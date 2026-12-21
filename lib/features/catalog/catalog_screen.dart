import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_page_route.dart';
import '../../app/app_theme.dart';
import '../../app/app_version.dart';
import '../../app/keyboard_dismiss.dart';
import '../../app/motion.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../l10n/app_strings.dart';
import '../history/scan_history_screen.dart';
import '../settings/settings_screen.dart';
import 'catalog_controller.dart';
import 'enroll_screen.dart';
import 'key_organization.dart';
import 'profile_detail_screen.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<CatalogScreen> {
  late final CatalogController _controller;
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _collapsed = <int>{};
  final ValueNotifier<String> _query = ValueNotifier<String>('');
  static const int _unassignedSectionKey = -1;
  static const Duration _undoDeleteWindow = Duration(seconds: 5);
  final Set<int> _hiddenProfileIds = <int>{};
  final Set<int> _hiddenKeyringIds = <int>{};

  /// Profiles whose exit animation is still running. They stay in the list
  /// until [_finishLeavingKey] hides them for good.
  final Set<int> _leavingProfileIds = <int>{};
  Timer? _pendingDeleteTimer;
  Future<void> Function()? _pendingDeleteAction;

  @override
  void initState() {
    super.initState();
    _controller = CatalogController(
      repository: widget.dependencies.repository,
      pipelineId: widget.dependencies.pipelineId,
      dimensions: widget.dependencies.dimensions,
    );
    unawaited(_controller.load());
  }

  @override
  void dispose() {
    _pendingDeleteTimer?.cancel();
    final pending = _pendingDeleteAction;
    _pendingDeleteAction = null;
    if (pending != null) {
      unawaited(pending());
    }
    _searchController.dispose();
    _query.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _finishLeavingKey(int id) {
    if (!mounted || !_leavingProfileIds.contains(id)) return;
    setState(() {
      _leavingProfileIds.remove(id);
      _hiddenProfileIds.add(id);
    });
  }

  void _scheduleDelete({
    required String undoMessage,
    required Future<void> Function() deleteAction,
    required VoidCallback onUndo,
  }) {
    _pendingDeleteTimer?.cancel();
    final previous = _pendingDeleteAction;
    if (previous != null) unawaited(previous());
    _pendingDeleteAction = deleteAction;
    _pendingDeleteTimer = Timer(_undoDeleteWindow, () {
      final action = _pendingDeleteAction;
      _pendingDeleteAction = null;
      if (action != null) unawaited(action());
    });
    if (!mounted) return;
    final s = AppStrings.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: _undoDeleteWindow,
          content: Text(undoMessage),
          action: SnackBarAction(
            label: s.t('Deshacer'),
            onPressed: () {
              _pendingDeleteTimer?.cancel();
              _pendingDeleteTimer = null;
              _pendingDeleteAction = null;
              onUndo();
            },
          ),
        ),
      );
  }

  Future<void> _openSettings() async {
    final settings = widget.dependencies.settings;
    final lockService = widget.dependencies.lockService;
    if (settings == null || lockService == null) return;
    await Navigator.of(context).push<void>(
      AppPageRoute<void>(
        builder: (BuildContext context) => SettingsScreen(
          dependencies: widget.dependencies,
          settings: settings,
          lockService: lockService,
          onDataChanged: () => unawaited(_controller.load()),
        ),
      ),
    );
    if (mounted) await _controller.load();
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openEnroll({Set<int>? initialKeyringIds}) async {
    final saved = await Navigator.of(context).push<KeyProfile>(
      AppPageRoute<KeyProfile>(
        builder: (BuildContext context) => EnrollScreen(
          dependencies: widget.dependencies,
          initialKeyringIds: initialKeyringIds ?? const <int>{},
        ),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      final s = AppStrings.of(context);
      final names = <String>[
        for (final keyring in _controller.keyrings)
          if (initialKeyringIds?.contains(keyring.id) == true) keyring.name,
      ];
      _showMessage(
        names.isEmpty
            ? s.tf('Llave «{name}» guardada.', <String, Object?>{
                'name': saved.keywayCode,
              })
            : s.tf('Llave «{name}» guardada en {keyrings}.', <String, Object?>{
                'name': saved.keywayCode,
                'keyrings': names.map((n) => '«$n»').join(', '),
              }),
      );
    }
    await _controller.load();
  }

  Future<void> _openDetail(KeyProfile profile, String heroTag) async {
    final id = profile.id;
    if (id == null) return;
    await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (BuildContext context) => ProfileDetailScreen(
          dependencies: widget.dependencies,
          profileId: id,
          initialProfile: profile,
          heroTag: heroTag,
        ),
      ),
    );
    if (mounted) await _controller.load();
  }

  Future<void> _showAddSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      sheetAnimationStyle: kAppSheetAnimationStyle,
      builder: (BuildContext sheetContext) {
        final theme = Theme.of(sheetContext);
        final s = AppStrings.of(sheetContext);
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text(
                    s.t('¿Qué quieres añadir?'),
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                ListTile(
                  key: const ValueKey<String>('add-key-option'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const KeyIconAvatar(radius: 24),
                  title: Text(
                    s.t('Llave'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.t('Toma fotos y guarda una nueva llave en el catálogo'),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_openEnroll());
                  },
                ),
                const SizedBox(height: 4),
                ListTile(
                  key: const ValueKey<String>('add-keyring-option'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  leading: const KeyIconAvatar(
                    icon: Icons.folder_outlined,
                    radius: 24,
                  ),
                  title: Text(
                    s.t('Llavero'),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    s.t('Crea un grupo para organizar tus llaves'),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.of(sheetContext).pop();
                    unawaited(_createKeyring());
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<Keyring?> _createKeyring() async {
    final draft = await showKeyringEditDialog(context);
    if (draft == null || !mounted) return null;
    final s = AppStrings.of(context);
    try {
      final created = await widget.dependencies.repository.createKeyring(
        name: draft.name,
        colorValue: draft.colorValue,
      );
      _showMessage(
        s.tf('Llavero «{name}» creado.', <String, Object?>{
          'name': created.name,
        }),
      );
      await _controller.load();
      return created;
    } on Object {
      _showMessage(s.t('No se pudo crear el llavero.'));
      return null;
    }
  }

  Future<void> _editKeyring(Keyring keyring) async {
    final draft = await showKeyringEditDialog(context, existing: keyring);
    if (draft == null || !mounted) return;
    final s = AppStrings.of(context);
    try {
      await widget.dependencies.repository.updateKeyring(
        keyring.copyWith(
          name: draft.name,
          colorValue: draft.colorValue,
          clearColor: draft.colorValue == null,
        ),
      );
      _showMessage(s.t('Llavero actualizado.'));
      await _controller.load();
    } on Object {
      _showMessage(s.t('No se pudo actualizar el llavero.'));
    }
  }

  Future<void> _deleteKeyring(Keyring keyring) async {
    final id = keyring.id;
    if (id == null) return;
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(
            s.tf('¿Eliminar llavero «{name}»?', <String, Object?>{
              'name': keyring.name,
            }),
          ),
          content: Text(
            s.t(
              'Las llaves no se eliminarán: solo dejarán de estar agrupadas en este llavero.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('Cancelar')),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-delete-keyring'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.t('Eliminar')),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _hiddenKeyringIds.add(id));
    _scheduleDelete(
      undoMessage: s.tf('Llavero «{name}» eliminado.', <String, Object?>{
        'name': keyring.name,
      }),
      deleteAction: () async {
        try {
          await widget.dependencies.repository.deleteKeyring(id);
        } on Object {
          if (mounted) _showMessage(s.t('No se pudo eliminar el llavero.'));
        }
        if (mounted) {
          _hiddenKeyringIds.remove(id);
          setState(() {});
          await _controller.load();
        }
      },
      onUndo: () {
        if (!mounted) return;
        setState(() => _hiddenKeyringIds.remove(id));
      },
    );
  }

  Future<void> _editKeyLlaveros(KeyProfile profile) async {
    final id = profile.id;
    if (id == null) return;
    final s = AppStrings.of(context);
    final selected = await showKeyringMultiSelectDialog(
      context,
      title: s.tf('Llaveros de «{name}»', <String, Object?>{
        'name': profile.keywayCode,
      }),
      keyrings: _controller.keyrings,
      selectedIds: _controller.keyringsByProfile[id] ?? const <int>{},
      onCreateKeyring: (_) => _createKeyring(),
    );
    if (selected == null || !mounted) return;
    try {
      await widget.dependencies.repository.setProfileKeyrings(id, selected);
      _showMessage(s.t('Llaveros actualizados.'));
      await _controller.load();
    } on Object {
      _showMessage(s.t('No se pudieron actualizar los llaveros.'));
    }
  }

  Future<void> _changeKeyColor(KeyProfile profile) async {
    final s = AppStrings.of(context);
    final selection = await showKeyColorPicker(
      context,
      title: s.tf('Color de «{name}»', <String, Object?>{
        'name': profile.keywayCode,
      }),
      selectedValue: profile.colorValue,
    );
    if (selection == null || !mounted) return;
    try {
      await widget.dependencies.repository.updateProfileMetadata(
        profile.copyWith(
          colorValue: selection.colorValue,
          clearColor: selection.colorValue == null,
        ),
      );
      _showMessage(s.t('Color actualizado.'));
      await _controller.load();
    } on Object {
      _showMessage(s.t('No se pudo cambiar el color.'));
    }
  }

  Future<void> _renameKey(KeyProfile profile) async {
    final s = AppStrings.of(context);
    final controller = TextEditingController(text: profile.keywayCode);
    final newName = await showDialog<String>(
      context: context,
      builder: (BuildContext dialogContext) {
        String? errorText;
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            void submit() {
              final trimmed = controller.text.trim();
              if (trimmed.isEmpty) {
                setState(
                  () => errorText = s.t(
                    'El código de la llave no puede estar vacío.',
                  ),
                );
                return;
              }
              Navigator.of(dialogContext).pop(trimmed);
            }

            return AlertDialog(
              title: Text(s.t('Renombrar llave')),
              content: TextField(
                key: const ValueKey<String>('rename-key-field'),
                controller: controller,
                onTapOutside: dismissKeyboardOnTapOutside,
                autofocus: true,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: s.t('Código o nombre de la llave'),
                  border: const OutlineInputBorder(),
                  errorText: errorText,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: Text(s.t('Cancelar')),
                ),
                FilledButton(
                  key: const ValueKey<String>('rename-key-save'),
                  onPressed: submit,
                  child: Text(s.t('Guardar')),
                ),
              ],
            );
          },
        );
      },
    );
    if (newName == null || !mounted) return;
    try {
      await widget.dependencies.repository.updateProfileMetadata(
        profile.copyWith(keywayCode: newName),
      );
      _showMessage(s.t('Llave renombrada.'));
      await _controller.load();
    } on Object {
      _showMessage(s.t('No se pudo renombrar la llave.'));
    }
  }

  Future<void> _deleteKey(KeyProfile profile) async {
    final id = profile.id;
    if (id == null) return;
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text(
            s.tf('¿Eliminar llave «{name}»?', <String, Object?>{
              'name': profile.keywayCode,
            }),
          ),
          content: Text(
            s.t(
              'Se borrarán sus referencias y fotos guardadas. Esta acción no se puede deshacer.',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(s.t('Cancelar')),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-delete-key'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(s.t('Eliminar')),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _leavingProfileIds.add(id));
    _scheduleDelete(
      undoMessage: s.tf('Llave «{name}» eliminada.', <String, Object?>{
        'name': profile.keywayCode,
      }),
      deleteAction: () async {
        try {
          await widget.dependencies.repository.deleteProfile(id);
        } on Object {
          if (mounted) _showMessage(s.t('No se pudo eliminar la llave.'));
        }
        if (mounted) {
          _hiddenProfileIds.remove(id);
          _leavingProfileIds.remove(id);
          setState(() {});
          await _controller.load();
        }
      },
      onUndo: () {
        if (!mounted) return;
        setState(() {
          _hiddenProfileIds.remove(id);
          _leavingProfileIds.remove(id);
        });
      },
    );
  }

  Future<void> _handleKeyAction(KeyProfile profile, String action) async {
    switch (action) {
      case 'keyrings':
        await _editKeyLlaveros(profile);
      case 'color':
        await _changeKeyColor(profile);
      case 'rename':
        await _renameKey(profile);
      case 'delete':
        await _deleteKey(profile);
    }
  }

  String _keyringNamesFor(KeyProfile profile, List<Keyring> keyrings) {
    final ids = _controller.keyringsByProfile[profile.id] ?? const <int>{};
    return keyrings
        .where((keyring) => ids.contains(keyring.id))
        .map((keyring) => keyring.name)
        .join(' ');
  }

  bool _matchesQuery(KeyProfile profile, String query, List<Keyring> keyrings) {
    if (query.isEmpty) return true;
    final haystack = <String>[
      profile.keywayCode,
      profile.manufacturer ?? '',
      profile.notes,
      _keyringNamesFor(profile, keyrings),
    ].join(' ').toLowerCase();
    return haystack.contains(query);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(s.t('Catálogo de llaves')),
            Text(
              AppVersion.display,
              key: const ValueKey<String>('app-version'),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          if (widget.dependencies.settings != null &&
              widget.dependencies.lockService != null)
            IconButton(
              key: const ValueKey<String>('settings-button'),
              tooltip: s.t('Configuración'),
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          IconButton(
            key: const ValueKey<String>('scan-history-button'),
            tooltip: s.t('Escaneos recientes'),
            onPressed: () => Navigator.of(context).push<void>(
              AppPageRoute<void>(
                builder: (BuildContext context) =>
                    ScanHistoryScreen(dependencies: widget.dependencies),
              ),
            ),
            icon: const Icon(Icons.history),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _controller,
        builder: (BuildContext context, Widget? child) {
          final Widget content;
          if (_controller.isLoading && _controller.profiles.isEmpty) {
            content = const Center(
              key: ValueKey<String>('catalog-loading'),
              child: CircularProgressIndicator(),
            );
          } else if (_controller.error != null &&
              _controller.profiles.isEmpty) {
            content = _ErrorState(
              key: const ValueKey<String>('catalog-error'),
              message: s.localizeMessage(_controller.error!),
              onRetry: () => unawaited(_controller.load()),
            );
          } else if (_controller.profiles.isEmpty &&
              _controller.keyrings.isEmpty) {
            content = _EmptyCatalog(
              key: const ValueKey<String>('catalog-empty'),
              onAdd: _showAddSheet,
            );
          } else {
            content = _buildContent(context, theme, s);
          }
          return AnimatedSwitcher(
            duration: motionDuration(context, AppMotion.medium),
            switchInCurve: AppMotion.standard,
            switchOutCurve: AppMotion.exit,
            child: content,
          );
        },
      ),
      floatingActionButton: _CatalogAddFab(onPressed: _showAddSheet),
    );
  }

  Widget _buildContent(BuildContext context, ThemeData theme, AppStrings s) {
    return KeyedSubtree(
      key: const ValueKey<String>('catalog-content'),
      child: Column(
        children: <Widget>[
          if (_controller.missingEmbeddingCount > 0)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                s.tf(
                  '{count} llave(s) necesitan volver a enrolarse para el modelo actual.',
                  <String, Object?>{'count': _controller.missingEmbeddingCount},
                ),
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
            child: ValueListenableBuilder<String>(
              valueListenable: _query,
              builder: (BuildContext context, String query, Widget? child) {
                return TextField(
                  key: const ValueKey<String>('catalog-search-field'),
                  controller: _searchController,
                  onTapOutside: dismissKeyboardOnTapOutside,
                  onChanged: (String value) =>
                      _query.value = value.trim().toLowerCase(),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: s.t('Buscar por código, fabricante o llavero'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: s.t('Limpiar búsqueda'),
                            onPressed: () {
                              _searchController.clear();
                              _query.value = '';
                            },
                            icon: const Icon(Icons.clear),
                          ),
                    isDense: true,
                    filled: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _controller.load,
              child: ValueListenableBuilder<String>(
                valueListenable: _query,
                builder: (BuildContext context, String query, Widget? child) {
                  return AnimatedSwitcher(
                    duration: motionDuration(context, AppMotion.medium),
                    switchInCurve: AppMotion.standard,
                    switchOutCurve: AppMotion.exit,
                    child: _buildSections(context, query),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSections(BuildContext context, String query) {
    final s = AppStrings.of(context);
    final keyrings = _controller.keyrings
        .where((keyring) => !_hiddenKeyringIds.contains(keyring.id))
        .toList(growable: false);
    final profiles = _controller.profiles
        .where((profile) => !_hiddenProfileIds.contains(profile.id))
        .toList(growable: false);
    final memberships = _controller.keyringsByProfile;
    final slivers = <Widget>[];
    var hasAnyMatch = false;

    for (final keyring in keyrings) {
      final id = keyring.id;
      if (id == null) continue;
      final nameMatches =
          query.isNotEmpty && keyring.name.toLowerCase().contains(query);
      final keys = profiles
          .where(
            (profile) =>
                (memberships[profile.id] ?? const <int>{}).contains(id) &&
                (query.isEmpty ||
                    nameMatches ||
                    _matchesQuery(profile, query, keyrings)),
          )
          .toList(growable: false);
      if (query.isNotEmpty && !nameMatches && keys.isEmpty) continue;
      hasAnyMatch = true;
      final collapsed = _collapsed.contains(id);
      slivers.add(
        _CatalogSectionSliver(
          sectionKey: 'keyring-section-$id',
          icon: Icons.folder_outlined,
          colorValue: keyring.colorValue,
          title: keyring.name,
          count: keys.length,
          collapsed: collapsed,
          onToggle: () => setState(() {
            if (collapsed) {
              _collapsed.remove(id);
            } else {
              _collapsed.add(id);
            }
          }),
          menu: PopupMenuButton<String>(
            key: ValueKey<String>('keyring-menu-$id'),
            tooltip: s.t('Opciones del llavero'),
            onSelected: (String action) {
              switch (action) {
                case 'edit':
                  unawaited(_editKeyring(keyring));
                case 'add_key':
                  unawaited(_openEnroll(initialKeyringIds: <int>{id}));
                case 'delete':
                  unawaited(_deleteKeyring(keyring));
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'edit',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(s.t('Renombrar o cambiar color')),
                ),
              ),
              PopupMenuItem<String>(
                value: 'add_key',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.add_a_photo_outlined),
                  title: Text(s.t('Añadir llave')),
                ),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_outline),
                  title: Text(s.t('Eliminar llavero')),
                ),
              ),
            ],
          ),
          emptyChild: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: <Widget>[
                Expanded(child: Text(s.t('Este llavero aún no tiene llaves.'))),
                TextButton.icon(
                  key: ValueKey<String>('keyring-add-key-$id'),
                  onPressed: () =>
                      unawaited(_openEnroll(initialKeyringIds: <int>{id})),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(s.t('Añadir llave')),
                ),
              ],
            ),
          ),
          keys: keys,
          isLeaving: (int profileId) => _leavingProfileIds.contains(profileId),
          onExitCompleted: _finishLeavingKey,
          onOpen: _openDetail,
          onAction: _handleKeyAction,
        ),
      );
    }

    final unassigned = profiles
        .where(
          (profile) =>
              (memberships[profile.id] ?? const <int>{}).isEmpty &&
              _matchesQuery(profile, query, keyrings),
        )
        .toList(growable: false);
    if (unassigned.isNotEmpty) {
      hasAnyMatch = true;
      final collapsed = _collapsed.contains(_unassignedSectionKey);
      slivers.add(
        _CatalogSectionSliver(
          sectionKey: 'keyring-section-unassigned',
          icon: Icons.key_outlined,
          colorValue: null,
          title: s.t('Sin llavero'),
          count: unassigned.length,
          collapsed: collapsed,
          onToggle: () => setState(() {
            if (collapsed) {
              _collapsed.remove(_unassignedSectionKey);
            } else {
              _collapsed.add(_unassignedSectionKey);
            }
          }),
          keys: unassigned,
          isLeaving: (int profileId) => _leavingProfileIds.contains(profileId),
          onExitCompleted: _finishLeavingKey,
          onOpen: _openDetail,
          onAction: _handleKeyAction,
        ),
      );
    }

    if (!hasAnyMatch) {
      return CustomScrollView(
        key: const ValueKey<String>('catalog-no-match'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverFillRemaining(
            hasScrollBody: false,
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Icon(Icons.search_off, size: 56),
                    const SizedBox(height: 12),
                    Text(
                      s.t('No se encontraron llaves ni llaveros.'),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      key: const ValueKey<String>('catalog-sections'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: <Widget>[
        const SliverToBoxAdapter(child: SizedBox(height: 4)),
        ...slivers,
        const SliverToBoxAdapter(child: SizedBox(height: 96)),
      ],
    );
  }
}

/// Floating action button with its own rotation state so tapping it does not
/// rebuild the catalog.
class _CatalogAddFab extends StatefulWidget {
  const _CatalogAddFab({required this.onPressed});

  final VoidCallback onPressed;

  @override
  State<_CatalogAddFab> createState() => _CatalogAddFabState();
}

class _CatalogAddFabState extends State<_CatalogAddFab> {
  double _turns = 0;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return FloatingActionButton(
      key: const ValueKey<String>('add-catalog-button'),
      tooltip: s.t('Añadir llave o llavero'),
      onPressed: () {
        unawaited(HapticFeedback.selectionClick());
        setState(() => _turns += 0.125);
        widget.onPressed();
      },
      child: AnimatedRotation(
        turns: _turns,
        duration: motionDuration(context, AppMotion.medium),
        curve: AppMotion.emphasized,
        child: const Icon(Icons.add),
      ),
    );
  }
}

class _CatalogSectionSliver extends StatelessWidget {
  const _CatalogSectionSliver({
    required this.sectionKey,
    required this.icon,
    required this.colorValue,
    required this.title,
    required this.count,
    required this.collapsed,
    required this.onToggle,
    required this.keys,
    required this.isLeaving,
    required this.onExitCompleted,
    required this.onOpen,
    required this.onAction,
    this.menu,
    this.emptyChild,
  });

  final String sectionKey;
  final IconData icon;
  final int? colorValue;
  final String title;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;
  final List<KeyProfile> keys;
  final bool Function(int profileId) isLeaving;
  final ValueChanged<int> onExitCompleted;
  final Future<void> Function(KeyProfile profile, String heroTag) onOpen;
  final Future<void> Function(KeyProfile profile, String action) onAction;
  final Widget? menu;
  final Widget? emptyChild;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final borderColor = catalogSectionBorderColor(context, colorValue);
    final headerTint = catalogSectionHeaderTint(context, colorValue);
    final radius = BorderRadius.circular(16);
    final cardColor =
        theme.cardTheme.color ?? theme.colorScheme.surfaceContainerLow;
    final headerShape = RoundedRectangleBorder(
      borderRadius: collapsed
          ? radius
          : const BorderRadius.vertical(top: Radius.circular(16)),
    );

    final header = Material(
      color: headerTint,
      shape: headerShape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey<String>('$sectionKey-header'),
        onTap: () {
          unawaited(HapticFeedback.selectionClick());
          onToggle();
        },
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 9, 4, 9),
          child: Row(
            children: <Widget>[
              KeyIconAvatar(colorValue: colorValue, icon: icon, radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      count == 1
                          ? s.t('1 llave')
                          : s.tf('{count} llaves', <String, Object?>{
                              'count': count,
                            }),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (menu != null) menu!,
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: AnimatedRotation(
                  turns: collapsed ? 0 : 0.5,
                  duration: motionDuration(context, AppMotion.medium),
                  curve: AppMotion.standard,
                  child: Icon(
                    Icons.expand_more,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      sliver: DecoratedSliver(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(color: borderColor, width: 1.5),
        ),
        sliver: DecoratedSliver(
          decoration: BoxDecoration(color: cardColor, borderRadius: radius),
          sliver: SliverMainAxisGroup(
            slivers: <Widget>[
              SliverToBoxAdapter(child: header),
              if (!collapsed) ...<Widget>[
                const SliverToBoxAdapter(child: Divider(height: 1)),
                if (keys.isEmpty)
                  SliverToBoxAdapter(
                    child: Material(
                      type: MaterialType.transparency,
                      child:
                          emptyChild ??
                          const Padding(
                            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
                            child: SizedBox.shrink(),
                          ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: keys.length,
                    itemBuilder: (BuildContext context, int index) {
                      final profile = keys[index];
                      final profileId = profile.id;
                      final heroTag = '$sectionKey-key-avatar-$profileId';
                      Widget tile = _CatalogKeyTile(
                        profile: profile,
                        heroTag: heroTag,
                        onOpen: () => unawaited(onOpen(profile, heroTag)),
                        onAction: (String action) =>
                            unawaited(onAction(profile, action)),
                      );
                      if (profileId != null && isLeaving(profileId)) {
                        tile = _CollapseOut(
                          key: ValueKey<String>(
                            'catalog-leaving-$sectionKey-$profileId',
                          ),
                          onEnd: () => onExitCompleted(profileId),
                          child: tile,
                        );
                      }
                      return MotionReveal(
                        key: ValueKey<String>(
                          'catalog-reveal-$sectionKey-${profile.id ?? index}',
                        ),
                        index: index,
                        child: tile,
                      );
                    },
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 4)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CatalogKeyTile extends StatelessWidget {
  const _CatalogKeyTile({
    required this.profile,
    required this.heroTag,
    required this.onOpen,
    required this.onAction,
  });

  final KeyProfile profile;
  final String heroTag;
  final VoidCallback onOpen;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Material(
      type: MaterialType.transparency,
      child: ListTile(
        key: ValueKey<String>('catalog-key-${profile.id}'),
        leading: Hero(
          tag: heroTag,
          child: KeyIconAvatar(colorValue: profile.colorValue),
        ),
        title: Text(
          profile.keywayCode,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: _subtitle(profile, s),
        onTap: onOpen,
        trailing: PopupMenuButton<String>(
          key: ValueKey<String>('key-menu-${profile.id}'),
          tooltip: s.t('Opciones de la llave'),
          icon: const Icon(Icons.more_vert),
          onSelected: onAction,
          itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
            PopupMenuItem<String>(
              value: 'keyrings',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.folder_outlined),
                title: Text(s.t('Llaveros…')),
              ),
            ),
            PopupMenuItem<String>(
              value: 'color',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.palette_outlined),
                title: Text(s.t('Color…')),
              ),
            ),
            PopupMenuItem<String>(
              value: 'rename',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.drive_file_rename_outline),
                title: Text(s.t('Renombrar…')),
              ),
            ),
            PopupMenuItem<String>(
              value: 'delete',
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: Text(s.t('Eliminar')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _subtitle(KeyProfile profile, AppStrings s) {
    final parts = <String>[
      if (profile.keyType == KeyType.dimple) s.t('Puntos · Beta'),
      if (profile.manufacturer != null && profile.manufacturer!.isNotEmpty)
        profile.manufacturer!,
      if (profile.notes.trim().isNotEmpty) profile.notes.trim(),
    ];
    if (parts.isEmpty) return null;
    return Text(parts.join(' — '));
  }
}

/// Collapses a removed row smoothly before the parent drops it from the list.
class _CollapseOut extends StatefulWidget {
  const _CollapseOut({super.key, required this.child, required this.onEnd});

  final Widget child;
  final VoidCallback onEnd;

  @override
  State<_CollapseOut> createState() => _CollapseOutState();
}

class _CollapseOutState extends State<_CollapseOut>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _size;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: AppMotion.medium);
    _size = CurvedAnimation(parent: _controller, curve: AppMotion.exit);
    _controller.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) _finish();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_done) return;
    if (reduceMotionOf(context)) {
      _finish();
    } else if (!_controller.isAnimating && _controller.value == 0) {
      _controller.forward();
    }
  }

  void _finish() {
    if (_done) return;
    _done = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onEnd();
    });
  }

  @override
  void dispose() {
    _size.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (reduceMotionOf(context)) return const SizedBox.shrink();
    return SizeTransition(
      sizeFactor: _size,
      alignment: Alignment.topCenter,
      child: FadeTransition(
        opacity: _size,
        child: IgnorePointer(child: widget.child),
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog({super.key, required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.key_outlined,
              size: 72,
              color: theme.colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Builder(
              builder: (BuildContext context) {
                final s = AppStrings.of(context);
                return Column(
                  children: <Widget>[
                    Text(
                      s.t('Aún no hay llaves de referencia'),
                      style: theme.textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.t(
                        'Añade una llave tomando dos o tres fotos sobre una superficie lisa y con contraste. Todo se queda en este dispositivo.',
                      ),
                      style: theme.textTheme.bodyMedium,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const ValueKey<String>('empty-add-button'),
                      onPressed: onAdd,
                      icon: const Icon(Icons.add),
                      label: Text(s.t('Añadir llave o llavero')),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: onRetry,
              child: Text(AppStrings.of(context).t('Reintentar')),
            ),
          ],
        ),
      ),
    );
  }
}
