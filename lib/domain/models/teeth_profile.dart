import 'dart:math' as math;

/// The two edge curves of the normalized teeth descriptor.
///
/// [top] and [bottom] hold inward depth deviations produced by the teeth
/// extractor. They describe relative geometry only; absolute physical
/// dimensions and photographs are not retained.
class TeethProfile {
  TeethProfile({required List<double> top, required List<double> bottom})
    : top = List<double>.unmodifiable(top),
      bottom = List<double>.unmodifiable(bottom) {
    if (this.top.length != this.bottom.length || this.top.isEmpty) {
      throw ArgumentError('Teeth profile edges must have equal length.');
    }
    for (final value in this.top) {
      if (!value.isFinite) {
        throw ArgumentError('Teeth profile contains a non-finite value.');
      }
    }
    for (final value in this.bottom) {
      if (!value.isFinite) {
        throw ArgumentError('Teeth profile contains a non-finite value.');
      }
    }
  }

  /// Splits a stored descriptor into its upper and lower edge curves.
  ///
  /// Throws [FormatException] for odd-length or empty legacy descriptors.
  factory TeethProfile.fromDescriptor(List<double> descriptor) {
    if (descriptor.isEmpty || descriptor.length.isOdd) {
      throw const FormatException(
        'A teeth descriptor needs an even number of values.',
      );
    }
    final columns = descriptor.length ~/ 2;
    return TeethProfile(
      top: descriptor.sublist(0, columns),
      bottom: descriptor.sublist(columns),
    );
  }

  /// Returns null instead of throwing when [descriptor] cannot be visualized.
  static TeethProfile? tryFromDescriptor(List<double> descriptor) {
    try {
      return TeethProfile.fromDescriptor(descriptor);
    } on Object {
      return null;
    }
  }

  final List<double> top;
  final List<double> bottom;

  int get columns => top.length;

  double get maximumDepth {
    var result = 0.0;
    for (final value in top) {
      if (value.abs() > result) result = value.abs();
    }
    for (final value in bottom) {
      if (value.abs() > result) result = value.abs();
    }
    return result;
  }

  /// Linearly samples both edges at a fractional column position.
  ({double top, double bottom}) sampleAt(double position) {
    final clamped = position.clamp(0.0, (columns - 1).toDouble());
    final index = clamped.floor().clamp(0, columns - 1);
    final next = math.min(index + 1, columns - 1);
    final fraction = clamped - index;
    return (
      top: top[index] + (top[next] - top[index]) * fraction,
      bottom: bottom[index] + (bottom[next] - bottom[index]) * fraction,
    );
  }
}

/// Alignment applied to a saved profile while comparing it with a scan.
///
/// [flipped] swaps the two blade edges (a face-down flip) and [reversed] runs
/// the blade the other way. [aligned] is false for short legacy descriptors
/// that were compared with plain cosine similarity.
class TeethAlignment {
  const TeethAlignment({
    this.shift = 0,
    this.scale = 1.0,
    this.flipped = false,
    this.reversed = false,
    this.aligned = true,
  });

  static const TeethAlignment identity = TeethAlignment();

  final int shift;
  final double scale;
  final bool flipped;
  final bool reversed;
  final bool aligned;

  /// Returns the saved-profile column that lines up with [queryColumn], or
  /// null when it falls outside the profile.
  ///
  /// This is the single mapping used by both scoring and the comparison
  /// graphic, so the drawing always matches the alignment that produced the
  /// score.
  int? referenceColumnFor(int queryColumn, int columns) {
    if (!aligned || columns <= 1 || queryColumn < 0 || queryColumn >= columns) {
      return null;
    }
    final center = (columns - 1) / 2.0;
    var index = (((queryColumn - center) * scale) + center + shift).round();
    if (reversed) index = columns - 1 - index;
    if (index < 0 || index >= columns) return null;
    return index;
  }

  /// Inverse mapping used by the comparison graphic to keep the saved
  /// reference in its stored orientation and transform the scanned profile
  /// onto the reference axis. Returns a fractional query column.
  double? queryColumnForReferenceColumn(int referenceColumn, int columns) {
    if (!aligned ||
        columns <= 1 ||
        referenceColumn < 0 ||
        referenceColumn >= columns ||
        scale.abs() < 1e-9) {
      return null;
    }
    final center = (columns - 1) / 2.0;
    final unmirrored = reversed
        ? columns - 1 - referenceColumn
        : referenceColumn;
    final query = (unmirrored - center - shift) / scale + center;
    if (!query.isFinite || query < 0 || query > columns - 1) return null;
    return query;
  }

  /// Reads the saved profile's upper/lower depth at [referenceColumn],
  /// applying the face-down edge swap when needed.
  ({double top, double bottom})? depthAt(
    TeethProfile reference,
    int referenceColumn,
  ) {
    if (referenceColumn < 0 || referenceColumn >= reference.columns) {
      return null;
    }
    final top = reference.top[referenceColumn];
    final bottom = reference.bottom[referenceColumn];
    if (flipped) return (top: bottom, bottom: top);
    return (top: top, bottom: bottom);
  }

  /// Short human-readable summary of the non-identity parts of the alignment.
  List<String> get labels => <String>[
    if (flipped) 'flipped',
    if (reversed) 'reversed',
    if (shift != 0) 'shift ${shift > 0 ? '+' : ''}$shift',
    if ((scale - 1.0).abs() > 0.0005) 'scale ${(scale * 100).round()}%',
  ];

  /// Largest absolute depth difference on overlapping columns, expressed as a
  /// fraction of the largest tooth depth in the two profiles.
  double visibleDifference(
    TeethProfile query,
    TeethProfile reference,
    int queryColumn,
  ) {
    final referenceColumn = referenceColumnFor(queryColumn, query.columns);
    if (referenceColumn == null) return 0.0;
    final depth = depthAt(reference, referenceColumn);
    if (depth == null) return 0.0;
    final topDifference = (query.top[queryColumn] - depth.top).abs();
    final bottomDifference = (query.bottom[queryColumn] - depth.bottom).abs();
    final scale = math.max(query.maximumDepth, reference.maximumDepth);
    if (scale <= 1e-12) return 0.0;
    return math.max(topDifference, bottomDifference) / scale;
  }
}
