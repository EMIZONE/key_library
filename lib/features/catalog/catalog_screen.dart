import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_theme.dart';
import '../../app/app_version.dart';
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
  String _query = '';
  static const int _unassignedSectionKey = -1;
  static const Duration _undoDeleteWindow = Duration(seconds: 5);
  final Set<int> _hiddenProfileIds = <int>{};
  final Set<int> _hiddenKeyringIds = <int>{};
  Timer? _pendingDeleteTimer;
  Future<void> Function()? _pendingDeleteAction;
  double _fabTurns = 0;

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
    _controller.dispose();
    super.dispose();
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
      MaterialPageRoute<void>(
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
      MaterialPageRoute<KeyProfile>(
        builder: (BuildContext context) => EnrollScreen(
          dependencies: widget.dependencies,
          initialKeyringIds: initialKeyringIds ?? const <int>{},
        ),
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      final names = <String>[
        for (final keyring in _controller.keyrings)
          if (initialKeyringIds?.contains(keyring.id) == true) keyring.name,
      ];
      _showMessage(
        names.isEmpty
            ? 'Llave «${saved.keywayCode}» guardada.'
            : 'Llave «${saved.keywayCode}» guardada en ${names.map((n) => '«$n»').join(', ')}.',
      );
    }
    await _controller.load();
  }

  Future<void> _openDetail(KeyProfile profile) async {
    final id = profile.id;
    if (id == null) return;
    await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (BuildContext context) => ProfileDetailScreen(
          dependencies: widget.dependencies,
          profileId: id,
        ),
      ),
    );
    if (mounted) await _controller.load();
  }

  Future<void> _showAddSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      sheetAnimationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 280),
        reverseDuration: Duration(milliseconds: 200),
      ),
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
    if (draft == null) return null;
    try {
      final created = await widget.dependencies.repository.createKeyring(
        name: draft.name,
        colorValue: draft.colorValue,
      );
      _showMessage('Llavero «${created.name}» creado.');
      await _controller.load();
      return created;
    } on Object {
      _showMessage('No se pudo crear el llavero.');
      return null;
    }
  }

  Future<void> _editKeyring(Keyring keyring) async {
    final draft = await showKeyringEditDialog(context, existing: keyring);
    if (draft == null || !mounted) return;
    try {
      await widget.dependencies.repository.updateKeyring(
        keyring.copyWith(
          name: draft.name,
          colorValue: draft.colorValue,
          clearColor: draft.colorValue == null,
        ),
      );
      _showMessage('Llavero actualizado.');
      await _controller.load();
    } on Object {
      _showMessage('No se pudo actualizar el llavero.');
    }
  }

  Future<void> _deleteKeyring(Keyring keyring) async {
    final id = keyring.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('¿Eliminar llavero «${keyring.name}»?'),
          content: const Text(
            'Las llaves no se eliminarán: solo dejarán de estar agrupadas en este llavero.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-delete-keyring'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _hiddenKeyringIds.add(id));
    _scheduleDelete(
      undoMessage: 'Llavero «${keyring.name}» eliminado.',
      deleteAction: () async {
        try {
          await widget.dependencies.repository.deleteKeyring(id);
        } on Object {
          if (mounted) _showMessage('No se pudo eliminar el llavero.');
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
    final selected = await showKeyringMultiSelectDialog(
      context,
      title: 'Llaveros de «${profile.keywayCode}»',
      keyrings: _controller.keyrings,
      selectedIds: _controller.keyringsByProfile[id] ?? const <int>{},
      onCreateKeyring: (_) => _createKeyring(),
    );
    if (selected == null || !mounted) return;
    try {
      await widget.dependencies.repository.setProfileKeyrings(id, selected);
      _showMessage('Llaveros actualizados.');
      await _controller.load();
    } on Object {
      _showMessage('No se pudieron actualizar los llaveros.');
    }
  }

  Future<void> _changeKeyColor(KeyProfile profile) async {
    final selection = await showKeyColorPicker(
      context,
      title: 'Color de «${profile.keywayCode}»',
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
      _showMessage('Color actualizado.');
      await _controller.load();
    } on Object {
      _showMessage('No se pudo cambiar el color.');
    }
  }

  Future<void> _renameKey(KeyProfile profile) async {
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
                  () =>
                      errorText = 'El código de la llave no puede estar vacío.',
                );
                return;
              }
              Navigator.of(dialogContext).pop(trimmed);
            }

            return AlertDialog(
              title: const Text('Renombrar llave'),
              content: TextField(
                key: const ValueKey<String>('rename-key-field'),
                controller: controller,
                autofocus: true,
                onSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Código o nombre de la llave',
                  border: const OutlineInputBorder(),
                  errorText: errorText,
                ),
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  key: const ValueKey<String>('rename-key-save'),
                  onPressed: submit,
                  child: const Text('Guardar'),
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
      _showMessage('Llave renombrada.');
      await _controller.load();
    } on Object {
      _showMessage('No se pudo renombrar la llave.');
    }
  }

  Future<void> _deleteKey(KeyProfile profile) async {
    final id = profile.id;
    if (id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('¿Eliminar llave «${profile.keywayCode}»?'),
          content: const Text(
            'Se borrarán sus referencias y fotos guardadas. Esta acción no se puede deshacer.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-delete-key'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Eliminar'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _hiddenProfileIds.add(id));
    _scheduleDelete(
      undoMessage: 'Llave «${profile.keywayCode}» eliminada.',
      deleteAction: () async {
        try {
          await widget.dependencies.repository.deleteProfile(id);
        } on Object {
          if (mounted) _showMessage('No se pudo eliminar la llave.');
        }
        if (mounted) {
          _hiddenProfileIds.remove(id);
          setState(() {});
          await _controller.load();
        }
      },
      onUndo: () {
        if (!mounted) return;
        setState(() => _hiddenProfileIds.remove(id));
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
    return Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(AppStrings.of(context).t('Catálogo de llaves')),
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
              tooltip: AppStrings.of(context).t('Configuración'),
              onPressed: _openSettings,
              icon: const Icon(Icons.settings_outlined),
            ),
          IconButton(
            key: const ValueKey<String>('scan-history-button'),
            tooltip: AppStrings.of(context).t('Escaneos recientes'),
            onPressed: () => Navigator.of(context).push<void>(
              MaterialPageRoute<void>(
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
          if (_controller.isLoading && _controller.profiles.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }
          if (_controller.error != null && _controller.profiles.isEmpty) {
            return _ErrorState(
              message: _controller.error!,
              onRetry: () => unawaited(_controller.load()),
            );
          }
          if (_controller.profiles.isEmpty && _controller.keyrings.isEmpty) {
            return _EmptyCatalog(onAdd: _showAddSheet);
          }
          return Column(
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
                    '${_controller.missingEmbeddingCount} llave(s) necesitan volver a enrolarse para el modelo actual.',
                    style: TextStyle(color: theme.colorScheme.onErrorContainer),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: TextField(
                  key: const ValueKey<String>('catalog-search-field'),
                  controller: _searchController,
                  onChanged: (String value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: AppStrings.of(
                      context,
                    ).t('Buscar por código, fabricante o llavero'),
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Limpiar búsqueda',
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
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
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _controller.load,
                  child: _buildSections(context),
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        key: const ValueKey<String>('add-catalog-button'),
        tooltip: AppStrings.of(context).t('Añadir llave o llavero'),
        onPressed: () {
          unawaited(HapticFeedback.selectionClick());
          setState(() => _fabTurns += 0.125);
          unawaited(_showAddSheet());
        },
        child: AnimatedRotation(
          turns: _fabTurns,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          child: const Icon(Icons.add),
        ),
      ),
    );
  }

  Widget _buildSections(BuildContext context) {
    final keyrings = _controller.keyrings
        .where((keyring) => !_hiddenKeyringIds.contains(keyring.id))
        .toList(growable: false);
    final profiles = _controller.profiles
        .where((profile) => !_hiddenProfileIds.contains(profile.id))
        .toList(growable: false);
    final memberships = _controller.keyringsByProfile;
    final query = _query;
    final sections = <Widget>[];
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
      sections.add(
        _SectionCard(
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
            tooltip: 'Opciones del llavero',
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
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'edit',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: Text('Renombrar o cambiar color'),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'add_key',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.add_a_photo_outlined),
                      title: Text('Añadir llave'),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline),
                      title: Text('Eliminar llavero'),
                    ),
                  ),
                ],
          ),
          child: keys.isEmpty
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  child: Row(
                    children: <Widget>[
                      const Expanded(
                        child: Text('Este llavero aún no tiene llaves.'),
                      ),
                      TextButton.icon(
                        key: ValueKey<String>('keyring-add-key-$id'),
                        onPressed: () => unawaited(
                          _openEnroll(initialKeyringIds: <int>{id}),
                        ),
                        icon: const Icon(Icons.add_a_photo_outlined),
                        label: const Text('Añadir llave'),
                      ),
                    ],
                  ),
                )
              : _KeyList(
                  keys: keys,
                  onOpen: _openDetail,
                  onAction: _handleKeyAction,
                ),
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
      sections.add(
        _SectionCard(
          sectionKey: 'keyring-section-unassigned',
          icon: Icons.key_outlined,
          colorValue: null,
          title: AppStrings.of(context).t('Sin llavero'),
          count: unassigned.length,
          collapsed: collapsed,
          onToggle: () => setState(() {
            if (collapsed) {
              _collapsed.remove(_unassignedSectionKey);
            } else {
              _collapsed.add(_unassignedSectionKey);
            }
          }),
          child: _KeyList(
            keys: unassigned,
            onOpen: _openDetail,
            onAction: _handleKeyAction,
          ),
        ),
      );
    }

    if (!hasAnyMatch) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: const <Widget>[
          SizedBox(height: 80),
          Icon(Icons.search_off, size: 56),
          SizedBox(height: 12),
          Center(
            child: Text(
              'No se encontraron llaves ni llaveros.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 96),
      children: sections,
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.sectionKey,
    required this.icon,
    required this.colorValue,
    required this.title,
    required this.count,
    required this.collapsed,
    required this.onToggle,
    required this.child,
    this.menu,
  });

  final String sectionKey;
  final IconData icon;
  final int? colorValue;
  final String title;
  final int count;
  final bool collapsed;
  final VoidCallback onToggle;
  final Widget child;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderColor = catalogSectionBorderColor(context, colorValue);
    final headerTint = catalogSectionHeaderTint(context, colorValue);
    return Card(
      key: ValueKey<String>(sectionKey),
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      clipBehavior: Clip.antiAlias,
      color: theme.cardTheme.color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Material(
            color: headerTint,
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
                    KeyIconAvatar(
                      colorValue: colorValue,
                      icon: icon,
                      radius: 20,
                    ),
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
                            count == 1 ? '1 llave' : '$count llaves',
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
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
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
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: collapsed
                ? const SizedBox(width: double.infinity)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[const Divider(height: 1), child],
                  ),
          ),
        ],
      ),
    );
  }
}

class _KeyList extends StatelessWidget {
  const _KeyList({
    required this.keys,
    required this.onOpen,
    required this.onAction,
  });

  final List<KeyProfile> keys;
  final Future<void> Function(KeyProfile profile) onOpen;
  final Future<void> Function(KeyProfile profile, String action) onAction;

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      children: <Widget>[
        for (var index = 0; index < keys.length; index++)
          _StaggeredItem(
            index: index,
            child: ListTile(
              key: ValueKey<String>('catalog-key-${keys[index].id}'),
              leading: KeyIconAvatar(colorValue: keys[index].colorValue),
              title: Text(
                keys[index].keywayCode,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: _subtitle(keys[index], s),
              onTap: () => unawaited(onOpen(keys[index])),
              trailing: PopupMenuButton<String>(
                key: ValueKey<String>('key-menu-${keys[index].id}'),
                tooltip: s.t('Opciones de la llave'),
                icon: const Icon(Icons.more_vert),
                onSelected: (String action) =>
                    unawaited(onAction(keys[index], action)),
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
          ),
      ],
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

class _StaggeredItem extends StatefulWidget {
  const _StaggeredItem({required this.index, required this.child});

  final int index;
  final Widget child;

  @override
  State<_StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<_StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _delay;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.isAnimating || _controller.isCompleted) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _controller.value = 1;
      return;
    }
    final delayMs = (widget.index.clamp(0, 8)) * 28;
    _delay = Timer(Duration(milliseconds: delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _delay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.05),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}

class _EmptyCatalog extends StatelessWidget {
  const _EmptyCatalog({required this.onAdd});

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
  const _ErrorState({required this.message, required this.onRetry});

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
            OutlinedButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
