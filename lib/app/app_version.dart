/// Visible application version.
///
/// Keep [name] and [buildNumber] in sync with `version: <name>+<buildNumber>`
/// in `pubspec.yaml`. `test/app/app_version_test.dart` enforces the match and
/// `tool/bump_version.dart` updates both files together.
class AppVersion {
  const AppVersion._();

  static const String name = '0.28.1';
  static const int buildNumber = 33;

  /// Compact form shown on the catalog and help screens.
  static const String display = 'v$name ($buildNumber)';

  /// Platform-style form, matching Android's versionName and versionCode.
  static const String full = '$name+$buildNumber';
}
