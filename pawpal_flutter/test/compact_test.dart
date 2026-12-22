import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';


import 'package:pawpal/logic/storage.dart';
import 'package:go_router/go_router.dart';
import 'app_test.dart' show start, finish;

void main() {
  setUpAll(() async {
    for (final (family, file) in [('Fraunces', 'Fraunces.ttf'), ('DMSans', 'DMSans.ttf')]) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  testWidgets('compact demo tabs remain usable', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store, size: const Size(320, 700));
    final router = GoRouter.of(tester.element(find.text('PawPal').first));
    for (final route in ['/today','/wellness','/moments','/services','/profile']) {
      router.go(route);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: route);
    }
    await finish(tester, state);
  });
}


