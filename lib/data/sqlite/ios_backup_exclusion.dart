import 'dart:io';

import 'package:flutter/services.dart';

class IosBackupExclusion {
  IosBackupExclusion({MethodChannel? channel})
    : _channel =
          channel ?? const MethodChannel('offline_key_identifier/storage');

  final MethodChannel _channel;

  Future<void> excludeDirectory(String path) async {
    if (!Platform.isIOS) return;
    final bool? excluded = await _channel.invokeMethod<bool>(
      'excludeFromBackup',
      path,
    );
    if (excluded != true) {
      throw StateError(
        'The catalog directory could not be excluded from backup.',
      );
    }
  }
}
