import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Best-effort rotating file sink for the `[Key...]` diagnostic lines.
///
/// `logcat` drops earlier sessions once its ring buffer wraps. Mirroring the
/// app's own diagnostic prints to a small rotating file keeps recent capture,
/// enrollment, and matching details available for later review without adding
/// any work to the recognition pipeline itself.
class DebugLog {
  DebugLog({
    required this.directory,
    this.fileName = 'key_library_debug.log',
    this.maxBytes = 512 * 1024,
  });

  static const String _prefix = '[Key';

  final Directory directory;
  final String fileName;
  final int maxBytes;

  RandomAccessFile? _file;
  int _size = 0;
  bool _closed = false;

  static const String _markerFileName = '.key_library_diagnostics_enabled';

  static DebugLog? _installed;
  static DebugPrintCallback? _previousDebugPrint;
  static Directory? _defaultDirectory;

  static DebugLog? get current => _installed;

  File get file => File('${directory.path}${Platform.pathSeparator}$fileName');

  File get rotatedFile => File('${file.path}.1');

  /// Remembers where diagnostics should be written when enabled later from
  /// the hidden Settings toggle.
  static void configureDefaultDirectory(Directory directory) {
    _defaultDirectory = directory;
  }

  /// Whether persistent diagnostics were enabled from Settings.
  static bool get isPersistentlyEnabled {
    final directory = _defaultDirectory;
    if (directory == null) return false;
    return File(
      '${directory.path}${Platform.pathSeparator}$_markerFileName',
    ).existsSync();
  }

  /// Toggles persistent diagnostics and installs or removes the file sink.
  /// Returns whether diagnostics are now enabled.
  static bool togglePersistent() {
    final directory = _defaultDirectory;
    if (directory == null) return false;
    final marker = File(
      '${directory.path}${Platform.pathSeparator}$_markerFileName',
    );
    final enable = !marker.existsSync();
    try {
      if (enable) {
        directory.createSync(recursive: true);
        marker.writeAsStringSync('1');
        install(directory: directory);
      } else {
        if (marker.existsSync()) marker.deleteSync();
        detach();
      }
    } on Object {
      return _installed != null;
    }
    return enable;
  }

  /// Routes `debugPrint` messages that start with `[Key` into a rotating file.
  /// Returns the installed sink; [detach] restores the previous printer.
  static DebugLog install({
    required Directory directory,
    String fileName = 'key_library_debug.log',
    int maxBytes = 512 * 1024,
  }) {
    detach();
    final log = DebugLog(
      directory: directory,
      fileName: fileName,
      maxBytes: maxBytes,
    );
    final previous = debugPrint;
    _previousDebugPrint = previous;
    _installed = log;
    debugPrint = (String? message, {int? wrapWidth}) {
      previous(message, wrapWidth: wrapWidth);
      if (message != null && message.startsWith(_prefix)) {
        _installed?.write(message);
      }
    };
    return log;
  }

  /// Restores the original `debugPrint` and closes the installed file.
  static void detach() {
    final previous = _previousDebugPrint;
    if (previous != null) {
      debugPrint = previous;
      _previousDebugPrint = null;
    }
    _installed?.close();
    _installed = null;
  }

  /// Appends one line, rotating the file when it would exceed [maxBytes].
  void write(String message) {
    if (_closed) return;
    try {
      final line = '${DateTime.now().toUtc().toIso8601String()} $message\n';
      final bytes = utf8.encode(line);
      if (_size > 0 && _size + bytes.length > maxBytes) {
        _rotate();
      }
      _file ??= _open();
      _file!.writeFromSync(bytes);
      _size += bytes.length;
    } on Object {
      // Diagnostics must never interfere with capture or matching.
      try {
        _file?.closeSync();
      } on Object {
        // Ignore a failing close; the next write will reopen the file.
      }
      _file = null;
      _size = 0;
    }
  }

  RandomAccessFile _open() {
    directory.createSync(recursive: true);
    final target = file;
    _size = target.existsSync() ? target.lengthSync() : 0;
    return target.openSync(mode: FileMode.append);
  }

  void _rotate() {
    _file?.closeSync();
    _file = null;
    _size = 0;
    final previous = rotatedFile;
    if (previous.existsSync()) previous.deleteSync();
    if (file.existsSync()) file.renameSync(previous.path);
  }

  void close() {
    _closed = true;
    try {
      _file?.closeSync();
    } on Object {
      // Ignore close failures during shutdown.
    }
    _file = null;
  }
}
