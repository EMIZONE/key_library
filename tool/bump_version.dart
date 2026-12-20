import 'dart:io';

/// Updates the app version in both pubspec.yaml and lib/app/app_version.dart.
///
/// Usage:
///   dart run tool/bump_version.dart              # keep version, increment build
///   dart run tool/bump_version.dart 0.7.0        # new version, increment build
///   dart run tool/bump_version.dart 0.7.0 --build 12
///   dart run tool/bump_version.dart --dry-run
void main(List<String> args) {
  String? requestedName;
  int? requestedBuild;
  var dryRun = false;

  for (var i = 0; i < args.length; i++) {
    final arg = args[i];
    if (arg == '--help' || arg == '-h') {
      stdout.writeln(
        'Usage: dart run tool/bump_version.dart [x.y.z] [--build N] [--dry-run]',
      );
      return;
    }
    if (arg == '--dry-run') {
      dryRun = true;
      continue;
    }
    if (arg == '--build') {
      if (i + 1 >= args.length) {
        stderr.writeln('--build requires a number.');
        exitCode = 64;
        return;
      }
      requestedBuild = int.tryParse(args[++i]);
      if (requestedBuild == null || requestedBuild <= 0) {
        stderr.writeln('--build must be a positive integer.');
        exitCode = 64;
        return;
      }
      continue;
    }
    if (arg.startsWith('-')) {
      stderr.writeln('Unknown option: $arg');
      exitCode = 64;
      return;
    }
    if (requestedName != null) {
      stderr.writeln('Only one version number may be supplied.');
      exitCode = 64;
      return;
    }
    requestedName = arg;
  }

  final pubspecFile = File('pubspec.yaml');
  final versionFile = File('lib/app/app_version.dart');
  if (!pubspecFile.existsSync() || !versionFile.existsSync()) {
    stderr.writeln('Run this command from the project root.');
    exitCode = 66;
    return;
  }

  final pubspec = pubspecFile.readAsStringSync();
  final versionPattern = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
    multiLine: true,
  );
  final current = versionPattern.firstMatch(pubspec);
  if (current == null) {
    stderr.writeln('pubspec.yaml does not contain a x.y.z+build version.');
    exitCode = 65;
    return;
  }
  final currentName = current.group(1)!;
  final currentBuild = int.parse(current.group(2)!);

  final String nextName;
  if (requestedName == null) {
    nextName = currentName;
  } else {
    final parts = requestedName.split('.');
    final normalized = parts.length == 2
        ? '${parts[0]}.${parts[1]}.0'
        : requestedName;
    if (!RegExp(r'^\d+\.\d+\.\d+$').hasMatch(normalized)) {
      stderr.writeln('Version must look like 0.6.0 or 0.7.');
      exitCode = 64;
      return;
    }
    nextName = normalized;
  }
  final nextBuild = requestedBuild ?? currentBuild + 1;

  final nextPubspec = pubspec.replaceFirst(
    versionPattern,
    'version: $nextName+$nextBuild',
  );
  final versionSource = versionFile.readAsStringSync();
  final nextVersionSource = versionSource
      .replaceFirst(
        RegExp(r"static const String name = '[^']*';"),
        "static const String name = '$nextName';",
      )
      .replaceFirst(
        RegExp(r'static const int buildNumber = \d+;'),
        'static const int buildNumber = $nextBuild;',
      );
  if (nextVersionSource == versionSource) {
    stderr.writeln('Could not update lib/app/app_version.dart.');
    exitCode = 65;
    return;
  }

  if (!dryRun) {
    pubspecFile.writeAsStringSync(nextPubspec);
    versionFile.writeAsStringSync(nextVersionSource);
  }
  stdout.writeln(
    '${dryRun ? 'Would set' : 'Set'} version $nextName+$nextBuild '
    '(was $currentName+$currentBuild). Rebuild and reinstall the app to see it.',
  );
}
