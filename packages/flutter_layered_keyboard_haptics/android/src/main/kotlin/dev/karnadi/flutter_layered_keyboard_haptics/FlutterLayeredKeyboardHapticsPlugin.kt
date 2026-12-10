package dev.karnadi.flutter_layered_keyboard_haptics

import android.content.Context
import android.media.AudioAttributes
import android.os.Build
import android.os.VibrationAttributes
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.HapticFeedbackConstants
import android.view.View
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// The usage every `always` pulse carries. Android applies the user's
// settings per usage: touch usage follows the touch vibration setting
// (the HAPTIC_FEEDBACK_ENABLED setting, replaced by USAGE_TOUCH in API
// 33), so a vibration that follows it is dropped while touch vibration
// is off. Media usage is governed by the separate media vibration
// intensity instead, and is documented for interactive media "that isn't
// for touch feedback specifically". Change this one constant if the
// test on a phone says otherwise.
private const val ALWAYS_USAGE = VibrationAttributes.USAGE_MEDIA

/** Vibrates for the keyboard: by the system's effects, or by its own. */
class FlutterLayeredKeyboardHapticsPlugin :
    FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private var context: Context? = null
    private var activityView: View? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        context = null
        activityView = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activityView = binding.activity.window.decorView
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activityView = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activityView = binding.activity.window.decorView
    }

    override fun onDetachedFromActivity() {
        activityView = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "vibrate" -> {
                // A failed pulse must not break typing, so nothing throws
                // out of here.
                try {
                    vibrate(
                        mode = call.argument<String>("mode"),
                        effect = call.argument<String>("effect") ?: "key",
                        durationMs = call.argument<Number>("durationMs")?.toLong() ?: 20L,
                        amplitude = call.argument<Number>("amplitude")?.toInt() ?: 255,
                        strength = call.argument<Number>("strength")?.toDouble() ?: 0.5,
                    )
                } catch (ignored: Exception) {
                    // No motor answers this pulse.
                }
                result.success(null)
            }
            "getCapabilities" -> result.success(capabilities())
            else -> result.notImplemented()
        }
    }

    private fun vibrate(
        mode: String?,
        effect: String,
        durationMs: Long,
        amplitude: Int,
        strength: Double,
    ) {
        if (mode == "always") {
            vibrateAlways(durationMs, amplitude, strength)
        } else {
            // The system's own effects, with the settings they follow.
            // FLAG_IGNORE_VIEW_SETTING only skips this view's own switch.
            activityView?.performHapticFeedback(
                hapticConstantFor(effect),
                HapticFeedbackConstants.FLAG_IGNORE_VIEW_SETTING,
            )
        }
    }

    private fun hapticConstantFor(effect: String): Int = when (effect) {
        "tick" ->
            if (Build.VERSION.SDK_INT >= 34) {
                HapticFeedbackConstants.SEGMENT_TICK
            } else {
                HapticFeedbackConstants.CLOCK_TICK
            }
        "strong" ->
            if (Build.VERSION.SDK_INT >= 23) {
                HapticFeedbackConstants.CONTEXT_CLICK
            } else {
                HapticFeedbackConstants.LONG_PRESS
            }
        else ->
            if (Build.VERSION.SDK_INT >= 27) {
                HapticFeedbackConstants.KEYBOARD_PRESS
            } else {
                HapticFeedbackConstants.KEYBOARD_TAP
            }
    }

    private fun vibrateAlways(durationMs: Long, amplitude: Int, strength: Double) {
        val vibrator = vibrator() ?: return
        if (!vibrator.hasVibrator()) return
        val milliseconds = durationMs.coerceAtLeast(1L)
        if (Build.VERSION.SDK_INT >= 26) {
            val effect = if (vibrator.hasAmplitudeControl()) {
                VibrationEffect.createOneShot(milliseconds, amplitude.coerceIn(1, 255))
            } else {
                // Without amplitude control a setting can only say how
                // long: stronger asks for longer.
                val grown = (milliseconds * (0.5 + strength.coerceIn(0.0, 1.0)))
                    .toLong()
                    .coerceAtLeast(1L)
                VibrationEffect.createOneShot(grown, VibrationEffect.DEFAULT_AMPLITUDE)
            }
            if (Build.VERSION.SDK_INT >= 33) {
                vibrator.vibrate(effect, VibrationAttributes.createForUsage(ALWAYS_USAGE))
            } else {
                // The same usage, in the spelling these levels take.
                val attributes = AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
                vibrator.vibrate(effect, attributes)
            }
        } else {
            vibrator.vibrate(milliseconds)
        }
    }

    private fun vibrator(): Vibrator? {
        val appContext = context ?: return null
        return if (Build.VERSION.SDK_INT >= 31) {
            appContext.getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            appContext.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun capabilities(): Map<String, Any?> {
        val vibrator = vibrator()
        val hasAmplitudeControl = Build.VERSION.SDK_INT >= 26 &&
            (vibrator?.hasAmplitudeControl() ?: false)
        val resolver = context?.contentResolver
        val touchEnabled: Boolean? = try {
            if (resolver == null) {
                null
            } else {
                Settings.System.getInt(resolver, Settings.System.HAPTIC_FEEDBACK_ENABLED) == 1
            }
        } catch (ignored: Exception) {
            null
        }
        return mapOf(
            "hasVibrator" to (vibrator?.hasVibrator() ?: false),
            "hasAmplitudeControl" to hasAmplitudeControl,
            "isTouchVibrationEnabled" to touchEnabled,
        )
    }

    private companion object {
        const val CHANNEL = "flutter_layered_keyboard_haptics"
    }
}
