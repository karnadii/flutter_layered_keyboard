import CoreHaptics
import Flutter
import Testing
@testable import flutter_layered_keyboard_haptics

struct RunnerTests {
  @Test @MainActor func capabilitiesReflectHardware() {
    let plugin = FlutterLayeredKeyboardHapticsPlugin()
    var response: Any?
    plugin.handle(FlutterMethodCall(methodName: "getCapabilities", arguments: nil)) {
      response = $0
    }

    let capabilities = response as? [String: Any]
    let supportsHaptics = CHHapticEngine.capabilitiesForHardware().supportsHaptics
    #expect(capabilities?["hasVibrator"] as? Bool == supportsHaptics)
    #expect(capabilities?["hasAmplitudeControl"] as? Bool == supportsHaptics)
    #expect(capabilities?["isTouchVibrationEnabled"] is NSNull)
  }
}
