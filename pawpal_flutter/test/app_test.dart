// Widget tests for the main workflows, run against the in-memory browser.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawpal/browser/browser.dart';
import 'package:pawpal/logic/backup.dart';
import 'package:pawpal/logic/care.dart';
import 'package:pawpal/logic/storage.dart';
import 'package:pawpal/main.dart';
import 'package:pawpal/state.dart';

final clock = DateTime(2026, 5, 14, 9, 30);

Future<AppState> start(WidgetTester tester, {MemoryStore? store, Size size = const Size(1280, 900)}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = AppState(Browser(store: store ?? MemoryStore()), clock: () => clock);
  await tester.pumpWidget(PawPalApp(state: state));
  await tester.pumpAndSettle();
  return state;
}

Future<void> finish(WidgetTester tester, AppState state) async {
  await tester.pumpWidget(const SizedBox.shrink());
  state.dispose();
}

void main() {
  // The default test font is a wide block face; load the real fonts so layouts measure as in the browser.
  setUpAll(() async {
    for (final (family, file) in [('Fraunces', 'Fraunces.ttf'), ('DMSans', 'DMSans.ttf')]) {
      final bytes = File('assets/fonts/$file').readAsBytesSync();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
  });

  testWidgets('first run walks through onboarding to Today', (tester) async {
    final state = await start(tester);
    expect(find.text('Every little moment of care matters.'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Sam');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your pet’s name.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Biscuit');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Build Biscuit’s routine'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Biscuit’s day is ready.'), findsOneWidget);
    expect(state.pets.single['name'], 'Biscuit');
    expect(state.data!['reminders'], isNotEmpty);

    await tester.tap(find.text('Open today'));
    await tester.pumpAndSettle();
    expect(find.text('Today'), findsWidgets);
    expect(find.textContaining('Biscuit'), findsWidgets);
    await finish(tester, state);
  });

  testWidgets('the sample pet shows the demo banner and leaving it returns to welcome', (tester) async {
    final state = await start(tester);
    await tester.tap(find.text('Explore with Milo'));
    await tester.pumpAndSettle();
    expect(state.mode, 'demo');
    expect(find.textContaining('exploring Milo’s sample data'), findsOneWidget);

    await tester.tap(find.text('Leave the sample'));
    await tester.pumpAndSettle();
    expect(state.mode, 'real');
    expect(find.text('Every little moment of care matters.'), findsOneWidget);
    await finish(tester, state);
  });

  testWidgets('completing a task can be undone from the toast', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    final row = careForDay(state.data!, state.activePet!['id'] as String, state.today).firstWhere((row) => !row.done && !row.skipped);

    state.toggleTask(row.id, state.today);
    await tester.pumpAndSettle();
    expect(state.outcome(row.id, state.today)?['done'], isNotNull);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(state.outcome(row.id, state.today)?['done'], isNull);
    await finish(tester, state);
  });

  testWidgets('screen readers can tick a task and use the top bar', (tester) async {
    final handle = tester.ensureSemantics();
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    final row = careForDay(state.data!, state.activePet!['id'] as String, state.today).firstWhere((row) => !row.done && !row.skipped);

    tester.semantics.tap(find.semantics.byLabel('Mark ${row.reminder['title']} done'));
    await tester.pumpAndSettle();
    expect(state.outcome(row.id, state.today)?['done'], isTrue);

    tester.semantics.tap(find.semantics.byLabel(RegExp(r'^Inbox')));
    await tester.pumpAndSettle();
    expect(find.text('Inbox'), findsWidgets);
    handle.dispose();
    await finish(tester, state);
  });

  testWidgets('a change saved in another tab is picked up', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    final other = jsonDecode(store.getItem(Keys.demo)!) as Json;
    (other['pets'] as List).first['name'] = 'Milo the Brave';
    store.setItem(Keys.demo, jsonEncode(other));

    (state.browser as dynamic).fireStorage(Keys.demo);
    await tester.pumpAndSettle();
    expect(state.activePet!['name'], 'Milo the Brave');
    expect(find.textContaining('Milo the Brave'), findsWidgets);
    await finish(tester, state);
  });

  testWidgets('unreadable data shows recovery and starting fresh keeps a copy', (tester) async {
    final store = MemoryStore()..setItem(Keys.real, '{not json');
    final state = await start(tester, store: store);
    expect(find.text('PawPal could not read its saved data'), findsOneWidget);

    await tester.tap(find.text('Download the saved data'));
    expect((state.browser as dynamic).downloads.values.single, '{not json');

    await tester.tap(find.text('Start fresh and keep a copy'));
    await tester.pumpAndSettle();
    expect(find.text('Every little moment of care matters.'), findsOneWidget);
    expect(store.keys.where((key) => key.contains('unreadable')).map(store.getItem), contains('{not json'));
    await finish(tester, state);
  });

  testWidgets('a backup restores into a fresh browser', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    await state.exportBackup();
    final text = (state.browser as dynamic).downloads.values.single as String;
    await finish(tester, state);

    final fresh = await start(tester);
    expect(await fresh.restoreBackup(readBackup(text)), isNull);
    await tester.pumpAndSettle();
    expect(fresh.mode, 'real');
    expect(fresh.pets.single['name'], 'Milo');
    expect(find.textContaining('Milo'), findsWidgets);
    await finish(tester, fresh);
  });

  testWidgets('narrow screens use bottom tabs and the More sheet', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store, size: const Size(390, 844));
    expect(find.text('Wellness'), findsWidgets);
    await tester.tap(find.bySemanticsLabel('More pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expenses').last);
    await tester.pumpAndSettle();
    expect(find.text('Expenses'), findsWidgets);
    await finish(tester, state);
  });
}
