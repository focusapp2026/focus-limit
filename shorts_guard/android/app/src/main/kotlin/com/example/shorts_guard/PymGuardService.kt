package com.example.shortsguard

import android.accessibilityservice.AccessibilityService
import android.os.SystemClock
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import org.json.JSONObject
import java.util.ArrayDeque
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class PymGuardService : AccessibilityService() {
    companion object {
        const val PREFS_NAME = "pym_guard"
        const val KEY_DAY = "dayKey"
        const val KEY_COUNTS = "counts"
        const val KEY_BLOCKED = "blockedAttempts"
        const val KEY_LOCK_PREFIX = "locked_"
        private const val EVENT_DEBOUNCE_MS = 700L
        private const val MAX_NODES_TO_INSPECT = 150
        var instance: PymGuardService? = null
            private set
    }

    private var todayKey = ""
    private val counts = mutableMapOf<String, Int>()
    private var blockedAttempts = 0
    private val lastEventAt = mutableMapOf<String, Long>()
    private val dayFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        todayKey = getSharedPreferences(PREFS_NAME, MODE_PRIVATE).getString(KEY_DAY, "") ?: ""
        resetIfNewDay()
        loadPersistedState()
        emitCurrentState()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null || event.eventType != AccessibilityEvent.TYPE_VIEW_SCROLLED) return
        resetIfNewDay()
        val packageName = event.packageName?.toString() ?: return
        val platform = when (packageName) {
            "com.zhiliaoapp.musically", "com.ss.android.ugc.trill" -> "tiktok"
            "com.instagram.android" -> "instagramReels"
            "com.google.android.youtube" ->
                if (isYouTubeShortsScreen()) "youtubeShorts" else "youtubeLong"
            else -> return
        }
        val now = SystemClock.elapsedRealtime()
        if (now - (lastEventAt[platform] ?: 0L) < EVENT_DEBOUNCE_MS) return
        lastEventAt[platform] = now
        if (isLocked(platform)) {
            exitAndLock(platform)
            return
        }
        val nextCount = (counts[platform] ?: 0) + 1
        counts[platform] = nextCount
        persist()
        emitCurrentState()
        if (nextCount >= limitFor(platform)) {
            setLocked(platform)
            exitAndLock(platform)
        }
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    fun emitCurrentState() {
        MainActivity.pushState(
            mapOf("dayKey" to todayKey, "counts" to counts.toMap(), "blockedAttempts" to blockedAttempts),
        )
    }

    private fun isYouTubeShortsScreen(): Boolean {
        val root = rootInActiveWindow ?: return false
        val pending = ArrayDeque<AccessibilityNodeInfo>()
        pending.add(root)
        var inspected = 0
        while (pending.isNotEmpty() && inspected < MAX_NODES_TO_INSPECT) {
            val node = pending.removeFirst()
            inspected++
            val resourceMarker = node.viewIdResourceName.orEmpty().lowercase(Locale.ROOT)
            val labelMarker = listOfNotNull(
                node.text?.toString(),
                node.contentDescription?.toString(),
            ).joinToString(" ").lowercase(Locale.ROOT)
            if (
                resourceMarker.contains("shorts") ||
                resourceMarker.contains("reel") ||
                labelMarker.contains("shorts player") ||
                labelMarker.contains("shorts video") ||
                labelMarker.contains("shorts feed")
            ) return true
            for (index in 0 until node.childCount) {
                node.getChild(index)?.let(pending::addLast)
            }
        }
        return false
    }

    private fun limitFor(platform: String): Int = if (platform == "youtubeLong") 2 else 5

    private fun isLocked(platform: String): Boolean =
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE).getBoolean(KEY_LOCK_PREFIX + platform, false)

    private fun setLocked(platform: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
            .putBoolean(KEY_LOCK_PREFIX + platform, true).apply()
    }

    private fun exitAndLock(platform: String) {
        blockedAttempts += 1
        persist()
        performGlobalAction(GLOBAL_ACTION_HOME)
        emitCurrentState()
    }

    private fun loadPersistedState() {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        counts.clear()
        try {
            val stored = JSONObject(prefs.getString(KEY_COUNTS, "{}") ?: "{}")
            for (platform in listOf("tiktok", "instagramReels", "youtubeShorts", "youtubeLong")) {
                if (stored.has(platform)) counts[platform] = stored.optInt(platform, 0)
            }
        } catch (_: Exception) {
            counts.clear()
        }
        blockedAttempts = prefs.getInt(KEY_BLOCKED, 0)
    }

    private fun persist() {
        val storedCounts = JSONObject()
        counts.forEach { (platform, count) -> storedCounts.put(platform, count) }
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
            .putString(KEY_DAY, todayKey)
            .putString(KEY_COUNTS, storedCounts.toString())
            .putInt(KEY_BLOCKED, blockedAttempts).apply()
    }

    private fun resetIfNewDay() {
        val key = dayFormat.format(Date())
        if (key == todayKey) return
        todayKey = key
        counts.clear()
        blockedAttempts = 0
        lastEventAt.clear()
        val editor = getSharedPreferences(PREFS_NAME, MODE_PRIVATE).edit()
        for (platform in listOf("tiktok", "instagramReels", "youtubeShorts", "youtubeLong")) {
            editor.putBoolean(KEY_LOCK_PREFIX + platform, false)
        }
        editor.putString(KEY_DAY, key).putString(KEY_COUNTS, "{}").putInt(KEY_BLOCKED, 0).apply()
    }
}
