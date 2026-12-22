// Features that live only on this device: your own providers and bookings, moments, the weekly summary and alerts.
import 'care.dart';
import 'format.dart';

class ProviderKind {
  const ProviderKind(this.label, this.icon, this.category, this.tone);
  final String label, icon, category, tone;
}

/// [category] is the reminder category a booking with this kind of provider gets.
const providerKinds = <String, ProviderKind>{
  'vet': ProviderKind('Vets', 'vet', 'vet', 'lilac'),
  'grooming': ProviderKind('Grooming', 'grooming', 'grooming', 'butter'),
  'walking': ProviderKind('Walking', 'walk', 'walk', 'mint'),
  'sitting': ProviderKind('Sitting', 'paw', 'other', 'peach'),
  'training': ProviderKind('Training', 'training', 'training', 'butter'),
  'other': ProviderKind('Other', 'other', 'other', 'paper'),
};

ProviderKind kindOf(Json? provider) => providerKinds[provider?['kind']] ?? providerKinds['other']!;

Json? providerById(Json data, String? id) => listOf(data, 'providers').where((item) => item['id'] == id).firstOrNull;
Json? bookingById(Json data, String? id) => listOf(data, 'bookings').where((item) => item['id'] == id).firstOrNull;

List<Json> servicesOf(Json? provider) => [for (final item in (provider?['services'] as List?) ?? const []) (item as Map).cast<String, dynamic>()];

/// The lowest service price, for sorting and the "from" label.
num? lowestPrice(Json provider) {
  final prices = servicesOf(provider).map((service) => service['price']).whereType<num>();
  return prices.isEmpty ? null : prices.reduce((a, b) => a < b ? a : b);
}

/// 'canceled', 'completed', 'today', 'upcoming' or 'past' (the time went by and it was not marked completed).
String bookingStatus(Json booking, String today, DateTime now) {
  final status = booking['status'];
  if (status == 'canceled' || status == 'completed') return status as String;
  final date = booking['date'] as String;
  if (after(date, today)) return 'upcoming';
  if (before(date, today)) return 'past';
  return 'today';
}

DateTime bookingStart(Json booking) {
  final day = localDate(booking['date'] as String);
  final parts = (booking['time'] as String).split(':').map(int.parse).toList();
  return DateTime(day.year, day.month, day.day, parts[0], parts[1]);
}

/// Another task for the same pet that overlaps the chosen time, so the person can pick a different slot.
CareRow? bookingConflict(Json data, String petId, String date, String time, int minutes, {String? ignoreReminderId}) {
  int at(String t) => int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3));
  final start = at(time), end = start + (minutes <= 0 ? 30 : minutes);
  for (final row in careForDay(data, petId, date)) {
    if (row.id == ignoreReminderId || row.skipped) continue;
    final other = at(row.time);
    final otherEnd = other + (row.reminder['bookingId'] != null ? 45 : 15);
    if (other < end && otherEnd > start) return row;
  }
  return null;
}

String _icsText(String value) => value.replaceAll(r'\', r'\\').replaceAll(';', r'\;').replaceAll(',', r'\,').replaceAll('\n', r'\n');
String _icsStamp(DateTime t) =>
    '${t.year.toString().padLeft(4, '0')}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}T'
    '${t.hour.toString().padLeft(2, '0')}${t.minute.toString().padLeft(2, '0')}00';

/// A calendar file (.ics) for one booking, in local time, so it can be added to any calendar app.
String bookingIcs(Json booking, Json? provider, Json? pet, DateTime now) {
  final start = bookingStart(booking);
  final minutes = (booking['minutes'] as num?)?.toInt() ?? 30;
  final utc = now.toUtc();
  final lines = [
    'BEGIN:VCALENDAR', 'VERSION:2.0', 'PRODID:-//PawPal//Bookings//EN', 'BEGIN:VEVENT',
    'UID:${booking['id']}@pawpal.local',
    'DTSTAMP:${_icsStamp(utc)}Z',
    'DTSTART:${_icsStamp(start)}',
    'DURATION:PT${minutes}M',
    'SUMMARY:${_icsText('${booking['service']}${pet != null ? ' for ${pet['name']}' : ''}')}',
    if (truthy(provider?['address'])) 'LOCATION:${_icsText('${provider!['name']}, ${provider['address']}')}' else if (provider != null) 'LOCATION:${_icsText(provider['name'] as String)}',
    if (truthy(booking['notes'])) 'DESCRIPTION:${_icsText(booking['notes'] as String)}',
    'END:VEVENT', 'END:VCALENDAR',
  ];
  return '${lines.join('\r\n')}\r\n';
}

/// A map search the person opens themselves; nothing is sent unless they follow the link.
String mapsUrl(Json provider) => 'https://www.openstreetmap.org/search?query=${Uri.encodeQueryComponent('${provider['name']} ${provider['address'] ?? ''}'.trim())}';

String websiteUrl(String value) => RegExp('^https?://', caseSensitive: false).hasMatch(value) ? value : 'https://$value';

// ---------- moments ----------

List<String> tagsOf(Json moment) => [for (final tag in (moment['tags'] as List?) ?? const []) if (tag is String && tag.isNotEmpty) tag];

/// Turns "Walks, #lake  park" into ['walks', 'lake', 'park'].
List<String> parseTags(String text) {
  final seen = <String>{};
  return [
    for (final raw in text.split(RegExp(r'[\s,]+')))
      if (raw.replaceAll('#', '').trim().toLowerCase() case final tag when tag.isNotEmpty && tag.length <= 24 && seen.add(tag)) tag,
  ].take(8).toList();
}

/// Tags used across moments, most used first.
List<(String, int)> tagCounts(Json data, [String? petId]) {
  final counts = <String, int>{};
  for (final moment in listOf(data, 'memories')) {
    if (petId != null && moment['petId'] != petId) continue;
    for (final tag in tagsOf(moment)) {
      counts[tag] = (counts[tag] ?? 0) + 1;
    }
  }
  final list = [for (final e in counts.entries) (e.key, e.value)]..sort((a, b) => b.$2 != a.$2 ? b.$2.compareTo(a.$2) : a.$1.compareTo(b.$1));
  return list;
}

/// Moments from this day in earlier years.
List<Json> onThisDay(Json data, String today, [String? petId]) => listOf(data, 'memories')
    .where((m) => (petId == null || m['petId'] == petId) && (m['date'] as String).substring(5) == today.substring(5) && before(m['date'] as String, today))
    .toList()
  ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));

// ---------- weekly summary ----------

class SummaryItem {
  const SummaryItem(this.title, this.date, this.time, this.minutes);
  final String title, date;
  final String? time;
  final int? minutes;
}

class WeeklySummary {
  const WeeklySummary(this.start, this.end, this.items);
  final String start, end;
  final List<SummaryItem> items;
  int get walks => items.length;
  int get minutes => items.fold(0, (sum, item) => sum + (item.minutes ?? 0));
  bool get enough => items.length >= 2;
  String get key => start;
}

/// Walks and exercise counted from the last seven days of records: done walk or exercise tasks,
/// plus exercise journal entries that are not already linked to one of those tasks. Descriptive only.
WeeklySummary weeklySummary(Json data, String petId, String today) {
  final start = addDays(today, -6);
  final items = <SummaryItem>[];
  final linked = <String>{};
  for (final entry in listOf(data, 'entries')) {
    if (entry['petId'] == petId && truthy(entry['taskKey'])) linked.add(entry['taskKey'] as String);
  }
  for (var day = start; !after(day, today); day = addDays(day, 1)) {
    for (final row in careForDay(data, petId, day)) {
      if (!row.done || !const ['walk', 'exercise'].contains(row.reminder['category'])) continue;
      final entry = listOf(data, 'entries').where((e) => e['taskKey'] == row.key).firstOrNull;
      items.add(SummaryItem(row.reminder['title'] as String, day, row.time, (entry?['minutes'] as num?)?.toInt()));
    }
  }
  for (final entry in listOf(data, 'entries')) {
    final date = entry['date'] as String;
    if (entry['petId'] != petId || entry['kind'] != 'exercise' || before(date, start) || after(date, today)) continue;
    if (truthy(entry['taskKey']) && linked.contains(entry['taskKey'])) continue;
    items.add(SummaryItem(truthy(entry['notes']) ? entry['notes'] as String : 'Exercise', date, entry['time'] as String?, (entry['minutes'] as num?)?.toInt()));
  }
  items.sort((a, b) => b.date != a.date ? b.date.compareTo(a.date) : (b.time ?? '').compareTo(a.time ?? ''));
  return WeeklySummary(start, today, items);
}

// ---------- alerts ----------

bool inQuietHours(Json settings, DateTime now) {
  final quiet = settings['quietHours'];
  if (quiet is! Map || quiet['on'] != true || !isTime(quiet['from']) || !isTime(quiet['to'])) return false;
  int at(String t) => int.parse(t.substring(0, 2)) * 60 + int.parse(t.substring(3));
  final minute = now.hour * 60 + now.minute, from = at(quiet['from'] as String), to = at(quiet['to'] as String);
  return from <= to ? minute >= from && minute < to : minute >= from || minute < to;
}

class Alert {
  const Alert(this.key, this.title, this.body);
  final String key, title, body;
}

/// Reminders whose alert time fell in the window (from, to]. Each key is 'id|day', so an alert fires once.
List<Alert> dueAlerts(Json data, DateTime from, DateTime to) {
  final petName = {for (final pet in listOf(data, 'pets')) pet['id']: pet['name']};
  final alerts = <Alert>[];
  for (final day in {dateKey(from), dateKey(to)}) {
    for (final row in careForDay(data, null, day)) {
      if (row.done || row.skipped) continue;
      final lead = (row.reminder['alert'] as num?)?.toInt();
      if (lead == null) continue;
      final parts = row.time.split(':').map(int.parse).toList();
      final date = localDate(day);
      final due = DateTime(date.year, date.month, date.day, parts[0], parts[1]);
      final fire = due.subtract(Duration(minutes: lead));
      if (!fire.isAfter(from) || fire.isAfter(to)) continue;
      alerts.add(Alert(row.key, '${row.reminder['title']} for ${petName[row.reminder['petId']] ?? 'your pet'}',
          lead == 0 ? 'Now, at ${formatTime(row.time)}.' : 'In $lead minutes, at ${formatTime(row.time)}.'));
    }
  }
  return alerts;
}

const alertChoices = {-1: 'No alert', 0: 'At the time', 10: '10 min before', 30: '30 min before', 60: '1 hour before'};
