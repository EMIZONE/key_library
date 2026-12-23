import 'dart:convert';

/// A crop region expressed as fractions (0..1) of the oriented still image.
///
/// Keeping the region independent of Flutter's widget layer lets the camera
/// preview, the capture worker, and the image preprocessor share one
/// coordinate system.
class CaptureRegion {
  const CaptureRegion({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
  });

  const CaptureRegion.centeredSquare(double fraction)
    : left = (1 - fraction) / 2,
      top = (1 - fraction) / 2,
      width = fraction,
      height = fraction;

  final double left;
  final double top;
  final double width;
  final double height;

  String toJsonString() => jsonEncode(toJson());

  static CaptureRegion? fromJsonString(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    try {
      return CaptureRegion.fromJson(jsonDecode(raw));
    } on Object {
      return null;
    }
  }

  double get right => left + width;
  double get bottom => top + height;

  bool get isUsable =>
      left.isFinite &&
      top.isFinite &&
      width.isFinite &&
      height.isFinite &&
      width > 0.02 &&
      height > 0.02 &&
      left >= -1e-6 &&
      top >= -1e-6 &&
      right <= 1.000001 &&
      bottom <= 1.000001;

  Map<String, double> toJson() => <String, double>{
    'left': left,
    'top': top,
    'width': width,
    'height': height,
  };

  static CaptureRegion? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final left = (raw['left'] as num?)?.toDouble();
    final top = (raw['top'] as num?)?.toDouble();
    final width = (raw['width'] as num?)?.toDouble();
    final height = (raw['height'] as num?)?.toDouble();
    if (left == null || top == null || width == null || height == null) {
      return null;
    }
    final region = CaptureRegion(
      left: left,
      top: top,
      width: width,
      height: height,
    );
    return region.isUsable ? region : null;
  }

  @override
  bool operator ==(Object other) =>
      other is CaptureRegion &&
      other.left == left &&
      other.top == top &&
      other.width == width &&
      other.height == height;

  @override
  int get hashCode => Object.hash(left, top, width, height);

  @override
  String toString() =>
      'CaptureRegion(left: $left, top: $top, width: $width, height: $height)';
}
