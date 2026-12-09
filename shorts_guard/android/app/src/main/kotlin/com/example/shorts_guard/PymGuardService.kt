package com.example.shortsguard

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.view.accessibility.AccessibilityEvent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

class PymGuardService : AccessibilityService() {

    companion object {
        const val CHANNEL = "pym/native_guard"
        const val STATE_EVENT = "pym/native_guard_state"
        const val PREFS_NAME = "pym_guard"
        const val KEY_DAY = "dayKey"
        const val KEY_COUNTS = "counts"
        const val KEY_BLOCKED = "blockedAttempts"
        const val KEY_LOCK_PREFIX = "locked_"

        var instance: PymGuardService? = null
            private set
    }

    private var todayKey: String = ""
    private var counts: MutableMap<String, Int> = mutableMapOf()
    private var blockedAttempts: Int = 0
    private var lastVideoId: String? = null

    private val dayFormat = SimpleDateFormat("yyyy-MM-dd", Locale.US)

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
        resetIfNewDay()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        resetIfNewDay()

        val packageName = event.packageName?.toString() ?: return
        val platform = platformFor(packageName) ?: return

        if (platform.isShortFeed && event.eventType == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            onShortVideoShown(platform)
        }
    }

    override fun onInterrupt() {}

    override fun onDestroy() {
        instance = null
        super.onDestroy()
    }

    private fun platformFor(packageName: String): String? = when (packageName) {
        "com.zhiliaoapp.musically", "com.ss.android.ugc.trill" -> "tiktok"
        "com.instagram.android" -> "instagramReels"
        "com.google.android.youtube" -> "youtubeShortsOrLong"
        else -> null
    }

    private fun onShortVideoShown(platformKey: String) {
        val platform = platformKey.takeIf { it != "youtubeShortsOrLong" } ?: return
        if (isLocked(platform)) {
            exitAndLock(platform)
            return
        }
        val current = counts[platform] ?: 0
        counts[platform] = current + 1
        persist()
        emitState()

        if ((counts[platform] ?: 0) >= limitFor(platform)) {
            setLocked(platform)
            exitAndLock(platform)
        }
    }

    private fun limitFor(platform: String): Int = when (platform) {
        "youtubeLong" -> 2
        else -> 5
    }

    private fun isLocked(platform: String): Boolean =
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .getBoolean(KEY_LOCK_PREFIX + platform, false)

    private fun setLocked(platform: String) {
        getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_LOCK_PREFIX + platform, true)
            .apply()
    }

    private fun exitAndLock(platform: String) {
        blockedAttempts += 1
        persist()
        performGlobalAction(GLOBAL_ACTION_HOME)
        emitState()
    }

    private fun persist() {
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val countsJson = counts.entries.joinToString(",", "{", "}") { entry ->
            "\"${entry.key}\":${entry.value}"
        }
        prefs.edit()
            .putString(KEY_DAY, todayKey)
            .putString(KEY_COUNTS, countsJson)
            .putInt(KEY_BLOCKED, blockedAttempts)
            .apply()
    }

    private fun resetIfNewDay() {
        val key = dayFormat.format(Date())
        if (key == todayKey) return
        todayKey = key
        counts = mutableMapOf()
        blockedAttempts = 0
        val prefs = getSharedPreferences(PREFS_NAME, MODE_PRIVATE)
        val editor = prefs.edit()
        for (platform in listOf("tiktok", "instagramReels", "youtubeShorts", "youtubeLong")) {
            editor.putBoolean(KEY_LOCK_PREFIX + platform, false)
        }
        editor.putString(KEY_DAY, key).putString(KEY_COUNTS, "{}").putInt(KEY_BLOCKED, 0).apply()
    }

    private fun emitState() {
        val payload = mapOf(
            "dayKey" to todayKey,
            "counts" to counts.toMap(),
            "blockedAttempts" to blockedAttempts,
        )
        MainActivity.pushState(payload)
    }
}
