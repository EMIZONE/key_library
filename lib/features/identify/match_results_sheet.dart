import 'package:material_ui/material_ui.dart';

import '../../app/motion.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/match_result.dart';
import '../../domain/models/teeth_profile.dart';
import '../../l10n/app_strings.dart';
import '../catalog/key_organization.dart';
import 'teeth_comparison.dart';

class MatchResultsSheet extends StatefulWidget {
  const MatchResultsSheet({
    super.key,
    required this.result,
    required this.onAddReference,
    this.queryProfile,
    this.keyringsByProfile = const <int, List<Keyring>>{},
    this.onViewKey,
  });

  final MatchResult result;
  final VoidCallback onAddReference;

  /// Teeth profile of the scanned key, shown alongside saved references.
  final TeethProfile? queryProfile;

  /// Current keyrings for each candidate profile id.
  final Map<int, List<Keyring>> keyringsByProfile;

  /// Opens the candidate's profile so its reference photos can be inspected.
  final Future<void> Function(KeyProfile profile)? onViewKey;

  @override
  State<MatchResultsSheet> createState() => _MatchResultsSheetState();
}

class _MatchResultsSheetState extends State<MatchResultsSheet> {
  bool _showSimilar = false;

  Widget _candidateCard(int index) {
    final result = widget.result;
    final candidate = result.candidates[index];
    return MotionReveal(
      key: ValueKey<String>('match-reveal-$index'),
      index: index,
      duration: AppMotion.slow,
      child: _CandidateCard(
        candidate: candidate,
        rank: index + 1,
        queryProfile: widget.queryProfile,
        keyrings:
            widget.keyringsByProfile[candidate.profile.id] ?? const <Keyring>[],
        onViewKey: widget.onViewKey == null
            ? null
            : () => widget.onViewKey!(candidate.profile),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final result = widget.result;
    final title = _title(s);
    final description = _description(s);
    final collapseSimilar =
        result.status == MatchStatus.matched && result.candidates.length > 1;
    final visibleCount = collapseSimilar && !_showSimilar
        ? 1
        : result.candidates.length;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              title,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Text(description, style: theme.textTheme.bodyMedium),
            if (result.candidates.isNotEmpty) ...<Widget>[
              const SizedBox(height: 16),
              for (var i = 0; i < visibleCount; i++) _candidateCard(i),
              if (collapseSimilar) ...<Widget>[
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey<String>('toggle-similar-candidates'),
                    onPressed: () =>
                        setState(() => _showSimilar = !_showSimilar),
                    icon: Icon(
                      _showSimilar ? Icons.expand_less : Icons.expand_more,
                      size: 18,
                    ),
                    label: Text(
                      _showSimilar
                          ? s.t('Ocultar similares')
                          : s.tf('Ver similares ({count})', <String, Object?>{
                              'count': result.candidates.length - 1,
                            }),
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 16),
            if (result.status == MatchStatus.emptyCatalog ||
                result.status == MatchStatus.reEnrollmentRequired)
              FilledButton.icon(
                onPressed: widget.onAddReference,
                icon: const Icon(Icons.add),
                label: Text(
                  result.status == MatchStatus.emptyCatalog
                      ? s.t('Añadir llave de referencia')
                      : s.t('Abrir catálogo'),
                ),
              ),
            if (result.status == MatchStatus.emptyCatalog ||
                result.status == MatchStatus.reEnrollmentRequired)
              const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(s.t('Escanear otra')),
            ),
          ],
        ),
      ),
    );
  }

  String _title(AppStrings s) {
    switch (widget.result.status) {
      case MatchStatus.emptyCatalog:
        return s.t('Aún no hay llaves de referencia');
      case MatchStatus.reEnrollmentRequired:
        return s.t('Las llaves de referencia deben volver a enrolarse');
      case MatchStatus.matched:
        return s.t('Mejor coincidencia');
      case MatchStatus.noConfidentMatch:
        return widget.result.candidates.isEmpty
            ? s.t('Sin coincidencia fiable')
            : widget.result.isAmbiguous
            ? s.t('Coincidencias posibles')
            : s.t('Sugerencias ordenadas');
    }
  }

  String _description(AppStrings s) {
    switch (widget.result.status) {
      case MatchStatus.emptyCatalog:
        return s.t(
          'Añade algunas llaves de referencia al catálogo local antes de identificar una llave.',
        );
      case MatchStatus.reEnrollmentRequired:
        return s.tf(
          'Hay {count} llaves de referencia, pero ninguna se puede buscar con el modelo actual. Vuelve a enrolarlas desde el catálogo.',
          <String, Object?>{'count': widget.result.catalogCount},
        );
      case MatchStatus.matched:
        return s.t(
          'Es una sugerencia visual del catálogo, no prueba de identidad exacta ni de compatibilidad con la cerradura. Verifica el código de la llave.',
        );
      case MatchStatus.noConfidentMatch:
        if (widget.result.candidates.isEmpty) {
          return s.t(
            'No se encontró ninguna llave de referencia parecida. Repite la foto con luz uniforme y la llave completa dentro de la guía.',
          );
        }
        if (widget.result.isAmbiguous) {
          return s.t(
            'Varias llaves de referencia se parecen mucho desde este ángulo. Prueba otro ángulo o gira la llave y verifica el código antes de decidir.',
          );
        }
        return s.t(
          'Sin coincidencia fiable. Estos perfiles son los candidatos visuales más cercanos, no coincidencias confirmadas.',
        );
    }
  }
}

class _CandidateCard extends StatefulWidget {
  const _CandidateCard({
    required this.candidate,
    required this.rank,
    required this.queryProfile,
    required this.keyrings,
    this.onViewKey,
  });

  final MatchCandidate candidate;
  final int rank;
  final TeethProfile? queryProfile;
  final List<Keyring> keyrings;
  final VoidCallback? onViewKey;

  @override
  State<_CandidateCard> createState() => _CandidateCardState();
}

class _CandidateCardState extends State<_CandidateCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    // Show the strongest candidate's geometry immediately; other candidates
    // stay compact until the user asks to inspect them.
    _expanded = widget.rank == 1;
  }

  bool get _hasComparison {
    final query = widget.queryProfile;
    final evidence = widget.candidate.evidence;
    if (query == null || evidence == null) return false;
    return evidence.references.any(
      (reference) =>
          reference.profile != null &&
          reference.alignment.aligned &&
          reference.profile!.columns == query.columns,
    );
  }

  Future<void> _openExpanded() async {
    final query = widget.queryProfile;
    final evidence = widget.candidate.evidence;
    if (query == null || evidence == null) return;
    await showTeethComparisonDialog(
      context,
      query: query,
      evidence: evidence,
      title:
          '${widget.candidate.profile.keywayCode} · ${AppStrings.of(context).t('Perfil de dientes')}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    final candidate = widget.candidate;
    final rank = widget.rank;
    final profile = candidate.profile;
    final percent = (candidate.score.clamp(0.0, 1.0) * 100).round();
    final subtitleParts = <String>[
      if (profile.manufacturer != null && profile.manufacturer!.isNotEmpty)
        profile.manufacturer!,
      if (profile.notes.trim().isNotEmpty) profile.notes.trim(),
    ];
    final hasComparison = _hasComparison;
    final showComparison = hasComparison && _expanded;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                CircleAvatar(radius: 16, child: Text('$rank')),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        profile.keywayCode,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (subtitleParts.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            subtitleParts.join(' — '),
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      if (widget.keyrings.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Wrap(
                            key: ValueKey<String>(
                              'match-keyrings-${profile.id ?? rank}',
                            ),
                            spacing: 6,
                            runSpacing: 4,
                            children: <Widget>[
                              for (final keyring in widget.keyrings)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: theme
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.folder_outlined,
                                        size: 13,
                                        color:
                                            colorFromValue(
                                              keyring.colorValue,
                                            ) ??
                                            theme.colorScheme.primary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        keyring.name,
                                        style: theme.textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    _AnimatedPercent(
                      key: ValueKey<String>(
                        'match-percentage-${profile.id ?? rank}',
                      ),
                      percent: percent,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                    Text(s.t('Similitud'), style: theme.textTheme.labelSmall),
                  ],
                ),
              ],
            ),
            if (widget.onViewKey != null) ...<Widget>[
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey<String>('view-key-${profile.id ?? rank}'),
                  onPressed: widget.onViewKey,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(s.t('Ver llave')),
                ),
              ),
            ],
            if (hasComparison) ...<Widget>[
              const SizedBox(height: 2),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: ValueKey<String>(
                    'toggle-teeth-comparison-${profile.id ?? rank}',
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                  icon: Icon(
                    _expanded ? Icons.expand_less : Icons.show_chart,
                    size: 18,
                  ),
                  label: Text(
                    s.t(_expanded ? 'Ocultar dientes' : 'Comparar dientes'),
                  ),
                ),
              ),
              AnimatedSwitcher(
                duration: motionDuration(context, AppMotion.medium),
                switchInCurve: AppMotion.standard,
                switchOutCurve: AppMotion.exit,
                transitionBuilder: (Widget child, Animation<double> animation) {
                  return FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, -0.015),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  );
                },
                child: showComparison
                    ? Column(
                        key: ValueKey<String>(
                          'teeth-comparison-panel-${profile.id ?? rank}',
                        ),
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          TeethComparisonDetails(
                            key: ValueKey<String>(
                              'teeth-comparison-${profile.id ?? rank}',
                            ),
                            query: widget.queryProfile!,
                            evidence: candidate.evidence!,
                            onExpand: _openExpanded,
                          ),
                          const SizedBox(height: 6),
                        ],
                      )
                    : const SizedBox(
                        key: ValueKey<String>('teeth-comparison-closed'),
                        width: double.infinity,
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Counts a similarity percentage up to its final value once, after the
/// first frame. The first frame already renders the final value so tests and
/// reduced-motion builds show the target immediately.
class _AnimatedPercent extends StatefulWidget {
  const _AnimatedPercent({super.key, required this.percent, this.style});

  final int percent;
  final TextStyle? style;

  @override
  State<_AnimatedPercent> createState() => _AnimatedPercentState();
}

class _AnimatedPercentState extends State<_AnimatedPercent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late int _shown;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _shown = widget.percent;
    _controller = AnimationController(vsync: this, duration: AppMotion.countUp)
      ..addListener(_onTick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (reduceMotionOf(context)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _shown = 0);
      _controller.forward();
    });
  }

  @override
  void didUpdateWidget(covariant _AnimatedPercent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.percent != widget.percent && !_controller.isAnimating) {
      _shown = widget.percent;
    }
  }

  void _onTick() {
    final value =
        (widget.percent * AppMotion.standard.transform(_controller.value))
            .round();
    if (value != _shown && mounted) {
      setState(() => _shown = value);
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTick);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Text('$_shown%', style: widget.style);
  }
}
