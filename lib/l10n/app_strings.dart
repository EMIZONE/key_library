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
  '• Sujeta la llave por la cabeza o el llavero, o colócala sobre una superficie que contraste con ella.\n• Pon la pala y los dientes dentro de la guía redondeada en cualquier ángulo. No tapes los dientes con los dedos.\n• Sujeta el teléfono aproximadamente encima de la pala. No hace falta un tapete impreso.\n• Toma dos o tres fotos cambiando el ángulo o girando la llave entre tomas. Las llaves giradas o al revés se reconocen automáticamente.\n• Toca la vista previa para enfocar, pellizca para acercar o usa los botones 1× y 2×.':
      '• Hold the key by the head or keyring, or place it on a contrasting surface.\n• Place the blade and teeth inside the rounded guide at any angle. Keep fingers off the teeth.\n• Hold the phone roughly above the blade. No printed mat is needed.\n• Take two or three photos changing the angle or turning the key between shots. Rotated or upside-down keys are recognised automatically.\n• Tap the preview to focus, pinch to zoom or use the 1× and 2× buttons.',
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
};
