import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/features/capture/camera_feedback.dart';

void main() {
  test(
    'enrollment mismatch and unreadable teeth use distinct short labels',
    () {
      final mismatch = feedbackForIssue(CaptureIssue.inconsistentCaptures);
      expect(mismatch.shortMessage, 'Prueba otro ángulo · Tomas conservadas');
      expect(mismatch.persistent, isTrue);

      final unreadable = feedbackForIssue(CaptureIssue.degenerateEmbedding);
      expect(unreadable.shortMessage, 'Dientes ilegibles · Tomas conservadas');
      expect(unreadable.shortMessage, isNot(mismatch.shortMessage));
    },
  );
}
