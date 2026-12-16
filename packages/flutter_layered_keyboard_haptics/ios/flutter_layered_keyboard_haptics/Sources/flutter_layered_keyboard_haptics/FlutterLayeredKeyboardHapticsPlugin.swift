import CoreHaptics
import Flutter
import UIKit

/// Vibrates for the keyboard with feedback generators, kept prepared.
public class FlutterLayeredKeyboardHapticsPlugin: NSObject, FlutterPlugin {
  private let lightGenerator = UIImpactFeedbackGenerator(style: .light)
  private let mediumGenerator = UIImpactFeedbackGenerator(style: .medium)

  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "flutter_layered_keyboard_haptics",
      binaryMessenger: registrar.messenger())
    let instance = FlutterLayeredKeyboardHapticsPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "vibrate":
      let args = call.arguments as? [String: Any]
      let strength = (args?["strength"] as? NSNumber)?.doubleValue ?? 0.5
      guard strength > 0 else {
        result(nil)
        return
      }
      let effect = args?["effect"] as? String ?? "key"
      let amplitude = (args?["amplitude"] as? NSNumber)?.intValue ?? 255
      // iOS has no public way around its own switch, so `always` and
      // `followSystem` play the same pulse here: the generator by kind,
      // with the amplitude Dart sends as the intensity.
      let intensity = CGFloat(max(0, min(255, amplitude))) / 255.0
      let generator = effect == "strong" ? mediumGenerator : lightGenerator
      generator.prepare()
      generator.impactOccurred(intensity: intensity)
      // Kept prepared, so the next pulse is already warm.
      generator.prepare()
      result(nil)
    case "getCapabilities":
      let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
      result([
        "hasVibrator": supportsHaptics,
        "hasAmplitudeControl": supportsHaptics,
        "isTouchVibrationEnabled": NSNull(),
      ])
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
