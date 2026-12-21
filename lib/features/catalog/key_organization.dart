import 'package:material_ui/material_ui.dart';

import '../../app/keyboard_dismiss.dart';
import '../../domain/models/keyring.dart';
import '../../l10n/app_strings.dart';

class KeyColorChoice {
  const KeyColorChoice(this.name, this.color);
  final String name;
  final Color color;
}

const List<KeyColorChoice> keyColorPalette = <KeyColorChoice>[
  KeyColorChoice('Rojo', Color(0xFFE53935)),
  KeyColorChoice('Naranja', Color(0xFFFB8C00)),
  KeyColorChoice('Amarillo', Color(0xFFFDD835)),
  KeyColorChoice('Verde', Color(0xFF43A047)),
  KeyColorChoice('Turquesa', Color(0xFF00ACC1)),
  KeyColorChoice('Azul', Color(0xFF1E88E5)),
  KeyColorChoice('Índigo', Color(0xFF3949AB)),
  KeyColorChoice('Violeta', Color(0xFF8E24AA)),
  KeyColorChoice('Rosa', Color(0xFFD81B60)),
  KeyColorChoice('Marrón', Color(0xFF6D4C41)),
  KeyColorChoice('Gris', Color(0xFF546E7A)),
];

int colorToValue(Color color) => color.toARGB32();

Color? colorFromValue(int? value) => value == null ? null : Color(value);

class KeyIconAvatar extends StatelessWidget {
  const KeyIconAvatar({
    super.key,
    this.colorValue,
    this.icon = Icons.key_outlined,
    this.radius = 20,
  });

  final int? colorValue;
  final IconData icon;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final chosen = colorFromValue(colorValue);
    final background = chosen == null
        ? scheme.primaryContainer
        : chosen.withAlpha(48);
    final foreground = chosen ?? scheme.onPrimaryContainer;
    return CircleAvatar(
      radius: radius,
      backgroundColor: background,
      child: Icon(icon, color: foreground, size: radius * 1.05),
    );
  }
}

class KeyColorSelection {
  const KeyColorSelection(this.colorValue);
  final int? colorValue;
}

/// Shows a palette with a "Sin color" option. Returns null when cancelled.
Future<KeyColorSelection?> showKeyColorPicker(
  BuildContext context, {
  required String title,
  int? selectedValue,
}) {
  final palette = <KeyColorChoice>[...keyColorPalette];
  return showDialog<KeyColorSelection>(
    context: context,
    builder: (BuildContext dialogContext) {
      final s = AppStrings.of(dialogContext);
      int? selected = selectedValue;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          final scheme = Theme.of(context).colorScheme;
          return AlertDialog(
            title: Text(title),
            content: SingleChildScrollView(
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  _ColorDot(
                    key: const ValueKey<String>('color-choice-none'),
                    label: s.t('Sin color'),
                    color: scheme.surfaceContainerHighest,
                    selected: selected == null,
                    onTap: () => setState(() => selected = null),
                  ),
                  for (final choice in palette)
                    _ColorDot(
                      key: ValueKey<String>(
                        'color-choice-${choice.name.toLowerCase()}',
                      ),
                      label: s.t(choice.name),
                      color: choice.color,
                      selected: selected == colorToValue(choice.color),
                      onTap: () =>
                          setState(() => selected = colorToValue(choice.color)),
                    ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.t('Cancelar')),
              ),
              FilledButton(
                key: const ValueKey<String>('color-picker-save'),
                onPressed: () => Navigator.of(
                  dialogContext,
                ).pop(KeyColorSelection(selected)),
                child: Text(s.t('Aplicar')),
              ),
            ],
          );
        },
      );
    },
  );
}

class _ColorDot extends StatelessWidget {
  const _ColorDot({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.onSurface : scheme.outlineVariant,
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? Icon(
                    Icons.check,
                    color:
                        ThemeData.estimateBrightnessForColor(color) ==
                            Brightness.dark
                        ? Colors.white
                        : Colors.black,
                    size: 22,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

class KeyringDraft {
  const KeyringDraft({required this.name, this.colorValue});
  final String name;
  final int? colorValue;
}

/// Creates or edits a keyring name and colour. Returns null when cancelled.
Future<KeyringDraft?> showKeyringEditDialog(
  BuildContext context, {
  Keyring? existing,
}) {
  final controller = TextEditingController(text: existing?.name ?? '');
  int? colorValue = existing?.colorValue;
  return showDialog<KeyringDraft>(
    context: context,
    builder: (BuildContext dialogContext) {
      final s = AppStrings.of(dialogContext);
      String? errorText;
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          void submit() {
            final trimmed = controller.text.trim();
            if (trimmed.isEmpty) {
              setState(
                () => errorText = s.t('Escribe un nombre para el llavero.'),
              );
              return;
            }
            Navigator.of(
              dialogContext,
            ).pop(KeyringDraft(name: trimmed, colorValue: colorValue));
          }

          return AlertDialog(
            title: Text(
              existing == null ? s.t('Nuevo llavero') : s.t('Editar llavero'),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    key: const ValueKey<String>('keyring-name-field'),
                    controller: controller,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => submit(),
                    onChanged: (_) {
                      if (errorText != null) {
                        setState(() => errorText = null);
                      }
                    },
                    decoration: InputDecoration(
                      labelText: s.t('Nombre del llavero'),
                      border: const OutlineInputBorder(),
                      errorText: errorText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.t('Color del icono'),
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      _PaletteChoice(
                        key: const ValueKey<String>('keyring-color-none'),
                        label: s.t('Sin color'),
                        color: Theme.of(
                          context,
                        ).colorScheme.surfaceContainerHighest,
                        selected: colorValue == null,
                        onTap: () => setState(() => colorValue = null),
                      ),
                      for (final choice in keyColorPalette)
                        _PaletteChoice(
                          key: ValueKey<String>(
                            'keyring-color-${choice.name.toLowerCase()}',
                          ),
                          label: s.t(choice.name),
                          color: choice.color,
                          selected: colorValue == colorToValue(choice.color),
                          onTap: () => setState(
                            () => colorValue = colorToValue(choice.color),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.t('Cancelar')),
              ),
              FilledButton(
                key: const ValueKey<String>('keyring-edit-save'),
                onPressed: submit,
                child: Text(existing == null ? s.t('Crear') : s.t('Guardar')),
              ),
            ],
          );
        },
      );
    },
  );
}

class _PaletteChoice extends StatelessWidget {
  const _PaletteChoice({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              border: Border.all(
                color: selected ? scheme.onSurface : scheme.outlineVariant,
                width: selected ? 3 : 1,
              ),
            ),
            child: selected
                ? Icon(
                    Icons.check,
                    size: 18,
                    color:
                        ThemeData.estimateBrightnessForColor(color) ==
                            Brightness.dark
                        ? Colors.white
                        : Colors.black,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}

/// Lets the user pick any number of keyrings for one profile, optionally
/// creating a new keyring inline. Returns null when cancelled.
Future<Set<int>?> showKeyringMultiSelectDialog(
  BuildContext context, {
  required String title,
  required List<Keyring> keyrings,
  required Set<int> selectedIds,
  Future<Keyring?> Function(BuildContext context)? onCreateKeyring,
}) {
  final working = <Keyring>[...keyrings];
  final selected = <int>{...selectedIds};
  return showDialog<Set<int>>(
    context: context,
    builder: (BuildContext dialogContext) {
      final s = AppStrings.of(dialogContext);
      return StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          Future<void> create() async {
            final creator = onCreateKeyring;
            if (creator == null) return;
            final created = await creator(dialogContext);
            if (created == null || !context.mounted) return;
            setState(() {
              working.add(created);
              if (created.id != null) selected.add(created.id!);
            });
          }

          return AlertDialog(
            title: Text(title),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (working.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          s.t(
                            'Aún no hay llaveros. Crea uno para agrupar esta llave.',
                          ),
                        ),
                      ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final keyring in working)
                          FilterChip(
                            key: ValueKey<String>(
                              'keyring-chip-${keyring.id ?? keyring.name}',
                            ),
                            avatar: CircleAvatar(
                              backgroundColor:
                                  colorFromValue(keyring.colorValue) ??
                                  Theme.of(context).colorScheme.primary,
                              radius: 8,
                            ),
                            label: Text(keyring.name),
                            selected: selected.contains(keyring.id),
                            onSelected: keyring.id == null
                                ? null
                                : (bool value) => setState(() {
                                    if (value) {
                                      selected.add(keyring.id!);
                                    } else {
                                      selected.remove(keyring.id!);
                                    }
                                  }),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextButton.icon(
                      key: const ValueKey<String>('keyring-create-inline'),
                      onPressed: onCreateKeyring == null ? null : create,
                      icon: const Icon(Icons.add),
                      label: Text(s.t('Nuevo llavero')),
                    ),
                  ],
                ),
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(s.t('Cancelar')),
              ),
              FilledButton(
                key: const ValueKey<String>('keyring-multi-save'),
                onPressed: () =>
                    Navigator.of(dialogContext).pop(Set<int>.from(selected)),
                child: Text(s.t('Guardar')),
              ),
            ],
          );
        },
      );
    },
  );
}
