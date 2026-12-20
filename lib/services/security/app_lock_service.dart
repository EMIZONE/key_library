import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Minimal key/value secret store abstraction so tests can avoid plugins.
abstract class SecureValueStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureValueStore implements SecureValueStore {
  FlutterSecureValueStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract class BiometricAuthenticator {
  Future<bool> isAvailable();
  Future<bool> authenticate(String reason);
}

class LocalBiometricAuthenticator implements BiometricAuthenticator {
  LocalBiometricAuthenticator([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      final supported = await _auth.isDeviceSupported();
      if (!supported) return false;
      final canCheck = await _auth.canCheckBiometrics;
      final enrolled = await _auth.getAvailableBiometrics();
      return canCheck && enrolled.isNotEmpty;
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: false,
      );
    } on PlatformException {
      return false;
    } on Object {
      return false;
    }
  }
}

/// Stores a salted PBKDF2-HMAC-SHA256 hash of the 6-digit PIN in secure
/// storage. The PIN itself is never persisted.
class AppLockService {
  AppLockService({
    SecureValueStore? store,
    BiometricAuthenticator? biometrics,
    this.iterations = 12000,
  }) : _store = store ?? FlutterSecureValueStore(),
       _biometrics = biometrics ?? LocalBiometricAuthenticator();

  static const String _saltKey = 'keylib_pin_salt';
  static const String _hashKey = 'keylib_pin_hash';
  static const String _iterationsKey = 'keylib_pin_iterations';
  static final RegExp _pinPattern = RegExp(r'^\d{6}$');

  final SecureValueStore _store;
  final BiometricAuthenticator _biometrics;
  final int iterations;

  static bool isValidPin(String pin) => _pinPattern.hasMatch(pin);

  Future<bool> hasPin() async {
    final hash = await _store.read(_hashKey);
    final salt = await _store.read(_saltKey);
    return hash != null && hash.isNotEmpty && salt != null && salt.isNotEmpty;
  }

  Future<void> setPin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError.value('******', 'pin', 'Must be exactly 6 digits.');
    }
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final storedIterations = iterations < 1 ? 1 : iterations;
    final hash = _pbkdf2(utf8.encode(pin), salt, storedIterations);
    await _store.write(_saltKey, base64Encode(salt));
    await _store.write(_hashKey, base64Encode(hash));
    await _store.write(_iterationsKey, '$storedIterations');
  }

  Future<bool> verifyPin(String pin) async {
    if (!isValidPin(pin)) return false;
    final saltText = await _store.read(_saltKey);
    final hashText = await _store.read(_hashKey);
    if (saltText == null || hashText == null) return false;
    final salt = base64Decode(saltText);
    final expected = base64Decode(hashText);
    final rounds =
        int.tryParse(await _store.read(_iterationsKey) ?? '') ?? iterations;
    final actual = _pbkdf2(utf8.encode(pin), salt, rounds < 1 ? 1 : rounds);
    return _constantTimeEquals(actual, expected);
  }

  Future<void> clearPin() async {
    await _store.delete(_hashKey);
    await _store.delete(_saltKey);
    await _store.delete(_iterationsKey);
  }

  Future<bool> isBiometricAvailable() async {
    try {
      return await _biometrics.isAvailable();
    } on Object {
      return false;
    }
  }

  Future<bool> authenticateBiometric(String reason) async {
    try {
      return await _biometrics.authenticate(reason);
    } on Object {
      return false;
    }
  }

  static List<int> _pbkdf2(List<int> password, List<int> salt, int rounds) {
    const keyLength = 32;
    final hmac = Hmac(sha256, password);
    final block = <int>[...salt, 0, 0, 0, 1];
    var u = hmac.convert(block).bytes;
    final output = Uint8List.fromList(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < output.length && j < keyLength; j++) {
        output[j] ^= u[j];
      }
    }
    return output.sublist(0, keyLength);
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
