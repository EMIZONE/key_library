import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/teeth_profile.dart';

void main() {
  test('splits an even descriptor into its upper and lower edges', () {
    final profile = TeethProfile.fromDescriptor(const <double>[
      1,
      2,
      3,
      4,
      0.5,
      1.5,
      2.5,
      3.5,
    ]);
    expect(profile.columns, 4);
    expect(profile.top, <double>[1, 2, 3, 4]);
    expect(profile.bottom, <double>[0.5, 1.5, 2.5, 3.5]);
    expect(profile.maximumDepth, 4);
    expect(TeethProfile.tryFromDescriptor(const <double>[1, 2, 3]), isNull);
    expect(
      () => TeethProfile.fromDescriptor(const <double>[]),
      throwsFormatException,
    );
  });

  test(
    'maps query columns for direct, shifted, scaled, and reversed alignments',
    () {
      const identity = TeethAlignment();
      expect(identity.referenceColumnFor(10, 20), 10);
      expect(identity.referenceColumnFor(20, 20), isNull);

      const shifted = TeethAlignment(shift: 2);
      expect(shifted.referenceColumnFor(10, 20), 12);
      expect(shifted.labels, <String>['shift +2']);

      const reversed = TeethAlignment(shift: -3, reversed: true);
      // 10 - 3 = 7, reversed across 20 columns -> 12.
      expect(reversed.referenceColumnFor(10, 20), 12);
      expect(reversed.labels, <String>['reversed', 'shift -3']);

      const legacy = TeethAlignment(aligned: false);
      expect(legacy.referenceColumnFor(0, 20), isNull);
    },
  );

  test('inverse mapping places the scan onto the saved reference axis', () {
    const alignment = TeethAlignment(
      shift: 3,
      scale: 1.015,
      flipped: true,
      reversed: true,
    );
    const columns = 384;
    for (
      var referenceColumn = 0;
      referenceColumn < columns;
      referenceColumn += 17
    ) {
      final queryColumn = alignment.queryColumnForReferenceColumn(
        referenceColumn,
        columns,
      );
      if (queryColumn == null) continue;
      final roundTrip = alignment.referenceColumnFor(
        queryColumn.round(),
        columns,
      );
      expect(roundTrip, isNotNull);
      expect((roundTrip! - referenceColumn).abs(), lessThanOrEqualTo(1));
    }
    const legacy = TeethAlignment(aligned: false);
    expect(legacy.queryColumnForReferenceColumn(0, columns), isNull);
  });

  test('swaps edges when the reference is face-down and reports labels', () {
    final reference = TeethProfile(
      top: List<double>.filled(8, 0.2),
      bottom: List<double>.filled(8, 0.8),
    );
    const alignment = TeethAlignment(
      flipped: true,
      reversed: true,
      shift: 4,
      scale: 0.97,
    );
    expect(alignment.labels, <String>[
      'flipped',
      'reversed',
      'shift +4',
      'scale 97%',
    ]);
    final depth = alignment.depthAt(reference, 2)!;
    expect(depth.top, 0.8);
    expect(depth.bottom, 0.2);
    expect(alignment.depthAt(reference, 8), isNull);
  });

  test('reports the largest curve difference as a fraction of tooth depth', () {
    final query = TeethProfile(
      top: <double>[0.1, 0.4, 0.2],
      bottom: <double>[0.2, 0.2, 0.5],
    );
    final reference = TeethProfile(
      top: <double>[0.1, 0.1, 0.2],
      bottom: <double>[0.2, 0.2, 0.5],
    );
    const alignment = TeethAlignment();
    expect(
      alignment.visibleDifference(query, reference, 0),
      closeTo(0.0, 1e-12),
    );
    expect(
      alignment.visibleDifference(query, reference, 1),
      closeTo(0.3 / 0.5, 1e-12),
    );
  });
}
