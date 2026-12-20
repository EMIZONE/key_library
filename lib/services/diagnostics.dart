import 'package:flutter/foundation.dart' show kDebugMode;

/// Whether the `[Key...]` diagnostic logs and detection overlays are produced.
///
/// Always on in debug builds. Release builds enable it only when compiled with
/// `--dart-define=KEY_DIAGNOSTICS=true`, which also makes the Android package
/// debuggable (see `android/app/build.gradle.kts`) so its log and database can
/// be read over adb. Being a compile-time constant, it is also valid inside the
/// worker isolate and the logging code is removed from normal release builds.
const bool kKeyDiagnostics =
    kDebugMode || bool.fromEnvironment('KEY_DIAGNOSTICS');
