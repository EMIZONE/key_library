import '../../domain/models/capture_quality.dart';

/// Short, single-line status shown over the camera preview.
enum CameraFeedbackState {
  searching,
  ready,
  tooFar,
  blurry,
  lowContrast,
  glare,
  clipped,
  moving,
  processing,
  accepted,
  inconsistent,
  error,
}

class CameraFeedback {
  const CameraFeedback({
    required this.state,
    required this.shortMessage,
    this.details,
    this.persistent = false,
  });

  final CameraFeedbackState state;
  final String shortMessage;
  final String? details;

  /// Persistent feedback stays visible until the next capture attempt rather
  /// than being replaced by live preview hints.
  final bool persistent;
}

/// The outcome returned by a capture consumer such as enrollment or identify.
///
/// Extraction succeeding is not the same as the capture being accepted: an
/// inconsistent enrollment candidate is extracted successfully and then
/// rejected by the enrollment policy.
sealed class CaptureDisposition {
  const CaptureDisposition();
}

class CaptureAccepted extends CaptureDisposition {
  const CaptureAccepted({this.shortMessage});

  /// Optional non-blocking status override, such as a similar-angle note.
  final String? shortMessage;
}

class CaptureRejected extends CaptureDisposition {
  const CaptureRejected({
    required this.issue,
    required this.message,
    this.shortMessage,
  });

  final CaptureIssue issue;
  final String message;

  /// Optional concise label for the status pill. When null the label comes
  /// from [feedbackForIssue].
  final String? shortMessage;
}

CameraFeedback feedbackForIssue(CaptureIssue issue, {String? details}) {
  final explanation = details ?? CaptureQuality.hintFor(issue);
  switch (issue) {
    case CaptureIssue.keyNotFound:
      return CameraFeedback(
        state: CameraFeedbackState.searching,
        shortMessage: 'Coloca la pala',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.keyClipped:
      return CameraFeedback(
        state: CameraFeedbackState.clipped,
        shortMessage: 'Aléjate un poco',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.blurred:
      return CameraFeedback(
        state: CameraFeedbackState.blurry,
        shortMessage: 'Sujeta firme',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.tooDark:
    case CaptureIssue.ambiguousMask:
      return CameraFeedback(
        state: CameraFeedbackState.lowContrast,
        shortMessage: 'Cambia el fondo',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.glare:
    case CaptureIssue.overexposed:
      return CameraFeedback(
        state: CameraFeedbackState.glare,
        shortMessage: 'Evita reflejos',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.unsteady:
      return CameraFeedback(
        state: CameraFeedbackState.moving,
        shortMessage: 'Sujeta firme',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.multipleKeys:
      return CameraFeedback(
        state: CameraFeedbackState.clipped,
        shortMessage: 'Muestra una sola pala',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.noDimples:
      return CameraFeedback(
        state: CameraFeedbackState.lowContrast,
        shortMessage: 'No se ven los puntos',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.inconsistentCaptures:
      return CameraFeedback(
        state: CameraFeedbackState.inconsistent,
        shortMessage: 'Prueba otro ángulo · Tomas conservadas',
        details: explanation,
        persistent: true,
      );
    case CaptureIssue.degenerateEmbedding:
      return CameraFeedback(
        state: CameraFeedbackState.inconsistent,
        shortMessage: 'Dientes ilegibles · Tomas conservadas',
        details: explanation,
        persistent: details != null,
      );
    case CaptureIssue.frameNotReady:
      return const CameraFeedback(
        state: CameraFeedbackState.searching,
        shortMessage: 'Coloca la pala',
        details:
            'Sujeta la llave por la cabeza o el llavero y coloca la pala y los dientes dentro de la guía en cualquier ángulo.',
      );
    case CaptureIssue.decodeFailed:
    case CaptureIssue.cameraUnavailable:
    case CaptureIssue.permissionDenied:
    case CaptureIssue.permissionRestricted:
    case CaptureIssue.matNotFound:
    case CaptureIssue.matDegenerate:
    case CaptureIssue.matClipped:
    case CaptureIssue.modelUnavailable:
      return CameraFeedback(
        state: CameraFeedbackState.error,
        shortMessage: 'Cámara no disponible',
        details: explanation,
        persistent: true,
      );
  }
}
