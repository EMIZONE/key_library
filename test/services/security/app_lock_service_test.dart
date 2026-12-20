import 'package:flutter_test/flutter_test.dart';
import 'package:offline_key_identifier/services/security/app_lock_service.dart';

class _MemoryStore implements SecureValueStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class _FakeBiometrics implements BiometricAuthenticator {
  bool available = true;
  bool succeeds = true;
  int calls = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    calls++;
    return succeeds;
  }
}

void main() {
  test('stores only a salted hash and verifies the six digit PIN', () async {
    final store = _MemoryStore();
    final service = AppLockService(
      store: store,
      biometrics: _FakeBiometrics(),
      iterations: 25,
    );
    expect(await service.hasPin(), isFalse);
    await expectLater(service.setPin('12345'), throwsA(isA<ArgumentError>()));
    await expectLater(service.setPin('abcdef'), throwsA(isA<ArgumentError>()));

    await service.setPin('123456');
    expect(await service.hasPin(), isTrue);
    expect(store.values.values, isNot(contains('123456')));
    expect(await service.verifyPin('123456'), isTrue);
    expect(await service.verifyPin('654321'), isFalse);
    expect(await service.verifyPin('12345'), isFalse);
    expect(await service.verifyPin('1234567'), isFalse);

    // A different PIN produces a different salt and hash.
    final firstSalt = store.values['keylib_pin_salt'];
    final firstHash = store.values['keylib_pin_hash'];
    await service.setPin('123456');
    expect(store.values['keylib_pin_salt'], isNot(firstSalt));
    expect(store.values['keylib_pin_hash'], isNot(firstHash));

    await service.clearPin();
    expect(await service.hasPin(), isFalse);
    expect(await service.verifyPin('123456'), isFalse);
  });

  test('reports biometric availability and authentication results', () async {
    final biometrics = _FakeBiometrics();
    final service = AppLockService(
      store: _MemoryStore(),
      biometrics: biometrics,
      iterations: 5,
    );
    expect(await service.isBiometricAvailable(), isTrue);
    expect(await service.authenticateBiometric('reason'), isTrue);
    expect(biometrics.calls, 1);

    biometrics
      ..available = false
      ..succeeds = false;
    expect(await service.isBiometricAvailable(), isFalse);
    expect(await service.authenticateBiometric('reason'), isFalse);
  });
}
