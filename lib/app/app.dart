import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;

import '../features/lock/lock_screen.dart';
import '../l10n/app_strings.dart';
import 'app_dependencies.dart';
import 'app_theme.dart';
import 'home_shell.dart';
import 'settings_controller.dart';

class KeyLibraryApp extends StatefulWidget {
  const KeyLibraryApp({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<KeyLibraryApp> createState() => _KeyLibraryAppState();
}

class _KeyLibraryAppState extends State<KeyLibraryApp> {
  @override
  void dispose() {
    widget.dependencies.dispose();
    super.dispose();
  }

  Widget _buildApp(SettingsController? settings) {
    final lockService = widget.dependencies.lockService;
    return MaterialApp(
      title: 'Key Library',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      themeMode: settings?.themeMode ?? ThemeMode.system,
      locale: settings?.locale,
      supportedLocales: AppStrings.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        AppStringsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: lockService != null && settings != null
          ? AppLockGate(
              settings: settings,
              lockService: lockService,
              repository: widget.dependencies.repository,
              historyRepository: widget.dependencies.scanHistoryRepository,
              child: HomeShell(dependencies: widget.dependencies),
            )
          : HomeShell(dependencies: widget.dependencies),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = widget.dependencies.settings;
    if (settings == null) return _buildApp(null);
    return ListenableBuilder(
      listenable: settings,
      builder: (BuildContext context, Widget? child) => _buildApp(settings),
    );
  }
}
