import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_dependencies.dart';
import '../../app/app_page_route.dart';
import '../../app/motion.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/scan_history_entry.dart';
import '../../l10n/app_strings.dart';
import '../catalog/key_organization.dart';

class ScanHistoryScreen extends StatefulWidget {
  const ScanHistoryScreen({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<ScanHistoryScreen> createState() => _ScanHistoryScreenState();
}

class _ScanHistoryScreenState extends State<ScanHistoryScreen> {
  List<ScanHistoryEntry> _entries = const <ScanHistoryEntry>[];
  Map<int, List<Keyring>> _keyringsByProfile = const <int, List<Keyring>>{};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final entries = await widget.dependencies.scanHistoryRepository
          .listRecent();
      Map<int, List<Keyring>> keyringsByProfile = const <int, List<Keyring>>{};
      try {
        final keyrings = await widget.dependencies.repository.listKeyrings();
        final memberships = await widget.dependencies.repository
            .readAllProfileKeyrings();
        final map = <int, List<Keyring>>{};
        for (final entry in memberships.entries) {
          final list = keyrings
              .where((keyring) => entry.value.contains(keyring.id))
              .toList(growable: false);
          if (list.isNotEmpty) map[entry.key] = list;
        }
        keyringsByProfile = map;
      } on Object {
        // Keyring names are optional decoration for history rows.
      }
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _keyringsByProfile = keyringsByProfile;
        _loading = false;
      });
    } on Object {
      if (!mounted) return;
      setState(() {
        _error = 'No se pudieron cargar los escaneos recientes.';
        _loading = false;
      });
    }
  }

  Future<void> _open(ScanHistoryEntry entry) async {
    final changed = await Navigator.of(context).push<bool>(
      AppPageRoute<bool>(
        builder: (BuildContext context) => ScanHistoryDetailScreen(
          dependencies: widget.dependencies,
          entry: entry,
        ),
      ),
    );
    if (changed == true && mounted) await _load();
  }

  Future<void> _clear() async {
    final s = AppStrings.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: Text(s.t('¿Borrar el historial de escaneos?')),
        content: Text(
          s.t(
            'Se eliminarán todas las fotos de revisión y los overlays de detección guardados. Las llaves del catálogo y sus descriptores no cambian.',
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(s.t('Cancelar')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(s.t('Borrar historial')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.dependencies.scanHistoryRepository.clear();
      if (mounted) await _load();
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No se pudo borrar el historial.'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Escaneos recientes')),
        actions: <Widget>[
          if (_entries.isNotEmpty)
            IconButton(
              tooltip: s.t('Borrar todo el historial'),
              onPressed: _clear,
              icon: const Icon(Icons.delete_sweep_outlined),
            ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: motionDuration(context, AppMotion.medium),
        switchInCurve: AppMotion.standard,
        switchOutCurve: AppMotion.exit,
        child: _loading
            ? const Center(
                key: ValueKey<String>('history-loading'),
                child: CircularProgressIndicator(),
              )
            : _error != null
            ? Center(
                key: const ValueKey<String>('history-error'),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        s.localizeMessage(_error!),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _load,
                        child: Text(s.t('Reintentar')),
                      ),
                    ],
                  ),
                ),
              )
            : _entries.isEmpty
            ? const _EmptyHistory(key: ValueKey<String>('history-empty'))
            : ListView.separated(
                key: const ValueKey<String>('scan-history-list'),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: _entries.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 4),
                      child: Text(
                        s.t(
                          'Las fotos de revisión se guardan de forma privada en este dispositivo y se borran automáticamente a los 7 días.',
                        ),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    );
                  }
                  final entry = _entries[index - 1];
                  final profileId = entry.profileId;
                  return _HistoryTile(
                    entry: entry,
                    keyrings: profileId == null
                        ? const <Keyring>[]
                        : _keyringsByProfile[profileId] ?? const <Keyring>[],
                    onTap: () => _open(entry),
                  );
                },
              ),
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              Icons.photo_library_outlined,
              size: 56,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text(
              s.t('Sin escaneos recientes'),
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              s.t(
                'Aquí aparecen las fotos de revisión de baja resolución cuando identificas una llave o guardas tomas de referencia. Caducan a los 7 días.',
              ),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({
    required this.entry,
    required this.keyrings,
    required this.onTap,
  });

  final ScanHistoryEntry entry;
  final List<Keyring> keyrings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final isReference = entry.kind == ScanHistoryKind.reference;
    final title = entry.keywayCode?.trim().isNotEmpty == true
        ? entry.keywayCode!
        : s.t('Escaneo sin coincidencia');
    final similarity = entry.similarity == null
        ? null
        : (entry.similarity!.clamp(0.0, 1.0) * 100).round();
    final details = <String>[
      if (entry.resultLabel != null && entry.resultLabel!.isNotEmpty)
        _localizedResultLabel(entry.resultLabel!, s),
      if (similarity != null) '$similarity%',
    ];
    final thumbnailCacheSize = (68 * MediaQuery.devicePixelRatioOf(context))
        .round();
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        key: ValueKey<String>(
          'scan-history-entry-${entry.id ?? entry.createdAtMs}',
        ),
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(
                  entry.thumbnailJpeg,
                  width: 68,
                  height: 68,
                  cacheWidth: thumbnailCacheSize,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => SizedBox(
                    width: 68,
                    height: 68,
                    child: ColoredBox(
                      color: theme.colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.broken_image_outlined),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _KindBadge(isReference: isReference),
                      ],
                    ),
                    const SizedBox(height: 4),
                    if (details.isNotEmpty)
                      Text(
                        details.join(' · '),
                        style: theme.textTheme.bodySmall,
                      ),
                    if (keyrings.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 3),
                      Wrap(
                        key: ValueKey<String>(
                          'scan-history-keyrings-${entry.id ?? entry.createdAtMs}',
                        ),
                        spacing: 6,
                        runSpacing: 2,
                        children: <Widget>[
                          for (final keyring in keyrings)
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.folder_outlined,
                                  size: 13,
                                  color:
                                      colorFromValue(keyring.colorValue) ??
                                      theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  keyring.name,
                                  style: theme.textTheme.labelSmall,
                                ),
                              ],
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      _formatTimestamp(entry.createdAtMs),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Older history rows stored English labels; map them for display too.
String _localizedResultLabel(String label, AppStrings s) {
  final key = switch (label) {
    'Best match' => 'Mejor coincidencia',
    'Possible matches' => 'Coincidencias posibles',
    'Ranked suggestions' => 'Sugerencias ordenadas',
    'No confident match' => 'Sin coincidencia fiable',
    'No match' => 'Sin coincidencia',
    _ => label,
  };
  return s.t(key);
}

class _KindBadge extends StatelessWidget {
  const _KindBadge({required this.isReference});

  final bool isReference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: isReference
            ? theme.colorScheme.secondaryContainer
            : theme.colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        s.t(isReference ? 'Referencia' : 'Identificación'),
        style: theme.textTheme.labelSmall?.copyWith(
          color: isReference
              ? theme.colorScheme.onSecondaryContainer
              : theme.colorScheme.onPrimaryContainer,
        ),
      ),
    );
  }
}

class ScanHistoryDetailScreen extends StatefulWidget {
  const ScanHistoryDetailScreen({
    super.key,
    required this.dependencies,
    required this.entry,
  });

  final AppDependencies dependencies;
  final ScanHistoryEntry entry;

  @override
  State<ScanHistoryDetailScreen> createState() =>
      _ScanHistoryDetailScreenState();
}

class _ScanHistoryDetailScreenState extends State<ScanHistoryDetailScreen> {
  bool _showDetection = false;
  List<Keyring> _keyrings = const <Keyring>[];
  bool _hasLoadedKeyrings = false;

  @override
  void initState() {
    super.initState();
    unawaited(_loadKeyrings());
  }

  Future<void> _loadKeyrings() async {
    final profileId = widget.entry.profileId;
    if (profileId == null) return;
    try {
      final keyrings = await widget.dependencies.repository.listKeyrings();
      final ids = await widget.dependencies.repository.readProfileKeyrings(
        profileId,
      );
      if (!mounted) return;
      setState(() {
        _keyrings = keyrings
            .where((keyring) => ids.contains(keyring.id))
            .toList(growable: false);
        _hasLoadedKeyrings = true;
      });
    } on Object {
      if (!mounted) return;
      setState(() => _hasLoadedKeyrings = true);
    }
  }

  Future<void> _delete() async {
    final id = widget.entry.id;
    if (id == null) return;
    try {
      await widget.dependencies.scanHistoryRepository.delete(id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.of(context).t('No se pudo borrar este escaneo.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final entry = widget.entry;
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final hasDiagnostic = entry.diagnosticJpeg != null;
    final showDiagnostic = _showDetection && hasDiagnostic;
    final bytes = showDiagnostic ? entry.diagnosticJpeg! : entry.thumbnailJpeg;
    final similarity = entry.similarity == null
        ? null
        : (entry.similarity!.clamp(0.0, 1.0) * 100).round();
    return Scaffold(
      appBar: AppBar(
        title: Text(s.t('Revisión del escaneo')),
        actions: <Widget>[
          IconButton(
            tooltip: s.t('Borrar escaneo'),
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          if (hasDiagnostic) ...<Widget>[
            Wrap(
              spacing: 8,
              children: <Widget>[
                ChoiceChip(
                  key: const ValueKey<String>('scan-view-photo'),
                  label: Text(s.t('Foto')),
                  selected: !showDiagnostic,
                  onSelected: (_) => setState(() => _showDetection = false),
                ),
                ChoiceChip(
                  key: const ValueKey<String>('scan-view-detection'),
                  label: Text(s.t('Detección')),
                  selected: showDiagnostic,
                  onSelected: (_) => setState(() => _showDetection = true),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          Container(
            key: const ValueKey<String>('scan-review-image'),
            constraints: const BoxConstraints(minHeight: 220),
            decoration: BoxDecoration(
              color: Colors.black,
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: InteractiveViewer(
              minScale: 1.0,
              maxScale: 5.0,
              child: Center(
                child: Image.memory(
                  bytes,
                  key: ValueKey<String>(
                    showDiagnostic
                        ? 'scan-diagnostic-image'
                        : 'scan-photo-image',
                  ),
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const Padding(
                    padding: EdgeInsets.all(32),
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: Colors.white70,
                      size: 48,
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (showDiagnostic) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              s.t(
                'Leyenda de detección: recuadro verde = llave seleccionada, recuadros rojos = componentes descartados, cian = ventana de la pala, amarillo = eje de la pala y borde superior, marca roja = punta, puntos cian = borde inferior.',
              ),
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: 16),
          _DetailRow(
            label: s.t('Captura'),
            value: s.t(
              entry.kind == ScanHistoryKind.reference
                  ? 'Referencia de enrolamiento'
                  : 'Escaneo de identificación',
            ),
          ),
          if (entry.keywayCode != null)
            _DetailRow(label: s.t('Llave'), value: entry.keywayCode!),
          if (entry.resultLabel != null)
            _DetailRow(
              label: s.t('Resultado'),
              value: _localizedResultLabel(entry.resultLabel!, s),
            ),
          if (entry.profileId != null &&
              (_hasLoadedKeyrings || _keyrings.isNotEmpty))
            _DetailRow(
              label: s.t('Llaveros'),
              value: _keyrings.isEmpty
                  ? s.t('Sin llavero')
                  : _keyrings.map((k) => k.name).join(', '),
            ),
          if (similarity != null)
            _DetailRow(label: s.t('Similitud'), value: '$similarity%'),
          _DetailRow(
            label: s.t('Capturado'),
            value: _formatTimestamp(entry.createdAtMs),
          ),
          const SizedBox(height: 12),
          Text(
            s.t(
              'Las fotos de revisión se quedan en este dispositivo y caducan a los 7 días.',
            ),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _delete,
            icon: const Icon(Icons.delete_outline),
            label: Text(s.t('Borrar este escaneo')),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: 92,
            child: Text(label, style: Theme.of(context).textTheme.labelMedium),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

String _formatTimestamp(int milliseconds) {
  final date = DateTime.fromMillisecondsSinceEpoch(milliseconds).toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${date.year}-${two(date.month)}-${two(date.day)} '
      '${two(date.hour)}:${two(date.minute)}';
}
