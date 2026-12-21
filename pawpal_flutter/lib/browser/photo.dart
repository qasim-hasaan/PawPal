import 'dart:convert';
import 'dart:typed_data';

class Photo {
  const Photo(this.bytes, this.type);
  final Uint8List bytes;
  final String type;

  String toDataUrl() => 'data:$type;base64,${base64Encode(bytes)}';

  /// Backups hold photos as data URLs; readBackup has already checked the format.
  static Photo fromDataUrl(String url) {
    final comma = url.indexOf(',');
    final type = url.substring(5, url.indexOf(';'));
    return Photo(base64Decode(url.substring(comma + 1)), type);
  }
}

class PickedFile {
  const PickedFile(this.name, this.type, this.size, this.bytes);
  final String name, type;
  final int size;
  final Uint8List bytes;
}

class StorageInfo {
  const StorageInfo(this.usage, this.quota, this.persisted);
  final int? usage, quota;
  final bool persisted;
}
