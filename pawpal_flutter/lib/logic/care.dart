// Care rules: dates, recurrence, occurrences and their outcomes. Pure Dart, so it is testable.
// Data is kept as JSON maps in exactly the shape the JavaScript app stores, so both apps read the
// same storage and the same backup files.
import 'dart:convert';

typedef Json = Map<String, dynamic>;

Json clone(Json value) => jsonDecode(jsonEncode(value)) as Json;
String str(Object? value) => value is String ? value : '';
bool truthy(Object? value) => value != null && value != false && value != '' && value != 0;
List<Json> listOf(Json data, String key) => (data[key] as List).cast<Json>();

class Category {
  const Category(this.label, this.icon, this.tone);
  final String label, icon, tone;
}

const categories = <String, Category>{
  'meal': Category('Feeding', 'meal', 'peach'),
  'water': Category('Water', 'water', 'mint'),
  'walk': Category('Walking', 'walk', 'mint'),
  'exercise': Category('Exercise', 'exercise', 'mint'),
  'grooming': Category('Grooming', 'grooming', 'butter'),
  'medication': Category('Medication', 'medication', 'lilac'),
  'vaccine': Category('Vaccination', 'vaccine', 'lilac'),
  'vet': Category('Vet appointment', 'vet', 'lilac'),
  'training': Category('Training', 'training', 'butter'),
  'play': Category('Playtime', 'play', 'peach'),
  'health': Category('Health check', 'health', 'lilac'),
  'other': Category('Other', 'other', 'paper'),
};

const repeats = {
  'once': 'Does not repeat',
  'daily': 'Every day',
  'weekly': 'Selected weekdays',
  'interval': 'Every few days',
  'monthly': 'Every month',
};

// ---------- dates (YYYY-MM-DD keys in local time) ----------

String _pad(int value) => value.toString().padLeft(2, '0');
String dateKey([DateTime? date]) {
  final d = date ?? DateTime.now();
  return '${d.year.toString().padLeft(4, '0')}-${_pad(d.month)}-${_pad(d.day)}';
}

DateTime localDate(String key, [String time = '12:00']) {
  final p = key.split('-').map(int.parse).toList();
  final t = time.split(':').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2], t[0], t[1]);
}

String clockTime(DateTime date) => '${_pad(date.hour)}:${_pad(date.minute)}';
final _dateRe = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final _timeRe = RegExp(r'^\d{2}:\d{2}$');
bool isDateKey(Object? value) => value is String && _dateRe.hasMatch(value);
bool isTime(Object? value) => value is String && _timeRe.hasMatch(value);

String addDays(String key, int days) {
  final d = localDate(key);
  return dateKey(DateTime(d.year, d.month, d.day + days, 12));
}

int diffDays(String from, String to) {
  DateTime utc(String key) {
    final p = key.split('-').map(int.parse).toList();
    return DateTime.utc(p[0], p[1], p[2]);
  }
  return (utc(to).difference(utc(from)).inHours / 24).round();
}

/// 0 = Sunday ... 6 = Saturday, like JavaScript's getDay().
int weekday(String key) => localDate(key).weekday % 7;
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;
String weekStart(String key, [int first = 1]) => addDays(key, -((weekday(key) - first + 7) % 7));
String monthStart(String key) => '${key.substring(0, 8)}01';

String addMonths(String key, int months) {
  final p = key.split('-').map(int.parse).toList();
  final index = p[0] * 12 + (p[1] - 1) + months;
  final year = index ~/ 12;
  final month = index % 12 + 1;
  final day = p[2] < daysInMonth(year, month) ? p[2] : daysInMonth(year, month);
  return '$year-${_pad(month)}-${_pad(day)}';
}

bool before(String a, String b) => a.compareTo(b) < 0;
bool after(String a, String b) => a.compareTo(b) > 0;

// ---------- recurrence ----------

List<int> reminderDays(Json reminder) {
  final days = (reminder['days'] as List?)?.cast<num>().map((d) => d.toInt()).toList() ?? const [];
  return days.isNotEmpty ? days : [weekday(reminder['date'] as String)];
}

bool occursOn(Json reminder, String day) {
  final start = reminder['date'] as String;
  final until = str(reminder['until']);
  if (before(day, start) || (until.isNotEmpty && after(day, until))) return false;
  switch (reminder['repeat']) {
    case 'daily':
      return true;
    case 'interval':
      final every = (reminder['every'] as num?)?.toInt() ?? 1;
      return diffDays(start, day) % (every < 1 ? 1 : every) == 0;
    case 'weekly':
      return reminderDays(reminder).contains(weekday(day));
    case 'monthly':
      final p = day.split('-').map(int.parse).toList();
      final wanted = int.parse(start.substring(8));
      final last = daysInMonth(p[0], p[1]);
      return p[2] == (wanted < last ? wanted : last);
    default:
      return day == start;
  }
}

/// The next days a reminder happens, starting at [from]. Stops after [limit] days of searching.
List<String> occurrences(Json reminder, String from, [int count = 1, int limit = 400]) {
  final days = <String>[];
  final start = reminder['date'] as String;
  final until = str(reminder['until']);
  var day = before(from, start) ? start : from;
  for (var i = 0; i < limit && days.length < count; i++, day = addDays(day, 1)) {
    if (until.isNotEmpty && after(day, until)) break;
    if (occursOn(reminder, day)) days.add(day);
  }
  return days;
}

/// One occurrence shown on a day.
class CareRow {
  CareRow({
    required this.reminder,
    required this.originalDay,
    required this.done,
    required this.skipped,
    required this.snoozed,
    required this.moved,
    required this.time,
  });
  final Json reminder;
  final String originalDay, time;
  final bool done, skipped, snoozed, moved;
  String get id => reminder['id'] as String;
  String get key => '$id|$originalDay';
}

Set<String> _activePets(Json data) =>
    listOf(data, 'pets').where((pet) => pet['archived'] != true).map((pet) => pet['id'] as String).toSet();

Json _outcomesOf(Json data, String id) => (data['outcomes'] as Map)[id] == null
    ? <String, dynamic>{}
    : ((data['outcomes'] as Map)[id] as Map).cast<String, dynamic>();

/// Rows for [day]. [petId] null means every pet that is not archived.
List<CareRow> careForDay(Json data, String? petId, String day) {
  final visible = petId == null ? _activePets(data) : null;
  final rows = <CareRow>[];
  for (final reminder in listOf(data, 'reminders')) {
    if (petId != null ? reminder['petId'] != petId : !visible!.contains(reminder['petId'])) continue;
    final outcomes = _outcomesOf(data, reminder['id'] as String);
    void addOccurrence(String originalDay, Map? outcome) {
      final o = outcome ?? const {};
      if (truthy(o['replaced'])) return;
      final later = truthy(o['snoozedUntil']) ? DateTime.parse(o['snoozedUntil'] as String).toLocal() : null;
      final shownDay = later != null ? dateKey(later) : originalDay;
      if (shownDay != day) return;
      rows.add(CareRow(
        reminder: reminder,
        originalDay: originalDay,
        done: o['done'] == true,
        skipped: o['skipped'] == true,
        snoozed: later != null && !truthy(o['moved']),
        moved: later != null && truthy(o['moved']),
        time: later != null ? clockTime(later) : reminder['time'] as String,
      ));
    }

    if (occursOn(reminder, day)) addOccurrence(day, outcomes[day] as Map?);
    for (final entry in outcomes.entries) {
      final o = entry.value as Map;
      if (entry.key != day && truthy(o['snoozedUntil']) && occursOn(reminder, entry.key)) addOccurrence(entry.key, o);
    }
  }
  rows.sort((a, b) {
    final byTime = a.time.compareTo(b.time);
    return byTime != 0 ? byTime : (a.reminder['title'] as String).compareTo(b.reminder['title'] as String);
  });
  return rows;
}

String rowStatus(CareRow row, String day, [DateTime? now]) {
  if (row.done) return 'done';
  if (row.skipped) return 'skipped';
  return localDate(day, row.time).isBefore(now ?? DateTime.now()) ? 'overdue' : 'upcoming';
}

/// Snoozing adds time to whichever is later: now, or the time already shown.
DateTime snoozeUntil(Map? outcome, String day, String time, int minutes, [DateTime? now]) {
  final current = now ?? DateTime.now();
  final scheduled = truthy(outcome?['snoozedUntil'])
      ? DateTime.parse(outcome!['snoozedUntil'] as String).toLocal()
      : localDate(day, time);
  final base = scheduled.isAfter(current) ? scheduled : current;
  return base.add(Duration(minutes: minutes));
}

/// Merge [change] into one occurrence's outcome. null or false values remove the field.
void setOutcome(Json data, String reminderId, String day, Map<String, Object?> change) {
  final all = data['outcomes'] as Map;
  final outcomes = (all[reminderId] ??= <String, dynamic>{}) as Map;
  final next = <String, dynamic>{...?(outcomes[day] as Map?)?.cast<String, dynamic>(), ...change};
  next.removeWhere((_, value) => value == null || value == false);
  if (next.isNotEmpty) {
    outcomes[day] = next;
  } else {
    outcomes.remove(day);
  }
  if (outcomes.isEmpty) all.remove(reminderId);
}

/// Edit one occurrence: hide it from the series and add a one-time copy with the changes.
void editOccurrence(Json data, String id, String day, Json next, String newId) {
  final done = (_outcomesOf(data, id)[day] as Map?)?['done'] == true;
  setOutcome(data, id, day, {'replaced': newId, 'snoozedUntil': null, 'moved': null});
  (data['reminders'] as List).add({...next, 'id': newId, 'repeat': 'once', 'days': <int>[], 'every': 1, 'until': '', 'fromSeries': id});
  if (done) setOutcome(data, newId, next['date'] as String, {'done': true});
}

/// Edit this and later occurrences: end the old series the day before and start a new one.
/// Records before [fromDay] stay with the old series; later ones move with the new series.
String editFuture(Json data, String id, String fromDay, Json next, String newId) {
  final reminders = data['reminders'] as List;
  final index = reminders.indexWhere((item) => (item as Map)['id'] == id);
  final old = index < 0 ? null : reminders[index] as Map;
  if (old == null || !after(fromDay, old['date'] as String)) {
    if (index >= 0) reminders[index] = {...next, 'id': id};
    return id;
  }
  final outcomes = (data['outcomes'] as Map)[id] as Map?;
  final moved = <String, dynamic>{};
  if (outcomes != null) {
    for (final day in outcomes.keys.cast<String>().toList()) {
      if (!before(day, fromDay)) moved[day] = outcomes.remove(day);
    }
    if (outcomes.isEmpty) (data['outcomes'] as Map).remove(id);
  }
  old['until'] = addDays(fromDay, -1);
  final start = next['date'] as String;
  reminders.add({...next, 'id': newId, 'date': before(start, fromDay) ? fromDay : start});
  if (moved.isNotEmpty) (data['outcomes'] as Map)[newId] = moved;
  return newId;
}

/// Another reminder for the same pet, with the same name and time, on a shared day in the next 60 days.
Json? findDuplicate(Json data, Json candidate, [String? ignoreId]) {
  final title = (candidate['title'] as String).trim().toLowerCase();
  final start = candidate['date'] as String;
  final days = occurrences(candidate, start, 60, 400).where((day) => diffDays(start, day) <= 60).toList();
  for (final item in listOf(data, 'reminders')) {
    if (item['id'] != ignoreId &&
        item['petId'] == candidate['petId'] &&
        item['time'] == candidate['time'] &&
        (item['title'] as String).trim().toLowerCase() == title &&
        days.any((day) => occursOn(item, day))) {
      return item;
    }
  }
  return null;
}

void removeReminder(Json data, String id) {
  (data['reminders'] as List).removeWhere((item) => (item as Map)['id'] == id);
  (data['outcomes'] as Map).remove(id);
}

void removeEntry(Json data, String id) {
  final entries = data['entries'] as List;
  final entry = entries.cast<Map?>().firstWhere((item) => item!['id'] == id, orElse: () => null);
  if (truthy(entry?['followUpReminderId'])) removeReminder(data, entry!['followUpReminderId'] as String);
  entries.removeWhere((item) => (item as Map)['id'] == id);
  (data['expenses'] as List).removeWhere((item) => (item as Map)['entryId'] == id);
}

void removePet(Json data, String id) {
  for (final reminder in listOf(data, 'reminders').where((item) => item['petId'] == id).toList()) {
    removeReminder(data, reminder['id'] as String);
  }
  for (final list in ['pets', 'entries', 'expenses', 'memories', 'bookings']) {
    (data[list] as List).removeWhere((item) => (item as Map)[list == 'pets' ? 'id' : 'petId'] == id);
  }
  if (data['activePetId'] == id) {
    final next = listOf(data, 'pets').where((pet) => pet['archived'] != true);
    data['activePetId'] = next.isEmpty ? null : next.first['id'];
  }
}

Json defaultSettings() => {
      'name': '',
      'theme': 'system',
      'dateFormat': 'mdy',
      'clock': '12',
      'unit': 'kg',
      'currency': 'USD',
      'weekStart': 1,
      'motion': 'system',
      'collapseDone': false,
      'onboarded': false,
      'notify': {'overdue': true, 'upcoming': true, 'vaccines': true, 'milestones': true, 'bookings': true},
      // Flutter-only settings; the web app keeps them untouched.
      'textScale': 1.0,
      'alerts': false,
      'quietHours': {'on': false, 'from': '22:00', 'to': '07:00'},
      'summaryHidden': <String, dynamic>{},
    };

Json emptyData() => {
      'version': 2,
      'settings': defaultSettings(),
      'activePetId': null,
      'pets': <Json>[],
      'reminders': <Json>[],
      'outcomes': <String, dynamic>{},
      'entries': <Json>[],
      'expenses': <Json>[],
      'memories': <Json>[],
      'providers': <Json>[],
      'bookings': <Json>[],
      'inbox': {'read': <String, dynamic>{}},
    };

Json demoData([String? todayKey]) {
  final today = todayKey ?? dateKey();
  String day(int offset) => addDays(today, offset);
  final data = emptyData();
  data['settings']['onboarded'] = true;
  data['settings']['name'] = 'friend';
  data['activePetId'] = 'milo';
  data['pets'] = <Json>[
    {
      'id': 'milo', 'name': 'Milo', 'species': 'Dog', 'breed': 'Golden retriever', 'sample': true, 'sex': 'male',
      'color': 'Golden', 'birthday': addMonths(day(9), -12 * 4), 'adoption': addMonths(day(-40), -12 * 3),
      'traits': 'Gentle, nosy, terrified of the vacuum', 'favorites': 'Lake swims, tennis balls, carrots',
    },
  ];
  data['reminders'] = <Json>[
    {'id': 'breakfast', 'title': 'Breakfast', 'petId': 'milo', 'date': day(-30), 'time': '07:00', 'repeat': 'daily', 'category': 'meal', 'notes': '1 cup of kibble.'},
    {'id': 'walk', 'title': 'Morning walk', 'petId': 'milo', 'date': day(-30), 'time': '08:30', 'repeat': 'daily', 'category': 'walk', 'notes': 'Bring a water bottle for Milo.'},
    {'id': 'water', 'title': 'Fresh water', 'petId': 'milo', 'date': day(-30), 'time': '12:00', 'repeat': 'daily', 'category': 'water', 'notes': ''},
    {'id': 'dinner', 'title': 'Dinner', 'petId': 'milo', 'date': day(-30), 'time': '18:00', 'repeat': 'daily', 'category': 'meal', 'notes': ''},
    {'id': 'brush', 'title': 'Brush coat', 'petId': 'milo', 'date': day(-30), 'time': '19:30', 'repeat': 'weekly', 'days': [1, 4], 'category': 'grooming', 'notes': ''},
    {'id': 'heartworm', 'title': 'Heartworm chew', 'petId': 'milo', 'date': day(-3), 'time': '09:00', 'repeat': 'monthly', 'category': 'medication', 'notes': 'As prescribed by the vet.'},
    {'id': 'checkup', 'title': 'Annual check-up', 'petId': 'milo', 'date': day(9), 'time': '10:30', 'repeat': 'once', 'category': 'vet', 'notes': 'Bring vaccination card.'},
  ];
  for (var offset = -6; offset <= 0; offset++) {
    for (final id in ['breakfast', 'walk', 'water', 'dinner']) {
      if (offset == 0 && id != 'breakfast') continue;
      if ((offset == -4 && id == 'walk') || (offset == -2 && id == 'water')) continue;
      setOutcome(data, id, day(offset), {'done': true});
    }
  }
  data['entries'] = <Json>[
    {'id': 'w1', 'petId': 'milo', 'kind': 'weight', 'date': day(-120), 'weight': 27.2, 'notes': ''},
    {'id': 'w2', 'petId': 'milo', 'kind': 'weight', 'date': day(-88), 'weight': 27.6, 'notes': ''},
    {'id': 'w3', 'petId': 'milo', 'kind': 'weight', 'date': day(-57), 'weight': 27.9, 'notes': ''},
    {'id': 'w4', 'petId': 'milo', 'kind': 'weight', 'date': day(-30), 'weight': 28.1, 'notes': ''},
    {'id': 'w5', 'petId': 'milo', 'kind': 'weight', 'date': day(-14), 'weight': 28, 'notes': ''},
    {'id': 'w6', 'petId': 'milo', 'kind': 'weight', 'date': day(-2), 'weight': 28.4, 'notes': 'After a long weekend of treats.'},
    {'id': 'v1', 'petId': 'milo', 'kind': 'vet', 'date': day(-45), 'clinic': 'Sample clinic', 'vet': 'Dr. Example', 'reason': 'Itchy ear', 'notes': 'Ear cleaned. Owner to check again in a month.'},
    {'id': 'x1', 'petId': 'milo', 'kind': 'vaccine', 'date': day(-345), 'vaccine': 'Rabies', 'clinic': 'Sample clinic', 'nextDue': day(20), 'notes': ''},
    {'id': 'm1', 'petId': 'milo', 'kind': 'mood', 'date': day(-1), 'level': 'great', 'notes': 'Zoomies after the bath.'},
    {'id': 'e1', 'petId': 'milo', 'kind': 'exercise', 'date': day(-1), 'minutes': 45, 'notes': 'Long walk by the lake.'},
  ];
  data['expenses'] = <Json>[
    {'id': 'ex1', 'petId': 'milo', 'date': day(-5), 'category': 'food', 'amount': 54, 'notes': 'Kibble, 12 kg bag'},
    {'id': 'ex2', 'petId': 'milo', 'date': day(-20), 'category': 'grooming', 'amount': 35, 'notes': 'Bath and nail trim'},
    {'id': 'ex3', 'petId': 'milo', 'date': day(-45), 'category': 'vet', 'amount': 80, 'notes': 'Ear check', 'entryId': 'v1'},
  ];
  data['memories'] = <Json>[
    {'id': 'mem1', 'petId': 'milo', 'date': day(-30), 'title': 'First swim at the lake', 'notes': 'He refused to come out for twenty minutes.', 'tags': ['lake', 'firsts'], 'saved': true},
    {'id': 'mem2', 'petId': 'milo', 'date': day(-75), 'title': 'Learned to shake hands', 'notes': 'Only for carrots.', 'tags': ['training', 'firsts']},
  ];
  data['providers'] = <Json>[
    {
      'id': 'groomer', 'name': 'Sample grooming studio', 'kind': 'grooming', 'address': '12 Example Street', 'phone': '', 'website': '',
      'hours': 'Mon–Sat, 8 AM–6 PM', 'notes': 'They take breaks when Milo gets wiggly.', 'saved': true,
      'services': [
        {'id': 'bath', 'name': 'Bath & brush', 'minutes': 45, 'price': 35},
        {'id': 'nails', 'name': 'Nail trim', 'minutes': 15, 'price': 18},
      ],
    },
    {
      'id': 'clinic', 'name': 'Sample clinic', 'kind': 'vet', 'address': '', 'phone': '', 'website': '', 'hours': '', 'notes': '',
      'services': [
        {'id': 'checkup', 'name': 'Check-up', 'minutes': 30, 'price': 80},
      ],
    },
  ];
  (data['reminders'] as List).add({
    'id': 'groom-booking', 'title': 'Bath & brush at Sample grooming studio', 'petId': 'milo', 'date': day(4), 'time': '10:00',
    'repeat': 'once', 'category': 'grooming', 'notes': '', 'bookingId': 'b1', 'alert': 60,
  });
  data['bookings'] = <Json>[
    {
      'id': 'b1', 'petId': 'milo', 'providerId': 'groomer', 'service': 'Bath & brush', 'minutes': 45, 'price': 35, 'date': day(4),
      'time': '10:00', 'notes': 'Sensitive around his back paws.', 'status': 'booked', 'reminderId': 'groom-booking',
    },
    {
      'id': 'b0', 'petId': 'milo', 'providerId': 'groomer', 'service': 'Bath & brush', 'minutes': 45, 'price': 35, 'date': day(-20),
      'time': '10:00', 'notes': '', 'status': 'completed', 'expenseId': 'ex2',
    },
  ];
  return data;
}
