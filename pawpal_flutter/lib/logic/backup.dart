// Backup files: build, check and summarise. Same format as the JavaScript app, so files move between them.
import 'dart:convert';

import 'care.dart';
import 'storage.dart';

const backupFormat = 1;
const _maxPhotoChars = 8000000;
final _photoRe = RegExp(r'^data:image/(webp|jpeg|png);base64,');

Json buildBackup(Json data, Map<String, String> photos, [DateTime? now]) => {
      'app': 'PawPal',
      'format': backupFormat,
      'exportedAt': (now ?? DateTime.now()).toUtc().toIso8601String(),
      'data': data,
      'photos': photos,
    };

class BackupSummary {
  const BackupSummary({
    required this.exportedAt,
    required this.pets,
    required this.reminders,
    required this.entries,
    required this.expenses,
    required this.memories,
    required this.photos,
    required this.missingPhotos,
    required this.petNames,
  });
  final String? exportedAt;
  final int pets, reminders, entries, expenses, memories, photos, missingPhotos;
  final List<String> petNames;
}

class Backup {
  const Backup(this.data, this.photos, this.summary);
  final Json data;
  final Map<String, String> photos;
  final BackupSummary summary;
}

/// Checks a backup file. Throws a [FormatException] whose message explains what is wrong.
Backup readBackup(String text) {
  Object? file;
  try {
    file = jsonDecode(text);
  } catch (_) {
    throw const FormatException('This file is not a PawPal backup: it is not valid JSON.');
  }
  if (file is! Map || file['app'] != 'PawPal') throw const FormatException('This file is not a PawPal backup.');
  if (file['format'] != backupFormat) {
    throw FormatException('This backup uses format ${file['format']}, which this version of PawPal cannot read.');
  }
  Object? raw = file['data'];
  if (raw is Map && raw['version'] == 1) raw = migrateV1(raw);
  late Json data;
  try {
    data = normalize(raw);
  } on FormatException catch (error) {
    throw FormatException('The backup is incomplete or damaged. ${error.message}');
  }
  final rawPhotos = file['photos'] ?? {};
  if (rawPhotos is! Map) throw const FormatException('The photos in this backup are damaged.');
  final photos = <String, String>{};
  for (final entry in rawPhotos.entries) {
    final value = entry.value;
    if (value is! String || !_photoRe.hasMatch(value) || value.length > _maxPhotoChars) {
      throw FormatException('Photo ${entry.key} in this backup is damaged or too large.');
    }
    photos[entry.key as String] = value;
  }
  final missing = photoIds(data).where((id) => !photos.containsKey(id)).length;
  return Backup(
    data,
    photos,
    BackupSummary(
      exportedAt: file['exportedAt'] as String?,
      pets: listOf(data, 'pets').length,
      reminders: listOf(data, 'reminders').length,
      entries: listOf(data, 'entries').length,
      expenses: listOf(data, 'expenses').length,
      memories: listOf(data, 'memories').length,
      photos: photos.length,
      missingPhotos: missing,
      petNames: [for (final pet in listOf(data, 'pets')) pet['name'] as String],
    ),
  );
}

Set<String> photoIds(Json data) => {
      for (final item in [...listOf(data, 'pets'), ...listOf(data, 'memories')])
        if (truthy(item['photoId'])) item['photoId'] as String,
    };
