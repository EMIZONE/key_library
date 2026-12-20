import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/app/app_version.dart';

void main() {
  test('in-app version matches pubspec and is displayed compactly', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec version must be x.y.z+build');
    final name = '${match!.group(1)}.${match.group(2)}.${match.group(3)}';
    final build = int.parse(match.group(4)!);

    expect(AppVersion.name, name);
    expect(AppVersion.buildNumber, build);
    expect(AppVersion.full, '$name+$build');
    expect(AppVersion.display, 'v$name ($build)');
  });
}
