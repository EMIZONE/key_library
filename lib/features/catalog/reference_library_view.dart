import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_page_route.dart';
import '../../app/motion.dart';
import '../../domain/models/reference_library_item.dart';
import '../../domain/models/teeth_profile.dart';
import '../../l10n/app_strings.dart';
import '../../services/ml/teeth_profile_chart.dart';
import '../identify/teeth_comparison.dart';

/// Grid of saved reference photos shown on a key profile.
class ReferenceLibraryCard extends StatelessWidget {
  const ReferenceLibraryCard({
    super.key,
    required this.items,
    required this.referenceCount,
    this.heroTagPrefix,
  });

  final List<ReferenceLibraryItem> items;
  final int referenceCount;

  /// When set, each saved photo is wrapped in a Hero tagged
  /// `<prefix>-<sampleIndex>` so it can fly into the photo viewer.
  final String? heroTagPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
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
                  s.t('Biblioteca de referencias'),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              withPhotos == 0
                  ? s.t(
                      'Todavía no hay fotos guardadas para estas referencias antiguas. Vuelve a enrolar o añade una referencia para guardar fotos.',
                    )
                  : s.tf(
                      '{withPhotos} de {referenceCount} fotos de referencia guardadas de forma privada en este dispositivo para esta llave. Toca una para revisar la foto y su perfil de dientes.',
                      <String, Object?>{
                        'withPhotos': withPhotos,
                        'referenceCount': referenceCount,
                      },
                    ),
              style: theme.textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: <Widget>[
                for (var index = 0; index < referenceCount; index++)
                  _ReferenceTile(
                    item: byIndex[index],
                    sampleIndex: index,
                    heroTagPrefix: heroTagPrefix,
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReferenceTile extends StatelessWidget {
  const _ReferenceTile({
    required this.item,
    required this.sampleIndex,
    this.heroTagPrefix,
  });

  final ReferenceLibraryItem? item;
  final int sampleIndex;
  final String? heroTagPrefix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final current = item;
    final hasPhoto = current?.hasPhoto == true;
    final prefix = heroTagPrefix;
    final heroTag = hasPhoto && prefix != null ? '$prefix-$sampleIndex' : null;
    final cacheSize = (94 * MediaQuery.devicePixelRatioOf(context)).round();
    Widget thumbnail = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: hasPhoto
          ? Image.memory(
              current!.thumbnailJpeg!,
              width: 94,
              height: 94,
              cacheWidth: cacheSize,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => _PhotoPlaceholder(),
            )
          : _PhotoPlaceholder(),
    );
    if (heroTag != null) {
      thumbnail = Hero(tag: heroTag, child: thumbnail);
    }
    return Semantics(
      button: true,
      label: s.tf('Referencia {count}', <String, Object?>{
        'count': sampleIndex + 1,
      }),
      child: InkWell(
        key: ValueKey<String>('reference-photo-$sampleIndex'),
        borderRadius: BorderRadius.circular(10),
        onTap: current == null
            ? null
            : () => Navigator.of(context).push<void>(
                AppPageRoute<void>(
                  builder: (BuildContext context) => ReferencePhotoViewerScreen(
                    item: current,
                    heroTag: heroTag,
                  ),
                ),
              ),
        child: SizedBox(
          width: 94,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              thumbnail,
              const SizedBox(height: 4),
              Text(
                s.tf('Ref {count}', <String, Object?>{
                  'count': sampleIndex + 1,
                }),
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
            Text(
              AppStrings.of(context).t('Sin foto'),
              style: theme.textTheme.labelSmall,
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-screen review of one reference: photo, derived teeth profile, and the
/// optional debug detection overlay.
class ReferencePhotoViewerScreen extends StatefulWidget {
  const ReferencePhotoViewerScreen({
    super.key,
    required this.item,
    this.heroTag,
  });

  final ReferenceLibraryItem item;
  final String? heroTag;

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
    final s = AppStrings.of(context);
    final hasPhoto = item.hasPhoto;
    final hasDiagnostic = item.diagnosticJpeg != null;
    final tabs = <Widget>[
      ChoiceChip(
        key: const ValueKey<String>('reference-tab-photo'),
        label: Text(s.t('Foto')),
        selected: _tab == 0,
        onSelected: hasPhoto ? (_) => setState(() => _tab = 0) : null,
      ),
      ChoiceChip(
        key: const ValueKey<String>('reference-tab-profile'),
        label: Text(s.t('Perfil de dientes')),
        selected: _tab == 1,
        onSelected: (_) => setState(() => _tab = 1),
      ),
      if (hasDiagnostic)
        ChoiceChip(
          key: const ValueKey<String>('reference-tab-detection'),
          label: Text(s.t('Detección')),
          selected: _tab == 2,
          onSelected: (_) => setState(() => _tab = 2),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          s.tf('Referencia {count}', <String, Object?>{
            'count': item.sampleIndex + 1,
          }),
        ),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Wrap(spacing: 8, runSpacing: 6, children: tabs),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: motionDuration(context, AppMotion.fast),
              switchInCurve: AppMotion.standard,
              switchOutCurve: AppMotion.exit,
              child: KeyedSubtree(
                key: ValueKey<int>(_tab),
                child: _buildContent(context, item),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: Text(
              _tab == 1
                  ? s.t(
                      'Geometría derivada del descriptor de referencia guardado (contorno completo, con punta). La comparación usa el perfil original.',
                    )
                  : _tab == 2
                  ? s.t(
                      'Overlay de detección para esta toma de referencia exacta.',
                    )
                  : s.t(
                      'Foto en color de baja resolución guardada de forma privada para esta referencia.',
                    ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _saveProfileChart(TeethProfile profile) async {
    final s = AppStrings.of(context);
    try {
      final bytes = await renderTeethProfileChartPng(profile);
      final name =
          'perfil_${widget.item.sampleIndex + 1}_${DateTime.now().millisecondsSinceEpoch}.png';
      await FilePicker.saveFile(
        dialogTitle: s.t('Guardar imagen de la gráfica'),
        fileName: name,
        mimeType: 'image/png',
        bytes: bytes,
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(s.t('No se pudo guardar la imagen.'))),
      );
    }
  }

  Widget _buildContent(BuildContext context, ReferenceLibraryItem item) {
    if (_tab == 0) {
      if (!item.hasPhoto) return const SizedBox.shrink();
      Widget photo = Image.memory(
        item.thumbnailJpeg!,
        key: const ValueKey<String>('reference-photo-image'),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) =>
            const Icon(Icons.broken_image_outlined, color: Colors.white70),
      );
      final heroTag = widget.heroTag;
      if (heroTag != null) {
        photo = Hero(tag: heroTag, child: photo);
      }
      return ColoredBox(
        color: Colors.black,
        child: InteractiveViewer(
          minScale: 1.0,
          maxScale: 5.0,
          child: Center(child: photo),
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
            AppStrings.of(
              context,
            ).t('No se puede dibujar este descriptor de referencia.'),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
    }
    final drawableProfile = profile;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          TeethProfileChart(profile: drawableProfile),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const ValueKey<String>('save-profile-chart-image'),
              onPressed: () => _saveProfileChart(drawableProfile),
              icon: const Icon(Icons.image_outlined, size: 18),
              label: Text(AppStrings.of(context).t('Guardar imagen')),
            ),
          ),
        ],
      ),
    );
  }
}
