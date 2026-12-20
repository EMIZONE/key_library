/// Maps the raw central-band teeth similarity to the displayed score.
///
/// The comparator scores only the central blade band (the shoulder/head and
/// rounded tip ends are used for alignment but excluded from the score), so
/// its raw values live on a lower range than the old full-profile cosine:
/// matching references usually sit around 0.80-0.99 while different keys
/// mostly stay below ~0.70. A linear ramp keeps good matches near 100% and
/// spreads the useful 0.52-0.98 interval across the 0-100% display.
double strictSimilarity(double raw) {
  if (!raw.isFinite) return 0;
  final t = (raw - floorRaw) / (ceilingRaw - floorRaw);
  return t.clamp(0.0, 1.0).toDouble();
}

/// Raw teeth similarity that displays as 0%.
const double floorRaw = 0.52;

/// Raw teeth similarity that displays as 100%.
const double ceilingRaw = 0.98;

/// Provisional calibration for the dimple channel comparator. The descriptor
/// is a centred, unit-length gradient fingerprint, so raw cosine similarity
/// behaves like a correlation: different keys sit near 0 while captures of
/// the same key should land well above it. These bounds remain intentionally
/// generous until real dimple-key captures are evaluated with
/// `tool/dimple_eval.dart`.
double dimpleSimilarity(double raw) {
  if (!raw.isFinite) return 0;
  const floor = 0.10;
  const ceiling = 0.80;
  final t = (raw - floor) / (ceiling - floor);
  return t.clamp(0.0, 1.0).toDouble();
}
