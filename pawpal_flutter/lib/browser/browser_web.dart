// Browser services for the web build: localStorage, IndexedDB photos, files, downloads and media queries.
import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import '../logic/storage.dart';
import 'photo.dart';

class LocalStore implements KeyValueStore {
  @override
  String? getItem(String key) => web.window.localStorage.getItem(key);
  @override
  void setItem(String key, String value) => web.window.localStorage.setItem(key, value);
  @override
  void removeItem(String key) => web.window.localStorage.removeItem(key);
  @override
  Iterable<String> get keys => [for (var i = 0; i < web.window.localStorage.length; i++) web.window.localStorage.key(i)!];
}

class Browser {
  Browser();

  final KeyValueStore store = LocalStore();
  final _dark = web.window.matchMedia('(prefers-color-scheme: dark)');
  final _reduce = web.window.matchMedia('(prefers-reduced-motion: reduce)');
  Future<web.IDBDatabase>? _opening;

  bool get prefersDark => _dark.matches;
  bool get prefersReducedMotion => _reduce.matches;
  bool get isMac => RegExp('Mac|iPhone|iPad').hasMatch(web.window.navigator.platform);
  bool get hidden => web.document.hidden;

  void onMediaChange(void Function() callback) {
    for (final query in [_dark, _reduce]) {
      query.addEventListener('change', ((web.Event _) => callback()).toJS);
    }
  }

  /// Another tab wrote to localStorage. The key is null when storage was cleared.
  void onStorage(void Function(String? key) callback) =>
      web.window.addEventListener('storage', ((web.StorageEvent event) => callback(event.key)).toJS);

  void onVisible(void Function() callback) => web.document.addEventListener(
      'visibilitychange', ((web.Event _) { if (!web.document.hidden) callback(); }).toJS);

  void setThemeColor(String hex) =>
      web.document.querySelector('meta[name="theme-color"]')?.setAttribute('content', hex);

  // ---------- photos (IndexedDB "pawpal-media", store "photos", Blob values: same as the web app) ----------

  Future<web.IDBDatabase> _db() => _opening ??= () {
        final done = Completer<web.IDBDatabase>();
        final request = web.window.indexedDB.open('pawpal-media', 1);
        request.onupgradeneeded = ((web.Event _) {
          (request.result as web.IDBDatabase).createObjectStore('photos');
        }).toJS;
        request.onsuccess = ((web.Event _) => done.complete(request.result as web.IDBDatabase)).toJS;
        request.onerror = ((web.Event _) {
          _opening = null;
          done.completeError(StateError('Photo storage is not available'));
        }).toJS;
        return done.future;
      }();

  Future<JSAny?> _run(String mode, web.IDBRequest Function(web.IDBObjectStore store) work) async {
    final db = await _db();
    final done = Completer<JSAny?>();
    final tx = db.transaction('photos'.toJS, mode);
    final request = work(tx.objectStore('photos'));
    tx.oncomplete = ((web.Event _) => done.complete(request.result)).toJS;
    void fail(web.Event _) {
      if (!done.isCompleted) done.completeError(StateError('Photo storage failed'));
    }

    tx.onerror = fail.toJS;
    tx.onabort = fail.toJS;
    return done.future;
  }

  web.Blob _blob(Uint8List bytes, String type) => web.Blob(<JSAny>[bytes.toJS].toJS, web.BlobPropertyBag(type: type));

  Future<void> putPhoto(String id, Photo photo) => _run('readwrite', (store) => store.put(_blob(photo.bytes, photo.type), id.toJS));

  Future<Photo?> getPhoto(String id) async {
    final result = await _run('readonly', (store) => store.get(id.toJS));
    if (result == null) return null;
    final blob = result as web.Blob;
    final buffer = await blob.arrayBuffer().toDart;
    return Photo(buffer.toDart.asUint8List(), blob.type);
  }

  Future<void> deletePhoto(String id) => _run('readwrite', (store) => store.delete(id.toJS));

  // ---------- files ----------

  /// Opens the file chooser. Completes with null when the person cancels.
  Future<PickedFile?> pickFile(String accept) {
    final done = Completer<PickedFile?>();
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = accept
      ..style.display = 'none';
    Future<void> read() async {
      final file = input.files?.item(0);
      input.remove();
      if (file == null) return done.complete(null);
      try {
        final buffer = await file.arrayBuffer().toDart;
        done.complete(PickedFile(file.name, file.type, file.size, buffer.toDart.asUint8List()));
      } catch (_) {
        done.complete(null);
      }
    }

    input.addEventListener('change', ((web.Event _) { read(); }).toJS);
    input.addEventListener('cancel', ((web.Event _) {
      input.remove();
      if (!done.isCompleted) done.complete(null);
    }).toJS);
    web.document.body!.appendChild(input);
    input.click();
    return done.future;
  }

  /// Checks that the browser can open the image. Throws a message for the person otherwise.
  Future<void> checkImage(PickedFile file) async {
    try {
      final bitmap = await web.window.createImageBitmap(_blob(file.bytes, file.type)).toDart;
      bitmap.close();
    } catch (_) {
      throw const FormatException('This image could not be opened. Try a JPEG or PNG.');
    }
  }

  /// Square crop, as in the web app: zoom >= 1, x and y from 0 to 1 choose which part of the overflow stays.
  Future<Photo> crop(PickedFile file, {double zoom = 1, double x = .5, double y = .5, int size = 720}) async {
    final image = await web.window.createImageBitmap(_blob(file.bytes, file.type)).toDart;
    final canvas = web.HTMLCanvasElement()
      ..width = size
      ..height = size;
    final side = math.min(image.width, image.height) / zoom;
    final ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D;
    ctx.drawImage(image, (image.width - side) * x, (image.height - side) * y, side, side, 0, 0, size, size);
    image.close();
    Future<web.Blob?> encode(String type, double quality) {
      final done = Completer<web.Blob?>();
      canvas.toBlob(((web.Blob? blob) => done.complete(blob)).toJS, type, quality.toJS);
      return done.future;
    }

    var blob = await encode('image/webp', .82);
    if (blob == null || blob.type != 'image/webp') blob = await encode('image/jpeg', .85);
    if (blob == null) throw StateError('The photo could not be prepared.');
    final buffer = await blob.arrayBuffer().toDart;
    return Photo(buffer.toDart.asUint8List(), blob.type);
  }

  void download(String name, String text, [String type = 'application/json']) {
    final url = web.URL.createObjectURL(web.Blob(<JSAny>[text.toJS].toJS, web.BlobPropertyBag(type: type)));
    final link = web.HTMLAnchorElement()
      ..href = url
      ..download = name;
    web.document.body!.appendChild(link);
    link.click();
    link.remove();
    Timer(const Duration(seconds: 1), () => web.URL.revokeObjectURL(url));
  }

  /// Prints a plain HTML document from a hidden frame, so the printout is real text, not a canvas.
  void printHtml(String html) {
    final frame = web.HTMLIFrameElement()..style.cssText = 'position:fixed;right:0;bottom:0;width:0;height:0;border:0';
    frame.addEventListener('load', ((web.Event _) {
      frame.contentWindow?.print();
      Timer(const Duration(minutes: 1), () => frame.remove());
    }).toJS);
    frame.srcdoc = html.toJS;
    web.document.body!.appendChild(frame);
  }

  Future<StorageInfo> storageInfo() async {
    try {
      final storage = web.window.navigator.storage;
      final estimate = await storage.estimate().toDart;
      final persisted = (await storage.persisted().toDart).toDart;
      return StorageInfo(estimate.usage, estimate.quota, persisted);
    } catch (_) {
      return const StorageInfo(null, null, false);
    }
  }

  Future<bool> persist() async {
    try {
      return (await web.window.navigator.storage.persist().toDart).toDart;
    } catch (_) {
      return false;
    }
  }
}
