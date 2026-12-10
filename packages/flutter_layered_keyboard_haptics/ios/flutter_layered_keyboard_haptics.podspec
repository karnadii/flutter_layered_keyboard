Pod::Spec.new do |s|
  s.name             = 'flutter_layered_keyboard_haptics'
  s.version          = '0.1.0-dev.1'
  s.summary          = 'Haptic pulses for flutter_layered_keyboard with their own switch and strength.'
  s.description      = <<-DESC
Haptic pulses for flutter_layered_keyboard with their own switch and
strength, on Android and iOS.
                       DESC
  s.homepage         = 'https://github.com/karnadii/flutter_layered_keyboard'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Ujang Karnadi' => 'https://github.com/karnadii' }
  s.source           = { :path => '.' }
  s.source_files = 'flutter_layered_keyboard_haptics/Sources/flutter_layered_keyboard_haptics/**/*'
  s.dependency 'Flutter'
  s.platform = :ios, '15.0'

  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version = '5.0'

  # This plugin uses no API that requires a reason, so the privacy
  # manifest records nothing. If that changes, uncomment this and fill
  # in PrivacyInfo.xcprivacy.
  # s.resource_bundles = {'flutter_layered_keyboard_haptics_privacy' => ['flutter_layered_keyboard_haptics/Sources/flutter_layered_keyboard_haptics/PrivacyInfo.xcprivacy']}
end
