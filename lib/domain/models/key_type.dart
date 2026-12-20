/// Kind of key geometry the app can catalog.
enum KeyType {
  teeth('Dientes', 'Teeth'),
  dimple('Puntos · Beta', 'Dimples · Beta');

  const KeyType(this.labelEs, this.labelEn);

  final String labelEs;
  final String labelEn;

  static KeyType fromName(String? value) {
    for (final type in KeyType.values) {
      if (type.name == value) return type;
    }
    return KeyType.teeth;
  }
}
