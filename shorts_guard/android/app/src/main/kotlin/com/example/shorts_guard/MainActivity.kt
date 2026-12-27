package com.example.shortsguard

import android.accessibilityservice.AccessibilityServiceInfo
import android.content.Context
import android.content.Intent
import android.provider.Settings
import android.view.accessibility.AccessibilityManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    companion object {
        const val CHANNEL = "pym/native_guard"
        const val STATE_EVENT = "pym/native_guard_state"

        private var stateSink: EventChannel.EventSink? = null

        fun pushState(payload: Map<String, Any?>) {
            stateSink?.success(payload)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger: BinaryMessenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAccessibilityEnabled" -> result.success(isAccessibilityEnabled())
                "openAccessibilitySettings" -> {
                    val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS)
                    intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    startActivity(intent)
                    result.success(null)
                }
                "openPlatform" -> {
                    val targetPackage = call.argument<String>("packageName")
                    val launchIntent = targetPackage?.let(packageManager::getLaunchIntentForPackage)
                    if (launchIntent == null) {
                        result.success(false)
                    } else {
                        launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        startActivity(launchIntent)
                        result.success(true)
                    }
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, STATE_EVENT).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    stateSink = events
                    com.example.shortsguard.PymGuardService.instance?.emitCurrentState()
                }

                override fun onCancel(arguments: Any?) {
                    stateSink = null
                }
            },
        )
    }

    private fun isAccessibilityEnabled(): Boolean {
        val manager =
            getSystemService(Context.ACCESSIBILITY_SERVICE) as AccessibilityManager
        return manager.getEnabledAccessibilityServiceList(
            AccessibilityServiceInfo.FEEDBACK_ALL_MASK
        ).any { it.id.startsWith("$packageName/com.example.shortsguard.") }
    }
}
