import 'dart:io';

import 'package:path/path.dart' as p;

class CaptureTempCleanup {
  CaptureTempCleanup({Directory? root}) : _root = root;

  final Directory? _root;

  Directory get captureDirectory {
    final root = _root ?? Directory.systemTemp;
    return Directory(p.join(root.path, 'key_library_captures'));
  }

  Future<void> sweep() async {
    final directory = captureDirectory;
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    await directory.create(recursive: true);
  }
}
