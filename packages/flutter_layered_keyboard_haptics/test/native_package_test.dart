import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the iOS package has the version and the minimum of the Dart one', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final podspec = File(
      'ios/flutter_layered_keyboard_haptics.podspec',
    ).readAsStringSync();
    final swift = File(
      'ios/flutter_layered_keyboard_haptics/Package.swift',
    ).readAsStringSync();
    final version = RegExp(
      r'^version: (\S+)',
      multiLine: true,
    ).firstMatch(pubspec)![1];

    expect(podspec, contains("s.version          = '$version'"));
    // The minimum of the oldest Flutter in the pubspec.
    expect(podspec, contains("s.platform = :ios, '13.0'"));
    expect(swift, contains('.iOS("13.0")'));
  });
}
