import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/domain/models/capture_quality.dart';
import 'package:offline_key_identifier/l10n/app_strings.dart';

void main() {
  const en = AppStrings(Locale('en'));

  test('capture feedback and hints translate to English', () {
    expect(en.t('Encuadre listo'), 'Framing ready');
    expect(en.t('Cambia el fondo'), 'Change background');
    expect(en.t('Evita reflejos'), 'Reduce glare');
    expect(en.t('Lista'), 'Ready');
    expect(
      en.t(CaptureQuality.hintFor(CaptureIssue.keyNotFound)),
      contains('No blade was found'),
    );
    expect(
      en.t(CaptureQuality.hintFor(CaptureIssue.tooDark)),
      contains('too dark'),
    );
  });

  test('composite enrollment messages translate fully', () {
    final hint = CaptureQuality.hintFor(CaptureIssue.inconsistentCaptures);
    final localized = en.localizeMessage(
      'Esta nueva toma no coincidió con tus tomas anteriores, así que no se añadió. Las tomas aceptadas se conservaron. $hint',
    );
    expect(localized, startsWith('This new shot did not match'));
    expect(localized, contains('The shots look too different'));
    expect(localized, isNot(contains('tomas anteriores')));

    final saveRejected = en.localizeMessage(
      '$hint Tus tomas aceptadas se conservaron; repite la última toma o borra las muestras para empezar de nuevo.',
    );
    expect(saveRejected, startsWith('The shots look too different'));
    expect(saveRejected, contains('Accepted shots were kept'));
  });
}
