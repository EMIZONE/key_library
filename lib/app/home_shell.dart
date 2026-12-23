import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../features/catalog/catalog_screen.dart';
import '../features/identify/identify_screen.dart';
import '../l10n/app_strings.dart';
import 'app_dependencies.dart';
import 'motion.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final service = widget.dependencies.reprocessService;
    if (service != null) {
      unawaited(service.runIfNeeded());
    }
  }

  void _openCatalog() {
    if (_index == 1) return;
    setState(() => _index = 1);
  }

  void _selectTab(int value) {
    if (value == _index) return;
    setState(() => _index = value);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final duration = motionDuration(context, AppMotion.page);
    return Scaffold(
      body: AnimatedSwitcher(
        duration: duration,
        reverseDuration: motionDuration(context, AppMotion.pageReverse),
        switchInCurve: AppMotion.standard,
        switchOutCurve: AppMotion.exit,
        transitionBuilder: (Widget child, Animation<double> animation) {
          // Catalog enters from the right (and leaves to the right when going
          // back); Identify mirrors the movement from the left.
          final fromRight =
              child.key == const ValueKey<String>('catalog-screen');
          final offset = Tween<Offset>(
            begin: Offset(fromRight ? 1.0 : -1.0, 0),
            end: Offset.zero,
          ).animate(animation);
          return SlideTransition(
            position: offset,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        child: _index == 0
            ? IdentifyScreen(
                key: const ValueKey<String>('identify-screen'),
                dependencies: widget.dependencies,
                onOpenCatalog: _openCatalog,
              )
            : CatalogScreen(
                key: const ValueKey<String>('catalog-screen'),
                dependencies: widget.dependencies,
              ),
      ),
      // Catalog keeps the bottom navigation. Identify hides it so the camera
      // fills the screen; its bottom key button opens the catalog instead.
      bottomNavigationBar: _index == 1
          ? NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _selectTab,
              destinations: <NavigationDestination>[
                NavigationDestination(
                  icon: const Icon(Icons.center_focus_strong_outlined),
                  selectedIcon: const Icon(Icons.center_focus_strong),
                  label: s.t('Identificar'),
                ),
                NavigationDestination(
                  icon: const Icon(Icons.key_outlined),
                  selectedIcon: const Icon(Icons.key),
                  label: s.t('Catálogo'),
                ),
              ],
            )
          : null,
    );
  }
}
