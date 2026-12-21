import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_page_route.dart';
import '../../app/keyboard_dismiss.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/reference_library_item.dart';
import '../../l10n/app_strings.dart';
import '../../services/ml/pipeline_config.dart';
import 'enroll_screen.dart';
import 'key_organization.dart';
import 'reference_library_view.dart';

class ProfileDetailScreen extends StatefulWidget {
  const ProfileDetailScreen({
    super.key,
    required this.dependencies,
    required this.profileId,
    this.initialProfile,
    this.heroTag,
  });

  final AppDependencies dependencies;
  final int profileId;

  /// Profile already loaded by the catalog so the header (and its hero
  /// transition) can be drawn before the remaining detail queries finish.
  final KeyProfile? initialProfile;

  /// Hero tag shared with the catalog row that opened this screen.
  final String? heroTag;

  @override
  State<ProfileDetailScreen> createState() => _ProfileDetailScreenState();
}

class _ProfileDetailScreenState extends State<ProfileDetailScreen> {
  KeyProfile? _profile;
  bool _embedded = false;
  List<List<double>> _references = const <List<double>>[];
  List<ReferenceLibraryItem> _library = const <ReferenceLibraryItem>[];
  List<Keyring> _keyrings = const <Keyring>[];
  Set<int> _profileKeyringIds = const <int>{};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _profile = widget.initialProfile;
    unawaited(_load());
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final profile = await widget.dependencies.repository.getProfile(
        widget.profileId,
      );
      if (profile == null) {
        if (!mounted) return;
        setState(() {
          _error = 'Esta llave de referencia ya no existe.';
          _loading = false;
        });
        return;
      }
      final profilePipeline = pipelineIdForKeyType(profile.keyType);
      final profileDimensions = dimensionsForKeyType(profile.keyType);
      final embedded = await widget.dependencies.repository.hasEmbedding(
        profile.id!,
        pipelineId: profilePipeline,
        dimensions: profileDimensions,
      );
      var references = const <List<double>>[];
      var library = const <ReferenceLibraryItem>[];
      if (embedded) {
        library = await widget.dependencies.repository.readReferenceLibrary(
          profileId: profile.id!,
          pipelineId: profilePipeline,
          dimensions: profileDimensions,
        );
        references = <List<double>>[for (final item in library) item.vector];
      }
      final keyrings = await widget.dependencies.repository.listKeyrings();
      final memberships = await widget.dependencies.repository
          .readProfileKeyrings(profile.id!);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _embedded = embedded;
        _references = references;
        _library = library;
        _keyrings = keyrings;
        _profileKeyringIds = memberships;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudo cargar esta llave de referencia.';
        _loading = false;
      });
    }
  }

  Future<void> _edit() async {
    final profile = _profile;
    if (profile == null) return;
    final updated = await showDialog<KeyProfile>(
      context: context,
      builder: (BuildContext context) => _EditProfileDialog(profile: profile),
    );
    if (updated == null || !mounted) return;
    final s = AppStrings.of(context);
    try {
      final saved = await widget.dependencies.repository.updateProfileMetadata(
        updated,
      );
      if (!mounted) return;
      setState(() => _profile = saved);
      _showMessage(s.t('Cambios guardados.'));
    } on Object {
      _showMessage(s.t('No se pudo actualizar la llave de referencia.'));
    }
  }

  Future<void> _pickColor() async {
    final profile = _profile;
    if (profile == null) return;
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
      final saved = await widget.dependencies.repository.updateProfileMetadata(
        profile.copyWith(
          colorValue: selection.colorValue,
          clearColor: selection.colorValue == null,
        ),
      );
      if (!mounted) return;
      setState(() => _profile = saved);
      _showMessage(s.t('Color actualizado.'));
    } on Object {
      _showMessage(s.t('No se pudo cambiar el color.'));
    }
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
      if (mounted) {
        setState(() => _keyrings = <Keyring>[..._keyrings, created]);
      }
      return created;
    } on Object {
      _showMessage(s.t('No se pudo crear el llavero.'));
      return null;
    }
  }

  Future<void> _editKeyrings() async {
    final profile = _profile;
    final id = profile?.id;
    if (profile == null || id == null) return;
    final s = AppStrings.of(context);
    final selected = await showKeyringMultiSelectDialog(
      context,
      title: s.tf('Llaveros de «{name}»', <String, Object?>{
        'name': profile.keywayCode,
      }),
      keyrings: _keyrings,
      selectedIds: _profileKeyringIds,
      onCreateKeyring: (_) => _createKeyring(),
    );
    if (selected == null || !mounted) return;
    try {
      await widget.dependencies.repository.setProfileKeyrings(id, selected);
      if (!mounted) return;
      setState(() => _profileKeyringIds = selected);
      _showMessage(s.t('Llaveros actualizados.'));
    } on Object {
      _showMessage(s.t('No se pudieron actualizar los llaveros.'));
    }
  }

  Future<void> _reEnroll() async {
    final profile = _profile;
    if (profile == null) return;
    final saved = await Navigator.of(context).push<KeyProfile>(
      AppPageRoute<KeyProfile>(
        builder: (BuildContext context) => EnrollScreen(
          dependencies: widget.dependencies,
          existingProfile: profile,
        ),
      ),
    );
    if (saved != null && mounted) {
      _showMessage(AppStrings.of(context).t('Llave actualizada.'));
      await _load();
    }
  }

  Future<void> _addReference() async {
    final profile = _profile;
    if (profile == null || _references.isEmpty) return;
    final saved = await Navigator.of(context).push<KeyProfile>(
      AppPageRoute<KeyProfile>(
        builder: (BuildContext context) => EnrollScreen(
          dependencies: widget.dependencies,
          existingProfile: profile,
          appendReferences: true,
          initialSamples: _references,
          initialKeyringIds: _profileKeyringIds,
          initialReferencePhotos: <ReferencePhotoData>[
            for (final item in _library)
              if (item.thumbnailJpeg != null)
                ReferencePhotoData(
                  sampleIndex: item.sampleIndex,
                  createdAtMs: item.createdAtMs,
                  thumbnailJpeg: item.thumbnailJpeg,
                  diagnosticJpeg: item.diagnosticJpeg,
                ),
          ],
        ),
      ),
    );
    if (saved != null && mounted) {
      _showMessage(AppStrings.of(context).t('Referencia añadida.'));
      await _load();
    }
  }

  Future<void> _delete() async {
    final profile = _profile;
    if (profile == null) return;
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(s.t('¿Eliminar llave de referencia?')),
          content: Text(
            s.tf(
              '¿Eliminar «{name}» y sus referencias de este dispositivo? Esta acción no se puede deshacer.',
              <String, Object?>{'name': profile.keywayCode},
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(s.t('Cancelar')),
            ),
            FilledButton(
              key: const ValueKey<String>('confirm-delete-profile'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(s.t('Eliminar')),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.dependencies.repository.deleteProfile(profile.id!);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object {
      _showMessage(s.t('No se pudo eliminar la llave de referencia.'));
    }
  }

  List<Keyring> get _profileKeyrings => <Keyring>[
    for (final keyring in _keyrings)
      if (_profileKeyringIds.contains(keyring.id)) keyring,
  ];

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Detalle de la llave')),
        actions: <Widget>[
          if (profile != null)
            IconButton(
              tooltip: s.t('Editar datos'),
              onPressed: _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
          if (profile != null)
            IconButton(
              tooltip: s.t('Eliminar llave'),
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: _loading && _profile == null
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      s.localizeMessage(_error!),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(s.t('Volver al catálogo')),
                    ),
                  ],
                ),
              ),
            )
          : profile == null
          ? const SizedBox.shrink()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            _ProfileAvatarHero(
                              heroTag: widget.heroTag,
                              child: KeyIconAvatar(
                                colorValue: profile.colorValue,
                                radius: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                profile.keywayCode,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              key: const ValueKey<String>(
                                'detail-color-button',
                              ),
                              onPressed: _pickColor,
                              icon: const Icon(Icons.palette_outlined),
                              label: Text(s.t('Color')),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          s.t('Llaveros'),
                          style: theme.textTheme.labelMedium,
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: <Widget>[
                            if (_profileKeyrings.isEmpty)
                              Text(
                                s.t('Sin llavero'),
                                style: theme.textTheme.bodyMedium,
                              ),
                            for (final keyring in _profileKeyrings)
                              Chip(
                                avatar: CircleAvatar(
                                  radius: 8,
                                  backgroundColor:
                                      colorFromValue(keyring.colorValue) ??
                                      theme.colorScheme.primary,
                                ),
                                label: Text(keyring.name),
                                visualDensity: VisualDensity.compact,
                              ),
                            TextButton.icon(
                              key: const ValueKey<String>(
                                'detail-keyrings-button',
                              ),
                              onPressed: _editKeyrings,
                              icon: const Icon(Icons.folder_outlined, size: 18),
                              label: Text(
                                _profileKeyrings.isEmpty
                                    ? s.t('Añadir a llavero')
                                    : s.t('Editar llaveros'),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: s.t('Tipo'),
                          value: s.t(
                            profile.keyType == KeyType.dimple
                                ? 'Puntos · Beta'
                                : 'Dientes',
                          ),
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: s.t('Fabricante'),
                          value: profile.manufacturer ?? s.t('Sin especificar'),
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: s.t('Notas'),
                          value: profile.notes.trim().isEmpty
                              ? s.t('Sin notas')
                              : profile.notes,
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: s.t('Creada'),
                          value: _formatTimestamp(profile.createdAtMs),
                        ),
                        const SizedBox(height: 12),
                        _InfoRow(
                          label: s.t('Actualizada'),
                          value: _formatTimestamp(profile.updatedAtMs),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (_loading)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(28),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  )
                else ...<Widget>[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                _embedded
                                    ? Icons.verified_outlined
                                    : Icons.warning_amber_outlined,
                                color: _embedded
                                    ? theme.colorScheme.primary
                                    : theme.colorScheme.error,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  s.t(
                                    _embedded
                                        ? 'Se puede identificar con el modelo actual'
                                        : 'Necesita volver a enrolarse para el modelo actual',
                                  ),
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _references.isNotEmpty
                                ? _references.length == 1
                                      ? s.t(
                                          '1 referencia aceptada guardada en este dispositivo. Las fotos de referencia de baja resolución se guardan de forma privada con esta llave.',
                                        )
                                      : s.tf(
                                          '{count} referencias aceptadas guardadas en este dispositivo. Las fotos de referencia de baja resolución se guardan de forma privada con esta llave.',
                                          <String, Object?>{
                                            'count': _references.length,
                                          },
                                        )
                                : s.t(
                                    'La referencia se construye con dos a cinco fotos y se guardan fotos pequeñas de forma privada con esta llave.',
                                  ),
                            style: theme.textTheme.bodySmall,
                          ),
                          if (_embedded &&
                              _references.isNotEmpty &&
                              _references.length < 5) ...<Widget>[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              key: const ValueKey<String>(
                                'add-reference-button',
                              ),
                              onPressed: _addReference,
                              icon: const Icon(Icons.playlist_add),
                              label: Text(
                                s.tf(
                                  'Añadir otra referencia ({count} / 5)',
                                  <String, Object?>{
                                    'count': _references.length,
                                  },
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          FilledButton.icon(
                            onPressed: _reEnroll,
                            icon: const Icon(Icons.add_a_photo_outlined),
                            label: Text(
                              s.t(
                                _embedded
                                    ? 'Reemplazar fotos y referencia'
                                    : 'Volver a enrolar esta llave',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_embedded && _references.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    ReferenceLibraryCard(
                      items: _library,
                      referenceCount: _references.length,
                      heroTagPrefix: 'profile-${profile.id}-ref',
                    ),
                  ],
                ],
              ],
            ),
    );
  }

  static String _formatTimestamp(int milliseconds) {
    final value = DateTime.fromMillisecondsSinceEpoch(
      milliseconds,
      isUtc: true,
    ).toLocal();
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }
}

class _ProfileAvatarHero extends StatelessWidget {
  const _ProfileAvatarHero({required this.heroTag, required this.child});

  final String? heroTag;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tag = heroTag;
    if (tag == null) return child;
    return Hero(tag: tag, child: child);
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: theme.textTheme.labelMedium),
        const SizedBox(height: 2),
        Text(value, style: theme.textTheme.bodyLarge),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.profile});

  final KeyProfile profile;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _keyway;
  late final TextEditingController _manufacturer;
  late final TextEditingController _notes;

  @override
  void initState() {
    super.initState();
    _keyway = TextEditingController(text: widget.profile.keywayCode);
    _manufacturer = TextEditingController(
      text: widget.profile.manufacturer ?? '',
    );
    _notes = TextEditingController(text: widget.profile.notes);
  }

  @override
  void dispose() {
    _keyway.dispose();
    _manufacturer.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    final keyway = _keyway.text.trim();
    if (keyway.isEmpty) return;
    final manufacturer = _manufacturer.text.trim();
    final updated = widget.profile.copyWith(
      keywayCode: keyway,
      manufacturer: manufacturer.isEmpty ? null : manufacturer,
      clearManufacturer: manufacturer.isEmpty,
      notes: _notes.text,
    );
    Navigator.of(context).pop(updated);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return AlertDialog(
      title: Text(s.t('Editar llave de referencia')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TextField(
              controller: _keyway,
              onTapOutside: dismissKeyboardOnTapOutside,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: s.t('Código de la llave (obligatorio)'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _manufacturer,
              onTapOutside: dismissKeyboardOnTapOutside,
              decoration: InputDecoration(
                labelText: s.t('Fabricante (opcional)'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _notes,
              onTapOutside: dismissKeyboardOnTapOutside,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: s.t('Notas (opcional)'),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(s.t('Cancelar')),
        ),
        FilledButton(
          key: const ValueKey<String>('edit-profile-save'),
          onPressed: _keyway.text.trim().isEmpty ? null : _submit,
          child: Text(s.t('Guardar')),
        ),
      ],
    );
  }
}
