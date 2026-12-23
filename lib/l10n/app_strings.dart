import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Minimal two-language localizer. Spanish source strings are used as keys and
/// returned as-is for Spanish; English lookups fall back to Spanish when a
/// translation has not been added yet.
class AppStrings {
  const AppStrings(this.locale);

  final Locale locale;

  static const Locale spanish = Locale('es');
  static const Locale english = Locale('en');
  static const List<Locale> supportedLocales = <Locale>[spanish, english];

  static AppStrings of(BuildContext context) {
    return Localizations.of<AppStrings>(context, AppStrings) ??
        const AppStrings(spanish);
  }

  bool get isEnglish => locale.languageCode == 'en';

  String t(String es) {
    if (!isEnglish) return es;
    return _en[es] ?? es;
  }

  String tf(String es, Map<String, Object?> args) {
    var value = t(es);
    for (final entry in args.entries) {
      value = value.replaceAll('{${entry.key}}', '${entry.value}');
    }
    return value;
  }

  /// Translates a message produced by a controller or domain service. Handles
  /// the composite enrollment messages whose prefix/suffix wrap a capture
  /// hint, as well as plain message keys.
  String localizeMessage(String message) {
    const rejectedPrefix =
        'Esta nueva toma no coincidió con tus tomas anteriores, así que no se añadió. Las tomas aceptadas se conservaron. ';
    if (message.startsWith(rejectedPrefix)) {
      final rest = message.substring(rejectedPrefix.length);
      return '${t(rejectedPrefix.trim())} ${localizeMessage(rest)}';
    }
    const saveSuffix =
        ' Tus tomas aceptadas se conservaron; repite la última toma o borra las muestras para empezar de nuevo.';
    if (message.endsWith(saveSuffix)) {
      final head = message.substring(0, message.length - saveSuffix.length);
      return '${localizeMessage(head)} ${t(saveSuffix.trim())}';
    }
    return t(message);
  }
}

class AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const AppStringsDelegate();

  @override
  bool isSupported(Locale locale) =>
      locale.languageCode == 'es' || locale.languageCode == 'en';

  @override
  Future<AppStrings> load(Locale locale) =>
      SynchronousFuture<AppStrings>(AppStrings(locale));

  @override
  bool shouldReload(AppStringsDelegate old) => false;
}

const Map<String, String> _en = <String, String>{
  // Navigation and common actions
  'Identificar': 'Identify',
  'Catálogo': 'Catalog',
  'Catálogo de llaves': 'Key catalog',
  'Cancelar': 'Cancel',
  'Guardar': 'Save',
  'Aplicar': 'Apply',
  'Crear': 'Create',
  'Eliminar': 'Delete',
  'Reintentar': 'Retry',
  'Volver al catálogo': 'Back to catalog',
  'Abrir catálogo': 'Open catalog',
  'Limpiar búsqueda': 'Clear search',
  'Añadir': 'Add',
  'Color': 'Color',
  'Eliminar llave': 'Delete key',
  'Editar datos': 'Edit details',
  'Editar llave de referencia': 'Edit reference key',
  // Home / camera
  'Identificar una llave': 'Identify a key',
  'Cerrar cámara': 'Close camera',
  'Linterna encendida': 'Torch on',
  'Linterna apagada': 'Torch off',
  'Flash': 'Flash',
  'Cómo capturar': 'How to capture',
  'Cómo capturar una llave': 'How to capture a key',
  'Entendido': 'Got it',
  'Captura automática activada': 'Auto capture on',
  'Captura automática desactivada': 'Auto capture off',
  'Tomar foto de la llave': 'Take key photo',
  'Deshacer': 'Undo',
  'Continuar': 'Continue',
  'Repetir última toma': 'Retake last shot',
  'Abriendo cámara': 'Opening camera',
  'Vista previa de cámara no disponible': 'Camera preview unavailable',
  'Abriendo cámara…': 'Opening camera…',
  'Cámara en pausa': 'Camera paused',
  'Preparando escáner…': 'Preparing scanner…',
  'Comprobando…': 'Checking…',
  'Capturada ✓': 'Captured ✓',
  'Lista': 'Ready',
  'Cámara no disponible': 'Camera unavailable',
  'Coloca la pala': 'Position blade',
  'Aléjate un poco': 'Move back',
  'Sujeta firme': 'Hold steady',
  'Cambia el fondo': 'Change background',
  'Evita reflejos': 'Reduce glare',
  'Muestra una sola pala': 'Show one blade',
  'Prueba otro ángulo · Tomas conservadas': 'Try another angle · Shots kept',
  'Dientes ilegibles · Tomas conservadas': 'Teeth unreadable · Shots kept',
  // Catalog
  'Buscar por código, fabricante o llavero':
      'Search by code, manufacturer or keyring',
  'Añadir llave o llavero': 'Add key or keyring',
  '¿Qué quieres añadir?': 'What do you want to add?',
  'Llave': 'Key',
  'Llavero': 'Keyring',
  'Toma fotos y guarda una nueva llave en el catálogo':
      'Take photos and save a new key in the catalog',
  'Crea un grupo para organizar tus llaves':
      'Create a group to organize your keys',
  'Sin llavero': 'No keyring',
  'Este llavero aún no tiene llaves.': 'This keyring has no keys yet.',
  'Añadir llave': 'Add key',
  'Renombrar o cambiar color': 'Rename or change colour',
  'Eliminar llavero': 'Delete keyring',
  'Opciones del llavero': 'Keyring options',
  'Opciones de la llave': 'Key options',
  'Llaveros…': 'Keyrings…',
  'Color…': 'Colour…',
  'Renombrar…': 'Rename…',
  'Renombrar llave': 'Rename key',
  'Código o nombre de la llave': 'Key code or name',
  'El código de la llave no puede estar vacío.':
      'The key code cannot be empty.',
  'Llaveros de «{name}»': 'Keyrings for “{name}”',
  'Llaveros actualizados.': 'Keyrings updated.',
  'No se pudieron actualizar los llaveros.': 'Could not update the keyrings.',
  'Color actualizado.': 'Colour updated.',
  'No se pudo cambiar el color.': 'Could not change the colour.',
  'Color de «{name}»': 'Colour for “{name}”',
  'Sin color': 'No colour',
  'Rojo': 'Red',
  'Naranja': 'Orange',
  'Amarillo': 'Yellow',
  'Verde': 'Green',
  'Turquesa': 'Teal',
  'Azul': 'Blue',
  'Índigo': 'Indigo',
  'Violeta': 'Purple',
  'Rosa': 'Pink',
  'Marrón': 'Brown',
  'Gris': 'Grey',
  'Colores': 'Colours',
  'Nuevo llavero': 'New keyring',
  'Editar llavero': 'Edit keyring',
  'Nombre del llavero': 'Keyring name',
  'Color del icono': 'Icon colour',
  'Escribe un nombre para el llavero.': 'Enter a name for the keyring.',
  'Aún no hay llaveros. Crea uno para agrupar esta llave.':
      'There are no keyrings yet. Create one to group this key.',
  'Aún no hay llaves de referencia': 'No reference keys yet',
  'Añade una llave tomando dos o tres fotos sobre una superficie lisa y con contraste. Todo se queda en este dispositivo.':
      'Add a key by taking two or three photos on a plain contrasting surface. Everything stays on this device.',
  'No se encontraron llaves ni llaveros.': 'No keys or keyrings found.',
  '¿Eliminar llavero «{name}»?': 'Delete keyring “{name}”?',
  'Las llaves no se eliminarán: solo dejarán de estar agrupadas en este llavero.':
      'Keys will not be deleted: they will only stop being grouped in this keyring.',
  '¿Eliminar llave «{name}»?': 'Delete key “{name}”?',
  'Se borrarán sus referencias y fotos guardadas. Esta acción no se puede deshacer.':
      'Its saved references and photos will be deleted. This cannot be undone.',
  'Escaneos recientes': 'Recent scans',
  // Undo / snackbars
  'Llave eliminada.': 'Key deleted.',
  'Llavero eliminado; las llaves se conservaron.':
      'Keyring deleted; keys were kept.',
  'Llavero «{name}» creado.': 'Keyring “{name}” created.',
  'Llave «{name}» guardada.': 'Key “{name}” saved.',
  // Settings
  'Configuración': 'Settings',
  'Apariencia': 'Appearance',
  'Tema': 'Theme',
  'Claro': 'Light',
  'Oscuro': 'Dark',
  'Automático': 'Automatic',
  'Idioma': 'Language',
  'Español': 'Spanish',
  'English': 'English',
  'Seguridad': 'Security',
  'Bloqueo al abrir la app': 'Lock when opening the app',
  'Desbloqueo con huella o rostro': 'Fingerprint or face unlock',
  'Cambiar PIN': 'Change PIN',
  'Copia de seguridad': 'Backup',
  'Exportar copia de seguridad': 'Export backup',
  'Importar copia de seguridad': 'Import backup',
  'Datos': 'Data',
  'Borrar todos los datos': 'Delete all data',
  'Acerca de': 'About',
  // Lock
  'Introduce tu PIN': 'Enter your PIN',
  'PIN incorrecto. Inténtalo de nuevo.': 'Wrong PIN. Try again.',
  'Usar huella o rostro': 'Use fingerprint or face',
  '¿Olvidaste tu PIN?': 'Forgot your PIN?',
  // Backup / data
  'Exportar': 'Export',
  'Importar': 'Import',
  'El archivo de copia de seguridad no es válido.':
      'The backup file is not valid.',
  'Copia de seguridad exportada.': 'Backup exported.',
  'Copia de seguridad importada.': 'Backup imported.',
  '¿Importar copia de seguridad?': 'Import backup?',
  'Se reemplazará todo el catálogo actual (llaves, llaveros, referencias, fotos e historial) por el contenido del archivo.':
      'The entire current catalog (keys, keyrings, references, photos and history) will be replaced by the file contents.',
  'Importar y reemplazar': 'Import and replace',
  '¿Borrar todos los datos?': 'Delete all data?',
  'Esta acción elimina todas las llaves, llaveros, referencias, fotos e historial. No se puede deshacer. Escribe BORRAR para confirmar.':
      'This deletes all keys, keyrings, references, photos and history. It cannot be undone. Type BORRAR to confirm.',
  'Borrar todo': 'Delete everything',
  'Todos los datos fueron eliminados.': 'All data was deleted.',
  // Identify / results
  'Escanear otra': 'Scan another',
  'Mejor coincidencia': 'Best match',
  'Coincidencias posibles': 'Possible matches',
  'Sugerencias ordenadas': 'Ranked suggestions',
  'Sin coincidencia fiable': 'No confident match',
  'Similitud': 'Similarity',
  'Comparar dientes': 'Compare teeth',
  'Ocultar dientes': 'Hide teeth',
  'Ampliar': 'Enlarge',
  'Cerrar': 'Close',
  'Perfil de dientes': 'Teeth profile',
  'Foto': 'Photo',
  'Detección': 'Detection',
  'Biblioteca de referencias': 'Reference library',
  'Sin foto': 'No photo',
  // History
  'Sin escaneos recientes': 'No recent scans',
  'Borrar historial': 'Clear history',
  '¿Borrar el historial de escaneos?': 'Clear scan history?',
  'Revisión del escaneo': 'Scan review',
  'Borrar este escaneo': 'Delete this scan',
  'Llaveros': 'Keyrings',
  'Resultado': 'Result',
  'Captura': 'Capture',
  'Capturado': 'Captured',
  // Enrollment
  'Guardar llave': 'Save key',
  'Añadir referencia': 'Add reference',
  'Volver a enrolar llave': 'Re-enroll key',
  'Código de la llave (obligatorio)': 'Key code (required)',
  'Fabricante (opcional)': 'Manufacturer (optional)',
  'Notas (opcional)': 'Notes (optional)',
  'Color del icono (opcional)': 'Icon colour (optional)',
  'Elegir color': 'Choose colour',
  'Color personalizado': 'Custom colour',
  'Sin color personalizado': 'No custom colour',
  'Llaveros (opcional)': 'Keyrings (optional)',
  'Añadir otra toma': 'Add another shot',
  'Borrar tomas y empezar de nuevo': 'Clear shots and start over',
  'Descartar tomas nuevas': 'Discard new shots',
  'Guardar referencia añadida': 'Save added reference',
  'Guardar cambios de la llave': 'Save key changes',
  'Volver a la cámara': 'Back to camera',
  'Capturar llave de referencia': 'Capture reference key',
  // Result descriptions
  'Añade algunas llaves de referencia al catálogo local antes de identificar una llave.':
      'Add a few reference keys to the local catalog before identifying a key.',
  'Hay {count} llaves de referencia, pero ninguna se puede buscar con el modelo actual. Vuelve a enrolarlas desde el catálogo.':
      '{count} reference keys exist, but none can be searched with the current model. Re-enroll them from the catalog.',
  'Es una sugerencia visual del catálogo, no prueba de identidad exacta ni de compatibilidad con la cerradura. Verifica el código de la llave.':
      'This is a visual catalog suggestion, not proof of exact identity or lock compatibility. Verify the key code.',
  'No se encontró ninguna llave de referencia parecida. Repite la foto con luz uniforme y la llave completa dentro de la guía.':
      'No similar reference key was found. Retake the photo with even light and the whole key inside the guide.',
  'Varias llaves de referencia se parecen mucho desde este ángulo. Prueba otro ángulo o gira la llave y verifica el código antes de decidir.':
      'Several reference keys look very similar from this angle. Try another angle or flip the key and verify the code before deciding.',
  'Sin coincidencia fiable. Estos perfiles son los candidatos visuales más cercanos, no coincidencias confirmadas.':
      'No confident match. These profiles are the closest visual candidates, not confirmed matches.',
  'Las llaves de referencia deben volver a enrolarse':
      'Reference keys need to be re-enrolled',
  'Añadir llave de referencia': 'Add reference key',
  // Profile detail
  'Detalle de la llave': 'Key details',
  'Creada': 'Created',
  'Actualizada': 'Updated',
  'Fabricante': 'Manufacturer',
  'Notas': 'Notes',
  'Sin especificar': 'Not specified',
  'Sin notas': 'No notes',
  'Añadir a llavero': 'Add to keyring',
  'Editar llaveros': 'Edit keyrings',
  'Se puede identificar con el modelo actual':
      'Searchable with the current model',
  'Necesita volver a enrolarse para el modelo actual':
      'Needs re-enrollment for the current model',
  'Añadir otra referencia ({count} / 5)': 'Add another reference ({count} / 5)',
  'Reemplazar fotos y referencia': 'Replace photos and reference',
  'Volver a enrolar esta llave': 'Re-enroll this key',
  '¿Eliminar llave de referencia?': 'Delete reference key?',
  '¿Eliminar «{name}» y sus referencias de este dispositivo? Esta acción no se puede deshacer.':
      'Delete “{name}” and its references from this device? This cannot be undone.',
  'Cambios guardados.': 'Changes saved.',
  // Capture help and labels
  '• Sujeta la llave por la cabeza o el llavero, o colócala sobre una superficie que contraste con ella.\n• Pon la pala y los dientes dentro de la guía en cualquier ángulo. No tapes los dientes con los dedos.\n• Coloca la pala de la llave bajo la cruz del centro de la guía: ese punto toma su color para recortar la llave.\n• Sujeta el teléfono aproximadamente encima de la pala. No hace falta un tapete impreso.\n• Toma dos o tres fotos cambiando el ángulo o girando la llave entre tomas. Las llaves giradas o al revés se reconocen automáticamente.\n• Toca la vista previa para enfocar, pellizca para acercar o usa los botones 1× y 2×.':
      '• Hold the key by the head or keyring, or place it on a contrasting surface.\n• Place the blade and teeth inside the guide at any angle. Keep fingers off the teeth.\n• Place the key blade under the centre crosshair of the guide: that point samples its colour to crop the key.\n• Hold the phone roughly above the blade. No printed mat is needed.\n• Take two or three photos changing the angle or turning the key between shots. Rotated or upside-down keys are recognised automatically.\n• Tap the preview to focus, pinch to zoom or use the 1× and 2× buttons.',
  'Coloca la pala y pulsa el obturador':
      'Position the blade and press the shutter',
  'Bloqueo activado. Se pedirá el PIN al abrir la app.':
      'Lock enabled. The PIN will be requested when opening the app.',
  'Bloqueo desactivado.': 'Lock disabled.',
  'Confirma tu huella o rostro': 'Confirm your fingerprint or face',
  'No se pudo verificar la biometría.': 'Biometric verification failed.',
  'Desbloqueo biométrico activado.': 'Biometric unlock enabled.',
  'Desbloqueo biométrico desactivado.': 'Biometric unlock disabled.',
  'PIN actualizado.': 'PIN updated.',
  'Pide un PIN de 6 dígitos o biometría cada vez que abres la aplicación.':
      'Ask for a 6-digit PIN or biometrics every time you open the app.',
  'Usa la biometría del dispositivo como método rápido.':
      'Use device biometrics as a quick method.',
  'No disponible: configura una huella o rostro en el sistema.':
      'Unavailable: set up a fingerprint or face in the system settings.',
  'Guarda llaves, llaveros, fotos e historial en un archivo .klbak.':
      'Save keys, keyrings, photos and history to a .klbak file.',
  'Reemplaza el catálogo actual por el archivo elegido.':
      'Replace the current catalog with the chosen file.',
  'Elimina catálogo, llaveros, fotos e historial. Conserva tema, idioma y bloqueo.':
      'Deletes catalog, keyrings, photos and history. Keeps theme, language and lock.',
  'Versión {version} · Funciona sin conexión y guarda todo en este dispositivo.':
      'Version {version} · Works offline and stores everything on this device.',
  'Escribe BORRAR para confirmar.': 'Type BORRAR to confirm.',
  'Escribe BORRAR': 'Type BORRAR',
  'No se pudo exportar la copia de seguridad.': 'Could not export the backup.',
  'No se pudo importar la copia de seguridad.': 'Could not import the backup.',
  'No se pudieron borrar los datos.': 'Could not delete the data.',
  'El PIN debe tener exactamente 6 dígitos.':
      'The PIN must be exactly 6 digits.',
  'Los dos PIN no coinciden.': 'The two PINs do not match.',
  'Crear PIN de 6 dígitos': 'Create 6-digit PIN',
  'Nuevo PIN': 'New PIN',
  'Repite el PIN': 'Repeat PIN',
  'Introduce tu PIN actual': 'Enter your current PIN',
  'PIN actual': 'Current PIN',
  'Huella o rostro': 'Fingerprint or face',
  'Comprobar': 'Verify',
  'Por seguridad no se puede recuperar el PIN. Puedes restablecer la app borrando todos los datos del catálogo, las fotos y el historial. Esta acción no se puede deshacer.':
      'For security the PIN cannot be recovered. You can reset the app by deleting all catalog data, photos and history. This cannot be undone.',
  'Borrar datos y restablecer': 'Delete data and reset',
  'No se pudo verificar la huella o el rostro. Usa tu PIN.':
      'Could not verify fingerprint or face. Use your PIN.',
  'Demasiados intentos. Espera un momento antes de reintentar.':
      'Too many attempts. Wait a moment before trying again.',
  'Has bloqueado el acceso': 'Access locked',
  'Desbloquea Key Library': 'Unlock Key Library',
  'Puntos': 'Dimples',
  'Puntos · Beta': 'Dimples · Beta',
  'Dientes': 'Teeth',
  'Diagnóstico activo en desarrollo': 'Diagnostics active in development',
  'Diagnóstico activado': 'Diagnostics enabled',
  'Diagnóstico desactivado': 'Diagnostics disabled',
  'Tipo': 'Type',
  'Identificar llave de puntos': 'Identify dimple key',
  'Capturar llave de puntos': 'Capture dimple key',
  'No se ven los puntos': 'Dimples not visible',
  'No se detectaron puntos en la cara de la llave. Acerca la cámara, enfoca bien la pala y usa luz difusa sin reflejos.':
      'No dimples were detected on the key face. Move closer, focus on the blade and use diffuse light without glare.',
  'Beta': 'Beta',
  'Funciones beta': 'Beta features',
  'Muestra las opciones experimentales, como las llaves de puntos (Beta).':
      'Shows experimental features, such as dimple keys (Beta).',
  'Encuadre listo': 'Framing ready',
  // Capture feedback, hints and enrollment messages
  'Tomas de referencia {count} de {maxSamples}':
      'Reference shots {count} of {maxSamples}',
  'La pala y los dientes están dentro de la guía. Pulsa el obturador o activa la captura automática para que dispare cuando estés quieto.':
      'The blade and teeth are inside the guide. Press the shutter or enable auto capture to shoot when you are steady.',
  'No se pudo procesar esta toma. Repite la foto.':
      'Could not process this shot. Retake the photo.',
  'Capturada ✓ · Conservada': 'Captured ✓ · Kept',
  'Capturada ✓ · Ángulo similar': 'Captured ✓ · Similar angle',
  'Capturada ✓ · Una toma difiere': 'Captured ✓ · One shot differs',
  'Espera a que termine el guardado actual.':
      'Wait for the current save to finish.',
  'Espera al guardado': 'Wait for saving',
  'Ya tienes {count} tomas. Pulsa ✓ para revisar y guardar, o deshaz la última toma.':
      'You already have {count} shots. Tap ✓ to review and save, or undo the last shot.',
  'Cinco tomas listas · Pulsa ✓ para guardar':
      'Five shots ready · Tap ✓ to save',
  'No se pudo añadir esta toma porque el descriptor tuvo un tamaño inesperado. Repite la foto.':
      'Could not add this shot because the descriptor had an unexpected size. Retake the photo.',
  'No se pudo añadir esta toma porque el descriptor tuvo un tamaño inesperado. Las tomas aceptadas se conservaron; repite la foto.':
      'Could not add this shot because the descriptor had an unexpected size. Accepted shots were kept; retake the photo.',
  'Esta nueva toma no coincidió con tus tomas anteriores, así que no se añadió. Las tomas aceptadas se conservaron.':
      'This new shot did not match your previous shots, so it was not added. Accepted shots were kept.',
  'Tus tomas aceptadas se conservaron; repite la última toma o borra las muestras para empezar de nuevo.':
      'Accepted shots were kept; retake the last shot or clear the samples to start over.',
  'Escribe un código de llave.': 'Enter a key code.',
  'Captura al menos dos fotos de la misma llave.':
      'Take at least two photos of the same key.',
  'No se pudo guardar esta llave de referencia. Inténtalo de nuevo.':
      'Could not save this reference key. Try again.',
  'Captura de dos a cinco fotos de la misma llave. Dos o tres suelen bastar.':
      'Take two to five photos of the same key. Two or three are usually enough.',
  'Las capturas no coinciden con el modelo activo. Repite las fotos de referencia.':
      'The shots do not match the active model. Retake the reference photos.',
  'No se pudo comparar esta llave con el catálogo local.':
      'Could not compare this key with the local catalog.',
  'No se pudo comparar esta llave con el catálogo local. Inténtalo de nuevo.':
      'Could not compare this key with the local catalog. Try again.',
  'La pantalla de captura se cerró antes de comparar la llave.':
      'The capture screen closed before comparing the key.',
  'La pantalla de captura se cerró antes de añadir esta toma.':
      'The capture screen closed before adding this shot.',
  'No se pudo cargar el catálogo de llaves.': 'Could not load the key catalog.',
  'Se denegó el permiso de cámara. Permite el acceso a la cámara en los ajustes del sistema para capturar llaves.':
      'Camera permission was denied. Allow camera access in system settings to capture keys.',
  'El acceso a la cámara está restringido en este dispositivo. El catálogo sigue disponible.':
      'Camera access is restricted on this device. The catalog is still available.',
  'No hay una cámara trasera utilizable. El catálogo sigue disponible.':
      'No usable rear camera was found. The catalog is still available.',
  'No se pudo decodificar la imagen capturada. Repite la foto.':
      'Could not decode the captured image. Retake the photo.',
  'La imagen está borrosa. Sujeta el teléfono firme, toca para enfocar y repite la foto.':
      'The image is blurry. Hold the phone steady, tap to focus and retake the photo.',
  'La imagen está demasiado oscura. Busca una luz más clara y uniforme sin hacer sombra sobre la llave.':
      'The image is too dark. Find brighter, even light without casting a shadow over the key.',
  'La imagen está sobreexpuesta. Aléjate de la luz directa o baja el brillo.':
      'The image is overexposed. Move away from direct light or lower the brightness.',
  'Un reflejo tapa parte de la llave o de la superficie. Inclina un poco el teléfono o tapa la fuente de luz.':
      'Glare covers part of the key or the surface. Tilt the phone slightly or shade the light source.',
  'No se encontró ninguna pala dentro de la guía. Sujeta o coloca la llave para que la pala contraste con el fondo, no tapes los dientes con los dedos e inténtalo de nuevo.':
      'No blade was found inside the guide. Hold or place the key so the blade contrasts with the background, keep fingers off the teeth and try again.',
  'La pala toca el borde del área de captura. Aléjate un poco para que toda la pala y los dientes queden dentro de la guía.':
      'The blade touches the edge of the capture area. Move back a little so the whole blade and teeth stay inside the guide.',
  'Se detectó más de un objeto grande. Deja solo la pala de la llave objetivo dentro de la guía y mantén el llavero u otras llaves fuera.':
      'More than one large object was detected. Leave only the target key blade inside the guide and keep the keyring or other keys out.',
  'El contorno de la pala no se distingue bien del fondo. Usa un fondo que contraste, evita sombras y reflejos y no tapes los dientes con los dedos.':
      'The blade outline does not stand out well from the background. Use a contrasting background, avoid shadows and glare and keep fingers off the teeth.',
  'La cámara se está moviendo. Sujeta el teléfono firme un momento.':
      'The camera is moving. Hold the phone steady for a moment.',
  'Sujeta la llave por la cabeza o el llavero y coloca la pala y los dientes dentro de la guía en cualquier ángulo.':
      'Hold the key by the head or keyring and place the blade and teeth inside the guide at any angle.',
  'Las capturas se parecen poco entre sí para ser la misma llave. Repite la última toma desde un ángulo algo distinto o girando la llave; las tomas aceptadas se conservan.':
      'The shots look too different from each other to be the same key. Retake the last shot from a slightly different angle or turning the key; accepted shots are kept.',
  'No se pudo construir una huella fiable con esas tomas. Repite las fotos de referencia.':
      'A reliable fingerprint could not be built from those shots. Retake the reference photos.',
  'El modelo incluido no está disponible o no es válido. El catálogo sigue disponible.':
      'The bundled model is unavailable or invalid. The catalog is still available.',
  // Enrollment UI
  'Añadir referencia a {name}': 'Add reference to {name}',
  'Volver a enrolar {name}': 'Re-enroll {name}',
  '¿Conservar esta toma?': 'Keep this shot?',
  'Esta toma no coincide': 'This shot does not match',
  'Esta toma se parece menos que de costumbre a las demás de la misma llave. ¿Guardarla igualmente como referencia? Puedes deshacerla antes de guardar.':
      'This shot looks less similar than usual to the other shots of the same key. Keep it as a reference anyway? You can undo it before saving.',
  'Esta toma difiere demasiado de las referencias de esta llave, así que no se guardará. Repítela con buena luz y la llave centrada.':
      'This shot differs too much from this key’s references, so it will not be saved. Retake it with good light and the key centred.',
  'Repetir': 'Retake',
  'Conservar toma': 'Keep shot',
  '¿Descartar las tomas nuevas?': 'Discard new shots?',
  '¿Borrar las tomas de referencia?': 'Delete reference shots?',
  'Solo se descartan las tomas capturadas en esta sesión. Las referencias ya guardadas de esta llave se conservan.':
      'Only shots captured in this session are discarded. References already saved for this key are kept.',
  'Se eliminan las tomas capturadas en esta sesión para empezar de nuevo. Las llaves guardadas del catálogo no cambian.':
      'Shots captured in this session are deleted to start over. Saved catalog keys are unchanged.',
  'Borrar tomas': 'Delete shots',
  'No se pudo crear el llavero.': 'Could not create the keyring.',
  '1 captura lista': '1 shot ready',
  '{count} capturas listas': '{count} shots ready',
  'Puedes guardar con {count} o más. También sirven tomas giradas o con la llave al revés.':
      'You can save with {count} or more. Rotated shots or shots with the key upside down also work.',
  'Color de la llave': 'Key colour',
  'Aún no hay llaveros. Puedes crear uno para agrupar esta llave.':
      'There are no keyrings yet. You can create one to group this key.',
  'Máximo de {count} tomas alcanzado': 'Maximum of {count} shots reached',
  // Catalog / profile / keyrings
  'Llave «{name}» guardada en {keyrings}.': 'Key “{name}” saved in {keyrings}.',
  'Llavero actualizado.': 'Keyring updated.',
  'No se pudo actualizar el llavero.': 'Could not update the keyring.',
  'Llavero «{name}» eliminado.': 'Keyring “{name}” deleted.',
  'No se pudo eliminar el llavero.': 'Could not delete the keyring.',
  'Llave renombrada.': 'Key renamed.',
  'No se pudo renombrar la llave.': 'Could not rename the key.',
  'Llave «{name}» eliminada.': 'Key “{name}” deleted.',
  'No se pudo eliminar la llave.': 'Could not delete the key.',
  '{count} llave(s) necesitan volver a enrolarse para el modelo actual.':
      '{count} key(s) need to be re-enrolled for the current model.',
  '1 llave': '1 key',
  '{count} llaves': '{count} keys',
  'Esta llave de referencia ya no existe.':
      'This reference key no longer exists.',
  'No se pudo cargar esta llave de referencia.':
      'Could not load this reference key.',
  'No se pudo actualizar la llave de referencia.':
      'Could not update the reference key.',
  'Llave actualizada.': 'Key updated.',
  'Referencia añadida.': 'Reference added.',
  'No se pudo eliminar la llave de referencia.':
      'Could not delete the reference key.',
  '1 referencia aceptada guardada en este dispositivo. Las fotos de referencia de baja resolución se guardan de forma privada con esta llave.':
      '1 reference accepted and saved on this device. Low-resolution reference photos are stored privately with this key.',
  '{count} referencias aceptadas guardadas en este dispositivo. Las fotos de referencia de baja resolución se guardan de forma privada con esta llave.':
      '{count} references accepted and saved on this device. Low-resolution reference photos are stored privately with this key.',
  'La referencia se construye con dos a cinco fotos y se guardan fotos pequeñas de forma privada con esta llave.':
      'The reference is built from two to five photos and small photos are stored privately with this key.',
  // Reference library
  'Todavía no hay fotos guardadas para estas referencias antiguas. Vuelve a enrolar o añade una referencia para guardar fotos.':
      'There are no saved photos for these old references yet. Re-enroll or add a reference to save photos.',
  '{withPhotos} de {referenceCount} fotos de referencia guardadas de forma privada en este dispositivo para esta llave. Toca una para revisar la foto y su perfil de dientes.':
      '{withPhotos} of {referenceCount} reference photos saved privately on this device for this key. Tap one to review the photo and its teeth profile.',
  'Referencia {count}': 'Reference {count}',
  'Ref {count}': 'Ref {count}',
  'Geometría derivada del descriptor de referencia guardado. Línea tenue = puntos originales · Línea sólida = vista suavizada. La comparación usa el perfil original.':
      'Geometry derived from the saved reference descriptor. Faint line = original points · Solid line = smoothed view. Matching uses the original profile.',
  'Overlay de detección para esta toma de referencia exacta.':
      'Detection overlay for this exact reference shot.',
  'Foto en color de baja resolución guardada de forma privada para esta referencia.':
      'Low-resolution colour photo stored privately for this reference.',
  'No se puede dibujar este descriptor de referencia.':
      'This reference descriptor cannot be drawn.',
  // Scan history
  'No se pudieron cargar los escaneos recientes.':
      'Could not load recent scans.',
  'Se eliminarán todas las fotos de revisión y los overlays de detección guardados. Las llaves del catálogo y sus descriptores no cambian.':
      'All saved review photos and detection overlays will be deleted. Catalog keys and their descriptors are unchanged.',
  'No se pudo borrar el historial.': 'Could not clear the history.',
  'Borrar todo el historial': 'Clear all history',
  'Las fotos de revisión se guardan de forma privada en este dispositivo y se borran automáticamente a los 7 días.':
      'Review photos are stored privately on this device and are automatically deleted after 7 days.',
  'Aquí aparecen las fotos de revisión de baja resolución cuando identificas una llave o guardas tomas de referencia. Caducan a los 7 días.':
      'Low-resolution review photos appear here when you identify a key or save reference shots. They expire after 7 days.',
  'Escaneo sin coincidencia': 'Scan without a match',
  'Hay que volver a enrolar': 'Re-enrollment required',
  'Sin coincidencia': 'No match',
  'Referencia': 'Reference',
  'Identificación': 'Identification',
  'No se pudo borrar este escaneo.': 'Could not delete this scan.',
  'Borrar escaneo': 'Delete scan',
  'Leyenda de detección: recuadro verde = llave seleccionada, recuadros rojos = componentes descartados, cian = ventana de la pala, amarillo = eje de la pala y borde superior, marca roja = punta, puntos cian = borde inferior.':
      'Detection legend: green box = selected key, red boxes = discarded components, cyan = blade window, yellow = blade axis and top edge, red mark = tip, cyan dots = bottom edge.',
  'Referencia de enrolamiento': 'Enrollment reference',
  'Escaneo de identificación': 'Identification scan',
  'Las fotos de revisión se quedan en este dispositivo y caducan a los 7 días.':
      'Review photos stay on this device and expire after 7 days.',
  // Teeth comparison
  'Comparación del contorno de los dientes. Llave escaneada en azul sólido, referencia guardada en naranja discontinuo, mayores diferencias sombreadas en rojo.':
      'Teeth outline comparison. Scanned key in solid blue, saved reference in dashed orange, largest differences shaded red.',
  'Llave escaneada': 'Scanned key',
  'Referencia guardada': 'Saved reference',
  'Mayores diferencias': 'Largest differences',
  'No hay un perfil de referencia guardado para dibujar esta llave.':
      'There is no saved reference profile to draw this key.',
  'La orientación del escaneo coincide con la referencia guardada':
      'Scan orientation matches the saved reference',
  'Escaneo ajustado a la referencia guardada: {labels}':
      'Scan aligned to saved reference: {labels}',
  'Comparación coseno simple (descriptor antiguo)':
      'Plain cosine comparison (old descriptor)',
  'volteada': 'flipped side',
  'invertida': 'reversed',
  'desplazamiento {value}': 'shift {value}',
  'escala {value}%': 'scale {value}%',
  'Ref {count} · {percent}%': 'Ref {count} · {percent}%',
  'Referencia más cercana: Ref {count} · {percent}%':
      'Closest reference: Ref {count} · {percent}%',
  'Ver escaneo en su orientación original':
      'View scan in its original orientation',
  'Alinear escaneo con la referencia guardada':
      'Align scan with saved reference',
  'Contorno completo sin suavizar · Proporciones reales · Solo geometría, no es una foto':
      'Full unsmoothed contour · True proportions · Geometry only, not a photo',
  'Ver llave': 'View key',
  'Ver similares ({count})': 'Show similar keys ({count})',
  'Ocultar similares': 'Hide similar keys',
  'Mover llave de «{from}» a «{to}»': 'Move key from “{from}” to “{to}”',
  '¿Quieres copiar la llave a «{to}» o moverla? Al moverla dejará de estar en «{from}».':
      'Do you want to copy the key to “{to}” or move it? Moving removes it from “{from}”.',
  'Copiar': 'Copy',
  'Mover': 'Move',
  'Llave copiada a «{name}».': 'Key copied to “{name}”.',
  'Llave movida a «{name}».': 'Key moved to “{name}”.',
  'Llave añadida a «{name}».': 'Key added to “{name}”.',
  'Llave quitada de «{name}».': 'Key removed from “{name}”.',
  'No se pudo mover la llave.': 'Could not move the key.',
  'No se pudo reordenar los llaveros.': 'Could not reorder keyrings.',
  'Guardar imagen': 'Save image',
  'Guardar imagen de la gráfica': 'Save chart image',
  'No se pudo guardar la imagen.': 'Could not save the image.',
  'Pellizca para acercar y arrastra para mover.':
      'Pinch to zoom and drag to pan.',
  'Confirma tu identidad': 'Confirm your identity',
};
