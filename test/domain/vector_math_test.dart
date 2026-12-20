import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/embedding_math.dart'
    as legacy;
import 'package:offline_key_identifier/domain/models/vector_math.dart';

void main() {
  group('vector math', () {
    test('detects finite vectors', () {
      expect(hasOnlyFiniteValues(<double>[]), isTrue);
      expect(hasOnlyFiniteValues(<double>[0, -1.5, 2.25]), isTrue);
      expect(hasOnlyFiniteValues(<double>[1, double.nan]), isFalse);
      expect(hasOnlyFiniteValues(<double>[1, double.infinity]), isFalse);
      expect(hasOnlyFiniteValues(<double>[double.negativeInfinity]), isFalse);
    });

    test('computes the L2 norm', () {
      expect(l2Norm(<double>[]), 0.0);
      expect(l2Norm(<double>[3, 4]), closeTo(5.0, 1e-12));
      expect(l2Norm(<double>[1, 2, 2]), closeTo(3.0, 1e-12));
      expect(l2Norm(<double>[double.nan]), isNaN);
    });

    test('checks unit norm within the default tolerance', () {
      expect(isUnitNorm(<double>[1, 0]), isTrue);
      expect(isUnitNorm(<double>[1, 0], tolerance: 0), isTrue);
      expect(isUnitNorm(<double>[1.0009, 0]), isTrue);
      expect(isUnitNorm(<double>[1.002, 0]), isFalse);
      expect(isUnitNorm(<double>[1.002, 0], tolerance: 0.01), isTrue);
      expect(isUnitNorm(<double>[3, 4]), isFalse);
      expect(isUnitNorm(<double>[]), isFalse);
      expect(isUnitNorm(<double>[double.nan, 0]), isFalse);
      expect(isUnitNorm(<double>[double.infinity, 0]), isFalse);
    });

    test('normalizes vectors into an unmodifiable unit vector', () {
      final normalized = normalizeVectorOrThrow(<double>[3, 4]);
      expect(normalized[0], closeTo(0.6, 1e-12));
      expect(normalized[1], closeTo(0.8, 1e-12));
      expect(isUnitNorm(normalized), isTrue);
      expect(() => normalized[0] = 1, throwsUnsupportedError);

      final scaled = normalizeVectorOrThrow(<double>[10, 0], minNorm: 0.002);
      expect(scaled, <double>[1.0, 0.0]);
    });

    test('rejects vectors that cannot be normalized', () {
      expect(() => normalizeVectorOrThrow(<double>[]), throwsArgumentError);
      expect(() => normalizeVectorOrThrow(<double>[0, 0]), throwsArgumentError);
      expect(
        () => normalizeVectorOrThrow(<double>[1e-7, 0]),
        throwsArgumentError,
      );
      expect(() => normalizeVectorOrThrow(<double>[1e-5, 0]), returnsNormally);
      expect(
        () => normalizeVectorOrThrow(<double>[double.nan, 1]),
        throwsArgumentError,
      );
      expect(
        () => normalizeVectorOrThrow(<double>[double.infinity, 1]),
        throwsArgumentError,
      );
    });

    test('computes dot products of unit vectors', () {
      expect(dotProduct(<double>[1, 0], <double>[1, 0]), closeTo(1.0, 1e-12));
      expect(dotProduct(<double>[1, 0], <double>[0, 1]), closeTo(0.0, 1e-12));
      expect(dotProduct(<double>[1, 0], <double>[-1, 0]), closeTo(-1.0, 1e-12));
      expect(dotProduct(<double>[], <double>[]), 0.0);
      expect(
        dotProduct(<double>[0.6, 0.8], <double>[1, 0]),
        closeTo(0.6, 1e-12),
      );
      expect(
        cosineFromUnitVectors(<double>[0.6, 0.8], <double>[1, 0]),
        closeTo(0.6, 1e-12),
      );
    });

    test('rejects mismatched or non-finite dot products', () {
      expect(
        () => dotProduct(<double>[1, 0], <double>[1, 0, 0]),
        throwsArgumentError,
      );
      expect(
        () => dotProduct(<double>[1e308, 1e308], <double>[1e308, 1e308]),
        throwsStateError,
      );
      expect(
        () => dotProduct(<double>[double.nan, 0], <double>[1, 0]),
        throwsStateError,
      );
    });

    test('keeps the embedding_math.dart exports compatible', () {
      expect(legacy.unitNormTolerance, unitNormTolerance);
      expect(legacy.hasOnlyFiniteValues(<double>[1, 2]), isTrue);
      expect(legacy.l2Norm(<double>[3, 4]), closeTo(5.0, 1e-12));
      expect(legacy.isUnitNorm(<double>[1, 0]), isTrue);
      expect(
        legacy.normalizeVectorOrThrow(<double>[3, 4]),
        equals(normalizeVectorOrThrow(<double>[3, 4])),
      );
      expect(legacy.dotProduct(<double>[1, 0], <double>[1, 0]), 1.0);
    });
  });
}
