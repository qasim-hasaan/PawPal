// Widget tests for the main workflows, run against the in-memory browser.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pawpal/browser/browser.dart';
import 'package:pawpal/logic/backup.dart';
import 'package:pawpal/logic/care.dart';
import 'package:pawpal/logic/storage.dart';
import 'package:pawpal/main.dart';
import 'package:pawpal/motion.dart';
import 'package:pawpal/widgets.dart';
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
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter your pet’s name.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'Biscuit');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('A few details about Biscuit'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '0');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Enter a weight greater than 0'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '12.5');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Biscuit’s starter routine'), findsOneWidget);

    await tester.ensureVisible(find.text('Enable alerts'));
    await tester.tap(find.text('Enable alerts'));
    await tester.pumpAndSettle();
    expect(find.text('Alerts are on'), findsOneWidget);

    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Biscuit’s day is ready.'), findsOneWidget);
    expect(state.pets.single['name'], 'Biscuit');
    expect(state.data!['reminders'], isNotEmpty);
    expect(listOf(state.data!, 'reminders').every((r) => r['alert'] == 0), isTrue);
    expect(listOf(state.data!, 'entries').single['weight'], 12.5);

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

  testWidgets('pressing the bell again returns to the page it was opened from', (tester) async {
    for (final size in const [Size(1280, 900), Size(390, 844)]) {
      final state = await start(tester, store: MemoryStore()..setItem(Keys.mode, 'demo'), size: size);
      final router = GoRouter.of(tester.element(find.byType(IconBtn).first));
      String at() => router.routerDelegate.currentConfiguration.last.matchedLocation;
      Finder bell(String label) => find.byWidgetPredicate((w) => w is IconBtn && w.label == label);
      for (final page in ['/today', '/calendar']) {
        router.go(page);
        await tester.pumpAndSettle();
        await tester.tap(bell('Inbox'));
        await tester.pumpAndSettle();
        expect(at(), '/inbox');
        await tester.tap(bell('Close inbox'));
        await tester.pumpAndSettle();
        expect(at(), page);
      }
      // Opened directly, there is no page to return to.
      router.go('/inbox');
      await tester.pumpAndSettle();
      await tester.tap(bell('Close inbox'));
      await tester.pumpAndSettle();
      expect(at(), '/today');
      await finish(tester, state);
    }
  });

  testWidgets('swiping a task right ticks it, and a short swipe springs back', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    final row = careForDay(state.data!, state.activePet!['id'] as String, state.today).firstWhere((row) => !row.done && !row.skipped);
    final task = find.byWidgetPredicate((w) => w is TaskRow && w.row.key == row.key);

    await tester.ensureVisible(task);
    await tester.pumpAndSettle();
    await tester.drag(task, const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(state.outcome(row.id, state.today)?['done'], isNull, reason: 'a short swipe changes nothing');

    await tester.drag(task, const Offset(400, 0));
    await tester.pumpAndSettle();
    expect(state.outcome(row.id, state.today)?['done'], isNotNull);
    expect(find.text('Undo'), findsOneWidget);
    await finish(tester, state);
  });

  testWidgets('patting the pet on Today shows hearts and the stat tiles read out', (tester) async {
    final handle = tester.ensureSemantics();
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    expect(find.semantics.byLabel(RegExp(r'in a row with all care done$|start one$')), findsOne);
    expect(find.semantics.byLabel(RegExp(r'journal entr(y|ies) this month$')), findsOne);

    tester.semantics.tap(find.semantics.byLabel('Give Milo a pat'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.widget<Hearts>(find.byType(Hearts)).trigger, 1);
    expect(tester.takeException(), isNull);
    await tester.pumpAndSettle();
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

  testWidgets('narrow screens use five bottom tabs, and Profile reaches the other pages', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store, size: const Size(390, 844));
    for (final tab in ['Today', 'Wellness', 'Moments', 'Services', 'Profile']) {
      expect(find.bySemanticsLabel(RegExp('^$tab(, current page)?\$')), findsWidgets);
    }
    await tester.tap(find.text('Services').last);
    await tester.pumpAndSettle();
    expect(find.text('Sample grooming studio'), findsWidgets);
    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Expenses'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    expect(find.text('Expenses'), findsWidgets);
    await finish(tester, state);
  });

  testWidgets('PawPal 02 detail screens show saved records and return to their tabs', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store, size: const Size(402, 873));
    final router = GoRouter.of(tester.element(find.text('PawPal').first));
    final petId = state.activePet!['id'] as String;
    final task = careForDay(state.data!, petId, state.today).firstWhere((row) => !row.done && !row.skipped);
    final provider = listOf(state.data!, 'providers').first;
    final booking = state.book({
      'providerId': provider['id'],
      'petId': petId,
      'service': 'Test grooming visit',
      'date': addDays(state.today, 2),
      'time': '10:00',
      'minutes': 45,
    })!;
    final momentId = newId();
    expect(state.commit((draft) {
      listOf(draft, 'memories').add({
        'id': momentId, 'petId': petId, 'title': 'Lakeside', 'date': state.today,
        'notes': 'The water was calm.',
      });
    }), isTrue);
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    final before = store.getItem(Keys.demo);
    final tabBar = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_BottomNav');
    expect(tabBar, findsOneWidget);

    final taskTitle = find.text(task.reminder['title'] as String).first;
    await tester.ensureVisible(taskTitle);
    await tester.tap(taskTitle);
    await tester.pumpAndSettle();
    expect(find.text('Task actions'), findsOneWidget);
    expect(tabBar, findsNothing);
    await tester.ensureVisible(find.text('Task actions'));
    await tester.tap(find.text('Task actions'));
    await tester.pumpAndSettle();
    expect(find.text('Move this occurrence'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Today').first);
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();
    expect(find.text('Today’s plan'), findsOneWidget);
    expect(tabBar, findsOneWidget);

    await tester.tap(find.text('Wellness').last);
    await tester.pumpAndSettle();
    expect(find.text('Weight trend'), findsOneWidget);
    await tester.tap(find.byTooltip('Weight history'));
    await tester.pumpAndSettle();
    expect(find.text('All measurements'), findsOneWidget);
    expect(tabBar, findsNothing);

    router.go('/moments');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lakeside').first);
    await tester.pumpAndSettle();
    expect(find.text('The water was calm.'), findsOneWidget);
    expect(tabBar, findsNothing);
    expect(find.text('Share'), findsOneWidget);

    router.go('/services');
    await tester.pumpAndSettle();
    final view = find.text('View booking  →');
    await tester.ensureVisible(view);
    await tester.tap(view);
    await tester.pumpAndSettle();
    expect(find.text('Booking details'), findsOneWidget);
    expect(tabBar, findsNothing);
    expect(find.text('Test grooming visit'), findsOneWidget);
    expect(GoRouterState.of(tester.element(find.text('Booking details'))).pathParameters['id'], booking);
    expect(find.text('Reschedule'), findsOneWidget);

    router.go('/profile');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pet profile  →'));
    await tester.pumpAndSettle();
    expect(find.text('Milo’s profile'), findsOneWidget);
    expect(tabBar, findsNothing);
    expect(find.text('Next appointment'), findsOneWidget);
    expect(store.getItem(Keys.demo), before);
    expect(tester.takeException(), isNull);
    await finish(tester, state);
  });

  testWidgets('booking a visit puts it on Today and exports a calendar file', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    final before = listOf(state.data!, 'bookings').length;
    await tester.tap(find.ancestor(of: find.text('Services'), matching: find.byType(InkWell)).first);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Book a visit with Sample grooming studio'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a time'), findsOneWidget);
    await tester.tap(find.text('Review booking'));
    await tester.pumpAndSettle();
    expect(find.text('Confirm booking'), findsOneWidget);
    expect(find.textContaining('PawPal does not contact them'), findsOneWidget);
    await tester.tap(find.text('Confirm booking'));
    await tester.pumpAndSettle();
    expect(find.text('Booked'), findsWidgets);

    final bookings = listOf(state.data!, 'bookings');
    expect(bookings.length, before + 1);
    final booking = bookings.last;
    expect(booking['status'], 'booked');
    final reminder = state.reminder(booking['reminderId'] as String)!;
    expect(reminder['bookingId'], booking['id']);
    expect(reminder['date'], booking['date']);

    await tester.tap(find.text('Add to calendar app'));
    expect(state.browser.downloads.keys.where((name) => name.endsWith('.ics')), isNotEmpty);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(state.cancelBooking(booking['id'] as String), isTrue);
    expect(state.reminder(booking['reminderId'] as String), isNull);
    await finish(tester, state);
  });

  testWidgets('a moment keeps a draft, saves with tags and can be shared and saved', (tester) async {
    final store = MemoryStore()..setItem(Keys.mode, 'demo');
    final state = await start(tester, store: store);
    await tester.tap(find.text('Moments').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add a moment').first);
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Snow day');
    await tester.enterText(fields.at(3), '#Snow fun');
    expect(store.getItem('pawpal:draft:moment'), contains('Snow day'));
    await tester.tap(find.text('Save moment'));
    await tester.pumpAndSettle();

    final moment = listOf(state.data!, 'memories').firstWhere((m) => m['title'] == 'Snow day');
    expect(moment['tags'], ['snow', 'fun']);
    expect(store.getItem('pawpal:draft:moment'), isNull);
    expect(find.text('Snow day'), findsWidgets);

    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(state.browser.shared.single, contains('Snow day'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(listOf(state.data!, 'memories').firstWhere((m) => m['id'] == moment['id'])['saved'], isTrue);
    await finish(tester, state);
  });

  testWidgets('alerts show once while the app is open, after permission', (tester) async {
    var now = DateTime(2026, 5, 14, 9, 30);
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = AppState(Browser(store: MemoryStore()..setItem(Keys.mode, 'demo')), clock: () => now);
    await tester.pumpWidget(PawPalApp(state: state));
    await tester.pumpAndSettle();
    state.commit((draft) => (draft['reminders'] as List).add({
          'id': 'pill', 'petId': state.activePet!['id'], 'title': 'Pill', 'date': state.today, 'time': '09:45', 'repeat': 'once',
          'days': <int>[], 'every': 1, 'until': '', 'category': 'medication', 'notes': '', 'alert': 10,
        }));
    expect(await state.enableAlerts(), 'granted');
    now = DateTime(2026, 5, 14, 9, 36);
    state.tick();
    state.tick();
    expect(state.browser.notifications.where((n) => n.startsWith('Pill for')).length, 1);
    await finish(tester, state);
  });
}
