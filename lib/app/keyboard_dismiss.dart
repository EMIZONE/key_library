import 'package:material_ui/material_ui.dart';

/// Oculta el teclado en pantalla cuando el usuario toca fuera del campo de
/// texto activo (un botón, la lista, el fondo, otro campo, etc.).
///
/// En iOS y Android Flutter no lo hace por defecto, así que se conecta en el
/// `onTapOutside` de todos los [TextField] de la app.
void dismissKeyboardOnTapOutside(PointerDownEvent event) {
  FocusManager.instance.primaryFocus?.unfocus();
}
