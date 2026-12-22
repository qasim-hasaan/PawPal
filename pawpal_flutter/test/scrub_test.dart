import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pawpal/logic/format.dart';
import 'package:pawpal/widgets.dart';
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

  testWidgets('Weight scrubbing selects the final reading on release', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store, size: const Size(390, 844));
    final router = GoRouter.of(tester.element(find.text('PawPal').first));
    router.go('/weight');
    await tester.pumpAndSettle();
    final chart = find.byType(WeightChart).first;
    await tester.ensureVisible(chart);
    await tester.pumpAndSettle();
    final points = tester.widget<WeightChart>(chart).points;
    expect(points.length, greaterThan(1));
    final bounds = tester.getRect(chart);
    final gesture = await tester.startGesture(bounds.centerRight - const Offset(4, 0));
    await gesture.moveBy(Offset(-bounds.width * .3, 0));
    await gesture.moveBy(Offset(-bounds.width * .65, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.text('Source entry'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text(trimNumber(toUnit(points.first.kg, prefs.unit), 2)), findsWidgets);
    await finish(tester, state);
  });
}


