import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/debug_log.dart';

void main() {
  test('mirrors [Key diagnostics into a rotating file', () {
    final directory = Directory.systemTemp.createTempSync('keylib_debug_log_');
    addTearDown(() {
      DebugLog.detach();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final original = debugPrint;
    final log = DebugLog.install(directory: directory, maxBytes: 130);

    debugPrint('not a key diagnostic');
    debugPrint('[KeyMatch] first line');
    debugPrint('[KeyEnroll] second line with more text');
    debugPrint('[KeySeg] third line to force rotation');
    DebugLog.detach();

    expect(debugPrint, same(original));
    expect(log.rotatedFile.existsSync(), isTrue);
    final rotated = log.rotatedFile.readAsStringSync();
    final current = log.file.readAsStringSync();
    expect(rotated, contains('[KeyMatch] first line'));
    expect(rotated, contains('[KeyEnroll] second line with more text'));
    expect(current, contains('[KeySeg] third line to force rotation'));
    expect(rotated, isNot(contains('not a key diagnostic')));
    expect(current, isNot(contains('not a key diagnostic')));
  });

  test('persistent toggle installs and detaches the file sink', () {
    final directory = Directory.systemTemp.createTempSync('keylib_debug_log_');
    addTearDown(() {
      DebugLog.detach();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final original = debugPrint;
    DebugLog.configureDefaultDirectory(directory);
    expect(DebugLog.isPersistentlyEnabled, isFalse);
    expect(DebugLog.togglePersistent(), isTrue);
    expect(DebugLog.isPersistentlyEnabled, isTrue);
    expect(DebugLog.current, isNotNull);
    debugPrint('[KeyDiag] persistent line');
    expect(DebugLog.togglePersistent(), isFalse);
    expect(DebugLog.isPersistentlyEnabled, isFalse);
    expect(DebugLog.current, isNull);
    expect(debugPrint, same(original));
    debugPrint('[KeyDiag] after disable');
    final content = File(
      '${directory.path}${Platform.pathSeparator}key_library_debug.log',
    ).readAsStringSync();
    expect(content, contains('[KeyDiag] persistent line'));
    expect(content, isNot(contains('after disable')));
  });

  test('detach restores the previous debug printer', () {
    final directory = Directory.systemTemp.createTempSync('keylib_debug_log_');
    addTearDown(() {
      DebugLog.detach();
      if (directory.existsSync()) directory.deleteSync(recursive: true);
    });
    final original = debugPrint;
    final log = DebugLog.install(directory: directory);
    debugPrint('[KeyPerf] total=10ms');
    DebugLog.detach();
    debugPrint('[KeyPerf] after detach');

    expect(debugPrint, same(original));
    expect(log.file.readAsStringSync(), contains('[KeyPerf] total=10ms'));
    expect(log.file.readAsStringSync(), isNot(contains('after detach')));
  });
}
