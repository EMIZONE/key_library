import 'package:material_ui/material_ui.dart';

import '../../app/keyboard_dismiss.dart';
import '../../domain/models/keyring.dart';
import '../../l10n/app_strings.dart';
import '../../services/matching/enrollment_policy.dart';
import 'enroll_controller.dart';
import 'key_organization.dart';

/// Second stage of enrollment. The camera is paused underneath this view and
/// all accepted descriptors and entered metadata stay in memory when the user
/// returns to take another shot.
class EnrollmentDetailsView extends StatelessWidget {
  const EnrollmentDetailsView({
    super.key,
    required this.controller,
    required this.keyway,
    required this.manufacturer,
    required this.notes,
    required this.isExisting,
    this.appendReferences = false,
    required this.keyrings,
    required this.selectedKeyringIds,
    required this.colorValue,
    required this.onKeyringsChanged,
    required this.onColorChanged,
    required this.onCreateKeyring,
    required this.onBackToCamera,
    required this.onSave,
    required this.onClearAll,
  });

  final EnrollController controller;
  final TextEditingController keyway;
  final TextEditingController manufacturer;
  final TextEditingController notes;
  final bool isExisting;
  final bool appendReferences;
  final List<Keyring> keyrings;
  final Set<int> selectedKeyringIds;
  final int? colorValue;
  final ValueChanged<Set<int>> onKeyringsChanged;
  final ValueChanged<int?> onColorChanged;
  final Future<void> Function() onCreateKeyring;
  final VoidCallback onBackToCamera;
  final VoidCallback onSave;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = AppStrings.of(context);
    return Material(
      color: theme.colorScheme.surface,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: s.t('Volver a la cámara'),
            icon: const Icon(Icons.arrow_back),
            onPressed: controller.isSaving ? null : onBackToCamera,
          ),
          title: Text(
            appendReferences
                ? s.t('Añadir referencia')
                : isExisting
                ? s.t('Volver a enrolar llave')
                : s.t('Guardar llave'),
          ),
        ),
        bottomNavigationBar: ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, Widget? child) {
            final saving = controller.isSaving;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: FilledButton.icon(
                  key: const ValueKey<String>('save-key-button'),
                  onPressed: controller.canSave && !saving ? onSave : null,
                  icon: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.save_outlined),
                  label: Text(
                    appendReferences
                        ? s.t('Guardar referencia añadida')
                        : isExisting
                        ? s.t('Guardar cambios de la llave')
                        : s.t('Guardar llave'),
                  ),
                ),
              ),
            );
          },
        ),
        body: SafeArea(
          child: ListenableBuilder(
            listenable: controller,
            builder: (BuildContext context, Widget? child) {
              final saving = controller.isSaving;
              final count = controller.sampleCount;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              count == 1
                                  ? s.t('1 captura lista')
                                  : s.tf(
                                      '{count} capturas listas',
                                      <String, Object?>{'count': count},
                                    ),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              s.tf(
                                'Puedes guardar con {count} o más. También sirven tomas giradas o con la llave al revés.',
                                <String, Object?>{
                                  'count': EnrollmentConfig.minimumSamples,
                                },
                              ),
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: keyway,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    enabled: !saving,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: s.t('Código de la llave (obligatorio)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: manufacturer,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    enabled: !saving,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      labelText: s.t('Fabricante (opcional)'),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: notes,
                    onTapOutside: dismissKeyboardOnTapOutside,
                    enabled: !saving,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: s.t('Notas (opcional)'),
                      alignLabelWithHint: true,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    s.t('Color del icono (opcional)'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      KeyIconAvatar(colorValue: colorValue, radius: 20),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          colorValue == null
                              ? s.t('Sin color personalizado')
                              : s.t('Color personalizado'),
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                      TextButton(
                        key: const ValueKey<String>('enroll-color-button'),
                        onPressed: saving
                            ? null
                            : () async {
                                final selection = await showKeyColorPicker(
                                  context,
                                  title: s.t('Color de la llave'),
                                  selectedValue: colorValue,
                                );
                                if (selection != null) {
                                  onColorChanged(selection.colorValue);
                                }
                              },
                        child: Text(s.t('Elegir color')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.t('Llaveros (opcional)'),
                    style: theme.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 6),
                  if (keyrings.isEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Text(
                        s.t(
                          'Aún no hay llaveros. Puedes crear uno para agrupar esta llave.',
                        ),
                        style: theme.textTheme.bodySmall,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final keyring in keyrings)
                          FilterChip(
                            key: ValueKey<String>(
                              'enroll-keyring-${keyring.id ?? keyring.name}',
                            ),
                            avatar: CircleAvatar(
                              radius: 8,
                              backgroundColor:
                                  colorFromValue(keyring.colorValue) ??
                                  theme.colorScheme.primary,
                            ),
                            label: Text(keyring.name),
                            selected:
                                keyring.id != null &&
                                selectedKeyringIds.contains(keyring.id),
                            onSelected: saving || keyring.id == null
                                ? null
                                : (bool selected) {
                                    final next = <int>{...selectedKeyringIds};
                                    if (selected) {
                                      next.add(keyring.id!);
                                    } else {
                                      next.remove(keyring.id!);
                                    }
                                    onKeyringsChanged(next);
                                  },
                          ),
                      ],
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      key: const ValueKey<String>('enroll-new-keyring'),
                      onPressed: saving ? null : () => onCreateKeyring(),
                      icon: const Icon(Icons.add),
                      label: Text(s.t('Nuevo llavero')),
                    ),
                  ),
                  if (controller.message != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        s.localizeMessage(controller.message!),
                        key: const ValueKey<String>('enrollment-message'),
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    onPressed: saving || !controller.canCaptureMore
                        ? null
                        : onBackToCamera,
                    icon: const Icon(Icons.add_a_photo_outlined),
                    label: Text(
                      controller.canCaptureMore
                          ? s.t('Añadir otra toma')
                          : s.tf(
                              'Máximo de {count} tomas alcanzado',
                              <String, Object?>{
                                'count': EnrollmentConfig.maximumSamples,
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: saving ? null : onClearAll,
                    child: Text(
                      appendReferences
                          ? s.t('Descartar tomas nuevas')
                          : s.t('Borrar tomas y empezar de nuevo'),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
