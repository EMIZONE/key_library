import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../../data/repositories/float32_blob_codec.dart';
import '../../domain/models/capture_region.dart';
import '../../domain/models/catalog_snapshot.dart';
import '../../domain/models/key_profile.dart';
import '../../domain/models/key_type.dart';
import '../../domain/models/keyring.dart';
import '../../domain/models/scan_history_entry.dart';
import '../../domain/models/teeth_profile.dart';
import '../../domain/ports/key_profile_repository.dart';
import '../../domain/ports/scan_history_repository.dart';
import '../ml/pipeline_config.dart';
import '../ml/teeth_profile_chart.dart';

class BackupSummary {
  const BackupSummary({
    required this.profiles,
    required this.keyrings,
    required this.history,
  });

  final int profiles;
  final int keyrings;
  final int history;
}

/// Portable gzip-compressed JSON backup of the catalog (keys, keyrings,
/// memberships, descriptors, photos and scan history). Settings, PIN and
/// colour/theme preferences are intentionally excluded.
class BackupService {
  const BackupService({
    required KeyProfileRepository repository,
    required ScanHistoryRepository historyRepository,
  }) : _repository = repository,
       _historyRepository = historyRepository;

  static const String format = 'key-library-backup';
  static const int version = 2;
  static const Set<int> supportedVersions = <int>{1, 2};

  final KeyProfileRepository _repository;
  final ScanHistoryRepository _historyRepository;

  Future<Uint8List> exportBackupBytes() async {
    final snapshot = await _repository.exportCatalogSnapshot();
    final history = await _historyRepository.exportAll();
    final charts = <Map<String, Object?>>[];
    for (final sample in snapshot.samples) {
      if (sample.pipelineId != PipelineContract.pipelineId ||
          sample.vector.length < 16) {
        continue;
      }
      try {
        final png = await renderTeethProfileChartPng(
          TeethProfile.fromDescriptor(sample.vector),
        );
        charts.add(<String, Object?>{
          'profileId': sample.profileId,
          'pipelineId': sample.pipelineId,
          'sampleIndex': sample.sampleIndex,
          'png': base64Encode(png),
        });
      } on Object {
        // Chart snapshots are diagnostic evidence; never block the backup.
      }
    }
    final data = <String, Object?>{
      'format': format,
      'version': version,
      'exportedAtMs': DateTime.now().toUtc().millisecondsSinceEpoch,
      'keyrings': <Map<String, Object?>>[
        for (final keyring in snapshot.keyrings)
          <String, Object?>{
            'id': keyring.id,
            'name': keyring.name,
            'colorValue': keyring.colorValue,
            'sortOrder': keyring.sortOrder,
            'createdAtMs': keyring.createdAtMs,
            'updatedAtMs': keyring.updatedAtMs,
          },
      ],
      'profiles': <Map<String, Object?>>[
        for (final profile in snapshot.profiles)
          <String, Object?>{
            'id': profile.id,
            'keywayCode': profile.keywayCode,
            'manufacturer': profile.manufacturer,
            'notes': profile.notes,
            'colorValue': profile.colorValue,
            'keyType': profile.keyType.name,
            'createdAtMs': profile.createdAtMs,
            'updatedAtMs': profile.updatedAtMs,
          },
      ],
      'memberships': <String, Object?>{
        for (final entry in snapshot.memberships.entries)
          '${entry.key}': entry.value.toList()..sort(),
      },
      'embeddings': <Map<String, Object?>>[
        for (final embedding in snapshot.embeddings)
          <String, Object?>{
            'profileId': embedding.profileId,
            'pipelineId': embedding.pipelineId,
            'dimensions': embedding.dimensions,
            'sampleCount': embedding.sampleCount,
            'vector': base64Encode(Float32BlobCodec.encode(embedding.vector)),
          },
      ],
      'samples': <Map<String, Object?>>[
        for (final sample in snapshot.samples)
          <String, Object?>{
            'profileId': sample.profileId,
            'pipelineId': sample.pipelineId,
            'dimensions': sample.dimensions,
            'sampleIndex': sample.sampleIndex,
            'vector': base64Encode(Float32BlobCodec.encode(sample.vector)),
            'createdAtMs': sample.createdAtMs,
          },
      ],
      'photos': <Map<String, Object?>>[
        for (final photo in snapshot.photos)
          <String, Object?>{
            'profileId': photo.profileId,
            'pipelineId': photo.pipelineId,
            'sampleIndex': photo.sampleIndex,
            'thumbnailJpeg': base64Encode(photo.thumbnailJpeg),
            'diagnosticJpeg': photo.diagnosticJpeg == null
                ? null
                : base64Encode(photo.diagnosticJpeg!),
            'createdAtMs': photo.createdAtMs,
          },
      ],
      'originals': <Map<String, Object?>>[
        for (final original in snapshot.originals)
          <String, Object?>{
            'profileId': original.profileId,
            'sampleIndex': original.sampleIndex,
            'jpeg': base64Encode(original.jpegBytes),
            'width': original.width,
            'height': original.height,
            'captureRegion': original.captureRegion?.toJsonString(),
            'createdAtMs': original.createdAtMs,
          },
      ],
      'charts': charts,
      'history': <Map<String, Object?>>[
        for (final entry in history)
          <String, Object?>{
            'createdAtMs': entry.createdAtMs,
            'kind': entry.kind.name,
            'profileId': entry.profileId,
            'keywayCode': entry.keywayCode,
            'resultLabel': entry.resultLabel,
            'similarity': entry.similarity,
            'pipelineId': entry.pipelineId,
            'thumbnailJpeg': base64Encode(entry.thumbnailJpeg),
            'diagnosticJpeg': entry.diagnosticJpeg == null
                ? null
                : base64Encode(entry.diagnosticJpeg!),
          },
      ],
    };
    final encoded = utf8.encode(jsonEncode(data));
    return Uint8List.fromList(gzip.encode(encoded));
  }

  Future<BackupSummary> importBackupBytes(Uint8List bytes) async {
    final Map<String, Object?> root;
    try {
      final decoded = jsonDecode(utf8.decode(gzip.decode(bytes)));
      if (decoded is! Map) throw const FormatException('Not an object.');
      root = decoded.cast<String, Object?>();
    } on Object {
      throw const FormatException('Invalid backup file.');
    }
    if (root['format'] != format ||
        root['version'] is! int ||
        !supportedVersions.contains(root['version'])) {
      throw const FormatException('Unsupported backup format.');
    }
    try {
      final snapshot = _snapshotFromJson(root);
      final history = _historyFromJson(root['history']);
      await _repository.replaceCatalogSnapshot(snapshot);
      await _historyRepository.replaceAll(history);
      return BackupSummary(
        profiles: snapshot.profiles.length,
        keyrings: snapshot.keyrings.length,
        history: history.length,
      );
    } on FormatException {
      rethrow;
    } on Object {
      throw const FormatException('Invalid backup file.');
    }
  }

  static CatalogSnapshot _snapshotFromJson(Map<String, Object?> root) {
    final keyrings = <Keyring>[];
    for (final raw in _list(root['keyrings'])) {
      final map = _map(raw);
      keyrings.add(
        Keyring(
          id: _int(map['id']),
          name: _string(map['name']),
          colorValue: _nullableInt(map['colorValue']),
          sortOrder: _nullableInt(map['sortOrder']) ?? 0,
          createdAtMs: _int(map['createdAtMs']),
          updatedAtMs: _int(map['updatedAtMs']),
        ),
      );
    }
    final profiles = <KeyProfile>[];
    for (final raw in _list(root['profiles'])) {
      final map = _map(raw);
      profiles.add(
        KeyProfile(
          id: _int(map['id']),
          keywayCode: _string(map['keywayCode']),
          manufacturer: map['manufacturer'] as String?,
          notes: (map['notes'] as String?) ?? '',
          colorValue: _nullableInt(map['colorValue']),
          keyType: KeyType.fromName(map['keyType'] as String?),
          createdAtMs: _int(map['createdAtMs']),
          updatedAtMs: _int(map['updatedAtMs']),
        ),
      );
    }
    final memberships = <int, Set<int>>{};
    final rawMemberships = root['memberships'];
    if (rawMemberships is Map) {
      for (final entry in rawMemberships.entries) {
        final profileId = int.tryParse('${entry.key}');
        if (profileId == null) continue;
        final ids = <int>{};
        if (entry.value is List) {
          for (final raw in entry.value as List) {
            final id = _nullableInt(raw);
            if (id != null) ids.add(id);
          }
        }
        if (ids.isNotEmpty) memberships[profileId] = ids;
      }
    }
    final embeddings = <SnapshotEmbedding>[];
    for (final raw in _list(root['embeddings'])) {
      final map = _map(raw);
      final dimensions = _int(map['dimensions']);
      embeddings.add(
        SnapshotEmbedding(
          profileId: _int(map['profileId']),
          pipelineId: _string(map['pipelineId']),
          dimensions: dimensions,
          sampleCount: _int(map['sampleCount']),
          vector: Float32BlobCodec.decode(
            base64Decode(_string(map['vector'])),
            expectedDimensions: dimensions,
          ),
        ),
      );
    }
    final samples = <SnapshotReferenceSample>[];
    for (final raw in _list(root['samples'])) {
      final map = _map(raw);
      final dimensions = _int(map['dimensions']);
      samples.add(
        SnapshotReferenceSample(
          profileId: _int(map['profileId']),
          pipelineId: _string(map['pipelineId']),
          dimensions: dimensions,
          sampleIndex: _int(map['sampleIndex']),
          vector: Float32BlobCodec.decode(
            base64Decode(_string(map['vector'])),
            expectedDimensions: dimensions,
          ),
          createdAtMs: _int(map['createdAtMs']),
        ),
      );
    }
    final photos = <SnapshotReferencePhoto>[];
    for (final raw in _list(root['photos'])) {
      final map = _map(raw);
      final diagnostic = map['diagnosticJpeg'];
      photos.add(
        SnapshotReferencePhoto(
          profileId: _int(map['profileId']),
          pipelineId: _string(map['pipelineId']),
          sampleIndex: _int(map['sampleIndex']),
          thumbnailJpeg: base64Decode(_string(map['thumbnailJpeg'])),
          diagnosticJpeg: diagnostic == null
              ? null
              : base64Decode(_string(diagnostic)),
          createdAtMs: _int(map['createdAtMs']),
        ),
      );
    }
    final originals = <SnapshotReferenceOriginal>[];
    for (final raw in _list(root['originals'])) {
      final map = _map(raw);
      originals.add(
        SnapshotReferenceOriginal(
          profileId: _int(map['profileId']),
          sampleIndex: _int(map['sampleIndex']),
          jpegBytes: base64Decode(_string(map['jpeg'])),
          width: _int(map['width']),
          height: _int(map['height']),
          captureRegion: CaptureRegion.fromJsonString(
            map['captureRegion'] as String?,
          ),
          createdAtMs: _int(map['createdAtMs']),
        ),
      );
    }
    return CatalogSnapshot(
      profiles: profiles,
      keyrings: keyrings,
      memberships: memberships,
      embeddings: embeddings,
      samples: samples,
      photos: photos,
      originals: originals,
    );
  }

  static List<ScanHistoryEntry> _historyFromJson(Object? raw) {
    final entries = <ScanHistoryEntry>[];
    for (final item in _list(raw)) {
      final map = _map(item);
      final kindName = _string(map['kind']);
      final kind = ScanHistoryKind.values.firstWhere(
        (value) => value.name == kindName,
        orElse: () => ScanHistoryKind.identify,
      );
      final diagnostic = map['diagnosticJpeg'];
      entries.add(
        ScanHistoryEntry(
          createdAtMs: _int(map['createdAtMs']),
          kind: kind,
          profileId: _nullableInt(map['profileId']),
          keywayCode: map['keywayCode'] as String?,
          resultLabel: map['resultLabel'] as String?,
          similarity: (map['similarity'] as num?)?.toDouble(),
          pipelineId: _string(map['pipelineId']),
          thumbnailJpeg: base64Decode(_string(map['thumbnailJpeg'])),
          diagnosticJpeg: diagnostic == null
              ? null
              : base64Decode(_string(diagnostic)),
        ),
      );
    }
    return entries;
  }

  static List<Object?> _list(Object? value) =>
      value is List ? value.cast<Object?>() : const <Object?>[];

  static Map<String, Object?> _map(Object? value) {
    if (value is Map) return value.cast<String, Object?>();
    throw const FormatException('Expected an object.');
  }

  static String _string(Object? value) {
    if (value is String) return value;
    throw const FormatException('Expected a string.');
  }

  static int _int(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    throw const FormatException('Expected an integer.');
  }

  static int? _nullableInt(Object? value) {
    if (value == null) return null;
    return _int(value);
  }
}
