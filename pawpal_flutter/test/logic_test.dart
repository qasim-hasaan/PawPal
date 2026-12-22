// The JavaScript app's unit tests, ported. Same cases, same expectations.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pawpal/logic/backup.dart';
import 'package:pawpal/logic/care.dart';
import 'package:pawpal/logic/format.dart';
import 'package:pawpal/logic/insights.dart';
import 'package:pawpal/logic/local.dart';
import 'package:pawpal/logic/storage.dart';

const day = '2026-12-22'; // a Tuesday

Json withPet() {
  final data = emptyData();
  (data['pets'] as List).add(<String, dynamic>{'id': 'p', 'name': 'Pip'});
  data['activePetId'] = 'p';
  return data;
}

Json reminder([Json extra = const {}]) => {
      'id': 'r', 'petId': 'p', 'title': 'Walk', 'date': day, 'time': '08:30', 'repeat': 'daily', 'category': 'walk', 'notes': '',
      ...extra,
    };

String iso(String key, String time) => localDate(key, time).toUtc().toIso8601String();
List<Json> rem(Json data) => listOf(data, 'reminders');

// The exact shape the first release saved.
final v1 = <String, dynamic>{
  'version': 1, 'activePetId': 'milo',
  'pets': [
    {'id': 'milo', 'name': 'Milo', 'species': 'Dog', 'breed': 'Golden retriever', 'sample': true},
    {'id': 'luna', 'name': 'Luna', 'species': 'Cat', 'breed': ''},
  ],
  'reminders': [
    {'id': 'walk', 'title': 'Morning walk', 'petId': 'milo', 'date': '2026-12-01', 'time': '08:30', 'repeat': 'daily', 'category': 'walk', 'notes': ''},
    {'id': 'brush', 'title': 'Brush coat', 'petId': 'milo', 'date': '2026-12-01', 'time': '17:00', 'repeat': 'weekly', 'category': 'grooming', 'notes': ''},
  ],
  'outcomes': {
    'walk': {'2026-12-20': {'done': true}, '2026-12-21': {'snoozedUntil': DateTime(2026, 12, 22, 0, 10).toUtc().toIso8601String()}},
  },
  'entries': [
    {'id': 'w', 'petId': 'milo', 'kind': 'weight', 'date': '2026-12-20', 'weight': 28.4, 'notes': ''},
    {'id': 'n', 'petId': 'luna', 'kind': 'note', 'date': '2026-12-21', 'notes': 'Shy'},
  ],
};

void main() {
  group('care', () {
    test('calendar dates are local and cross months, years and leap days', () {
      expect(weekStart('2027-01-03'), '2026-12-28');
      expect(weekStart('2027-01-03', 0), '2027-01-03');
      expect(addDays('2026-12-31', 1), '2027-01-01');
      expect(addMonths('2027-01-31', 1), '2027-02-28');
      expect(addMonths('2028-01-31', 1), '2028-02-29');
      expect(addMonths('2026-12-15', -12), '2025-12-15');
    });

    test('recurrence: once, daily, weekdays, interval, monthly and end dates', () {
      expect(occursOn(reminder({'repeat': 'once'}), addDays(day, 1)), false);
      expect(occursOn(reminder(), addDays(day, -1)), false);
      final mwf = reminder({'repeat': 'weekly', 'days': [1, 3, 5]});
      expect(occurrences(mwf, day, 4), ['2026-12-23', '2026-12-25', '2026-12-28', '2026-12-30']);
      expect(occursOn(reminder({'repeat': 'weekly'}), addDays(day, 7)), true, reason: 'weekly without days uses the start weekday');
      expect(occurrences(reminder({'repeat': 'interval', 'every': 3}), day, 3), [day, '2026-12-25', '2026-12-28']);
      expect(occurrences(reminder({'repeat': 'monthly', 'date': '2027-01-31'}), '2027-01-01', 3), ['2027-01-31', '2027-02-28', '2027-03-31']);
      expect(occurrences(reminder({'until': addDays(day, 2)}), day, 10).length, 3);
    });

    test('schedule preview reads naturally', () {
      setPrefs({'clock': '12', 'dateFormat': 'mdy'});
      expect(describeSchedule(reminder({'repeat': 'weekly', 'days': [1, 3, 5]})), 'Every Monday, Wednesday and Friday at 8:30 AM.');
      expect(describeSchedule(reminder({'repeat': 'weekly', 'days': [1, 2, 3, 4, 5]})), 'Every weekday at 8:30 AM.');
      expect(describeSchedule(reminder({'until': '2027-01-05'})), 'Every day at 8:30 AM, until Jan 5, 2027.');
      expect(describeSchedule(reminder({'repeat': 'monthly', 'date': '2027-01-31', 'time': '20:00'})),
          'Every month on the 31st (or the last day of shorter months) at 8:00 PM.');
      setPrefs({'clock': '24'});
      expect(describeSchedule(reminder({'repeat': 'once'})), 'Once, on Tuesday, December 22 at 08:30.');
      setPrefs({'clock': '12'});
    });

    test('completion, undo and snooze only affect the chosen occurrence', () {
      final data = demoData(day);
      final tomorrow = addDays(day, 1);
      setOutcome(data, 'walk', day, {'done': true});
      expect(careForDay(data, 'milo', day).firstWhere((row) => row.id == 'walk').done, true);
      expect(careForDay(data, 'milo', tomorrow).firstWhere((row) => row.id == 'walk').done, false);
      setOutcome(data, 'walk', day, {'done': false, 'snoozedUntil': iso(tomorrow, '00:10')});
      expect(careForDay(data, 'milo', day).any((row) => row.id == 'walk'), false);
      final walks = careForDay(data, 'milo', tomorrow).where((row) => row.id == 'walk');
      expect(walks.map((row) => [row.originalDay, row.time, row.snoozed]).toList(), [
        [day, '00:10', true],
        [tomorrow, '08:30', false],
      ]);
    });

    test('setOutcome drops empty fields so undo leaves no trace', () {
      final data = withPet();
      setOutcome(data, 'r', day, {'done': true});
      setOutcome(data, 'r', day, {'done': false});
      expect((data['outcomes'] as Map)['r'], isNull);
    });

    test('a snoozed occurrence disappears when the reminder no longer happens on its original day', () {
      final data = withPet();
      final tomorrow = addDays(day, 1);
      rem(data).add(reminder({'id': 'pill', 'title': 'Pill', 'time': '23:55', 'repeat': 'once', 'category': 'medication'}));
      setOutcome(data, 'pill', day, {'snoozedUntil': iso(tomorrow, '00:05')});
      int pills(String key) => careForDay(data, 'p', key).length;
      expect(pills(tomorrow), 1);
      rem(data)[0]['date'] = addDays(day, 7);
      expect(pills(tomorrow), 0);
      expect(pills(addDays(day, 7)), 1);
    });

    test('snooze adds time to the later of now and the time already shown', () {
      final now = localDate(day, '10:00');
      expect(snoozeUntil(null, day, '12:00', 10, now), localDate(day, '12:10'));
      expect(snoozeUntil(null, day, '08:00', 30, now), localDate(day, '10:30'));
      expect(snoozeUntil({'snoozedUntil': iso(day, '11:00')}, day, '08:00', 10, now), localDate(day, '11:10'));
    });

    test('skip, move and status labels', () {
      final data = withPet();
      rem(data).add(reminder());
      setOutcome(data, 'r', day, {'skipped': true});
      expect(rowStatus(careForDay(data, 'p', day).first, day, localDate(day, '09:00')), 'skipped');
      setOutcome(data, 'r', day, {'skipped': null});
      expect(rowStatus(careForDay(data, 'p', day).first, day, localDate(day, '09:00')), 'overdue');
      expect(rowStatus(careForDay(data, 'p', day).first, day, localDate(day, '08:00')), 'upcoming');
      setOutcome(data, 'r', day, {'snoozedUntil': iso(addDays(day, 2), '15:00'), 'moved': true});
      final moved = careForDay(data, 'p', addDays(day, 2)).firstWhere((item) => item.originalDay == day);
      expect(moved.moved, true);
      expect(moved.snoozed, false);
    });

    test('editing one occurrence keeps the series and history intact', () {
      final data = withPet();
      rem(data).add(reminder({'date': addDays(day, -5)}));
      setOutcome(data, 'r', addDays(day, -1), {'done': true});
      editOccurrence(data, 'r', day, {...reminder(), 'title': 'Long walk', 'time': '17:00'}, 'one-off');
      expect(careForDay(data, 'p', day).map((row) => [row.reminder['title'], row.time]).toList(), [
        ['Long walk', '17:00'],
      ]);
      expect(careForDay(data, 'p', addDays(day, 1)).first.reminder['title'], 'Walk');
      expect(careForDay(data, 'p', addDays(day, -1)).first.done, true);
    });

    test('editing this and future occurrences preserves earlier completion records', () {
      final data = withPet();
      rem(data).add(reminder({'date': addDays(day, -10)}));
      setOutcome(data, 'r', addDays(day, -2), {'done': true});
      setOutcome(data, 'r', addDays(day, 3), {'skipped': true});
      final newId = editFuture(data, 'r', day, {...reminder(), 'time': '09:15'}, 'r2');
      expect(newId, 'r2');
      expect(rem(data).firstWhere((item) => item['id'] == 'r')['until'], addDays(day, -1));
      expect(careForDay(data, 'p', addDays(day, -2)).first.done, true);
      expect(careForDay(data, 'p', addDays(day, -2)).first.time, '08:30');
      expect(careForDay(data, 'p', day).map((row) => [row.id, row.time]).toList(), [
        ['r2', '09:15'],
      ]);
      expect(careForDay(data, 'p', addDays(day, 3)).first.skipped, true, reason: 'later records move with the new series');
    });

    test('duplicate reminders are detected only when they overlap', () {
      final data = withPet();
      rem(data).add(reminder({'repeat': 'weekly', 'days': [1]}));
      expect(findDuplicate(data, reminder({'id': 'x', 'title': ' walk ', 'repeat': 'once', 'date': '2026-12-28'})), isNotNull);
      expect(findDuplicate(data, reminder({'id': 'x', 'repeat': 'once', 'date': '2026-12-29'})), isNull);
      expect(findDuplicate(data, reminder({'id': 'x', 'time': '09:00'})), isNull);
      expect(findDuplicate(data, reminder(), 'r'), isNull, reason: 'a reminder never duplicates itself');
    });

    test('removing a pet only removes its own records and picks a visible active pet', () {
      final data = demoData(day);
      (data['pets'] as List)
        ..add(<String, dynamic>{'id': 'old', 'name': 'Old', 'archived': true})
        ..add(<String, dynamic>{'id': 'luna', 'name': 'Luna'});
      rem(data).add(reminder({'id': 'luna-meal', 'petId': 'luna'}));
      (data['entries'] as List).add(<String, dynamic>{'id': 'luna-weight', 'petId': 'luna', 'kind': 'weight', 'date': day, 'weight': 4});
      (data['expenses'] as List).add(<String, dynamic>{'id': 'luna-food', 'petId': 'luna', 'date': day, 'category': 'food', 'amount': 3});
      removePet(data, 'milo');
      expect(data['activePetId'], 'luna');
      List<String> ids(String list) => listOf(data, list).map((item) => item['id'] as String).toList();
      expect(ids('reminders'), ['luna-meal']);
      expect(ids('entries'), ['luna-weight']);
      expect(ids('expenses'), ['luna-food']);
      expect(ids('memories'), isEmpty);
      expect((data['outcomes'] as Map).keys, isEmpty);
    });

    test('deleting a vet entry removes its linked reminder and expense', () {
      final data = withPet();
      rem(data).add(reminder({'id': 'follow', 'repeat': 'once'}));
      (data['entries'] as List).add(<String, dynamic>{'id': 'v', 'petId': 'p', 'kind': 'vet', 'date': day, 'followUpReminderId': 'follow'});
      (data['expenses'] as List).add(<String, dynamic>{'id': 'x', 'petId': 'p', 'date': day, 'category': 'vet', 'amount': 50, 'entryId': 'v'});
      removeEntry(data, 'v');
      expect([data['entries'], data['reminders'], data['expenses']], [[], [], []]);
    });

    test('archived pets are left out of all-pets views', () {
      final data = withPet();
      (data['pets'] as List).add(<String, dynamic>{'id': 'q', 'name': 'Quill', 'archived': true});
      rem(data)
        ..add(reminder())
        ..add(reminder({'id': 'r2', 'petId': 'q'}));
      expect(careForDay(data, null, day).length, 1);
      expect(careForDay(data, 'q', day).length, 1, reason: 'the pet itself still shows its records');
    });

    test('weights convert between units without losing precision', () {
      expect(formatWeight(28.4, 'kg'), '28.4 kg');
      expect(formatWeight(28.4, 'lb'), '62.6 lb');
      expect(dateKey(localDate(day, '23:59')), day);
    });
  });

  group('data', () {
    test('version 1 data migrates with every id, record and relationship intact', () {
      final store = MemoryStore()..setItem(Keys.legacy, jsonEncode(v1));
      final result = loadCare(store);
      final data = result.data!;
      expect(result.migrated, true);
      expect(validateData(data), isNull);
      expect(data['settings']['onboarded'], true, reason: 'existing users skip onboarding');
      expect(data['pets'], v1['pets']);
      expect(data['outcomes'], v1['outcomes']);
      expect(data['entries'], v1['entries']);
      expect(data['activePetId'], 'milo');
      expect(rem(data).firstWhere((r) => r['id'] == 'brush')['days'], [2], reason: 'Dec 1, 2026 is a Tuesday');
      expect(careForDay(data, 'milo', '2026-12-22').where((row) => row.id == 'walk').length, 2);
      expect(store.getItem(Keys.legacy), jsonEncode(v1), reason: 'the old copy is never touched');
    });

    test('saved data round-trips; unreadable data is reported and never overwritten', () {
      final store = MemoryStore();
      expect(loadCare(store).data, isNull, reason: 'a new user has nothing saved');
      final data = demoData(day);
      saveCare(data, store);
      expect(loadCare(store).data, data);
      store.setItem(Keys.real, '{"version":9}');
      expect(() => loadCare(store), throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('Unsupported data version'))));
      store.setItem(Keys.real, '{broken');
      expect(() => loadCare(store), throwsFormatException);
      expect(store.getItem(Keys.real), '{broken');
      final copy = setAsideUnreadable(store)!;
      expect(store.getItem(copy), '{broken');
      expect(store.getItem(Keys.real), isNull);
    });

    test('the demo lives under its own key and never touches real data', () {
      final store = MemoryStore();
      saveCare(demoData(day), store, Keys.demo);
      expect(store.getItem(Keys.real), isNull);
      expect(listOf(loadCare(store, Keys.demo).data!, 'pets').first['id'], 'milo');
    });

    test('validation rejects records that point at missing pets or have bad values', () {
      final data = demoData(day);
      expect(validateData(data), isNull);
      Json first(String list) => listOf(data, list).first;
      expect(validateData({...data, 'reminders': [{...first('reminders'), 'petId': 'ghost'}]}), contains('does not exist'));
      expect(validateData({...data, 'entries': [{...first('entries'), 'weight': -1}]}), contains('weight'));
      expect(validateData({...data, 'expenses': [{...first('expenses'), 'amount': 'ten'}]}), contains('expense'));
      expect(validateData({...data, 'pets': [...listOf(data, 'pets'), {...first('pets')}]}), contains('share an id'));
    });

    test('backups export, validate and restore every relationship and photo', () {
      final data = demoData(day);
      listOf(data, 'pets').first['photoId'] = 'ph1';
      final file = jsonEncode(buildBackup(data, {'ph1': 'data:image/webp;base64,AAAA'}, DateTime.utc(2026, 12, 22, 10)));
      final restored = readBackup(file);
      expect(restored.data, data);
      expect(restored.photos['ph1'], 'data:image/webp;base64,AAAA');
      expect(restored.summary.pets, 1);
      expect(restored.summary.missingPhotos, 0);
      expect(careForDay(restored.data, 'milo', day).length, careForDay(data, 'milo', day).length);
    });

    test('invalid or incomplete backups are refused with a reason', () {
      Matcher fails(String text) => throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(text)));
      expect(() => readBackup('not json'), fails('not valid JSON'));
      expect(() => readBackup('{"app":"Other"}'), fails('not a PawPal backup'));
      expect(() => readBackup(jsonEncode({'app': 'PawPal', 'format': 99})), fails('format 99'));
      final broken = buildBackup({
        ...demoData(day),
        'reminders': [
          {'id': 'x', 'petId': 'ghost', 'title': 'x', 'date': day, 'time': '08:00', 'repeat': 'once', 'category': 'other'},
        ],
      }, {});
      expect(() => readBackup(jsonEncode(broken)), fails('damaged'));
      expect(() => readBackup(jsonEncode(buildBackup(demoData(day), {'a': 'javascript:alert(1)'}))), fails('Photo a'));
      final old = readBackup(jsonEncode({'app': 'PawPal', 'format': 1, 'data': v1}));
      expect(old.data['version'], 2, reason: 'a backup holding version 1 data is migrated');
    });

    test('weights: same-day entries keep order, ranges never invent points', () {
      final data = demoData(day);
      (data['entries'] as List)
        ..add(<String, dynamic>{'id': 'a', 'petId': 'milo', 'kind': 'weight', 'date': day, 'weight': 28})
        ..add(<String, dynamic>{'id': 'b', 'petId': 'milo', 'kind': 'weight', 'date': day, 'weight': 29});
      final series = weightSeries(data, 'milo');
      final summary = weightSummary(series);
      expect([summary.latest!.kg, summary.previous!.kg, summary.change], [29, 28, 1]);
      expect(inRange(series, '7', day).length, 3);
      expect(inRange(series, 'all', day).length, series.length);
      final none = weightSummary(const []);
      expect([none.latest, none.previous, none.change], [null, null, null]);
    });

    test('insights and notes are counted from real records only', () {
      final data = demoData(day);
      final notes = wellnessNotes(data, listOf(data, 'pets').first, day);
      expect(notes.any((note) => note.contains('last weight entry was 2 days ago')), true, reason: notes.join(' | '));
      expect(RegExp('diagnos|should|recommend', caseSensitive: false).hasMatch(notes.join(' ')), false);
      final empty = demoData(day)..['entries'] = <Json>[];
      expect(wellnessNotes(empty, listOf(empty, 'pets').first, day), contains('No weight has been recorded for Milo yet.'));
      for (final (id, offset) in [('breakfast', 0), ('walk', 0), ('water', 0), ('dinner', 0), ('walk', -4), ('water', -2)]) {
        setOutcome(data, id, addDays(day, offset), {'done': true});
      }
      expect(consistency(data, 'milo', day), greaterThanOrEqualTo(1));
    });

    test('notifications cover overdue care, appointments, vaccines and milestones with stable ids', () {
      final data = demoData(day);
      final now = DateTime(2026, 12, 22, 10);
      final items = notifications(data, day, now);
      expect(items.any((item) => item.id == 'overdue:walk:$day'), true);
      expect(items.any((item) => item.group == 'upcoming' && item.title.contains('check-up')), true);
      expect(upcomingDates(data, 'milo', day, 30).any((item) => item.kind == 'vaccine'), true);
      expect(upcomingDates(data, 'milo', day, 30).any((item) => item.kind == 'milestone'), true);
      (data['inbox']['read'] as Map)['overdue:walk:$day'] = true;
      expect(notifications(data, day, now).firstWhere((item) => item.id == 'overdue:walk:$day').read, true);
      data['settings']['notify']['overdue'] = false;
      expect(notifications(data, day, now).any((item) => item.id.startsWith('overdue')), false);
    });

    test('expenses total by month and category', () {
      final data = demoData(day);
      (data['expenses'] as List)
        ..add(<String, dynamic>{'id': 'z', 'petId': 'milo', 'date': '2026-12-01', 'category': 'food', 'amount': 10.1})
        ..add(<String, dynamic>{'id': 'y', 'petId': 'milo', 'date': '2026-11-30', 'category': 'food', 'amount': 99});
      final summary = expenseSummary(data, 'milo', '2026-12-15');
      final inMonth = listOf(data, 'expenses').where((item) => (item['date'] as String).startsWith('2026-12'));
      expect(summary.total, (inMonth.fold<num>(0, (s, item) => s + (item['amount'] as num)) * 100).round() / 100);
      expect(summary.byCategory['food'],
          closeTo(inMonth.where((item) => item['category'] == 'food').fold<num>(0, (s, item) => s + (item['amount'] as num)), 1e-9));
      expect(expenseSummary(data, 'milo', '2025-01-01').total, 0);
    });

    test('search finds pets, reminders, journal entries, moments, providers and expenses', () {
      final data = demoData(day);
      bool finds(String q, String group) => search(data, q).any((item) => item.group == group);
      expect(finds('milo', 'Pets'), true);
      expect(finds('walk', 'Reminders'), true);
      expect(finds('ear', 'Vet visits'), true);
      expect(finds('rabies', 'Vaccinations'), true);
      expect(finds('lake', 'Moments'), true);
      expect(finds('bath', 'Services'), true);
      expect(finds('kibble', 'Expenses'), true);
      expect(search(data, '   '), isEmpty);
    });
  });

  group('local services, moments, summaries and alerts', () {
    test('tags are lowercase, without #, unique and at most 8', () {
      expect(parseTags('Walks, #lake  park #LAKE'), ['walks', 'lake', 'park']);
      expect(parseTags(''), isEmpty);
      expect(parseTags(List.generate(12, (i) => 't$i').join(' ')).length, 8);
      expect(parseTags('a' * 25), isEmpty);
    });

    test('a booking exports as a calendar event with escaped text and its length', () {
      final ics = bookingIcs(
        {'id': 'b', 'date': '2026-12-24', 'time': '10:30', 'minutes': 45, 'service': 'Bath, brush; nails', 'notes': ''},
        {'name': 'Studio', 'address': '1 Main St'},
        {'name': 'Pip'},
        DateTime.utc(2026, 12, 22, 9),
      );
      expect(ics, contains('BEGIN:VEVENT'));
      expect(ics, contains('DTSTART:20261224T103000'));
      expect(ics, contains('DURATION:PT45M'));
      expect(ics, contains(r'Bath\, brush\; nails'));
      expect(ics, contains('\r\n'));
    });

    test('a booking that overlaps another task for the same pet is reported', () {
      final data = withPet();
      rem(data).add(reminder());
      expect(bookingConflict(data, 'p', day, '08:00', 45)?.id, 'r');
      expect(bookingConflict(data, 'p', day, '09:00', 30), isNull);
      expect(bookingConflict(data, 'p', day, '08:00', 45, ignoreReminderId: 'r'), isNull);
    });

    test('booking status follows the date unless canceled or completed', () {
      final now = DateTime(2026, 12, 22, 9);
      expect(bookingStatus({'date': '2026-12-23', 'time': '10:00', 'status': 'booked'}, day, now), 'upcoming');
      expect(bookingStatus({'date': day, 'time': '10:00', 'status': 'booked'}, day, now), 'today');
      expect(bookingStatus({'date': '2026-12-20', 'time': '10:00', 'status': 'booked'}, day, now), 'past');
      expect(bookingStatus({'date': '2026-12-20', 'time': '10:00', 'status': 'completed'}, day, now), 'completed');
    });

    test('the care streak counts finished days, waits for today and skips empty days', () {
      expect(consistency(withPet(), 'p', day), 0);
      final data = withPet();
      rem(data).add(reminder({'date': addDays(day, -5)}));
      for (var i = 1; i <= 4; i++) {
        setOutcome(data, 'r', addDays(day, -i), {'done': true});
      }
      expect(consistency(data, 'p', day), 4, reason: 'today unfinished does not break it');
      setOutcome(data, 'r', day, {'done': true});
      expect(consistency(data, 'p', day), 5);
      setOutcome(data, 'r', addDays(day, -1), {'done': false});
      expect(consistency(data, 'p', day), 1);
      setOutcome(data, 'r', day, {'done': false});
      expect(consistency(data, 'p', day), 0);
    });

    test('the weekly summary counts done walks and unlinked exercise once each', () {
      final data = withPet();
      rem(data).add(reminder({'date': addDays(day, -5)}));
      setOutcome(data, 'r', day, {'done': true});
      setOutcome(data, 'r', addDays(day, -1), {'done': true});
      (data['entries'] as List)
        ..add(<String, dynamic>{'id': 'e1', 'petId': 'p', 'kind': 'exercise', 'date': day, 'minutes': 30, 'taskKey': 'r|$day', 'notes': ''})
        ..add(<String, dynamic>{'id': 'e2', 'petId': 'p', 'kind': 'exercise', 'date': addDays(day, -2), 'minutes': 20, 'notes': 'Fetch'})
        ..add(<String, dynamic>{'id': 'e3', 'petId': 'p', 'kind': 'exercise', 'date': addDays(day, -9), 'minutes': 50, 'notes': 'Old'});
      final summary = weeklySummary(data, 'p', day);
      expect(summary.walks, 3);
      expect(summary.minutes, 50);
      expect(summary.enough, true);
      expect(weeklySummary(withPet(), 'p', day).enough, false);
    });

    test('alerts fire once in their window and stay quiet in quiet hours', () {
      final data = withPet();
      rem(data).add(reminder({'alert': 10}));
      final due = dueAlerts(data, DateTime(2026, 12, 22, 8, 15), DateTime(2026, 12, 22, 8, 21));
      expect(due.single.key, 'r|$day');
      expect(due.single.body, contains('In 10 minutes'));
      expect(dueAlerts(data, DateTime(2026, 12, 22, 8, 21), DateTime(2026, 12, 22, 8, 25)), isEmpty);
      setOutcome(data, 'r', day, {'done': true});
      expect(dueAlerts(data, DateTime(2026, 12, 22, 8, 15), DateTime(2026, 12, 22, 8, 21)), isEmpty);

      final quiet = {'quietHours': {'on': true, 'from': '22:00', 'to': '07:00'}};
      expect(inQuietHours(quiet, DateTime(2026, 12, 22, 23)), true);
      expect(inQuietHours(quiet, DateTime(2026, 12, 22, 6, 59)), true);
      expect(inQuietHours(quiet, DateTime(2026, 12, 22, 7)), false);
      expect(inQuietHours({'quietHours': {'on': false, 'from': '22:00', 'to': '07:00'}}, DateTime(2026, 12, 22, 23)), false);
    });

    test('providers and bookings are validated and kept through a backup with documents', () {
      final data = demoData(day);
      expect(validateData(data), isNull);
      final broken = clone(data);
      (broken['bookings'] as List).add(clone((broken['bookings'] as List).first as Json));
      expect(validateData(broken), isNotNull);

      final withFile = clone(data);
      (withFile['entries'] as List).add(<String, dynamic>{
        'id': 'v9', 'petId': 'milo', 'kind': 'vet', 'date': day, 'reason': 'Check', 'notes': '',
        'attachments': [{'id': 'f1', 'name': 'lab.pdf', 'type': 'application/pdf', 'size': 3}],
      });
      final text = jsonEncode(buildBackup(withFile, {}, DateTime(2026, 12, 22), {'f1': 'data:application/pdf;base64,JVBE'}));
      final restored = readBackup(text);
      expect(restored.files['f1'], startsWith('data:application/pdf'));
      expect(listOf(restored.data, 'providers'), isNotEmpty);
      expect(listOf(restored.data, 'bookings').length, listOf(data, 'bookings').length);
      expect(fileIds(restored.data), contains('f1'));
    });
  });
}
