// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $KeyProfilesTable extends KeyProfiles
    with TableInfo<$KeyProfilesTable, KeyProfileRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyProfilesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    $customConstraints: 'PRIMARY KEY',
  );
  static const VerificationMeta _keywayCodeMeta = const VerificationMeta(
    'keywayCode',
  );
  @override
  late final GeneratedColumn<String> keywayCode = GeneratedColumn<String>(
    'keyway_code',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('length(trim(keyway_code)) > 0'),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _manufacturerMeta = const VerificationMeta(
    'manufacturer',
  );
  @override
  late final GeneratedColumn<String> manufacturer = GeneratedColumn<String>(
    'manufacturer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
    'notes',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _keyTypeMeta = const VerificationMeta(
    'keyType',
  );
  @override
  late final GeneratedColumn<String> keyType = GeneratedColumn<String>(
    'key_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('teeth'),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    keywayCode,
    manufacturer,
    notes,
    colorValue,
    keyType,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_profiles';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyProfileRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('keyway_code')) {
      context.handle(
        _keywayCodeMeta,
        keywayCode.isAcceptableOrUnknown(data['keyway_code']!, _keywayCodeMeta),
      );
    } else if (isInserting) {
      context.missing(_keywayCodeMeta);
    }
    if (data.containsKey('manufacturer')) {
      context.handle(
        _manufacturerMeta,
        manufacturer.isAcceptableOrUnknown(
          data['manufacturer']!,
          _manufacturerMeta,
        ),
      );
    }
    if (data.containsKey('notes')) {
      context.handle(
        _notesMeta,
        notes.isAcceptableOrUnknown(data['notes']!, _notesMeta),
      );
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    }
    if (data.containsKey('key_type')) {
      context.handle(
        _keyTypeMeta,
        keyType.isAcceptableOrUnknown(data['key_type']!, _keyTypeMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KeyProfileRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyProfileRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      ),
      keywayCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}keyway_code'],
      )!,
      manufacturer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}manufacturer'],
      ),
      notes: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}notes'],
      )!,
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      ),
      keyType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key_type'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $KeyProfilesTable createAlias(String alias) {
    return $KeyProfilesTable(attachedDatabase, alias);
  }
}

class KeyProfileRow extends DataClass implements Insertable<KeyProfileRow> {
  final int? id;
  final String keywayCode;
  final String? manufacturer;
  final String notes;
  final int? colorValue;
  final String keyType;
  final int createdAtMs;
  final int updatedAtMs;
  const KeyProfileRow({
    this.id,
    required this.keywayCode,
    this.manufacturer,
    required this.notes,
    this.colorValue,
    required this.keyType,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || id != null) {
      map['id'] = Variable<int>(id);
    }
    map['keyway_code'] = Variable<String>(keywayCode);
    if (!nullToAbsent || manufacturer != null) {
      map['manufacturer'] = Variable<String>(manufacturer);
    }
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || colorValue != null) {
      map['color_value'] = Variable<int>(colorValue);
    }
    map['key_type'] = Variable<String>(keyType);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  KeyProfilesCompanion toCompanion(bool nullToAbsent) {
    return KeyProfilesCompanion(
      id: id == null && nullToAbsent ? const Value.absent() : Value(id),
      keywayCode: Value(keywayCode),
      manufacturer: manufacturer == null && nullToAbsent
          ? const Value.absent()
          : Value(manufacturer),
      notes: Value(notes),
      colorValue: colorValue == null && nullToAbsent
          ? const Value.absent()
          : Value(colorValue),
      keyType: Value(keyType),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory KeyProfileRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyProfileRow(
      id: serializer.fromJson<int?>(json['id']),
      keywayCode: serializer.fromJson<String>(json['keywayCode']),
      manufacturer: serializer.fromJson<String?>(json['manufacturer']),
      notes: serializer.fromJson<String>(json['notes']),
      colorValue: serializer.fromJson<int?>(json['colorValue']),
      keyType: serializer.fromJson<String>(json['keyType']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int?>(id),
      'keywayCode': serializer.toJson<String>(keywayCode),
      'manufacturer': serializer.toJson<String?>(manufacturer),
      'notes': serializer.toJson<String>(notes),
      'colorValue': serializer.toJson<int?>(colorValue),
      'keyType': serializer.toJson<String>(keyType),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  KeyProfileRow copyWith({
    Value<int?> id = const Value.absent(),
    String? keywayCode,
    Value<String?> manufacturer = const Value.absent(),
    String? notes,
    Value<int?> colorValue = const Value.absent(),
    String? keyType,
    int? createdAtMs,
    int? updatedAtMs,
  }) => KeyProfileRow(
    id: id.present ? id.value : this.id,
    keywayCode: keywayCode ?? this.keywayCode,
    manufacturer: manufacturer.present ? manufacturer.value : this.manufacturer,
    notes: notes ?? this.notes,
    colorValue: colorValue.present ? colorValue.value : this.colorValue,
    keyType: keyType ?? this.keyType,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  KeyProfileRow copyWithCompanion(KeyProfilesCompanion data) {
    return KeyProfileRow(
      id: data.id.present ? data.id.value : this.id,
      keywayCode: data.keywayCode.present
          ? data.keywayCode.value
          : this.keywayCode,
      manufacturer: data.manufacturer.present
          ? data.manufacturer.value
          : this.manufacturer,
      notes: data.notes.present ? data.notes.value : this.notes,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      keyType: data.keyType.present ? data.keyType.value : this.keyType,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyProfileRow(')
          ..write('id: $id, ')
          ..write('keywayCode: $keywayCode, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('notes: $notes, ')
          ..write('colorValue: $colorValue, ')
          ..write('keyType: $keyType, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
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
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyProfileRow &&
          other.id == this.id &&
          other.keywayCode == this.keywayCode &&
          other.manufacturer == this.manufacturer &&
          other.notes == this.notes &&
          other.colorValue == this.colorValue &&
          other.keyType == this.keyType &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class KeyProfilesCompanion extends UpdateCompanion<KeyProfileRow> {
  final Value<int?> id;
  final Value<String> keywayCode;
  final Value<String?> manufacturer;
  final Value<String> notes;
  final Value<int?> colorValue;
  final Value<String> keyType;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  const KeyProfilesCompanion({
    this.id = const Value.absent(),
    this.keywayCode = const Value.absent(),
    this.manufacturer = const Value.absent(),
    this.notes = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.keyType = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  KeyProfilesCompanion.insert({
    this.id = const Value.absent(),
    required String keywayCode,
    this.manufacturer = const Value.absent(),
    this.notes = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.keyType = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
  }) : keywayCode = Value(keywayCode),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<KeyProfileRow> custom({
    Expression<int>? id,
    Expression<String>? keywayCode,
    Expression<String>? manufacturer,
    Expression<String>? notes,
    Expression<int>? colorValue,
    Expression<String>? keyType,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (keywayCode != null) 'keyway_code': keywayCode,
      if (manufacturer != null) 'manufacturer': manufacturer,
      if (notes != null) 'notes': notes,
      if (colorValue != null) 'color_value': colorValue,
      if (keyType != null) 'key_type': keyType,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  KeyProfilesCompanion copyWith({
    Value<int?>? id,
    Value<String>? keywayCode,
    Value<String?>? manufacturer,
    Value<String>? notes,
    Value<int?>? colorValue,
    Value<String>? keyType,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
  }) {
    return KeyProfilesCompanion(
      id: id ?? this.id,
      keywayCode: keywayCode ?? this.keywayCode,
      manufacturer: manufacturer ?? this.manufacturer,
      notes: notes ?? this.notes,
      colorValue: colorValue ?? this.colorValue,
      keyType: keyType ?? this.keyType,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (keywayCode.present) {
      map['keyway_code'] = Variable<String>(keywayCode.value);
    }
    if (manufacturer.present) {
      map['manufacturer'] = Variable<String>(manufacturer.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (keyType.present) {
      map['key_type'] = Variable<String>(keyType.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyProfilesCompanion(')
          ..write('id: $id, ')
          ..write('keywayCode: $keywayCode, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('notes: $notes, ')
          ..write('colorValue: $colorValue, ')
          ..write('keyType: $keyType, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $ProfileEmbeddingsTable extends ProfileEmbeddings
    with TableInfo<$ProfileEmbeddingsTable, ProfileEmbeddingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProfileEmbeddingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pipelineIdMeta = const VerificationMeta(
    'pipelineId',
  );
  @override
  late final GeneratedColumn<String> pipelineId = GeneratedColumn<String>(
    'pipeline_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dimensionsMeta = const VerificationMeta(
    'dimensions',
  );
  @override
  late final GeneratedColumn<int> dimensions = GeneratedColumn<int>(
    'dimensions',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('dimensions > 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sampleCountMeta = const VerificationMeta(
    'sampleCount',
  );
  @override
  late final GeneratedColumn<int> sampleCount = GeneratedColumn<int>(
    'sample_count',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('sample_count IN (2, 3, 4, 5)'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vectorMeta = const VerificationMeta('vector');
  @override
  late final GeneratedColumn<Uint8List> vector = GeneratedColumn<Uint8List>(
    'vector',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>(
      "typeof(vector) = 'blob' AND length(vector) = 4 * dimensions",
    ),
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    pipelineId,
    dimensions,
    sampleCount,
    vector,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'profile_embeddings';
  @override
  VerificationContext validateIntegrity(
    Insertable<ProfileEmbeddingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('pipeline_id')) {
      context.handle(
        _pipelineIdMeta,
        pipelineId.isAcceptableOrUnknown(data['pipeline_id']!, _pipelineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pipelineIdMeta);
    }
    if (data.containsKey('dimensions')) {
      context.handle(
        _dimensionsMeta,
        dimensions.isAcceptableOrUnknown(data['dimensions']!, _dimensionsMeta),
      );
    } else if (isInserting) {
      context.missing(_dimensionsMeta);
    }
    if (data.containsKey('sample_count')) {
      context.handle(
        _sampleCountMeta,
        sampleCount.isAcceptableOrUnknown(
          data['sample_count']!,
          _sampleCountMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sampleCountMeta);
    }
    if (data.containsKey('vector')) {
      context.handle(
        _vectorMeta,
        vector.isAcceptableOrUnknown(data['vector']!, _vectorMeta),
      );
    } else if (isInserting) {
      context.missing(_vectorMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, pipelineId};
  @override
  ProfileEmbeddingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ProfileEmbeddingRow(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      )!,
      pipelineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pipeline_id'],
      )!,
      dimensions: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dimensions'],
      )!,
      sampleCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_count'],
      )!,
      vector: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}vector'],
      )!,
    );
  }

  @override
  $ProfileEmbeddingsTable createAlias(String alias) {
    return $ProfileEmbeddingsTable(attachedDatabase, alias);
  }
}

class ProfileEmbeddingRow extends DataClass
    implements Insertable<ProfileEmbeddingRow> {
  final int profileId;
  final String pipelineId;
  final int dimensions;
  final int sampleCount;
  final Uint8List vector;
  const ProfileEmbeddingRow({
    required this.profileId,
    required this.pipelineId,
    required this.dimensions,
    required this.sampleCount,
    required this.vector,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<int>(profileId);
    map['pipeline_id'] = Variable<String>(pipelineId);
    map['dimensions'] = Variable<int>(dimensions);
    map['sample_count'] = Variable<int>(sampleCount);
    map['vector'] = Variable<Uint8List>(vector);
    return map;
  }

  ProfileEmbeddingsCompanion toCompanion(bool nullToAbsent) {
    return ProfileEmbeddingsCompanion(
      profileId: Value(profileId),
      pipelineId: Value(pipelineId),
      dimensions: Value(dimensions),
      sampleCount: Value(sampleCount),
      vector: Value(vector),
    );
  }

  factory ProfileEmbeddingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ProfileEmbeddingRow(
      profileId: serializer.fromJson<int>(json['profileId']),
      pipelineId: serializer.fromJson<String>(json['pipelineId']),
      dimensions: serializer.fromJson<int>(json['dimensions']),
      sampleCount: serializer.fromJson<int>(json['sampleCount']),
      vector: serializer.fromJson<Uint8List>(json['vector']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<int>(profileId),
      'pipelineId': serializer.toJson<String>(pipelineId),
      'dimensions': serializer.toJson<int>(dimensions),
      'sampleCount': serializer.toJson<int>(sampleCount),
      'vector': serializer.toJson<Uint8List>(vector),
    };
  }

  ProfileEmbeddingRow copyWith({
    int? profileId,
    String? pipelineId,
    int? dimensions,
    int? sampleCount,
    Uint8List? vector,
  }) => ProfileEmbeddingRow(
    profileId: profileId ?? this.profileId,
    pipelineId: pipelineId ?? this.pipelineId,
    dimensions: dimensions ?? this.dimensions,
    sampleCount: sampleCount ?? this.sampleCount,
    vector: vector ?? this.vector,
  );
  ProfileEmbeddingRow copyWithCompanion(ProfileEmbeddingsCompanion data) {
    return ProfileEmbeddingRow(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      pipelineId: data.pipelineId.present
          ? data.pipelineId.value
          : this.pipelineId,
      dimensions: data.dimensions.present
          ? data.dimensions.value
          : this.dimensions,
      sampleCount: data.sampleCount.present
          ? data.sampleCount.value
          : this.sampleCount,
      vector: data.vector.present ? data.vector.value : this.vector,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ProfileEmbeddingRow(')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('dimensions: $dimensions, ')
          ..write('sampleCount: $sampleCount, ')
          ..write('vector: $vector')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    pipelineId,
    dimensions,
    sampleCount,
    $driftBlobEquality.hash(vector),
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ProfileEmbeddingRow &&
          other.profileId == this.profileId &&
          other.pipelineId == this.pipelineId &&
          other.dimensions == this.dimensions &&
          other.sampleCount == this.sampleCount &&
          $driftBlobEquality.equals(other.vector, this.vector));
}

class ProfileEmbeddingsCompanion extends UpdateCompanion<ProfileEmbeddingRow> {
  final Value<int> profileId;
  final Value<String> pipelineId;
  final Value<int> dimensions;
  final Value<int> sampleCount;
  final Value<Uint8List> vector;
  final Value<int> rowid;
  const ProfileEmbeddingsCompanion({
    this.profileId = const Value.absent(),
    this.pipelineId = const Value.absent(),
    this.dimensions = const Value.absent(),
    this.sampleCount = const Value.absent(),
    this.vector = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProfileEmbeddingsCompanion.insert({
    required int profileId,
    required String pipelineId,
    required int dimensions,
    required int sampleCount,
    required Uint8List vector,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       pipelineId = Value(pipelineId),
       dimensions = Value(dimensions),
       sampleCount = Value(sampleCount),
       vector = Value(vector);
  static Insertable<ProfileEmbeddingRow> custom({
    Expression<int>? profileId,
    Expression<String>? pipelineId,
    Expression<int>? dimensions,
    Expression<int>? sampleCount,
    Expression<Uint8List>? vector,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (pipelineId != null) 'pipeline_id': pipelineId,
      if (dimensions != null) 'dimensions': dimensions,
      if (sampleCount != null) 'sample_count': sampleCount,
      if (vector != null) 'vector': vector,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProfileEmbeddingsCompanion copyWith({
    Value<int>? profileId,
    Value<String>? pipelineId,
    Value<int>? dimensions,
    Value<int>? sampleCount,
    Value<Uint8List>? vector,
    Value<int>? rowid,
  }) {
    return ProfileEmbeddingsCompanion(
      profileId: profileId ?? this.profileId,
      pipelineId: pipelineId ?? this.pipelineId,
      dimensions: dimensions ?? this.dimensions,
      sampleCount: sampleCount ?? this.sampleCount,
      vector: vector ?? this.vector,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (pipelineId.present) {
      map['pipeline_id'] = Variable<String>(pipelineId.value);
    }
    if (dimensions.present) {
      map['dimensions'] = Variable<int>(dimensions.value);
    }
    if (sampleCount.present) {
      map['sample_count'] = Variable<int>(sampleCount.value);
    }
    if (vector.present) {
      map['vector'] = Variable<Uint8List>(vector.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProfileEmbeddingsCompanion(')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('dimensions: $dimensions, ')
          ..write('sampleCount: $sampleCount, ')
          ..write('vector: $vector, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyReferenceSamplesTable extends KeyReferenceSamples
    with TableInfo<$KeyReferenceSamplesTable, KeyReferenceSampleRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyReferenceSamplesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pipelineIdMeta = const VerificationMeta(
    'pipelineId',
  );
  @override
  late final GeneratedColumn<String> pipelineId = GeneratedColumn<String>(
    'pipeline_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dimensionsMeta = const VerificationMeta(
    'dimensions',
  );
  @override
  late final GeneratedColumn<int> dimensions = GeneratedColumn<int>(
    'dimensions',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('dimensions > 0'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sampleIndexMeta = const VerificationMeta(
    'sampleIndex',
  );
  @override
  late final GeneratedColumn<int> sampleIndex = GeneratedColumn<int>(
    'sample_index',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _vectorMeta = const VerificationMeta('vector');
  @override
  late final GeneratedColumn<Uint8List> vector = GeneratedColumn<Uint8List>(
    'vector',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>(
      "typeof(vector) = 'blob' AND length(vector) = 4 * dimensions",
    ),
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    profileId,
    pipelineId,
    dimensions,
    sampleIndex,
    vector,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_reference_samples';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyReferenceSampleRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('pipeline_id')) {
      context.handle(
        _pipelineIdMeta,
        pipelineId.isAcceptableOrUnknown(data['pipeline_id']!, _pipelineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pipelineIdMeta);
    }
    if (data.containsKey('dimensions')) {
      context.handle(
        _dimensionsMeta,
        dimensions.isAcceptableOrUnknown(data['dimensions']!, _dimensionsMeta),
      );
    } else if (isInserting) {
      context.missing(_dimensionsMeta);
    }
    if (data.containsKey('sample_index')) {
      context.handle(
        _sampleIndexMeta,
        sampleIndex.isAcceptableOrUnknown(
          data['sample_index']!,
          _sampleIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sampleIndexMeta);
    }
    if (data.containsKey('vector')) {
      context.handle(
        _vectorMeta,
        vector.isAcceptableOrUnknown(data['vector']!, _vectorMeta),
      );
    } else if (isInserting) {
      context.missing(_vectorMeta);
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KeyReferenceSampleRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyReferenceSampleRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      )!,
      pipelineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pipeline_id'],
      )!,
      dimensions: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}dimensions'],
      )!,
      sampleIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_index'],
      )!,
      vector: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}vector'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $KeyReferenceSamplesTable createAlias(String alias) {
    return $KeyReferenceSamplesTable(attachedDatabase, alias);
  }
}

class KeyReferenceSampleRow extends DataClass
    implements Insertable<KeyReferenceSampleRow> {
  final int id;
  final int profileId;
  final String pipelineId;
  final int dimensions;
  final int sampleIndex;
  final Uint8List vector;
  final int createdAtMs;
  const KeyReferenceSampleRow({
    required this.id,
    required this.profileId,
    required this.pipelineId,
    required this.dimensions,
    required this.sampleIndex,
    required this.vector,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['profile_id'] = Variable<int>(profileId);
    map['pipeline_id'] = Variable<String>(pipelineId);
    map['dimensions'] = Variable<int>(dimensions);
    map['sample_index'] = Variable<int>(sampleIndex);
    map['vector'] = Variable<Uint8List>(vector);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  KeyReferenceSamplesCompanion toCompanion(bool nullToAbsent) {
    return KeyReferenceSamplesCompanion(
      id: Value(id),
      profileId: Value(profileId),
      pipelineId: Value(pipelineId),
      dimensions: Value(dimensions),
      sampleIndex: Value(sampleIndex),
      vector: Value(vector),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory KeyReferenceSampleRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyReferenceSampleRow(
      id: serializer.fromJson<int>(json['id']),
      profileId: serializer.fromJson<int>(json['profileId']),
      pipelineId: serializer.fromJson<String>(json['pipelineId']),
      dimensions: serializer.fromJson<int>(json['dimensions']),
      sampleIndex: serializer.fromJson<int>(json['sampleIndex']),
      vector: serializer.fromJson<Uint8List>(json['vector']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'profileId': serializer.toJson<int>(profileId),
      'pipelineId': serializer.toJson<String>(pipelineId),
      'dimensions': serializer.toJson<int>(dimensions),
      'sampleIndex': serializer.toJson<int>(sampleIndex),
      'vector': serializer.toJson<Uint8List>(vector),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  KeyReferenceSampleRow copyWith({
    int? id,
    int? profileId,
    String? pipelineId,
    int? dimensions,
    int? sampleIndex,
    Uint8List? vector,
    int? createdAtMs,
  }) => KeyReferenceSampleRow(
    id: id ?? this.id,
    profileId: profileId ?? this.profileId,
    pipelineId: pipelineId ?? this.pipelineId,
    dimensions: dimensions ?? this.dimensions,
    sampleIndex: sampleIndex ?? this.sampleIndex,
    vector: vector ?? this.vector,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  KeyReferenceSampleRow copyWithCompanion(KeyReferenceSamplesCompanion data) {
    return KeyReferenceSampleRow(
      id: data.id.present ? data.id.value : this.id,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      pipelineId: data.pipelineId.present
          ? data.pipelineId.value
          : this.pipelineId,
      dimensions: data.dimensions.present
          ? data.dimensions.value
          : this.dimensions,
      sampleIndex: data.sampleIndex.present
          ? data.sampleIndex.value
          : this.sampleIndex,
      vector: data.vector.present ? data.vector.value : this.vector,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferenceSampleRow(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('dimensions: $dimensions, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('vector: $vector, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    profileId,
    pipelineId,
    dimensions,
    sampleIndex,
    $driftBlobEquality.hash(vector),
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyReferenceSampleRow &&
          other.id == this.id &&
          other.profileId == this.profileId &&
          other.pipelineId == this.pipelineId &&
          other.dimensions == this.dimensions &&
          other.sampleIndex == this.sampleIndex &&
          $driftBlobEquality.equals(other.vector, this.vector) &&
          other.createdAtMs == this.createdAtMs);
}

class KeyReferenceSamplesCompanion
    extends UpdateCompanion<KeyReferenceSampleRow> {
  final Value<int> id;
  final Value<int> profileId;
  final Value<String> pipelineId;
  final Value<int> dimensions;
  final Value<int> sampleIndex;
  final Value<Uint8List> vector;
  final Value<int> createdAtMs;
  const KeyReferenceSamplesCompanion({
    this.id = const Value.absent(),
    this.profileId = const Value.absent(),
    this.pipelineId = const Value.absent(),
    this.dimensions = const Value.absent(),
    this.sampleIndex = const Value.absent(),
    this.vector = const Value.absent(),
    this.createdAtMs = const Value.absent(),
  });
  KeyReferenceSamplesCompanion.insert({
    this.id = const Value.absent(),
    required int profileId,
    required String pipelineId,
    required int dimensions,
    required int sampleIndex,
    required Uint8List vector,
    required int createdAtMs,
  }) : profileId = Value(profileId),
       pipelineId = Value(pipelineId),
       dimensions = Value(dimensions),
       sampleIndex = Value(sampleIndex),
       vector = Value(vector),
       createdAtMs = Value(createdAtMs);
  static Insertable<KeyReferenceSampleRow> custom({
    Expression<int>? id,
    Expression<int>? profileId,
    Expression<String>? pipelineId,
    Expression<int>? dimensions,
    Expression<int>? sampleIndex,
    Expression<Uint8List>? vector,
    Expression<int>? createdAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (profileId != null) 'profile_id': profileId,
      if (pipelineId != null) 'pipeline_id': pipelineId,
      if (dimensions != null) 'dimensions': dimensions,
      if (sampleIndex != null) 'sample_index': sampleIndex,
      if (vector != null) 'vector': vector,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
    });
  }

  KeyReferenceSamplesCompanion copyWith({
    Value<int>? id,
    Value<int>? profileId,
    Value<String>? pipelineId,
    Value<int>? dimensions,
    Value<int>? sampleIndex,
    Value<Uint8List>? vector,
    Value<int>? createdAtMs,
  }) {
    return KeyReferenceSamplesCompanion(
      id: id ?? this.id,
      profileId: profileId ?? this.profileId,
      pipelineId: pipelineId ?? this.pipelineId,
      dimensions: dimensions ?? this.dimensions,
      sampleIndex: sampleIndex ?? this.sampleIndex,
      vector: vector ?? this.vector,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (pipelineId.present) {
      map['pipeline_id'] = Variable<String>(pipelineId.value);
    }
    if (dimensions.present) {
      map['dimensions'] = Variable<int>(dimensions.value);
    }
    if (sampleIndex.present) {
      map['sample_index'] = Variable<int>(sampleIndex.value);
    }
    if (vector.present) {
      map['vector'] = Variable<Uint8List>(vector.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferenceSamplesCompanion(')
          ..write('id: $id, ')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('dimensions: $dimensions, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('vector: $vector, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }
}

class $ScanHistoryEntriesTable extends ScanHistoryEntries
    with TableInfo<$ScanHistoryEntriesTable, ScanHistoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ScanHistoryEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    check: () =>
        const CustomExpression<bool>("kind IN ('identify', 'reference')"),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE SET NULL',
    ),
  );
  static const VerificationMeta _keywayCodeMeta = const VerificationMeta(
    'keywayCode',
  );
  @override
  late final GeneratedColumn<String> keywayCode = GeneratedColumn<String>(
    'keyway_code',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _resultLabelMeta = const VerificationMeta(
    'resultLabel',
  );
  @override
  late final GeneratedColumn<String> resultLabel = GeneratedColumn<String>(
    'result_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _similarityMeta = const VerificationMeta(
    'similarity',
  );
  @override
  late final GeneratedColumn<double> similarity = GeneratedColumn<double>(
    'similarity',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _pipelineIdMeta = const VerificationMeta(
    'pipelineId',
  );
  @override
  late final GeneratedColumn<String> pipelineId = GeneratedColumn<String>(
    'pipeline_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thumbnailJpegMeta = const VerificationMeta(
    'thumbnailJpeg',
  );
  @override
  late final GeneratedColumn<Uint8List> thumbnailJpeg =
      GeneratedColumn<Uint8List>(
        'thumbnail_jpeg',
        aliasedName,
        false,
        type: DriftSqlType.blob,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _diagnosticJpegMeta = const VerificationMeta(
    'diagnosticJpeg',
  );
  @override
  late final GeneratedColumn<Uint8List> diagnosticJpeg =
      GeneratedColumn<Uint8List>(
        'diagnostic_jpeg',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    createdAtMs,
    kind,
    profileId,
    keywayCode,
    resultLabel,
    similarity,
    pipelineId,
    thumbnailJpeg,
    diagnosticJpeg,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'scan_history';
  @override
  VerificationContext validateIntegrity(
    Insertable<ScanHistoryRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    }
    if (data.containsKey('keyway_code')) {
      context.handle(
        _keywayCodeMeta,
        keywayCode.isAcceptableOrUnknown(data['keyway_code']!, _keywayCodeMeta),
      );
    }
    if (data.containsKey('result_label')) {
      context.handle(
        _resultLabelMeta,
        resultLabel.isAcceptableOrUnknown(
          data['result_label']!,
          _resultLabelMeta,
        ),
      );
    }
    if (data.containsKey('similarity')) {
      context.handle(
        _similarityMeta,
        similarity.isAcceptableOrUnknown(data['similarity']!, _similarityMeta),
      );
    }
    if (data.containsKey('pipeline_id')) {
      context.handle(
        _pipelineIdMeta,
        pipelineId.isAcceptableOrUnknown(data['pipeline_id']!, _pipelineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pipelineIdMeta);
    }
    if (data.containsKey('thumbnail_jpeg')) {
      context.handle(
        _thumbnailJpegMeta,
        thumbnailJpeg.isAcceptableOrUnknown(
          data['thumbnail_jpeg']!,
          _thumbnailJpegMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_thumbnailJpegMeta);
    }
    if (data.containsKey('diagnostic_jpeg')) {
      context.handle(
        _diagnosticJpegMeta,
        diagnosticJpeg.isAcceptableOrUnknown(
          data['diagnostic_jpeg']!,
          _diagnosticJpegMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ScanHistoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ScanHistoryRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      ),
      keywayCode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}keyway_code'],
      ),
      resultLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}result_label'],
      ),
      similarity: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}similarity'],
      ),
      pipelineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pipeline_id'],
      )!,
      thumbnailJpeg: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}thumbnail_jpeg'],
      )!,
      diagnosticJpeg: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}diagnostic_jpeg'],
      ),
    );
  }

  @override
  $ScanHistoryEntriesTable createAlias(String alias) {
    return $ScanHistoryEntriesTable(attachedDatabase, alias);
  }
}

class ScanHistoryRow extends DataClass implements Insertable<ScanHistoryRow> {
  final int id;
  final int createdAtMs;
  final String kind;
  final int? profileId;
  final String? keywayCode;
  final String? resultLabel;
  final double? similarity;
  final String pipelineId;
  final Uint8List thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
  const ScanHistoryRow({
    required this.id,
    required this.createdAtMs,
    required this.kind,
    this.profileId,
    this.keywayCode,
    this.resultLabel,
    this.similarity,
    required this.pipelineId,
    required this.thumbnailJpeg,
    this.diagnosticJpeg,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['kind'] = Variable<String>(kind);
    if (!nullToAbsent || profileId != null) {
      map['profile_id'] = Variable<int>(profileId);
    }
    if (!nullToAbsent || keywayCode != null) {
      map['keyway_code'] = Variable<String>(keywayCode);
    }
    if (!nullToAbsent || resultLabel != null) {
      map['result_label'] = Variable<String>(resultLabel);
    }
    if (!nullToAbsent || similarity != null) {
      map['similarity'] = Variable<double>(similarity);
    }
    map['pipeline_id'] = Variable<String>(pipelineId);
    map['thumbnail_jpeg'] = Variable<Uint8List>(thumbnailJpeg);
    if (!nullToAbsent || diagnosticJpeg != null) {
      map['diagnostic_jpeg'] = Variable<Uint8List>(diagnosticJpeg);
    }
    return map;
  }

  ScanHistoryEntriesCompanion toCompanion(bool nullToAbsent) {
    return ScanHistoryEntriesCompanion(
      id: Value(id),
      createdAtMs: Value(createdAtMs),
      kind: Value(kind),
      profileId: profileId == null && nullToAbsent
          ? const Value.absent()
          : Value(profileId),
      keywayCode: keywayCode == null && nullToAbsent
          ? const Value.absent()
          : Value(keywayCode),
      resultLabel: resultLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(resultLabel),
      similarity: similarity == null && nullToAbsent
          ? const Value.absent()
          : Value(similarity),
      pipelineId: Value(pipelineId),
      thumbnailJpeg: Value(thumbnailJpeg),
      diagnosticJpeg: diagnosticJpeg == null && nullToAbsent
          ? const Value.absent()
          : Value(diagnosticJpeg),
    );
  }

  factory ScanHistoryRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ScanHistoryRow(
      id: serializer.fromJson<int>(json['id']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      kind: serializer.fromJson<String>(json['kind']),
      profileId: serializer.fromJson<int?>(json['profileId']),
      keywayCode: serializer.fromJson<String?>(json['keywayCode']),
      resultLabel: serializer.fromJson<String?>(json['resultLabel']),
      similarity: serializer.fromJson<double?>(json['similarity']),
      pipelineId: serializer.fromJson<String>(json['pipelineId']),
      thumbnailJpeg: serializer.fromJson<Uint8List>(json['thumbnailJpeg']),
      diagnosticJpeg: serializer.fromJson<Uint8List?>(json['diagnosticJpeg']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'kind': serializer.toJson<String>(kind),
      'profileId': serializer.toJson<int?>(profileId),
      'keywayCode': serializer.toJson<String?>(keywayCode),
      'resultLabel': serializer.toJson<String?>(resultLabel),
      'similarity': serializer.toJson<double?>(similarity),
      'pipelineId': serializer.toJson<String>(pipelineId),
      'thumbnailJpeg': serializer.toJson<Uint8List>(thumbnailJpeg),
      'diagnosticJpeg': serializer.toJson<Uint8List?>(diagnosticJpeg),
    };
  }

  ScanHistoryRow copyWith({
    int? id,
    int? createdAtMs,
    String? kind,
    Value<int?> profileId = const Value.absent(),
    Value<String?> keywayCode = const Value.absent(),
    Value<String?> resultLabel = const Value.absent(),
    Value<double?> similarity = const Value.absent(),
    String? pipelineId,
    Uint8List? thumbnailJpeg,
    Value<Uint8List?> diagnosticJpeg = const Value.absent(),
  }) => ScanHistoryRow(
    id: id ?? this.id,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    kind: kind ?? this.kind,
    profileId: profileId.present ? profileId.value : this.profileId,
    keywayCode: keywayCode.present ? keywayCode.value : this.keywayCode,
    resultLabel: resultLabel.present ? resultLabel.value : this.resultLabel,
    similarity: similarity.present ? similarity.value : this.similarity,
    pipelineId: pipelineId ?? this.pipelineId,
    thumbnailJpeg: thumbnailJpeg ?? this.thumbnailJpeg,
    diagnosticJpeg: diagnosticJpeg.present
        ? diagnosticJpeg.value
        : this.diagnosticJpeg,
  );
  ScanHistoryRow copyWithCompanion(ScanHistoryEntriesCompanion data) {
    return ScanHistoryRow(
      id: data.id.present ? data.id.value : this.id,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      kind: data.kind.present ? data.kind.value : this.kind,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      keywayCode: data.keywayCode.present
          ? data.keywayCode.value
          : this.keywayCode,
      resultLabel: data.resultLabel.present
          ? data.resultLabel.value
          : this.resultLabel,
      similarity: data.similarity.present
          ? data.similarity.value
          : this.similarity,
      pipelineId: data.pipelineId.present
          ? data.pipelineId.value
          : this.pipelineId,
      thumbnailJpeg: data.thumbnailJpeg.present
          ? data.thumbnailJpeg.value
          : this.thumbnailJpeg,
      diagnosticJpeg: data.diagnosticJpeg.present
          ? data.diagnosticJpeg.value
          : this.diagnosticJpeg,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ScanHistoryRow(')
          ..write('id: $id, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('kind: $kind, ')
          ..write('profileId: $profileId, ')
          ..write('keywayCode: $keywayCode, ')
          ..write('resultLabel: $resultLabel, ')
          ..write('similarity: $similarity, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('thumbnailJpeg: $thumbnailJpeg, ')
          ..write('diagnosticJpeg: $diagnosticJpeg')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    createdAtMs,
    kind,
    profileId,
    keywayCode,
    resultLabel,
    similarity,
    pipelineId,
    $driftBlobEquality.hash(thumbnailJpeg),
    $driftBlobEquality.hash(diagnosticJpeg),
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ScanHistoryRow &&
          other.id == this.id &&
          other.createdAtMs == this.createdAtMs &&
          other.kind == this.kind &&
          other.profileId == this.profileId &&
          other.keywayCode == this.keywayCode &&
          other.resultLabel == this.resultLabel &&
          other.similarity == this.similarity &&
          other.pipelineId == this.pipelineId &&
          $driftBlobEquality.equals(other.thumbnailJpeg, this.thumbnailJpeg) &&
          $driftBlobEquality.equals(other.diagnosticJpeg, this.diagnosticJpeg));
}

class ScanHistoryEntriesCompanion extends UpdateCompanion<ScanHistoryRow> {
  final Value<int> id;
  final Value<int> createdAtMs;
  final Value<String> kind;
  final Value<int?> profileId;
  final Value<String?> keywayCode;
  final Value<String?> resultLabel;
  final Value<double?> similarity;
  final Value<String> pipelineId;
  final Value<Uint8List> thumbnailJpeg;
  final Value<Uint8List?> diagnosticJpeg;
  const ScanHistoryEntriesCompanion({
    this.id = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.kind = const Value.absent(),
    this.profileId = const Value.absent(),
    this.keywayCode = const Value.absent(),
    this.resultLabel = const Value.absent(),
    this.similarity = const Value.absent(),
    this.pipelineId = const Value.absent(),
    this.thumbnailJpeg = const Value.absent(),
    this.diagnosticJpeg = const Value.absent(),
  });
  ScanHistoryEntriesCompanion.insert({
    this.id = const Value.absent(),
    required int createdAtMs,
    required String kind,
    this.profileId = const Value.absent(),
    this.keywayCode = const Value.absent(),
    this.resultLabel = const Value.absent(),
    this.similarity = const Value.absent(),
    required String pipelineId,
    required Uint8List thumbnailJpeg,
    this.diagnosticJpeg = const Value.absent(),
  }) : createdAtMs = Value(createdAtMs),
       kind = Value(kind),
       pipelineId = Value(pipelineId),
       thumbnailJpeg = Value(thumbnailJpeg);
  static Insertable<ScanHistoryRow> custom({
    Expression<int>? id,
    Expression<int>? createdAtMs,
    Expression<String>? kind,
    Expression<int>? profileId,
    Expression<String>? keywayCode,
    Expression<String>? resultLabel,
    Expression<double>? similarity,
    Expression<String>? pipelineId,
    Expression<Uint8List>? thumbnailJpeg,
    Expression<Uint8List>? diagnosticJpeg,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (kind != null) 'kind': kind,
      if (profileId != null) 'profile_id': profileId,
      if (keywayCode != null) 'keyway_code': keywayCode,
      if (resultLabel != null) 'result_label': resultLabel,
      if (similarity != null) 'similarity': similarity,
      if (pipelineId != null) 'pipeline_id': pipelineId,
      if (thumbnailJpeg != null) 'thumbnail_jpeg': thumbnailJpeg,
      if (diagnosticJpeg != null) 'diagnostic_jpeg': diagnosticJpeg,
    });
  }

  ScanHistoryEntriesCompanion copyWith({
    Value<int>? id,
    Value<int>? createdAtMs,
    Value<String>? kind,
    Value<int?>? profileId,
    Value<String?>? keywayCode,
    Value<String?>? resultLabel,
    Value<double?>? similarity,
    Value<String>? pipelineId,
    Value<Uint8List>? thumbnailJpeg,
    Value<Uint8List?>? diagnosticJpeg,
  }) {
    return ScanHistoryEntriesCompanion(
      id: id ?? this.id,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      kind: kind ?? this.kind,
      profileId: profileId ?? this.profileId,
      keywayCode: keywayCode ?? this.keywayCode,
      resultLabel: resultLabel ?? this.resultLabel,
      similarity: similarity ?? this.similarity,
      pipelineId: pipelineId ?? this.pipelineId,
      thumbnailJpeg: thumbnailJpeg ?? this.thumbnailJpeg,
      diagnosticJpeg: diagnosticJpeg ?? this.diagnosticJpeg,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (keywayCode.present) {
      map['keyway_code'] = Variable<String>(keywayCode.value);
    }
    if (resultLabel.present) {
      map['result_label'] = Variable<String>(resultLabel.value);
    }
    if (similarity.present) {
      map['similarity'] = Variable<double>(similarity.value);
    }
    if (pipelineId.present) {
      map['pipeline_id'] = Variable<String>(pipelineId.value);
    }
    if (thumbnailJpeg.present) {
      map['thumbnail_jpeg'] = Variable<Uint8List>(thumbnailJpeg.value);
    }
    if (diagnosticJpeg.present) {
      map['diagnostic_jpeg'] = Variable<Uint8List>(diagnosticJpeg.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ScanHistoryEntriesCompanion(')
          ..write('id: $id, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('kind: $kind, ')
          ..write('profileId: $profileId, ')
          ..write('keywayCode: $keywayCode, ')
          ..write('resultLabel: $resultLabel, ')
          ..write('similarity: $similarity, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('thumbnailJpeg: $thumbnailJpeg, ')
          ..write('diagnosticJpeg: $diagnosticJpeg')
          ..write(')'))
        .toString();
  }
}

class $KeyReferencePhotosTable extends KeyReferencePhotos
    with TableInfo<$KeyReferencePhotosTable, KeyReferencePhotoRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyReferencePhotosTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _pipelineIdMeta = const VerificationMeta(
    'pipelineId',
  );
  @override
  late final GeneratedColumn<String> pipelineId = GeneratedColumn<String>(
    'pipeline_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _sampleIndexMeta = const VerificationMeta(
    'sampleIndex',
  );
  @override
  late final GeneratedColumn<int> sampleIndex = GeneratedColumn<int>(
    'sample_index',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _thumbnailJpegMeta = const VerificationMeta(
    'thumbnailJpeg',
  );
  @override
  late final GeneratedColumn<Uint8List> thumbnailJpeg =
      GeneratedColumn<Uint8List>(
        'thumbnail_jpeg',
        aliasedName,
        false,
        type: DriftSqlType.blob,
        requiredDuringInsert: true,
      );
  static const VerificationMeta _diagnosticJpegMeta = const VerificationMeta(
    'diagnosticJpeg',
  );
  @override
  late final GeneratedColumn<Uint8List> diagnosticJpeg =
      GeneratedColumn<Uint8List>(
        'diagnostic_jpeg',
        aliasedName,
        true,
        type: DriftSqlType.blob,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    pipelineId,
    sampleIndex,
    thumbnailJpeg,
    diagnosticJpeg,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_reference_photos';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyReferencePhotoRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('pipeline_id')) {
      context.handle(
        _pipelineIdMeta,
        pipelineId.isAcceptableOrUnknown(data['pipeline_id']!, _pipelineIdMeta),
      );
    } else if (isInserting) {
      context.missing(_pipelineIdMeta);
    }
    if (data.containsKey('sample_index')) {
      context.handle(
        _sampleIndexMeta,
        sampleIndex.isAcceptableOrUnknown(
          data['sample_index']!,
          _sampleIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sampleIndexMeta);
    }
    if (data.containsKey('thumbnail_jpeg')) {
      context.handle(
        _thumbnailJpegMeta,
        thumbnailJpeg.isAcceptableOrUnknown(
          data['thumbnail_jpeg']!,
          _thumbnailJpegMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_thumbnailJpegMeta);
    }
    if (data.containsKey('diagnostic_jpeg')) {
      context.handle(
        _diagnosticJpegMeta,
        diagnosticJpeg.isAcceptableOrUnknown(
          data['diagnostic_jpeg']!,
          _diagnosticJpegMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, pipelineId, sampleIndex};
  @override
  KeyReferencePhotoRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyReferencePhotoRow(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      )!,
      pipelineId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}pipeline_id'],
      )!,
      sampleIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_index'],
      )!,
      thumbnailJpeg: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}thumbnail_jpeg'],
      )!,
      diagnosticJpeg: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}diagnostic_jpeg'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $KeyReferencePhotosTable createAlias(String alias) {
    return $KeyReferencePhotosTable(attachedDatabase, alias);
  }
}

class KeyReferencePhotoRow extends DataClass
    implements Insertable<KeyReferencePhotoRow> {
  final int profileId;
  final String pipelineId;
  final int sampleIndex;
  final Uint8List thumbnailJpeg;
  final Uint8List? diagnosticJpeg;
  final int createdAtMs;
  const KeyReferencePhotoRow({
    required this.profileId,
    required this.pipelineId,
    required this.sampleIndex,
    required this.thumbnailJpeg,
    this.diagnosticJpeg,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<int>(profileId);
    map['pipeline_id'] = Variable<String>(pipelineId);
    map['sample_index'] = Variable<int>(sampleIndex);
    map['thumbnail_jpeg'] = Variable<Uint8List>(thumbnailJpeg);
    if (!nullToAbsent || diagnosticJpeg != null) {
      map['diagnostic_jpeg'] = Variable<Uint8List>(diagnosticJpeg);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  KeyReferencePhotosCompanion toCompanion(bool nullToAbsent) {
    return KeyReferencePhotosCompanion(
      profileId: Value(profileId),
      pipelineId: Value(pipelineId),
      sampleIndex: Value(sampleIndex),
      thumbnailJpeg: Value(thumbnailJpeg),
      diagnosticJpeg: diagnosticJpeg == null && nullToAbsent
          ? const Value.absent()
          : Value(diagnosticJpeg),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory KeyReferencePhotoRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyReferencePhotoRow(
      profileId: serializer.fromJson<int>(json['profileId']),
      pipelineId: serializer.fromJson<String>(json['pipelineId']),
      sampleIndex: serializer.fromJson<int>(json['sampleIndex']),
      thumbnailJpeg: serializer.fromJson<Uint8List>(json['thumbnailJpeg']),
      diagnosticJpeg: serializer.fromJson<Uint8List?>(json['diagnosticJpeg']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<int>(profileId),
      'pipelineId': serializer.toJson<String>(pipelineId),
      'sampleIndex': serializer.toJson<int>(sampleIndex),
      'thumbnailJpeg': serializer.toJson<Uint8List>(thumbnailJpeg),
      'diagnosticJpeg': serializer.toJson<Uint8List?>(diagnosticJpeg),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  KeyReferencePhotoRow copyWith({
    int? profileId,
    String? pipelineId,
    int? sampleIndex,
    Uint8List? thumbnailJpeg,
    Value<Uint8List?> diagnosticJpeg = const Value.absent(),
    int? createdAtMs,
  }) => KeyReferencePhotoRow(
    profileId: profileId ?? this.profileId,
    pipelineId: pipelineId ?? this.pipelineId,
    sampleIndex: sampleIndex ?? this.sampleIndex,
    thumbnailJpeg: thumbnailJpeg ?? this.thumbnailJpeg,
    diagnosticJpeg: diagnosticJpeg.present
        ? diagnosticJpeg.value
        : this.diagnosticJpeg,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  KeyReferencePhotoRow copyWithCompanion(KeyReferencePhotosCompanion data) {
    return KeyReferencePhotoRow(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      pipelineId: data.pipelineId.present
          ? data.pipelineId.value
          : this.pipelineId,
      sampleIndex: data.sampleIndex.present
          ? data.sampleIndex.value
          : this.sampleIndex,
      thumbnailJpeg: data.thumbnailJpeg.present
          ? data.thumbnailJpeg.value
          : this.thumbnailJpeg,
      diagnosticJpeg: data.diagnosticJpeg.present
          ? data.diagnosticJpeg.value
          : this.diagnosticJpeg,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferencePhotoRow(')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('thumbnailJpeg: $thumbnailJpeg, ')
          ..write('diagnosticJpeg: $diagnosticJpeg, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    pipelineId,
    sampleIndex,
    $driftBlobEquality.hash(thumbnailJpeg),
    $driftBlobEquality.hash(diagnosticJpeg),
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyReferencePhotoRow &&
          other.profileId == this.profileId &&
          other.pipelineId == this.pipelineId &&
          other.sampleIndex == this.sampleIndex &&
          $driftBlobEquality.equals(other.thumbnailJpeg, this.thumbnailJpeg) &&
          $driftBlobEquality.equals(
            other.diagnosticJpeg,
            this.diagnosticJpeg,
          ) &&
          other.createdAtMs == this.createdAtMs);
}

class KeyReferencePhotosCompanion
    extends UpdateCompanion<KeyReferencePhotoRow> {
  final Value<int> profileId;
  final Value<String> pipelineId;
  final Value<int> sampleIndex;
  final Value<Uint8List> thumbnailJpeg;
  final Value<Uint8List?> diagnosticJpeg;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const KeyReferencePhotosCompanion({
    this.profileId = const Value.absent(),
    this.pipelineId = const Value.absent(),
    this.sampleIndex = const Value.absent(),
    this.thumbnailJpeg = const Value.absent(),
    this.diagnosticJpeg = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyReferencePhotosCompanion.insert({
    required int profileId,
    required String pipelineId,
    required int sampleIndex,
    required Uint8List thumbnailJpeg,
    this.diagnosticJpeg = const Value.absent(),
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       pipelineId = Value(pipelineId),
       sampleIndex = Value(sampleIndex),
       thumbnailJpeg = Value(thumbnailJpeg),
       createdAtMs = Value(createdAtMs);
  static Insertable<KeyReferencePhotoRow> custom({
    Expression<int>? profileId,
    Expression<String>? pipelineId,
    Expression<int>? sampleIndex,
    Expression<Uint8List>? thumbnailJpeg,
    Expression<Uint8List>? diagnosticJpeg,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (pipelineId != null) 'pipeline_id': pipelineId,
      if (sampleIndex != null) 'sample_index': sampleIndex,
      if (thumbnailJpeg != null) 'thumbnail_jpeg': thumbnailJpeg,
      if (diagnosticJpeg != null) 'diagnostic_jpeg': diagnosticJpeg,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyReferencePhotosCompanion copyWith({
    Value<int>? profileId,
    Value<String>? pipelineId,
    Value<int>? sampleIndex,
    Value<Uint8List>? thumbnailJpeg,
    Value<Uint8List?>? diagnosticJpeg,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return KeyReferencePhotosCompanion(
      profileId: profileId ?? this.profileId,
      pipelineId: pipelineId ?? this.pipelineId,
      sampleIndex: sampleIndex ?? this.sampleIndex,
      thumbnailJpeg: thumbnailJpeg ?? this.thumbnailJpeg,
      diagnosticJpeg: diagnosticJpeg ?? this.diagnosticJpeg,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (pipelineId.present) {
      map['pipeline_id'] = Variable<String>(pipelineId.value);
    }
    if (sampleIndex.present) {
      map['sample_index'] = Variable<int>(sampleIndex.value);
    }
    if (thumbnailJpeg.present) {
      map['thumbnail_jpeg'] = Variable<Uint8List>(thumbnailJpeg.value);
    }
    if (diagnosticJpeg.present) {
      map['diagnostic_jpeg'] = Variable<Uint8List>(diagnosticJpeg.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferencePhotosCompanion(')
          ..write('profileId: $profileId, ')
          ..write('pipelineId: $pipelineId, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('thumbnailJpeg: $thumbnailJpeg, ')
          ..write('diagnosticJpeg: $diagnosticJpeg, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyReferenceOriginalsTable extends KeyReferenceOriginals
    with TableInfo<$KeyReferenceOriginalsTable, KeyReferenceOriginalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyReferenceOriginalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _sampleIndexMeta = const VerificationMeta(
    'sampleIndex',
  );
  @override
  late final GeneratedColumn<int> sampleIndex = GeneratedColumn<int>(
    'sample_index',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('sample_index BETWEEN 0 AND 4'),
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _jpegMeta = const VerificationMeta('jpeg');
  @override
  late final GeneratedColumn<Uint8List> jpeg = GeneratedColumn<Uint8List>(
    'jpeg',
    aliasedName,
    false,
    type: DriftSqlType.blob,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _widthMeta = const VerificationMeta('width');
  @override
  late final GeneratedColumn<int> width = GeneratedColumn<int>(
    'width',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _heightMeta = const VerificationMeta('height');
  @override
  late final GeneratedColumn<int> height = GeneratedColumn<int>(
    'height',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _captureRegionMeta = const VerificationMeta(
    'captureRegion',
  );
  @override
  late final GeneratedColumn<String> captureRegion = GeneratedColumn<String>(
    'capture_region',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    profileId,
    sampleIndex,
    jpeg,
    width,
    height,
    captureRegion,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'key_reference_originals';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyReferenceOriginalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('sample_index')) {
      context.handle(
        _sampleIndexMeta,
        sampleIndex.isAcceptableOrUnknown(
          data['sample_index']!,
          _sampleIndexMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_sampleIndexMeta);
    }
    if (data.containsKey('jpeg')) {
      context.handle(
        _jpegMeta,
        jpeg.isAcceptableOrUnknown(data['jpeg']!, _jpegMeta),
      );
    } else if (isInserting) {
      context.missing(_jpegMeta);
    }
    if (data.containsKey('width')) {
      context.handle(
        _widthMeta,
        width.isAcceptableOrUnknown(data['width']!, _widthMeta),
      );
    } else if (isInserting) {
      context.missing(_widthMeta);
    }
    if (data.containsKey('height')) {
      context.handle(
        _heightMeta,
        height.isAcceptableOrUnknown(data['height']!, _heightMeta),
      );
    } else if (isInserting) {
      context.missing(_heightMeta);
    }
    if (data.containsKey('capture_region')) {
      context.handle(
        _captureRegionMeta,
        captureRegion.isAcceptableOrUnknown(
          data['capture_region']!,
          _captureRegionMeta,
        ),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {profileId, sampleIndex};
  @override
  KeyReferenceOriginalRow map(
    Map<String, dynamic> data, {
    String? tablePrefix,
  }) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyReferenceOriginalRow(
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      )!,
      sampleIndex: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_index'],
      )!,
      jpeg: attachedDatabase.typeMapping.read(
        DriftSqlType.blob,
        data['${effectivePrefix}jpeg'],
      )!,
      width: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}width'],
      )!,
      height: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}height'],
      )!,
      captureRegion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}capture_region'],
      ),
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $KeyReferenceOriginalsTable createAlias(String alias) {
    return $KeyReferenceOriginalsTable(attachedDatabase, alias);
  }
}

class KeyReferenceOriginalRow extends DataClass
    implements Insertable<KeyReferenceOriginalRow> {
  final int profileId;
  final int sampleIndex;
  final Uint8List jpeg;
  final int width;
  final int height;
  final String? captureRegion;
  final int createdAtMs;
  const KeyReferenceOriginalRow({
    required this.profileId,
    required this.sampleIndex,
    required this.jpeg,
    required this.width,
    required this.height,
    this.captureRegion,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['profile_id'] = Variable<int>(profileId);
    map['sample_index'] = Variable<int>(sampleIndex);
    map['jpeg'] = Variable<Uint8List>(jpeg);
    map['width'] = Variable<int>(width);
    map['height'] = Variable<int>(height);
    if (!nullToAbsent || captureRegion != null) {
      map['capture_region'] = Variable<String>(captureRegion);
    }
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  KeyReferenceOriginalsCompanion toCompanion(bool nullToAbsent) {
    return KeyReferenceOriginalsCompanion(
      profileId: Value(profileId),
      sampleIndex: Value(sampleIndex),
      jpeg: Value(jpeg),
      width: Value(width),
      height: Value(height),
      captureRegion: captureRegion == null && nullToAbsent
          ? const Value.absent()
          : Value(captureRegion),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory KeyReferenceOriginalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyReferenceOriginalRow(
      profileId: serializer.fromJson<int>(json['profileId']),
      sampleIndex: serializer.fromJson<int>(json['sampleIndex']),
      jpeg: serializer.fromJson<Uint8List>(json['jpeg']),
      width: serializer.fromJson<int>(json['width']),
      height: serializer.fromJson<int>(json['height']),
      captureRegion: serializer.fromJson<String?>(json['captureRegion']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'profileId': serializer.toJson<int>(profileId),
      'sampleIndex': serializer.toJson<int>(sampleIndex),
      'jpeg': serializer.toJson<Uint8List>(jpeg),
      'width': serializer.toJson<int>(width),
      'height': serializer.toJson<int>(height),
      'captureRegion': serializer.toJson<String?>(captureRegion),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  KeyReferenceOriginalRow copyWith({
    int? profileId,
    int? sampleIndex,
    Uint8List? jpeg,
    int? width,
    int? height,
    Value<String?> captureRegion = const Value.absent(),
    int? createdAtMs,
  }) => KeyReferenceOriginalRow(
    profileId: profileId ?? this.profileId,
    sampleIndex: sampleIndex ?? this.sampleIndex,
    jpeg: jpeg ?? this.jpeg,
    width: width ?? this.width,
    height: height ?? this.height,
    captureRegion: captureRegion.present
        ? captureRegion.value
        : this.captureRegion,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  KeyReferenceOriginalRow copyWithCompanion(
    KeyReferenceOriginalsCompanion data,
  ) {
    return KeyReferenceOriginalRow(
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      sampleIndex: data.sampleIndex.present
          ? data.sampleIndex.value
          : this.sampleIndex,
      jpeg: data.jpeg.present ? data.jpeg.value : this.jpeg,
      width: data.width.present ? data.width.value : this.width,
      height: data.height.present ? data.height.value : this.height,
      captureRegion: data.captureRegion.present
          ? data.captureRegion.value
          : this.captureRegion,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferenceOriginalRow(')
          ..write('profileId: $profileId, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('jpeg: $jpeg, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('captureRegion: $captureRegion, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    profileId,
    sampleIndex,
    $driftBlobEquality.hash(jpeg),
    width,
    height,
    captureRegion,
    createdAtMs,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyReferenceOriginalRow &&
          other.profileId == this.profileId &&
          other.sampleIndex == this.sampleIndex &&
          $driftBlobEquality.equals(other.jpeg, this.jpeg) &&
          other.width == this.width &&
          other.height == this.height &&
          other.captureRegion == this.captureRegion &&
          other.createdAtMs == this.createdAtMs);
}

class KeyReferenceOriginalsCompanion
    extends UpdateCompanion<KeyReferenceOriginalRow> {
  final Value<int> profileId;
  final Value<int> sampleIndex;
  final Value<Uint8List> jpeg;
  final Value<int> width;
  final Value<int> height;
  final Value<String?> captureRegion;
  final Value<int> createdAtMs;
  final Value<int> rowid;
  const KeyReferenceOriginalsCompanion({
    this.profileId = const Value.absent(),
    this.sampleIndex = const Value.absent(),
    this.jpeg = const Value.absent(),
    this.width = const Value.absent(),
    this.height = const Value.absent(),
    this.captureRegion = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyReferenceOriginalsCompanion.insert({
    required int profileId,
    required int sampleIndex,
    required Uint8List jpeg,
    required int width,
    required int height,
    this.captureRegion = const Value.absent(),
    required int createdAtMs,
    this.rowid = const Value.absent(),
  }) : profileId = Value(profileId),
       sampleIndex = Value(sampleIndex),
       jpeg = Value(jpeg),
       width = Value(width),
       height = Value(height),
       createdAtMs = Value(createdAtMs);
  static Insertable<KeyReferenceOriginalRow> custom({
    Expression<int>? profileId,
    Expression<int>? sampleIndex,
    Expression<Uint8List>? jpeg,
    Expression<int>? width,
    Expression<int>? height,
    Expression<String>? captureRegion,
    Expression<int>? createdAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (profileId != null) 'profile_id': profileId,
      if (sampleIndex != null) 'sample_index': sampleIndex,
      if (jpeg != null) 'jpeg': jpeg,
      if (width != null) 'width': width,
      if (height != null) 'height': height,
      if (captureRegion != null) 'capture_region': captureRegion,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyReferenceOriginalsCompanion copyWith({
    Value<int>? profileId,
    Value<int>? sampleIndex,
    Value<Uint8List>? jpeg,
    Value<int>? width,
    Value<int>? height,
    Value<String?>? captureRegion,
    Value<int>? createdAtMs,
    Value<int>? rowid,
  }) {
    return KeyReferenceOriginalsCompanion(
      profileId: profileId ?? this.profileId,
      sampleIndex: sampleIndex ?? this.sampleIndex,
      jpeg: jpeg ?? this.jpeg,
      width: width ?? this.width,
      height: height ?? this.height,
      captureRegion: captureRegion ?? this.captureRegion,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (sampleIndex.present) {
      map['sample_index'] = Variable<int>(sampleIndex.value);
    }
    if (jpeg.present) {
      map['jpeg'] = Variable<Uint8List>(jpeg.value);
    }
    if (width.present) {
      map['width'] = Variable<int>(width.value);
    }
    if (height.present) {
      map['height'] = Variable<int>(height.value);
    }
    if (captureRegion.present) {
      map['capture_region'] = Variable<String>(captureRegion.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyReferenceOriginalsCompanion(')
          ..write('profileId: $profileId, ')
          ..write('sampleIndex: $sampleIndex, ')
          ..write('jpeg: $jpeg, ')
          ..write('width: $width, ')
          ..write('height: $height, ')
          ..write('captureRegion: $captureRegion, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KeyringsTable extends Keyrings
    with TableInfo<$KeyringsTable, KeyringRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyringsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    check: () => const CustomExpression<bool>('length(trim(name)) > 0'),
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _colorValueMeta = const VerificationMeta(
    'colorValue',
  );
  @override
  late final GeneratedColumn<int> colorValue = GeneratedColumn<int>(
    'color_value',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sortOrderMeta = const VerificationMeta(
    'sortOrder',
  );
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
    'sort_order',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMsMeta = const VerificationMeta(
    'updatedAtMs',
  );
  @override
  late final GeneratedColumn<int> updatedAtMs = GeneratedColumn<int>(
    'updated_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    colorValue,
    sortOrder,
    createdAtMs,
    updatedAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'keyrings';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyringRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('color_value')) {
      context.handle(
        _colorValueMeta,
        colorValue.isAcceptableOrUnknown(data['color_value']!, _colorValueMeta),
      );
    }
    if (data.containsKey('sort_order')) {
      context.handle(
        _sortOrderMeta,
        sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    if (data.containsKey('updated_at_ms')) {
      context.handle(
        _updatedAtMsMeta,
        updatedAtMs.isAcceptableOrUnknown(
          data['updated_at_ms']!,
          _updatedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_updatedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  KeyringRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyringRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      colorValue: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}color_value'],
      ),
      sortOrder: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sort_order'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
      updatedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}updated_at_ms'],
      )!,
    );
  }

  @override
  $KeyringsTable createAlias(String alias) {
    return $KeyringsTable(attachedDatabase, alias);
  }
}

class KeyringRow extends DataClass implements Insertable<KeyringRow> {
  final int id;
  final String name;
  final int? colorValue;
  final int sortOrder;
  final int createdAtMs;
  final int updatedAtMs;
  const KeyringRow({
    required this.id,
    required this.name,
    this.colorValue,
    required this.sortOrder,
    required this.createdAtMs,
    required this.updatedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || colorValue != null) {
      map['color_value'] = Variable<int>(colorValue);
    }
    map['sort_order'] = Variable<int>(sortOrder);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    map['updated_at_ms'] = Variable<int>(updatedAtMs);
    return map;
  }

  KeyringsCompanion toCompanion(bool nullToAbsent) {
    return KeyringsCompanion(
      id: Value(id),
      name: Value(name),
      colorValue: colorValue == null && nullToAbsent
          ? const Value.absent()
          : Value(colorValue),
      sortOrder: Value(sortOrder),
      createdAtMs: Value(createdAtMs),
      updatedAtMs: Value(updatedAtMs),
    );
  }

  factory KeyringRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyringRow(
      id: serializer.fromJson<int>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      colorValue: serializer.fromJson<int?>(json['colorValue']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
      updatedAtMs: serializer.fromJson<int>(json['updatedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'name': serializer.toJson<String>(name),
      'colorValue': serializer.toJson<int?>(colorValue),
      'sortOrder': serializer.toJson<int>(sortOrder),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
      'updatedAtMs': serializer.toJson<int>(updatedAtMs),
    };
  }

  KeyringRow copyWith({
    int? id,
    String? name,
    Value<int?> colorValue = const Value.absent(),
    int? sortOrder,
    int? createdAtMs,
    int? updatedAtMs,
  }) => KeyringRow(
    id: id ?? this.id,
    name: name ?? this.name,
    colorValue: colorValue.present ? colorValue.value : this.colorValue,
    sortOrder: sortOrder ?? this.sortOrder,
    createdAtMs: createdAtMs ?? this.createdAtMs,
    updatedAtMs: updatedAtMs ?? this.updatedAtMs,
  );
  KeyringRow copyWithCompanion(KeyringsCompanion data) {
    return KeyringRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      colorValue: data.colorValue.present
          ? data.colorValue.value
          : this.colorValue,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
      updatedAtMs: data.updatedAtMs.present
          ? data.updatedAtMs.value
          : this.updatedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyringRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorValue: $colorValue, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, colorValue, sortOrder, createdAtMs, updatedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyringRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.colorValue == this.colorValue &&
          other.sortOrder == this.sortOrder &&
          other.createdAtMs == this.createdAtMs &&
          other.updatedAtMs == this.updatedAtMs);
}

class KeyringsCompanion extends UpdateCompanion<KeyringRow> {
  final Value<int> id;
  final Value<String> name;
  final Value<int?> colorValue;
  final Value<int> sortOrder;
  final Value<int> createdAtMs;
  final Value<int> updatedAtMs;
  const KeyringsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.colorValue = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.createdAtMs = const Value.absent(),
    this.updatedAtMs = const Value.absent(),
  });
  KeyringsCompanion.insert({
    this.id = const Value.absent(),
    required String name,
    this.colorValue = const Value.absent(),
    this.sortOrder = const Value.absent(),
    required int createdAtMs,
    required int updatedAtMs,
  }) : name = Value(name),
       createdAtMs = Value(createdAtMs),
       updatedAtMs = Value(updatedAtMs);
  static Insertable<KeyringRow> custom({
    Expression<int>? id,
    Expression<String>? name,
    Expression<int>? colorValue,
    Expression<int>? sortOrder,
    Expression<int>? createdAtMs,
    Expression<int>? updatedAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (colorValue != null) 'color_value': colorValue,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
      if (updatedAtMs != null) 'updated_at_ms': updatedAtMs,
    });
  }

  KeyringsCompanion copyWith({
    Value<int>? id,
    Value<String>? name,
    Value<int?>? colorValue,
    Value<int>? sortOrder,
    Value<int>? createdAtMs,
    Value<int>? updatedAtMs,
  }) {
    return KeyringsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      colorValue: colorValue ?? this.colorValue,
      sortOrder: sortOrder ?? this.sortOrder,
      createdAtMs: createdAtMs ?? this.createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (colorValue.present) {
      map['color_value'] = Variable<int>(colorValue.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    if (updatedAtMs.present) {
      map['updated_at_ms'] = Variable<int>(updatedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyringsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('colorValue: $colorValue, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('createdAtMs: $createdAtMs, ')
          ..write('updatedAtMs: $updatedAtMs')
          ..write(')'))
        .toString();
  }
}

class $KeyringMembersTable extends KeyringMembers
    with TableInfo<$KeyringMembersTable, KeyringMemberRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KeyringMembersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyringIdMeta = const VerificationMeta(
    'keyringId',
  );
  @override
  late final GeneratedColumn<int> keyringId = GeneratedColumn<int>(
    'keyring_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES keyrings (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _profileIdMeta = const VerificationMeta(
    'profileId',
  );
  @override
  late final GeneratedColumn<int> profileId = GeneratedColumn<int>(
    'profile_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES key_profiles (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _addedAtMsMeta = const VerificationMeta(
    'addedAtMs',
  );
  @override
  late final GeneratedColumn<int> addedAtMs = GeneratedColumn<int>(
    'added_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [keyringId, profileId, addedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'keyring_members';
  @override
  VerificationContext validateIntegrity(
    Insertable<KeyringMemberRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('keyring_id')) {
      context.handle(
        _keyringIdMeta,
        keyringId.isAcceptableOrUnknown(data['keyring_id']!, _keyringIdMeta),
      );
    } else if (isInserting) {
      context.missing(_keyringIdMeta);
    }
    if (data.containsKey('profile_id')) {
      context.handle(
        _profileIdMeta,
        profileId.isAcceptableOrUnknown(data['profile_id']!, _profileIdMeta),
      );
    } else if (isInserting) {
      context.missing(_profileIdMeta);
    }
    if (data.containsKey('added_at_ms')) {
      context.handle(
        _addedAtMsMeta,
        addedAtMs.isAcceptableOrUnknown(data['added_at_ms']!, _addedAtMsMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {keyringId, profileId};
  @override
  KeyringMemberRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KeyringMemberRow(
      keyringId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}keyring_id'],
      )!,
      profileId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}profile_id'],
      )!,
      addedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}added_at_ms'],
      )!,
    );
  }

  @override
  $KeyringMembersTable createAlias(String alias) {
    return $KeyringMembersTable(attachedDatabase, alias);
  }
}

class KeyringMemberRow extends DataClass
    implements Insertable<KeyringMemberRow> {
  final int keyringId;
  final int profileId;
  final int addedAtMs;
  const KeyringMemberRow({
    required this.keyringId,
    required this.profileId,
    required this.addedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['keyring_id'] = Variable<int>(keyringId);
    map['profile_id'] = Variable<int>(profileId);
    map['added_at_ms'] = Variable<int>(addedAtMs);
    return map;
  }

  KeyringMembersCompanion toCompanion(bool nullToAbsent) {
    return KeyringMembersCompanion(
      keyringId: Value(keyringId),
      profileId: Value(profileId),
      addedAtMs: Value(addedAtMs),
    );
  }

  factory KeyringMemberRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KeyringMemberRow(
      keyringId: serializer.fromJson<int>(json['keyringId']),
      profileId: serializer.fromJson<int>(json['profileId']),
      addedAtMs: serializer.fromJson<int>(json['addedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'keyringId': serializer.toJson<int>(keyringId),
      'profileId': serializer.toJson<int>(profileId),
      'addedAtMs': serializer.toJson<int>(addedAtMs),
    };
  }

  KeyringMemberRow copyWith({int? keyringId, int? profileId, int? addedAtMs}) =>
      KeyringMemberRow(
        keyringId: keyringId ?? this.keyringId,
        profileId: profileId ?? this.profileId,
        addedAtMs: addedAtMs ?? this.addedAtMs,
      );
  KeyringMemberRow copyWithCompanion(KeyringMembersCompanion data) {
    return KeyringMemberRow(
      keyringId: data.keyringId.present ? data.keyringId.value : this.keyringId,
      profileId: data.profileId.present ? data.profileId.value : this.profileId,
      addedAtMs: data.addedAtMs.present ? data.addedAtMs.value : this.addedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KeyringMemberRow(')
          ..write('keyringId: $keyringId, ')
          ..write('profileId: $profileId, ')
          ..write('addedAtMs: $addedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(keyringId, profileId, addedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KeyringMemberRow &&
          other.keyringId == this.keyringId &&
          other.profileId == this.profileId &&
          other.addedAtMs == this.addedAtMs);
}

class KeyringMembersCompanion extends UpdateCompanion<KeyringMemberRow> {
  final Value<int> keyringId;
  final Value<int> profileId;
  final Value<int> addedAtMs;
  final Value<int> rowid;
  const KeyringMembersCompanion({
    this.keyringId = const Value.absent(),
    this.profileId = const Value.absent(),
    this.addedAtMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KeyringMembersCompanion.insert({
    required int keyringId,
    required int profileId,
    required int addedAtMs,
    this.rowid = const Value.absent(),
  }) : keyringId = Value(keyringId),
       profileId = Value(profileId),
       addedAtMs = Value(addedAtMs);
  static Insertable<KeyringMemberRow> custom({
    Expression<int>? keyringId,
    Expression<int>? profileId,
    Expression<int>? addedAtMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (keyringId != null) 'keyring_id': keyringId,
      if (profileId != null) 'profile_id': profileId,
      if (addedAtMs != null) 'added_at_ms': addedAtMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KeyringMembersCompanion copyWith({
    Value<int>? keyringId,
    Value<int>? profileId,
    Value<int>? addedAtMs,
    Value<int>? rowid,
  }) {
    return KeyringMembersCompanion(
      keyringId: keyringId ?? this.keyringId,
      profileId: profileId ?? this.profileId,
      addedAtMs: addedAtMs ?? this.addedAtMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (keyringId.present) {
      map['keyring_id'] = Variable<int>(keyringId.value);
    }
    if (profileId.present) {
      map['profile_id'] = Variable<int>(profileId.value);
    }
    if (addedAtMs.present) {
      map['added_at_ms'] = Variable<int>(addedAtMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KeyringMembersCompanion(')
          ..write('keyringId: $keyringId, ')
          ..write('profileId: $profileId, ')
          ..write('addedAtMs: $addedAtMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppSettingsTable extends AppSettings
    with TableInfo<$AppSettingsTable, AppSettingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppSettingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  AppSettingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppSettingRow(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $AppSettingsTable createAlias(String alias) {
    return $AppSettingsTable(attachedDatabase, alias);
  }
}

class AppSettingRow extends DataClass implements Insertable<AppSettingRow> {
  final String key;
  final String value;
  const AppSettingRow({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  AppSettingsCompanion toCompanion(bool nullToAbsent) {
    return AppSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory AppSettingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppSettingRow(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  AppSettingRow copyWith({String? key, String? value}) =>
      AppSettingRow(key: key ?? this.key, value: value ?? this.value);
  AppSettingRow copyWithCompanion(AppSettingsCompanion data) {
    return AppSettingRow(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingRow(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppSettingRow &&
          other.key == this.key &&
          other.value == this.value);
}

class AppSettingsCompanion extends UpdateCompanion<AppSettingRow> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const AppSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AppSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<AppSettingRow> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AppSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return AppSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$KeyLibraryDatabase extends GeneratedDatabase {
  _$KeyLibraryDatabase(QueryExecutor e) : super(e);
  $KeyLibraryDatabaseManager get managers => $KeyLibraryDatabaseManager(this);
  late final $KeyProfilesTable keyProfiles = $KeyProfilesTable(this);
  late final $ProfileEmbeddingsTable profileEmbeddings =
      $ProfileEmbeddingsTable(this);
  late final $KeyReferenceSamplesTable keyReferenceSamples =
      $KeyReferenceSamplesTable(this);
  late final $ScanHistoryEntriesTable scanHistoryEntries =
      $ScanHistoryEntriesTable(this);
  late final $KeyReferencePhotosTable keyReferencePhotos =
      $KeyReferencePhotosTable(this);
  late final $KeyReferenceOriginalsTable keyReferenceOriginals =
      $KeyReferenceOriginalsTable(this);
  late final $KeyringsTable keyrings = $KeyringsTable(this);
  late final $KeyringMembersTable keyringMembers = $KeyringMembersTable(this);
  late final $AppSettingsTable appSettings = $AppSettingsTable(this);
  late final Index ixEmbeddingsSearch = Index(
    'ix_embeddings_search',
    'CREATE INDEX ix_embeddings_search ON profile_embeddings (pipeline_id, dimensions, profile_id)',
  );
  late final Index uxReferenceSamplesLookup = Index(
    'ux_reference_samples_lookup',
    'CREATE UNIQUE INDEX ux_reference_samples_lookup ON key_reference_samples (profile_id, pipeline_id, dimensions, sample_index)',
  );
  late final Index ixScanHistoryCreated = Index(
    'ix_scan_history_created',
    'CREATE INDEX ix_scan_history_created ON scan_history (created_at_ms)',
  );
  late final Index ixKeyringMembersProfile = Index(
    'ix_keyring_members_profile',
    'CREATE INDEX ix_keyring_members_profile ON keyring_members (profile_id)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    keyProfiles,
    profileEmbeddings,
    keyReferenceSamples,
    scanHistoryEntries,
    keyReferencePhotos,
    keyReferenceOriginals,
    keyrings,
    keyringMembers,
    appSettings,
    ixEmbeddingsSearch,
    uxReferenceSamplesLookup,
    ixScanHistoryCreated,
    ixKeyringMembersProfile,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('profile_embeddings', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('key_reference_samples', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('scan_history', kind: UpdateKind.update)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('key_reference_photos', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('key_reference_originals', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'keyrings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('keyring_members', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'key_profiles',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('keyring_members', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$KeyProfilesTableCreateCompanionBuilder =
    KeyProfilesCompanion Function({
      Value<int?> id,
      required String keywayCode,
      Value<String?> manufacturer,
      Value<String> notes,
      Value<int?> colorValue,
      Value<String> keyType,
      required int createdAtMs,
      required int updatedAtMs,
    });
typedef $$KeyProfilesTableUpdateCompanionBuilder =
    KeyProfilesCompanion Function({
      Value<int?> id,
      Value<String> keywayCode,
      Value<String?> manufacturer,
      Value<String> notes,
      Value<int?> colorValue,
      Value<String> keyType,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
    });

final class $$KeyProfilesTableReferences
    extends
        BaseReferences<_$KeyLibraryDatabase, $KeyProfilesTable, KeyProfileRow> {
  $$KeyProfilesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$ProfileEmbeddingsTable, List<ProfileEmbeddingRow>>
  _profileEmbeddingsRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.profileEmbeddings,
        aliasName: 'key_profiles__id__profile_embeddings__profile_id',
      );

  $$ProfileEmbeddingsTableProcessedTableManager get profileEmbeddingsRefs {
    final manager = $$ProfileEmbeddingsTableTableManager(
      $_db,
      $_db.profileEmbeddings,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(
      _profileEmbeddingsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $KeyReferenceSamplesTable,
    List<KeyReferenceSampleRow>
  >
  _keyReferenceSamplesRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.keyReferenceSamples,
        aliasName: 'key_profiles__id__key_reference_samples__profile_id',
      );

  $$KeyReferenceSamplesTableProcessedTableManager get keyReferenceSamplesRefs {
    final manager = $$KeyReferenceSamplesTableTableManager(
      $_db,
      $_db.keyReferenceSamples,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(
      _keyReferenceSamplesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$ScanHistoryEntriesTable, List<ScanHistoryRow>>
  _scanHistoryEntriesRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.scanHistoryEntries,
        aliasName: 'key_profiles__id__scan_history__profile_id',
      );

  $$ScanHistoryEntriesTableProcessedTableManager get scanHistoryEntriesRefs {
    final manager = $$ScanHistoryEntriesTableTableManager(
      $_db,
      $_db.scanHistoryEntries,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(
      _scanHistoryEntriesRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $KeyReferencePhotosTable,
    List<KeyReferencePhotoRow>
  >
  _keyReferencePhotosRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.keyReferencePhotos,
        aliasName: 'key_profiles__id__key_reference_photos__profile_id',
      );

  $$KeyReferencePhotosTableProcessedTableManager get keyReferencePhotosRefs {
    final manager = $$KeyReferencePhotosTableTableManager(
      $_db,
      $_db.keyReferencePhotos,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(
      _keyReferencePhotosRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<
    $KeyReferenceOriginalsTable,
    List<KeyReferenceOriginalRow>
  >
  _keyReferenceOriginalsRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.keyReferenceOriginals,
        aliasName: 'key_profiles__id__key_reference_originals__profile_id',
      );

  $$KeyReferenceOriginalsTableProcessedTableManager
  get keyReferenceOriginalsRefs {
    final manager = $$KeyReferenceOriginalsTableTableManager(
      $_db,
      $_db.keyReferenceOriginals,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(
      _keyReferenceOriginalsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$KeyringMembersTable, List<KeyringMemberRow>>
  _keyringMembersRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.keyringMembers,
        aliasName: 'key_profiles__id__keyring_members__profile_id',
      );

  $$KeyringMembersTableProcessedTableManager get keyringMembersRefs {
    final manager = $$KeyringMembersTableTableManager(
      $_db,
      $_db.keyringMembers,
    ).filter((f) => f.profileId.id.sqlEquals($_itemColumn<int>('id')));

    final cache = $_typedResult.readTableOrNull(_keyringMembersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$KeyProfilesTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyProfilesTable> {
  $$KeyProfilesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get manufacturer => $composableBuilder(
    column: $table.manufacturer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keyType => $composableBuilder(
    column: $table.keyType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> profileEmbeddingsRefs(
    Expression<bool> Function($$ProfileEmbeddingsTableFilterComposer f) f,
  ) {
    final $$ProfileEmbeddingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.profileEmbeddings,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ProfileEmbeddingsTableFilterComposer(
            $db: $db,
            $table: $db.profileEmbeddings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> keyReferenceSamplesRefs(
    Expression<bool> Function($$KeyReferenceSamplesTableFilterComposer f) f,
  ) {
    final $$KeyReferenceSamplesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyReferenceSamples,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyReferenceSamplesTableFilterComposer(
            $db: $db,
            $table: $db.keyReferenceSamples,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> scanHistoryEntriesRefs(
    Expression<bool> Function($$ScanHistoryEntriesTableFilterComposer f) f,
  ) {
    final $$ScanHistoryEntriesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.scanHistoryEntries,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ScanHistoryEntriesTableFilterComposer(
            $db: $db,
            $table: $db.scanHistoryEntries,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> keyReferencePhotosRefs(
    Expression<bool> Function($$KeyReferencePhotosTableFilterComposer f) f,
  ) {
    final $$KeyReferencePhotosTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyReferencePhotos,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyReferencePhotosTableFilterComposer(
            $db: $db,
            $table: $db.keyReferencePhotos,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> keyReferenceOriginalsRefs(
    Expression<bool> Function($$KeyReferenceOriginalsTableFilterComposer f) f,
  ) {
    final $$KeyReferenceOriginalsTableFilterComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.keyReferenceOriginals,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$KeyReferenceOriginalsTableFilterComposer(
                $db: $db,
                $table: $db.keyReferenceOriginals,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<bool> keyringMembersRefs(
    Expression<bool> Function($$KeyringMembersTableFilterComposer f) f,
  ) {
    final $$KeyringMembersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyringMembers,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringMembersTableFilterComposer(
            $db: $db,
            $table: $db.keyringMembers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$KeyProfilesTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyProfilesTable> {
  $$KeyProfilesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get manufacturer => $composableBuilder(
    column: $table.manufacturer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get notes => $composableBuilder(
    column: $table.notes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keyType => $composableBuilder(
    column: $table.keyType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyProfilesTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyProfilesTable> {
  $$KeyProfilesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get manufacturer => $composableBuilder(
    column: $table.manufacturer,
    builder: (column) => column,
  );

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<String> get keyType =>
      $composableBuilder(column: $table.keyType, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  Expression<T> profileEmbeddingsRefs<T extends Object>(
    Expression<T> Function($$ProfileEmbeddingsTableAnnotationComposer a) f,
  ) {
    final $$ProfileEmbeddingsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.profileEmbeddings,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ProfileEmbeddingsTableAnnotationComposer(
                $db: $db,
                $table: $db.profileEmbeddings,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> keyReferenceSamplesRefs<T extends Object>(
    Expression<T> Function($$KeyReferenceSamplesTableAnnotationComposer a) f,
  ) {
    final $$KeyReferenceSamplesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.keyReferenceSamples,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$KeyReferenceSamplesTableAnnotationComposer(
                $db: $db,
                $table: $db.keyReferenceSamples,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> scanHistoryEntriesRefs<T extends Object>(
    Expression<T> Function($$ScanHistoryEntriesTableAnnotationComposer a) f,
  ) {
    final $$ScanHistoryEntriesTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.scanHistoryEntries,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$ScanHistoryEntriesTableAnnotationComposer(
                $db: $db,
                $table: $db.scanHistoryEntries,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> keyReferencePhotosRefs<T extends Object>(
    Expression<T> Function($$KeyReferencePhotosTableAnnotationComposer a) f,
  ) {
    final $$KeyReferencePhotosTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.keyReferencePhotos,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$KeyReferencePhotosTableAnnotationComposer(
                $db: $db,
                $table: $db.keyReferencePhotos,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> keyReferenceOriginalsRefs<T extends Object>(
    Expression<T> Function($$KeyReferenceOriginalsTableAnnotationComposer a) f,
  ) {
    final $$KeyReferenceOriginalsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.keyReferenceOriginals,
          getReferencedColumn: (t) => t.profileId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$KeyReferenceOriginalsTableAnnotationComposer(
                $db: $db,
                $table: $db.keyReferenceOriginals,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }

  Expression<T> keyringMembersRefs<T extends Object>(
    Expression<T> Function($$KeyringMembersTableAnnotationComposer a) f,
  ) {
    final $$KeyringMembersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyringMembers,
      getReferencedColumn: (t) => t.profileId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringMembersTableAnnotationComposer(
            $db: $db,
            $table: $db.keyringMembers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$KeyProfilesTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyProfilesTable,
          KeyProfileRow,
          $$KeyProfilesTableFilterComposer,
          $$KeyProfilesTableOrderingComposer,
          $$KeyProfilesTableAnnotationComposer,
          $$KeyProfilesTableCreateCompanionBuilder,
          $$KeyProfilesTableUpdateCompanionBuilder,
          (KeyProfileRow, $$KeyProfilesTableReferences),
          KeyProfileRow,
          PrefetchHooks Function({
            bool profileEmbeddingsRefs,
            bool keyReferenceSamplesRefs,
            bool scanHistoryEntriesRefs,
            bool keyReferencePhotosRefs,
            bool keyReferenceOriginalsRefs,
            bool keyringMembersRefs,
          })
        > {
  $$KeyProfilesTableTableManager(
    _$KeyLibraryDatabase db,
    $KeyProfilesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyProfilesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyProfilesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyProfilesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                Value<String> keywayCode = const Value.absent(),
                Value<String?> manufacturer = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<String> keyType = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => KeyProfilesCompanion(
                id: id,
                keywayCode: keywayCode,
                manufacturer: manufacturer,
                notes: notes,
                colorValue: colorValue,
                keyType: keyType,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int?> id = const Value.absent(),
                required String keywayCode,
                Value<String?> manufacturer = const Value.absent(),
                Value<String> notes = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<String> keyType = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
              }) => KeyProfilesCompanion.insert(
                id: id,
                keywayCode: keywayCode,
                manufacturer: manufacturer,
                notes: notes,
                colorValue: colorValue,
                keyType: keyType,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyProfilesTable, KeyProfileRow>(table),
                  $$KeyProfilesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({
                profileEmbeddingsRefs = false,
                keyReferenceSamplesRefs = false,
                scanHistoryEntriesRefs = false,
                keyReferencePhotosRefs = false,
                keyReferenceOriginalsRefs = false,
                keyringMembersRefs = false,
              }) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (profileEmbeddingsRefs) db.profileEmbeddings,
                    if (keyReferenceSamplesRefs) db.keyReferenceSamples,
                    if (scanHistoryEntriesRefs) db.scanHistoryEntries,
                    if (keyReferencePhotosRefs) db.keyReferencePhotos,
                    if (keyReferenceOriginalsRefs) db.keyReferenceOriginals,
                    if (keyringMembersRefs) db.keyringMembers,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (profileEmbeddingsRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          ProfileEmbeddingRow,
                          $ProfileEmbeddingsTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._profileEmbeddingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).profileEmbeddingsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                      if (keyReferenceSamplesRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          KeyReferenceSampleRow,
                          $KeyReferenceSamplesTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._keyReferenceSamplesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).keyReferenceSamplesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                      if (scanHistoryEntriesRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          ScanHistoryRow,
                          $ScanHistoryEntriesTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._scanHistoryEntriesRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).scanHistoryEntriesRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                      if (keyReferencePhotosRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          KeyReferencePhotoRow,
                          $KeyReferencePhotosTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._keyReferencePhotosRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).keyReferencePhotosRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                      if (keyReferenceOriginalsRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          KeyReferenceOriginalRow,
                          $KeyReferenceOriginalsTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._keyReferenceOriginalsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).keyReferenceOriginalsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                      if (keyringMembersRefs)
                        await $_getPrefetchedDataByColumns<
                          KeyProfileRow,
                          $KeyProfilesTable,
                          KeyringMemberRow,
                          $KeyringMembersTable
                        >(
                          currentTable: table,
                          referencedTable: $$KeyProfilesTableReferences
                              ._keyringMembersRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$KeyProfilesTableReferences(
                                db,
                                table,
                                p0,
                              ).keyringMembersRefs,
                          currentColumn: 'id',
                          referencedColumn: 'profile_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$KeyProfilesTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyProfilesTable,
      KeyProfileRow,
      $$KeyProfilesTableFilterComposer,
      $$KeyProfilesTableOrderingComposer,
      $$KeyProfilesTableAnnotationComposer,
      $$KeyProfilesTableCreateCompanionBuilder,
      $$KeyProfilesTableUpdateCompanionBuilder,
      (KeyProfileRow, $$KeyProfilesTableReferences),
      KeyProfileRow,
      PrefetchHooks Function({
        bool profileEmbeddingsRefs,
        bool keyReferenceSamplesRefs,
        bool scanHistoryEntriesRefs,
        bool keyReferencePhotosRefs,
        bool keyReferenceOriginalsRefs,
        bool keyringMembersRefs,
      })
    >;
typedef $$ProfileEmbeddingsTableCreateCompanionBuilder =
    ProfileEmbeddingsCompanion Function({
      required int profileId,
      required String pipelineId,
      required int dimensions,
      required int sampleCount,
      required Uint8List vector,
      Value<int> rowid,
    });
typedef $$ProfileEmbeddingsTableUpdateCompanionBuilder =
    ProfileEmbeddingsCompanion Function({
      Value<int> profileId,
      Value<String> pipelineId,
      Value<int> dimensions,
      Value<int> sampleCount,
      Value<Uint8List> vector,
      Value<int> rowid,
    });

final class $$ProfileEmbeddingsTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $ProfileEmbeddingsTable,
          ProfileEmbeddingRow
        > {
  $$ProfileEmbeddingsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) => db
      .keyProfiles
      .createAlias('profile_embeddings__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<int>('profile_id')!;

    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ProfileEmbeddingsTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $ProfileEmbeddingsTable> {
  $$ProfileEmbeddingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get vector => $composableBuilder(
    column: $table.vector,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProfileEmbeddingsTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $ProfileEmbeddingsTable> {
  $$ProfileEmbeddingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get vector => $composableBuilder(
    column: $table.vector,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProfileEmbeddingsTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $ProfileEmbeddingsTable> {
  $$ProfileEmbeddingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sampleCount => $composableBuilder(
    column: $table.sampleCount,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get vector =>
      $composableBuilder(column: $table.vector, builder: (column) => column);

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ProfileEmbeddingsTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $ProfileEmbeddingsTable,
          ProfileEmbeddingRow,
          $$ProfileEmbeddingsTableFilterComposer,
          $$ProfileEmbeddingsTableOrderingComposer,
          $$ProfileEmbeddingsTableAnnotationComposer,
          $$ProfileEmbeddingsTableCreateCompanionBuilder,
          $$ProfileEmbeddingsTableUpdateCompanionBuilder,
          (ProfileEmbeddingRow, $$ProfileEmbeddingsTableReferences),
          ProfileEmbeddingRow,
          PrefetchHooks Function({bool profileId})
        > {
  $$ProfileEmbeddingsTableTableManager(
    _$KeyLibraryDatabase db,
    $ProfileEmbeddingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProfileEmbeddingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProfileEmbeddingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProfileEmbeddingsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> profileId = const Value.absent(),
                Value<String> pipelineId = const Value.absent(),
                Value<int> dimensions = const Value.absent(),
                Value<int> sampleCount = const Value.absent(),
                Value<Uint8List> vector = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProfileEmbeddingsCompanion(
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleCount: sampleCount,
                vector: vector,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int profileId,
                required String pipelineId,
                required int dimensions,
                required int sampleCount,
                required Uint8List vector,
                Value<int> rowid = const Value.absent(),
              }) => ProfileEmbeddingsCompanion.insert(
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleCount: sampleCount,
                vector: vector,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProfileEmbeddingsTable, ProfileEmbeddingRow>(
                    table,
                  ),
                  $$ProfileEmbeddingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable:
                                    $$ProfileEmbeddingsTableReferences
                                        ._profileIdTable(db),
                                referencedColumn:
                                    $$ProfileEmbeddingsTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ProfileEmbeddingsTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $ProfileEmbeddingsTable,
      ProfileEmbeddingRow,
      $$ProfileEmbeddingsTableFilterComposer,
      $$ProfileEmbeddingsTableOrderingComposer,
      $$ProfileEmbeddingsTableAnnotationComposer,
      $$ProfileEmbeddingsTableCreateCompanionBuilder,
      $$ProfileEmbeddingsTableUpdateCompanionBuilder,
      (ProfileEmbeddingRow, $$ProfileEmbeddingsTableReferences),
      ProfileEmbeddingRow,
      PrefetchHooks Function({bool profileId})
    >;
typedef $$KeyReferenceSamplesTableCreateCompanionBuilder =
    KeyReferenceSamplesCompanion Function({
      Value<int> id,
      required int profileId,
      required String pipelineId,
      required int dimensions,
      required int sampleIndex,
      required Uint8List vector,
      required int createdAtMs,
    });
typedef $$KeyReferenceSamplesTableUpdateCompanionBuilder =
    KeyReferenceSamplesCompanion Function({
      Value<int> id,
      Value<int> profileId,
      Value<String> pipelineId,
      Value<int> dimensions,
      Value<int> sampleIndex,
      Value<Uint8List> vector,
      Value<int> createdAtMs,
    });

final class $$KeyReferenceSamplesTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $KeyReferenceSamplesTable,
          KeyReferenceSampleRow
        > {
  $$KeyReferenceSamplesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) => db
      .keyProfiles
      .createAlias('key_reference_samples__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<int>('profile_id')!;

    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$KeyReferenceSamplesTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceSamplesTable> {
  $$KeyReferenceSamplesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get vector => $composableBuilder(
    column: $table.vector,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceSamplesTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceSamplesTable> {
  $$KeyReferenceSamplesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get vector => $composableBuilder(
    column: $table.vector,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceSamplesTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceSamplesTable> {
  $$KeyReferenceSamplesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get dimensions => $composableBuilder(
    column: $table.dimensions,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get vector =>
      $composableBuilder(column: $table.vector, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceSamplesTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyReferenceSamplesTable,
          KeyReferenceSampleRow,
          $$KeyReferenceSamplesTableFilterComposer,
          $$KeyReferenceSamplesTableOrderingComposer,
          $$KeyReferenceSamplesTableAnnotationComposer,
          $$KeyReferenceSamplesTableCreateCompanionBuilder,
          $$KeyReferenceSamplesTableUpdateCompanionBuilder,
          (KeyReferenceSampleRow, $$KeyReferenceSamplesTableReferences),
          KeyReferenceSampleRow,
          PrefetchHooks Function({bool profileId})
        > {
  $$KeyReferenceSamplesTableTableManager(
    _$KeyLibraryDatabase db,
    $KeyReferenceSamplesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyReferenceSamplesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyReferenceSamplesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$KeyReferenceSamplesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> profileId = const Value.absent(),
                Value<String> pipelineId = const Value.absent(),
                Value<int> dimensions = const Value.absent(),
                Value<int> sampleIndex = const Value.absent(),
                Value<Uint8List> vector = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
              }) => KeyReferenceSamplesCompanion(
                id: id,
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleIndex: sampleIndex,
                vector: vector,
                createdAtMs: createdAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int profileId,
                required String pipelineId,
                required int dimensions,
                required int sampleIndex,
                required Uint8List vector,
                required int createdAtMs,
              }) => KeyReferenceSamplesCompanion.insert(
                id: id,
                profileId: profileId,
                pipelineId: pipelineId,
                dimensions: dimensions,
                sampleIndex: sampleIndex,
                vector: vector,
                createdAtMs: createdAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyReferenceSamplesTable, KeyReferenceSampleRow>(
                    table,
                  ),
                  $$KeyReferenceSamplesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable:
                                    $$KeyReferenceSamplesTableReferences
                                        ._profileIdTable(db),
                                referencedColumn:
                                    $$KeyReferenceSamplesTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$KeyReferenceSamplesTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyReferenceSamplesTable,
      KeyReferenceSampleRow,
      $$KeyReferenceSamplesTableFilterComposer,
      $$KeyReferenceSamplesTableOrderingComposer,
      $$KeyReferenceSamplesTableAnnotationComposer,
      $$KeyReferenceSamplesTableCreateCompanionBuilder,
      $$KeyReferenceSamplesTableUpdateCompanionBuilder,
      (KeyReferenceSampleRow, $$KeyReferenceSamplesTableReferences),
      KeyReferenceSampleRow,
      PrefetchHooks Function({bool profileId})
    >;
typedef $$ScanHistoryEntriesTableCreateCompanionBuilder =
    ScanHistoryEntriesCompanion Function({
      Value<int> id,
      required int createdAtMs,
      required String kind,
      Value<int?> profileId,
      Value<String?> keywayCode,
      Value<String?> resultLabel,
      Value<double?> similarity,
      required String pipelineId,
      required Uint8List thumbnailJpeg,
      Value<Uint8List?> diagnosticJpeg,
    });
typedef $$ScanHistoryEntriesTableUpdateCompanionBuilder =
    ScanHistoryEntriesCompanion Function({
      Value<int> id,
      Value<int> createdAtMs,
      Value<String> kind,
      Value<int?> profileId,
      Value<String?> keywayCode,
      Value<String?> resultLabel,
      Value<double?> similarity,
      Value<String> pipelineId,
      Value<Uint8List> thumbnailJpeg,
      Value<Uint8List?> diagnosticJpeg,
    });

final class $$ScanHistoryEntriesTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $ScanHistoryEntriesTable,
          ScanHistoryRow
        > {
  $$ScanHistoryEntriesTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) =>
      db.keyProfiles.createAlias('scan_history__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager? get profileId {
    final $_column = $_itemColumn<int>('profile_id');
    if ($_column == null) return null;
    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$ScanHistoryEntriesTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $ScanHistoryEntriesTable> {
  $$ScanHistoryEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get resultLabel => $composableBuilder(
    column: $table.resultLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get similarity => $composableBuilder(
    column: $table.similarity,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScanHistoryEntriesTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $ScanHistoryEntriesTable> {
  $$ScanHistoryEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get resultLabel => $composableBuilder(
    column: $table.resultLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get similarity => $composableBuilder(
    column: $table.similarity,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScanHistoryEntriesTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $ScanHistoryEntriesTable> {
  $$ScanHistoryEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get keywayCode => $composableBuilder(
    column: $table.keywayCode,
    builder: (column) => column,
  );

  GeneratedColumn<String> get resultLabel => $composableBuilder(
    column: $table.resultLabel,
    builder: (column) => column,
  );

  GeneratedColumn<double> get similarity => $composableBuilder(
    column: $table.similarity,
    builder: (column) => column,
  );

  GeneratedColumn<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => column,
  );

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$ScanHistoryEntriesTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $ScanHistoryEntriesTable,
          ScanHistoryRow,
          $$ScanHistoryEntriesTableFilterComposer,
          $$ScanHistoryEntriesTableOrderingComposer,
          $$ScanHistoryEntriesTableAnnotationComposer,
          $$ScanHistoryEntriesTableCreateCompanionBuilder,
          $$ScanHistoryEntriesTableUpdateCompanionBuilder,
          (ScanHistoryRow, $$ScanHistoryEntriesTableReferences),
          ScanHistoryRow,
          PrefetchHooks Function({bool profileId})
        > {
  $$ScanHistoryEntriesTableTableManager(
    _$KeyLibraryDatabase db,
    $ScanHistoryEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ScanHistoryEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ScanHistoryEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ScanHistoryEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int?> profileId = const Value.absent(),
                Value<String?> keywayCode = const Value.absent(),
                Value<String?> resultLabel = const Value.absent(),
                Value<double?> similarity = const Value.absent(),
                Value<String> pipelineId = const Value.absent(),
                Value<Uint8List> thumbnailJpeg = const Value.absent(),
                Value<Uint8List?> diagnosticJpeg = const Value.absent(),
              }) => ScanHistoryEntriesCompanion(
                id: id,
                createdAtMs: createdAtMs,
                kind: kind,
                profileId: profileId,
                keywayCode: keywayCode,
                resultLabel: resultLabel,
                similarity: similarity,
                pipelineId: pipelineId,
                thumbnailJpeg: thumbnailJpeg,
                diagnosticJpeg: diagnosticJpeg,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int createdAtMs,
                required String kind,
                Value<int?> profileId = const Value.absent(),
                Value<String?> keywayCode = const Value.absent(),
                Value<String?> resultLabel = const Value.absent(),
                Value<double?> similarity = const Value.absent(),
                required String pipelineId,
                required Uint8List thumbnailJpeg,
                Value<Uint8List?> diagnosticJpeg = const Value.absent(),
              }) => ScanHistoryEntriesCompanion.insert(
                id: id,
                createdAtMs: createdAtMs,
                kind: kind,
                profileId: profileId,
                keywayCode: keywayCode,
                resultLabel: resultLabel,
                similarity: similarity,
                pipelineId: pipelineId,
                thumbnailJpeg: thumbnailJpeg,
                diagnosticJpeg: diagnosticJpeg,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ScanHistoryEntriesTable, ScanHistoryRow>(table),
                  $$ScanHistoryEntriesTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable:
                                    $$ScanHistoryEntriesTableReferences
                                        ._profileIdTable(db),
                                referencedColumn:
                                    $$ScanHistoryEntriesTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$ScanHistoryEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $ScanHistoryEntriesTable,
      ScanHistoryRow,
      $$ScanHistoryEntriesTableFilterComposer,
      $$ScanHistoryEntriesTableOrderingComposer,
      $$ScanHistoryEntriesTableAnnotationComposer,
      $$ScanHistoryEntriesTableCreateCompanionBuilder,
      $$ScanHistoryEntriesTableUpdateCompanionBuilder,
      (ScanHistoryRow, $$ScanHistoryEntriesTableReferences),
      ScanHistoryRow,
      PrefetchHooks Function({bool profileId})
    >;
typedef $$KeyReferencePhotosTableCreateCompanionBuilder =
    KeyReferencePhotosCompanion Function({
      required int profileId,
      required String pipelineId,
      required int sampleIndex,
      required Uint8List thumbnailJpeg,
      Value<Uint8List?> diagnosticJpeg,
      required int createdAtMs,
      Value<int> rowid,
    });
typedef $$KeyReferencePhotosTableUpdateCompanionBuilder =
    KeyReferencePhotosCompanion Function({
      Value<int> profileId,
      Value<String> pipelineId,
      Value<int> sampleIndex,
      Value<Uint8List> thumbnailJpeg,
      Value<Uint8List?> diagnosticJpeg,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

final class $$KeyReferencePhotosTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $KeyReferencePhotosTable,
          KeyReferencePhotoRow
        > {
  $$KeyReferencePhotosTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) => db
      .keyProfiles
      .createAlias('key_reference_photos__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<int>('profile_id')!;

    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$KeyReferencePhotosTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferencePhotosTable> {
  $$KeyReferencePhotosTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferencePhotosTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferencePhotosTable> {
  $$KeyReferencePhotosTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferencePhotosTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferencePhotosTable> {
  $$KeyReferencePhotosTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get pipelineId => $composableBuilder(
    column: $table.pipelineId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get thumbnailJpeg => $composableBuilder(
    column: $table.thumbnailJpeg,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get diagnosticJpeg => $composableBuilder(
    column: $table.diagnosticJpeg,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferencePhotosTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyReferencePhotosTable,
          KeyReferencePhotoRow,
          $$KeyReferencePhotosTableFilterComposer,
          $$KeyReferencePhotosTableOrderingComposer,
          $$KeyReferencePhotosTableAnnotationComposer,
          $$KeyReferencePhotosTableCreateCompanionBuilder,
          $$KeyReferencePhotosTableUpdateCompanionBuilder,
          (KeyReferencePhotoRow, $$KeyReferencePhotosTableReferences),
          KeyReferencePhotoRow,
          PrefetchHooks Function({bool profileId})
        > {
  $$KeyReferencePhotosTableTableManager(
    _$KeyLibraryDatabase db,
    $KeyReferencePhotosTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyReferencePhotosTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyReferencePhotosTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyReferencePhotosTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> profileId = const Value.absent(),
                Value<String> pipelineId = const Value.absent(),
                Value<int> sampleIndex = const Value.absent(),
                Value<Uint8List> thumbnailJpeg = const Value.absent(),
                Value<Uint8List?> diagnosticJpeg = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyReferencePhotosCompanion(
                profileId: profileId,
                pipelineId: pipelineId,
                sampleIndex: sampleIndex,
                thumbnailJpeg: thumbnailJpeg,
                diagnosticJpeg: diagnosticJpeg,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int profileId,
                required String pipelineId,
                required int sampleIndex,
                required Uint8List thumbnailJpeg,
                Value<Uint8List?> diagnosticJpeg = const Value.absent(),
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => KeyReferencePhotosCompanion.insert(
                profileId: profileId,
                pipelineId: pipelineId,
                sampleIndex: sampleIndex,
                thumbnailJpeg: thumbnailJpeg,
                diagnosticJpeg: diagnosticJpeg,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyReferencePhotosTable, KeyReferencePhotoRow>(
                    table,
                  ),
                  $$KeyReferencePhotosTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable:
                                    $$KeyReferencePhotosTableReferences
                                        ._profileIdTable(db),
                                referencedColumn:
                                    $$KeyReferencePhotosTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$KeyReferencePhotosTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyReferencePhotosTable,
      KeyReferencePhotoRow,
      $$KeyReferencePhotosTableFilterComposer,
      $$KeyReferencePhotosTableOrderingComposer,
      $$KeyReferencePhotosTableAnnotationComposer,
      $$KeyReferencePhotosTableCreateCompanionBuilder,
      $$KeyReferencePhotosTableUpdateCompanionBuilder,
      (KeyReferencePhotoRow, $$KeyReferencePhotosTableReferences),
      KeyReferencePhotoRow,
      PrefetchHooks Function({bool profileId})
    >;
typedef $$KeyReferenceOriginalsTableCreateCompanionBuilder =
    KeyReferenceOriginalsCompanion Function({
      required int profileId,
      required int sampleIndex,
      required Uint8List jpeg,
      required int width,
      required int height,
      Value<String?> captureRegion,
      required int createdAtMs,
      Value<int> rowid,
    });
typedef $$KeyReferenceOriginalsTableUpdateCompanionBuilder =
    KeyReferenceOriginalsCompanion Function({
      Value<int> profileId,
      Value<int> sampleIndex,
      Value<Uint8List> jpeg,
      Value<int> width,
      Value<int> height,
      Value<String?> captureRegion,
      Value<int> createdAtMs,
      Value<int> rowid,
    });

final class $$KeyReferenceOriginalsTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $KeyReferenceOriginalsTable,
          KeyReferenceOriginalRow
        > {
  $$KeyReferenceOriginalsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) => db
      .keyProfiles
      .createAlias('key_reference_originals__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<int>('profile_id')!;

    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$KeyReferenceOriginalsTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceOriginalsTable> {
  $$KeyReferenceOriginalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<Uint8List> get jpeg => $composableBuilder(
    column: $table.jpeg,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get captureRegion => $composableBuilder(
    column: $table.captureRegion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceOriginalsTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceOriginalsTable> {
  $$KeyReferenceOriginalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<Uint8List> get jpeg => $composableBuilder(
    column: $table.jpeg,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get width => $composableBuilder(
    column: $table.width,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get height => $composableBuilder(
    column: $table.height,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get captureRegion => $composableBuilder(
    column: $table.captureRegion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceOriginalsTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyReferenceOriginalsTable> {
  $$KeyReferenceOriginalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get sampleIndex => $composableBuilder(
    column: $table.sampleIndex,
    builder: (column) => column,
  );

  GeneratedColumn<Uint8List> get jpeg =>
      $composableBuilder(column: $table.jpeg, builder: (column) => column);

  GeneratedColumn<int> get width =>
      $composableBuilder(column: $table.width, builder: (column) => column);

  GeneratedColumn<int> get height =>
      $composableBuilder(column: $table.height, builder: (column) => column);

  GeneratedColumn<String> get captureRegion => $composableBuilder(
    column: $table.captureRegion,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyReferenceOriginalsTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyReferenceOriginalsTable,
          KeyReferenceOriginalRow,
          $$KeyReferenceOriginalsTableFilterComposer,
          $$KeyReferenceOriginalsTableOrderingComposer,
          $$KeyReferenceOriginalsTableAnnotationComposer,
          $$KeyReferenceOriginalsTableCreateCompanionBuilder,
          $$KeyReferenceOriginalsTableUpdateCompanionBuilder,
          (KeyReferenceOriginalRow, $$KeyReferenceOriginalsTableReferences),
          KeyReferenceOriginalRow,
          PrefetchHooks Function({bool profileId})
        > {
  $$KeyReferenceOriginalsTableTableManager(
    _$KeyLibraryDatabase db,
    $KeyReferenceOriginalsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyReferenceOriginalsTableFilterComposer(
                $db: db,
                $table: table,
              ),
          createOrderingComposer: () =>
              $$KeyReferenceOriginalsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$KeyReferenceOriginalsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<int> profileId = const Value.absent(),
                Value<int> sampleIndex = const Value.absent(),
                Value<Uint8List> jpeg = const Value.absent(),
                Value<int> width = const Value.absent(),
                Value<int> height = const Value.absent(),
                Value<String?> captureRegion = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyReferenceOriginalsCompanion(
                profileId: profileId,
                sampleIndex: sampleIndex,
                jpeg: jpeg,
                width: width,
                height: height,
                captureRegion: captureRegion,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int profileId,
                required int sampleIndex,
                required Uint8List jpeg,
                required int width,
                required int height,
                Value<String?> captureRegion = const Value.absent(),
                required int createdAtMs,
                Value<int> rowid = const Value.absent(),
              }) => KeyReferenceOriginalsCompanion.insert(
                profileId: profileId,
                sampleIndex: sampleIndex,
                jpeg: jpeg,
                width: width,
                height: height,
                captureRegion: captureRegion,
                createdAtMs: createdAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $KeyReferenceOriginalsTable,
                    KeyReferenceOriginalRow
                  >(table),
                  $$KeyReferenceOriginalsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable:
                                    $$KeyReferenceOriginalsTableReferences
                                        ._profileIdTable(db),
                                referencedColumn:
                                    $$KeyReferenceOriginalsTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$KeyReferenceOriginalsTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyReferenceOriginalsTable,
      KeyReferenceOriginalRow,
      $$KeyReferenceOriginalsTableFilterComposer,
      $$KeyReferenceOriginalsTableOrderingComposer,
      $$KeyReferenceOriginalsTableAnnotationComposer,
      $$KeyReferenceOriginalsTableCreateCompanionBuilder,
      $$KeyReferenceOriginalsTableUpdateCompanionBuilder,
      (KeyReferenceOriginalRow, $$KeyReferenceOriginalsTableReferences),
      KeyReferenceOriginalRow,
      PrefetchHooks Function({bool profileId})
    >;
typedef $$KeyringsTableCreateCompanionBuilder =
    KeyringsCompanion Function({
      Value<int> id,
      required String name,
      Value<int?> colorValue,
      Value<int> sortOrder,
      required int createdAtMs,
      required int updatedAtMs,
    });
typedef $$KeyringsTableUpdateCompanionBuilder =
    KeyringsCompanion Function({
      Value<int> id,
      Value<String> name,
      Value<int?> colorValue,
      Value<int> sortOrder,
      Value<int> createdAtMs,
      Value<int> updatedAtMs,
    });

final class $$KeyringsTableReferences
    extends BaseReferences<_$KeyLibraryDatabase, $KeyringsTable, KeyringRow> {
  $$KeyringsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$KeyringMembersTable, List<KeyringMemberRow>>
  _keyringMembersRefsTable(_$KeyLibraryDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.keyringMembers,
        aliasName: 'keyrings__id__keyring_members__keyring_id',
      );

  $$KeyringMembersTableProcessedTableManager get keyringMembersRefs {
    final manager = $$KeyringMembersTableTableManager(
      $_db,
      $_db.keyringMembers,
    ).filter((f) => f.keyringId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_keyringMembersRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$KeyringsTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringsTable> {
  $$KeyringsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> keyringMembersRefs(
    Expression<bool> Function($$KeyringMembersTableFilterComposer f) f,
  ) {
    final $$KeyringMembersTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyringMembers,
      getReferencedColumn: (t) => t.keyringId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringMembersTableFilterComposer(
            $db: $db,
            $table: $db.keyringMembers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$KeyringsTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringsTable> {
  $$KeyringsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sortOrder => $composableBuilder(
    column: $table.sortOrder,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KeyringsTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringsTable> {
  $$KeyringsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get colorValue => $composableBuilder(
    column: $table.colorValue,
    builder: (column) => column,
  );

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get updatedAtMs => $composableBuilder(
    column: $table.updatedAtMs,
    builder: (column) => column,
  );

  Expression<T> keyringMembersRefs<T extends Object>(
    Expression<T> Function($$KeyringMembersTableAnnotationComposer a) f,
  ) {
    final $$KeyringMembersTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.keyringMembers,
      getReferencedColumn: (t) => t.keyringId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringMembersTableAnnotationComposer(
            $db: $db,
            $table: $db.keyringMembers,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$KeyringsTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyringsTable,
          KeyringRow,
          $$KeyringsTableFilterComposer,
          $$KeyringsTableOrderingComposer,
          $$KeyringsTableAnnotationComposer,
          $$KeyringsTableCreateCompanionBuilder,
          $$KeyringsTableUpdateCompanionBuilder,
          (KeyringRow, $$KeyringsTableReferences),
          KeyringRow,
          PrefetchHooks Function({bool keyringMembersRefs})
        > {
  $$KeyringsTableTableManager(_$KeyLibraryDatabase db, $KeyringsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyringsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyringsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyringsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int?> colorValue = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
                Value<int> updatedAtMs = const Value.absent(),
              }) => KeyringsCompanion(
                id: id,
                name: name,
                colorValue: colorValue,
                sortOrder: sortOrder,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String name,
                Value<int?> colorValue = const Value.absent(),
                Value<int> sortOrder = const Value.absent(),
                required int createdAtMs,
                required int updatedAtMs,
              }) => KeyringsCompanion.insert(
                id: id,
                name: name,
                colorValue: colorValue,
                sortOrder: sortOrder,
                createdAtMs: createdAtMs,
                updatedAtMs: updatedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyringsTable, KeyringRow>(table),
                  $$KeyringsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({keyringMembersRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (keyringMembersRefs) db.keyringMembers,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (keyringMembersRefs)
                    await $_getPrefetchedDataByColumns<
                      KeyringRow,
                      $KeyringsTable,
                      KeyringMemberRow,
                      $KeyringMembersTable
                    >(
                      currentTable: table,
                      referencedTable: $$KeyringsTableReferences
                          ._keyringMembersRefsTable(db),
                      managerFromTypedResult: (p0) => $$KeyringsTableReferences(
                        db,
                        table,
                        p0,
                      ).keyringMembersRefs,
                      currentColumn: 'id',
                      referencedColumn: 'keyring_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$KeyringsTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyringsTable,
      KeyringRow,
      $$KeyringsTableFilterComposer,
      $$KeyringsTableOrderingComposer,
      $$KeyringsTableAnnotationComposer,
      $$KeyringsTableCreateCompanionBuilder,
      $$KeyringsTableUpdateCompanionBuilder,
      (KeyringRow, $$KeyringsTableReferences),
      KeyringRow,
      PrefetchHooks Function({bool keyringMembersRefs})
    >;
typedef $$KeyringMembersTableCreateCompanionBuilder =
    KeyringMembersCompanion Function({
      required int keyringId,
      required int profileId,
      required int addedAtMs,
      Value<int> rowid,
    });
typedef $$KeyringMembersTableUpdateCompanionBuilder =
    KeyringMembersCompanion Function({
      Value<int> keyringId,
      Value<int> profileId,
      Value<int> addedAtMs,
      Value<int> rowid,
    });

final class $$KeyringMembersTableReferences
    extends
        BaseReferences<
          _$KeyLibraryDatabase,
          $KeyringMembersTable,
          KeyringMemberRow
        > {
  $$KeyringMembersTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $KeyringsTable _keyringIdTable(_$KeyLibraryDatabase db) =>
      db.keyrings.createAlias('keyring_members__keyring_id__keyrings__id');

  $$KeyringsTableProcessedTableManager get keyringId {
    final $_column = $_itemColumn<int>('keyring_id')!;

    final manager = $$KeyringsTableTableManager(
      $_db,
      $_db.keyrings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_keyringIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }

  static $KeyProfilesTable _profileIdTable(_$KeyLibraryDatabase db) => db
      .keyProfiles
      .createAlias('keyring_members__profile_id__key_profiles__id');

  $$KeyProfilesTableProcessedTableManager get profileId {
    final $_column = $_itemColumn<int>('profile_id')!;

    final manager = $$KeyProfilesTableTableManager(
      $_db,
      $_db.keyProfiles,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_profileIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$KeyringMembersTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringMembersTable> {
  $$KeyringMembersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get addedAtMs => $composableBuilder(
    column: $table.addedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  $$KeyringsTableFilterComposer get keyringId {
    final $$KeyringsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keyringId,
      referencedTable: $db.keyrings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringsTableFilterComposer(
            $db: $db,
            $table: $db.keyrings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$KeyProfilesTableFilterComposer get profileId {
    final $$KeyProfilesTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableFilterComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyringMembersTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringMembersTable> {
  $$KeyringMembersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get addedAtMs => $composableBuilder(
    column: $table.addedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  $$KeyringsTableOrderingComposer get keyringId {
    final $$KeyringsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keyringId,
      referencedTable: $db.keyrings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringsTableOrderingComposer(
            $db: $db,
            $table: $db.keyrings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$KeyProfilesTableOrderingComposer get profileId {
    final $$KeyProfilesTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableOrderingComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyringMembersTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $KeyringMembersTable> {
  $$KeyringMembersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get addedAtMs =>
      $composableBuilder(column: $table.addedAtMs, builder: (column) => column);

  $$KeyringsTableAnnotationComposer get keyringId {
    final $$KeyringsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.keyringId,
      referencedTable: $db.keyrings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyringsTableAnnotationComposer(
            $db: $db,
            $table: $db.keyrings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }

  $$KeyProfilesTableAnnotationComposer get profileId {
    final $$KeyProfilesTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.profileId,
      referencedTable: $db.keyProfiles,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$KeyProfilesTableAnnotationComposer(
            $db: $db,
            $table: $db.keyProfiles,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$KeyringMembersTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $KeyringMembersTable,
          KeyringMemberRow,
          $$KeyringMembersTableFilterComposer,
          $$KeyringMembersTableOrderingComposer,
          $$KeyringMembersTableAnnotationComposer,
          $$KeyringMembersTableCreateCompanionBuilder,
          $$KeyringMembersTableUpdateCompanionBuilder,
          (KeyringMemberRow, $$KeyringMembersTableReferences),
          KeyringMemberRow,
          PrefetchHooks Function({bool keyringId, bool profileId})
        > {
  $$KeyringMembersTableTableManager(
    _$KeyLibraryDatabase db,
    $KeyringMembersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KeyringMembersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KeyringMembersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KeyringMembersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> keyringId = const Value.absent(),
                Value<int> profileId = const Value.absent(),
                Value<int> addedAtMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => KeyringMembersCompanion(
                keyringId: keyringId,
                profileId: profileId,
                addedAtMs: addedAtMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int keyringId,
                required int profileId,
                required int addedAtMs,
                Value<int> rowid = const Value.absent(),
              }) => KeyringMembersCompanion.insert(
                keyringId: keyringId,
                profileId: profileId,
                addedAtMs: addedAtMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KeyringMembersTable, KeyringMemberRow>(table),
                  $$KeyringMembersTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({keyringId = false, profileId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (keyringId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.keyringId,
                                referencedTable: $$KeyringMembersTableReferences
                                    ._keyringIdTable(db),
                                referencedColumn:
                                    $$KeyringMembersTableReferences
                                        ._keyringIdTable(db)
                                        .id,
                              )
                              as T;
                    }
                    if (profileId) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.profileId,
                                referencedTable: $$KeyringMembersTableReferences
                                    ._profileIdTable(db),
                                referencedColumn:
                                    $$KeyringMembersTableReferences
                                        ._profileIdTable(db)
                                        .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$KeyringMembersTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $KeyringMembersTable,
      KeyringMemberRow,
      $$KeyringMembersTableFilterComposer,
      $$KeyringMembersTableOrderingComposer,
      $$KeyringMembersTableAnnotationComposer,
      $$KeyringMembersTableCreateCompanionBuilder,
      $$KeyringMembersTableUpdateCompanionBuilder,
      (KeyringMemberRow, $$KeyringMembersTableReferences),
      KeyringMemberRow,
      PrefetchHooks Function({bool keyringId, bool profileId})
    >;
typedef $$AppSettingsTableCreateCompanionBuilder =
    AppSettingsCompanion Function({
      required String key,
      required String value,
      Value<int> rowid,
    });
typedef $$AppSettingsTableUpdateCompanionBuilder =
    AppSettingsCompanion Function({
      Value<String> key,
      Value<String> value,
      Value<int> rowid,
    });

class $$AppSettingsTableFilterComposer
    extends Composer<_$KeyLibraryDatabase, $AppSettingsTable> {
  $$AppSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppSettingsTableOrderingComposer
    extends Composer<_$KeyLibraryDatabase, $AppSettingsTable> {
  $$AppSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppSettingsTableAnnotationComposer
    extends Composer<_$KeyLibraryDatabase, $AppSettingsTable> {
  $$AppSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$AppSettingsTableTableManager
    extends
        RootTableManager<
          _$KeyLibraryDatabase,
          $AppSettingsTable,
          AppSettingRow,
          $$AppSettingsTableFilterComposer,
          $$AppSettingsTableOrderingComposer,
          $$AppSettingsTableAnnotationComposer,
          $$AppSettingsTableCreateCompanionBuilder,
          $$AppSettingsTableUpdateCompanionBuilder,
          (
            AppSettingRow,
            BaseReferences<
              _$KeyLibraryDatabase,
              $AppSettingsTable,
              AppSettingRow
            >,
          ),
          AppSettingRow,
          PrefetchHooks Function()
        > {
  $$AppSettingsTableTableManager(
    _$KeyLibraryDatabase db,
    $AppSettingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> key = const Value.absent(),
                Value<String> value = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => AppSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppSettingsTable, AppSettingRow>(table),
                  BaseReferences<
                    _$KeyLibraryDatabase,
                    $AppSettingsTable,
                    AppSettingRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$KeyLibraryDatabase,
      $AppSettingsTable,
      AppSettingRow,
      $$AppSettingsTableFilterComposer,
      $$AppSettingsTableOrderingComposer,
      $$AppSettingsTableAnnotationComposer,
      $$AppSettingsTableCreateCompanionBuilder,
      $$AppSettingsTableUpdateCompanionBuilder,
      (
        AppSettingRow,
        BaseReferences<_$KeyLibraryDatabase, $AppSettingsTable, AppSettingRow>,
      ),
      AppSettingRow,
      PrefetchHooks Function()
    >;

class $KeyLibraryDatabaseManager {
  final _$KeyLibraryDatabase _db;
  $KeyLibraryDatabaseManager(this._db);
  $$KeyProfilesTableTableManager get keyProfiles =>
      $$KeyProfilesTableTableManager(_db, _db.keyProfiles);
  $$ProfileEmbeddingsTableTableManager get profileEmbeddings =>
      $$ProfileEmbeddingsTableTableManager(_db, _db.profileEmbeddings);
  $$KeyReferenceSamplesTableTableManager get keyReferenceSamples =>
      $$KeyReferenceSamplesTableTableManager(_db, _db.keyReferenceSamples);
  $$ScanHistoryEntriesTableTableManager get scanHistoryEntries =>
      $$ScanHistoryEntriesTableTableManager(_db, _db.scanHistoryEntries);
  $$KeyReferencePhotosTableTableManager get keyReferencePhotos =>
      $$KeyReferencePhotosTableTableManager(_db, _db.keyReferencePhotos);
  $$KeyReferenceOriginalsTableTableManager get keyReferenceOriginals =>
      $$KeyReferenceOriginalsTableTableManager(_db, _db.keyReferenceOriginals);
  $$KeyringsTableTableManager get keyrings =>
      $$KeyringsTableTableManager(_db, _db.keyrings);
  $$KeyringMembersTableTableManager get keyringMembers =>
      $$KeyringMembersTableTableManager(_db, _db.keyringMembers);
  $$AppSettingsTableTableManager get appSettings =>
      $$AppSettingsTableTableManager(_db, _db.appSettings);
}
