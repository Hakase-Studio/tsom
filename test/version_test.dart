import 'dart:io';

import 'package:fasting/screens/about.dart';
import 'package:flutter_test/flutter_test.dart';

/// The version shown on the Hakase Studio page matches pubspec.yaml.
void main() {
  test('appVersion matches pubspec.yaml', () {
    final line = File('pubspec.yaml')
        .readAsLinesSync()
        .firstWhere((l) => l.startsWith('version:'));
    final version = line.split(':')[1].trim().split('+').first;
    expect(appVersion, version);
  });
}
