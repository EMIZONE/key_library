enum CaptureIssue {
  permissionDenied,
  permissionRestricted,
  cameraUnavailable,
  decodeFailed,
  blurred,
  tooDark,
  overexposed,
  glare,
  matNotFound,
  matDegenerate,
  matClipped,
  keyNotFound,
  keyClipped,
  multipleKeys,
  ambiguousMask,
  unsteady,
  frameNotReady,
  inconsistentCaptures,
  degenerateEmbedding,
  modelUnavailable,
  noDimples,
}

class CaptureQuality {
  const CaptureQuality(this.issues);

  const CaptureQuality.acceptable() : issues = const <CaptureIssue>[];

  final List<CaptureIssue> issues;

  bool get isAcceptable => issues.isEmpty;

  CaptureIssue? get primaryIssue => issues.isEmpty ? null : issues.first;

  String get primaryHint {
    final issue = primaryIssue;
    return issue == null ? '' : hintFor(issue);
  }

  static String hintFor(CaptureIssue issue) {
    switch (issue) {
      case CaptureIssue.permissionDenied:
        return 'Se denegó el permiso de cámara. Permite el acceso a la cámara en los ajustes del sistema para capturar llaves.';
      case CaptureIssue.permissionRestricted:
        return 'El acceso a la cámara está restringido en este dispositivo. El catálogo sigue disponible.';
      case CaptureIssue.cameraUnavailable:
        return 'No hay una cámara trasera utilizable. El catálogo sigue disponible.';
      case CaptureIssue.decodeFailed:
        return 'No se pudo decodificar la imagen capturada. Repite la foto.';
      case CaptureIssue.blurred:
        return 'La imagen está borrosa. Sujeta el teléfono firme, toca para enfocar y repite la foto.';
      case CaptureIssue.tooDark:
        return 'La imagen está demasiado oscura. Busca una luz más clara y uniforme sin hacer sombra sobre la llave.';
      case CaptureIssue.overexposed:
        return 'La imagen está sobreexpuesta. Aléjate de la luz directa o baja el brillo.';
      case CaptureIssue.glare:
        return 'Un reflejo tapa parte de la llave o de la superficie. Inclina un poco el teléfono o tapa la fuente de luz.';
      case CaptureIssue.matNotFound:
        return 'No se encontraron las cuatro marcas negras de las esquinas del tapete impreso. Imprime el tapete A4 al 100 %, coloca la llave encima y encuadra el tapete completo.';
      case CaptureIssue.matDegenerate:
        return 'Las esquinas del tapete impreso se ven deformadas. Alisa el tapete y fotografíalo más desde arriba.';
      case CaptureIssue.matClipped:
        return 'El tapete está recortado o demasiado inclinado. Aléjate para que se vean las cuatro marcas negras de las esquinas del tapete A4.';
      case CaptureIssue.keyNotFound:
        return 'No se encontró ninguna pala dentro de la guía. Sujeta o coloca la llave para que la pala contraste con el fondo, no tapes los dientes con los dedos e inténtalo de nuevo.';
      case CaptureIssue.keyClipped:
        return 'La pala toca el borde del área de captura. Aléjate un poco para que toda la pala y los dientes queden dentro de la guía.';
      case CaptureIssue.multipleKeys:
        return 'Se detectó más de un objeto grande. Deja solo la pala de la llave objetivo dentro de la guía y mantén el llavero u otras llaves fuera.';
      case CaptureIssue.ambiguousMask:
        return 'El contorno de la pala no se distingue bien del fondo. Usa un fondo que contraste, evita sombras y reflejos y no tapes los dientes con los dedos.';
      case CaptureIssue.unsteady:
        return 'La cámara se está moviendo. Sujeta el teléfono firme un momento.';
      case CaptureIssue.frameNotReady:
        return 'Sujeta la llave por la cabeza o el llavero y coloca la pala y los dientes dentro de la guía en cualquier ángulo.';
      case CaptureIssue.inconsistentCaptures:
        return 'Las capturas se parecen poco entre sí para ser la misma llave. Repite la última toma desde un ángulo algo distinto o girando la llave; las tomas aceptadas se conservan.';
      case CaptureIssue.degenerateEmbedding:
        return 'No se pudo construir una huella fiable con esas tomas. Repite las fotos de referencia.';
      case CaptureIssue.modelUnavailable:
        return 'El modelo incluido no está disponible o no es válido. El catálogo sigue disponible.';
      case CaptureIssue.noDimples:
        return 'No se detectaron puntos en la cara de la llave. Acerca la cámara, enfoca bien la pala y usa luz difusa sin reflejos.';
    }
  }

  CaptureQuality withIssue(CaptureIssue issue) {
    if (issues.contains(issue)) return this;
    return CaptureQuality(<CaptureIssue>[...issues, issue]);
  }

  @override
  bool operator ==(Object other) {
    if (other is! CaptureQuality) return false;
    if (other.issues.length != issues.length) return false;
    for (var i = 0; i < issues.length; i++) {
      if (other.issues[i] != issues[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(issues);

  @override
  String toString() => 'CaptureQuality(${issues.map((i) => i.name).join(',')})';
}
