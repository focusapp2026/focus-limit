package com.example.shortsguard

import android.accessibilityservice.AccessibilityService
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.ArrayDeque
import java.util.Date
import java.util.Locale

class PymGuardService : AccessibilityService() {
    companion object {
        const val PREFS_NAME = "pym_guard"
        const val KEY_DAY = "dayKey"
        const val KEY_COUNTS = "counts"
        const val KEY_BLOCKED = "blockedAttempts"
        const val KEY_LOCK_PREFIX = "locked_"
        var instance: PymGuardService? = null
            private set
    }

    private val platforms = listOf("tiktok", "instagramReels", "youtubeShorts", "youtubeLong")
    private val handler = Handler(Looper.getMainLooper())
    private val lastEventAt = mutableMapOf<String, Long>()
    private val lastBlockedAt = mutableMapOf<String, Long>()
    private val dayFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)

    private var todayKey = ""
    private val counts = mutableMapOf<String, Int>()
    private var blockedAttempts = 0
    private var activeFeedPlatform = ""
    private var activeYoutubeSurface = "other"
    private var lastYoutubeLongFingerprint = ""
    private var pendingYoutubeEventType = AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED
    private var lastShortScrollAt = 0L

    private val inspectYoutubeRunnable = Runnable {
        inspectYouTube(pendingYoutubeEventType)
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        todayKey = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getString(KEY_DAY, "") ?: ""
        resetIfNewDay()
        loadPersistedState()
        emitCurrentState()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val packageName = event.packageName?.toString() ?: return
        if (packageName !in setOf(
                "com.zhiliaoapp.musically",
                "com.ss.android.ugc.trill",
                "com.instagram.android",
                "com.google.android.youtube",
            )
        ) return

        resetIfNewDay()

        if (packageName == "com.google.android.youtube") {
            if (event.eventType == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED ||
                event.eventType == AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED ||
                event.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED
            ) {
                pendingYoutubeEventType = event.eventType
                handler.removeCallbacks(inspectYoutubeRunnable)
                handler.postDelayed(inspectYoutubeRunnable, 220L)
            }
            return
        }

        val platform = when (packageName) {
            "com.zhiliaoapp.musically", "com.ss.android.ugc.trill" -> "tiktok"
            "com.instagram.android" -> "instagramReels"
            else -> return
        }

        when (event.eventType) {
            AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED -> {
                if (activeFeedPlatform != platform) {
                    activeFeedPlatform = platform
                    consumeVideo(platform)
                }
            }
            AccessibilityEvent.TYPE_VIEW_SCROLLED -> {
                activeFeedPlatform = platform
                consumeVideo(platform)
            }
        }
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        handler.removeCallbacks(inspectYoutubeRunnable)
        instance = null
        super.onDestroy()
    }

    fun emitCurrentState() {
        MainActivity.pushState(
            mapOf(
                "dayKey" to todayKey,
                "counts" to counts.toMap(),
                "blockedAttempts" to blockedAttempts,
            ),
        )
    }

    private fun consumeVideo(platform: String) {
        val now = SystemClock.elapsedRealtime()
        val previous = lastEventAt[platform] ?: 0L
        if (now - previous < 650L) return
        lastEventAt[platform] = now

        if (isLocked(platform)) {
            blockAttempt(platform)
            return
        }

        counts[platform] = ((counts[platform] ?: 0) + 1).coerceAtMost(limitFor(platform))
        persist()
        emitCurrentState()
    }

    private fun inspectYouTube(eventType: Int) {
        resetIfNewDay()

        if (isLocked("youtubeShorts") && isLocked("youtubeLong")) {
            activeYoutubeSurface = "other"
            blockAttempt("youtube", markLocked = false)
            return
        }

        val root = rootInActiveWindow ?: return
        val surface = inspectYouTubeTree(root)

        when (surface.kind) {
            "shorts" -> {
                if (activeYoutubeSurface != "shorts") {
                    activeYoutubeSurface = "shorts"
                    lastYoutubeLongFingerprint = ""
                    consumeVideo("youtubeShorts")
                } else if (eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
                    val now = SystemClock.elapsedRealtime()
                    if (now - lastShortScrollAt >= 900L) {
                        lastShortScrollAt = now
                        consumeVideo("youtubeShorts")
                    }
                }
            }
            "long" -> {
                activeYoutubeSurface = "long"
                if (surface.fingerprint.isNotBlank() &&
                    surface.fingerprint != lastYoutubeLongFingerprint
                ) {
                    lastYoutubeLongFingerprint = surface.fingerprint
                    consumeVideo("youtubeLong")
                }
            }
            else -> {
                activeYoutubeSurface = "other"
                lastYoutubeLongFingerprint = ""
            }
        }
    }

    private data class YouTubeSurface(
        val kind: String,
        val fingerprint: String = "",
    )

    private fun inspectYouTubeTree(root: AccessibilityNodeInfo): YouTubeSurface {
        val pending = ArrayDeque<AccessibilityNodeInfo>()
        val resourceIds = mutableListOf<String>()
        val visibleText = mutableListOf<String>()
        pending.add(root)
        var inspected = 0

        while (pending.isNotEmpty() && inspected < 450) {
            val node = pending.removeFirst()
            inspected++

            node.viewIdResourceName?.lowercase(Locale.ROOT)?.let(resourceIds::add)
            node.text?.toString()?.trim()?.takeIf(String::isNotEmpty)?.let(visibleText::add)
            node.contentDescription?.toString()?.trim()
                ?.takeIf(String::isNotEmpty)?.let(visibleText::add)

            for (index in 0 until node.childCount) {
                node.getChild(index)?.let(pending::addLast)
            }
        }

        val hasPlayer = resourceIds.any {
            it.contains("player") || it.contains("reel_watch")
        }
        val hasShortsMarker = resourceIds.any {
            it.contains("shorts_player") ||
                it.contains("shorts_view_pager") ||
                it.contains("reel_watch_player") ||
                it.contains("shorts_recycler")
        } || (
            hasPlayer && visibleText.any {
                val value = it.lowercase(Locale.ROOT)
                value.contains("shorts player") || value.contains("shorts video")
            }
        )

        if (hasShortsMarker) return YouTubeSurface("shorts")

        val hasWatchPlayer = resourceIds.any {
            it.contains("watch_player") ||
                it.contains("watch_page") ||
                it.contains("player_fragment")
        }
        if (!hasWatchPlayer) return YouTubeSurface("other")

        val ignoredLabels = setOf(
            "subscribe", "subscribed", "like", "dislike", "share",
            "comments", "home", "shorts", "subscriptions",
        )
        val fingerprintParts = visibleText
            .map(String::trim)
            .filter { it.length in 8..180 }
            .filterNot { it.lowercase(Locale.ROOT) in ignoredLabels }
            .distinct()
            .take(3)

        return YouTubeSurface("long", fingerprintParts.joinToString("|"))
    }

    private fun limitFor(platform: String): Int = when (platform) {
        "youtubeLong" -> 2
        "youtubeShorts", "tiktok", "instagramReels" -> 5
        else -> 0
    }

    private fun isLocked(platform: String): Boolean {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        return prefs.getBoolean(KEY_LOCK_PREFIX + platform, false) ||
            (counts[platform] ?: 0) >= limitFor(platform)
    }

    private fun setLocked(platform: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
            .putBoolean(KEY_LOCK_PREFIX + platform, true)
            .apply()
    }

    private fun blockAttempt(platform: String, markLocked: Boolean = true) {
        val now = SystemClock.elapsedRealtime()
        val previous = lastBlockedAt[platform] ?: 0L
        if (now - previous < 1800L) return
        lastBlockedAt[platform] = now

        if (markLocked) setLocked(platform)
        blockedAttempts++
        persist()
        performGlobalAction(GLOBAL_ACTION_HOME)
        emitCurrentState()
    }

    private fun loadPersistedState() {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        counts.clear()
        try {
            val stored = JSONObject(prefs.getString(KEY_COUNTS, "{}") ?: "{}")
            for (platform in platforms) {
                if (stored.has(platform)) {
                    counts[platform] = stored.optInt(platform, 0).coerceIn(0, limitFor(platform))
                }
            }
        } catch (_: Exception) {
            counts.clear()
        }
        blockedAttempts = prefs.getInt(KEY_BLOCKED, 0).coerceAtLeast(0)
    }

    private fun persist() {
        val storedCounts = JSONObject()
        counts.forEach { (platform, count) ->
            storedCounts.put(platform, count.coerceIn(0, limitFor(platform)))
        }
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
            .putString(KEY_DAY, todayKey)
            .putString(KEY_COUNTS, storedCounts.toString())
            .putInt(KEY_BLOCKED, blockedAttempts)
            .apply()
    }

    private fun resetIfNewDay() {
        val key = dayFormat.format(Date())
        if (key == todayKey) return

        todayKey = key
        counts.clear()
        blockedAttempts = 0
        lastEventAt.clear()
        lastBlockedAt.clear()
        activeFeedPlatform = ""
        activeYoutubeSurface = "other"
        lastYoutubeLongFingerprint = ""
        lastShortScrollAt = 0L

        val editor = getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
        for (platform in platforms) {
            editor.putBoolean(KEY_LOCK_PREFIX + platform, false)
        }
        editor.putString(KEY_DAY, key)
            .putString(KEY_COUNTS, "{}")
            .putInt(KEY_BLOCKED, 0)
            .apply()
        emitCurrentState()
    }
}
