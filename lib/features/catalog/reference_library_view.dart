import 'package:material_ui/material_ui.dart';

import '../../domain/models/reference_library_item.dart';
import '../../domain/models/teeth_profile.dart';
import '../identify/teeth_comparison.dart';

/// Grid of saved reference photos shown on a key profile.
class ReferenceLibraryCard extends StatelessWidget {
  const ReferenceLibraryCard({
    super.key,
    required this.items,
    required this.referenceCount,
  });

  final List<ReferenceLibraryItem> items;
  final int referenceCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final byIndex = <int, ReferenceLibraryItem>{
      for (final item in items) item.sampleIndex: item,
    };
    final withPhotos = items.where((item) => item.hasPhoto).length;
    return Card(
      key: const ValueKey<String>('reference-library-card'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(
                  Icons.photo_library_outlined,
                  color: theme.colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Text(
                  'Biblioteca de referencias',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              withPhotos == 0
                  ? 'Todavía no hay fotos guardadas para estas referencias antiguas. '
                        'Vuelve a enrolar o añade una referencia para guardar fotos.'
                  : '$withPhotos de $referenceCount fotos de referencia guardadas '
                        'de forma privada en este dispositivo para esta llave. Toca una para '
                        'revisar la foto y su perfil de dientes.',
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (var index = 0; index < referenceCount; index++)
                  _ReferenceTile(item: byIndex[index], sampleIndex: index),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReferenceTile extends StatelessWidget {
  const _ReferenceTile({required this.item, required this.sampleIndex});

  final ReferenceLibraryItem? item;
  final int sampleIndex;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = item;
    final hasPhoto = current?.hasPhoto == true;
    return Semantics(
      button: true,
      label: 'Referencia ${sampleIndex + 1}',
      child: InkWell(
        key: ValueKey<String>('reference-photo-$sampleIndex'),
        borderRadius: BorderRadius.circular(10),
        onTap: current == null
            ? null
            : () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (BuildContext context) =>
                      ReferencePhotoViewerScreen(item: current),
                ),
              ),
        child: SizedBox(
          width: 94,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: hasPhoto
                    ? Image.memory(
                        current!.thumbnailJpeg!,
                        width: 94,
                        height: 94,
                        fit: BoxFit.cover,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => _PhotoPlaceholder(),
                      )
                    : _PhotoPlaceholder(),
              ),
              const SizedBox(height: 4),
              Text(
                'Ref ${sampleIndex + 1}',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PhotoPlaceholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 94,
      height: 94,
      child: ColoredBox(
        color: theme.colorScheme.surfaceContainerHighest,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Icon(
              Icons.no_photography_outlined,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 4),
            Text('Sin foto', style: theme.textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

/// Full-screen review of one reference: photo, derived teeth profile, and the
/// optional debug detection overlay.
class ReferencePhotoViewerScreen extends StatefulWidget {
  const ReferencePhotoViewerScreen({super.key, required this.item});

  final ReferenceLibraryItem item;

  @override
  State<ReferencePhotoViewerScreen> createState() =>
      _ReferencePhotoViewerScreenState();
}

class _ReferencePhotoViewerScreenState
    extends State<ReferencePhotoViewerScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    if (!widget.item.hasPhoto) _tab = 1;
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final hasPhoto = item.hasPhoto;
    final hasDiagnostic = item.diagnosticJpeg != null;
    final tabs = <Widget>[
      ChoiceChip(
        key: const ValueKey<String>('reference-tab-photo'),
        label: const Text('Foto'),
        selected: _tab == 0,
        onSelected: hasPhoto ? (_) => setState(() => _tab = 0) : null,
      ),
      ChoiceChip(
        key: const ValueKey<String>('reference-tab-profile'),
        label: const Text('Perfil de dientes'),
        selected: _tab == 1,
        onSelected: (_) => setState(() => _tab = 1),
      ),
      if (hasDiagnostic)
        ChoiceChip(
          key: const ValueKey<String>('reference-tab-detection'),
          label: const Text('Detección'),
          selected: _tab == 2,
          onSelected: (_) => setState(() => _tab = 2),
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Referencia ${item.sampleIndex + 1}')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(spacing: 8, runSpacing: 6, children: tabs),
          ),
          Expanded(child: _buildContent(context, item)),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              _tab == 1
                  ? 'Geometría derivada del descriptor de referencia guardado. '
                        'Línea tenue = puntos originales · Línea sólida = vista '
                        'suavizada. La comparación usa el perfil original.'
                  : _tab == 2
                  ? 'Overlay de detección para esta toma de referencia exacta.'
                  : 'Foto en color de baja resolución guardada de forma privada '
                        'para esta referencia.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context, ReferenceLibraryItem item) {
    if (_tab == 0) {
      if (!item.hasPhoto) return const SizedBox.shrink();
      return ColoredBox(
        color: Colors.black,
        child: InteractiveViewer(
          minScale: 1.0,
          maxScale: 5.0,
          child: Center(
            child: Image.memory(
              item.thumbnailJpeg!,
              key: const ValueKey<String>('reference-photo-image'),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
              ),
            ),
          ),
        ),
      );
    }
    if (_tab == 2 && item.diagnosticJpeg != null) {
      return ColoredBox(
        color: Colors.black,
        child: InteractiveViewer(
          minScale: 1.0,
          maxScale: 5.0,
          child: Center(
            child: Image.memory(
              item.diagnosticJpeg!,
              key: const ValueKey<String>('reference-detection-image'),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const Icon(
                Icons.broken_image_outlined,
                color: Colors.white70,
              ),
            ),
          ),
        ),
      );
    }
    TeethProfile? profile;
    try {
      profile = TeethProfile.fromDescriptor(item.vector);
    } on Object {
      profile = null;
    }
    if (profile == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'No se puede dibujar este descriptor de referencia.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[TeethProfileChart(profile: profile)],
      ),
    );
  }
}
