// In-memory stand-in for the browser, used by tests that run on the Dart VM.
import 'dart:typed_data';

import '../logic/storage.dart';
import 'photo.dart';

class Browser {
  Browser({KeyValueStore? store}) : store = store ?? MemoryStore();

  final KeyValueStore store;
  final photos = <String, Photo>{};
  final downloads = <String, String>{};
  final printed = <String>[];
  void Function(String? key)? _storage;
  PickedFile? nextFile;

  bool prefersDark = false;
  bool prefersReducedMotion = true;
  bool get isMac => false;
  bool get hidden => false;

  void onMediaChange(void Function() callback) {}
  void onStorage(void Function(String? key) callback) => _storage = callback;
  void onVisible(void Function() callback) {}
  void setThemeColor(String hex) {}

  /// Test hook: pretend another tab wrote [key].
  void fireStorage(String? key) => _storage?.call(key);

  Future<void> putPhoto(String id, Photo photo) async => photos[id] = photo;
  Future<Photo?> getPhoto(String id) async => photos[id];
  Future<void> deletePhoto(String id) async => photos.remove(id);

  Future<PickedFile?> pickFile(String accept) async {
    final file = nextFile;
    nextFile = null;
    return file;
  }

  Future<void> checkImage(PickedFile file) async {}
  Future<Photo> crop(PickedFile file, {double zoom = 1, double x = .5, double y = .5, int size = 720}) async => Photo(file.bytes, file.type);
  void download(String name, String text, [String type = 'application/json']) => downloads[name] = text;
  void printHtml(String html) => printed.add(html);
  Future<StorageInfo> storageInfo() async => const StorageInfo(1048576, 1073741824, false);
  Future<bool> persist() async => true;

  String notificationPermission = 'default';
  final notifications = <String>[];
  Future<String> requestNotifications() async => notificationPermission = 'granted';
  void showNotification(String title, String body, String tag) {
    if (notificationPermission == 'granted') notifications.add('$title|$body|$tag');
  }

  bool online = true;
  void Function()? _connection;
  void onConnection(void Function() callback) => _connection = callback;

  /// Test hook: pretend the connection changed.
  void setOnline(bool value) {
    online = value;
    _connection?.call();
  }

  final shared = <String>[];
  Future<String> share({required String title, required String text, Photo? photo, String fileName = 'pawpal.jpg'}) async {
    shared.add(text);
    return 'shared';
  }

  final copied = <String>[];
  Future<bool> copyText(String text) async {
    copied.add(text);
    return true;
  }

  final opened = <String>[];
  void downloadBytes(String name, Uint8List bytes, String type) => downloads[name] = '${bytes.length} bytes';
  void openBytes(Uint8List bytes, String type) => opened.add(type);
  void openUrl(String url) => opened.add(url);
}
