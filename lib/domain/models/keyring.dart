/// A user-defined group of keys ("llavero").
///
/// Keys can belong to several keyrings; deleting a keyring removes only the
/// grouping and never deletes the keys themselves.
class Keyring {
  const Keyring({
    this.id,
    required this.name,
    this.colorValue,
    required this.createdAtMs,
    required this.updatedAtMs,
  });

  final int? id;
  final String name;

  /// Optional ARGB colour chosen by the user for this keyring's icon.
  final int? colorValue;
  final int createdAtMs;
  final int updatedAtMs;

  Keyring copyWith({
    int? id,
    String? name,
    int? colorValue,
    bool clearColor = false,
    int? createdAtMs,
    int? updatedAtMs,
  }) {
    return Keyring(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: clearColor ? null : (colorValue ?? this.colorValue),
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  bool operator ==(Object other) {
    return other is Keyring &&
        other.id == id &&
        other.name == name &&
        other.colorValue == colorValue &&
        other.createdAtMs == createdAtMs &&
        other.updatedAtMs == updatedAtMs;
  }

  @override
  int get hashCode =>
      Object.hash(id, name, colorValue, createdAtMs, updatedAtMs);

  @override
  String toString() => 'Keyring(id: $id, name: $name)';
}
