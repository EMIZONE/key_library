import 'key_type.dart';

class KeyProfile {
  const KeyProfile({
    this.id,
    required this.keywayCode,
    this.manufacturer,
    this.notes = '',
    this.colorValue,
    this.keyType = KeyType.teeth,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final int? id;
  final String keywayCode;
  final String? manufacturer;
  final String notes;

  /// Optional ARGB colour chosen by the user for this key's icon.
  final int? colorValue;

  /// Recognised geometry: blade teeth (default) or dimple face.
  final KeyType keyType;
  final int createdAtMs;
  final int updatedAtMs;

  KeyProfile copyWith({
    int? id,
    String? keywayCode,
    String? manufacturer,
    bool clearManufacturer = false,
    String? notes,
    int? colorValue,
    bool clearColor = false,
    KeyType? keyType,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return KeyProfile(
      id: id ?? this.id,
      keywayCode: keywayCode ?? this.keywayCode,
      manufacturer: clearManufacturer
          ? null
          : (manufacturer ?? this.manufacturer),
      notes: notes ?? this.notes,
      colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      keyType: keyType ?? this.keyType,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is KeyProfile &&
        other.id == id &&
        other.keywayCode == keywayCode &&
        other.manufacturer == manufacturer &&
        other.notes == notes &&
        other.colorValue == colorValue &&
        other.keyType == keyType &&
        other.createdAtMs == createdAtMs &&
        other.updatedAtMs == updatedAtMs;
  }

  @override
  int get hashCode => Object.hash(
    id,
    keywayCode,
    manufacturer,
    notes,
    colorValue,
    keyType,
    createdAtMs,
    updatedAtMs,
  );

  @override
  String toString() =>
      'KeyProfile(id: $id, keywayCode: $keywayCode, manufacturer: $manufacturer)';
}
