import 'package:flutter/widgets.dart';

abstract interface class CameraPreviewSource {
  double? get previewAspectRatio;

  Widget buildPreview(BuildContext context);
}
