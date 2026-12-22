// Summaries computed only from stored records: weights, care stats, notifications, dates, search.
import 'care.dart';
import 'format.dart';
import 'storage.dart';

class WeightPoint {
  const WeightPoint(this.id, this.date, this.kg);
  final String id, date;
  final double kg;
}

/// Weights oldest first. Entries on the same date keep the order they were added, so the last one is the latest.
List<WeightPoint> weightSeries(Json data, String petId) {
  final entries = listOf(data, 'entries');
  final indexed = [
    for (var i = 0; i < entries.length; i++)
      if (entries[i]['petId'] == petId && entries[i]['kind'] == 'weight') (i, entries[i]),
  ];
  indexed.sort((a, b) {
    final byDate = (a.$2['date'] as String).compareTo(b.$2['date'] as String);
    return byDate != 0 ? byDate : a.$1 - b.$1;
  });
  return [for (final (_, e) in indexed) WeightPoint(e['id'] as String, e['date'] as String, (e['weight'] as num).toDouble())];
}

const ranges = {'7': '7 days', '30': '30 days', '90': '90 days', '365': '1 year', 'all': 'All'};

List<WeightPoint> inRange(List<WeightPoint> series, String range, String today) {
  if (range == 'all') return series;
  final from = addDays(today, -int.parse(range) + 1);
  return series.where((p) => !before(p.date, from) && !after(p.date, today)).toList();
}

class WeightSummary {
  const WeightSummary(this.latest, this.previous, this.change);
  final WeightPoint? latest, previous;
  final double? change;
}

WeightSummary weightSummary(List<WeightPoint> series) {
  final latest = series.isEmpty ? null : series.last;
  final previous = series.length < 2 ? null : series[series.length - 2];
  final change = latest != null && previous != null ? double.parse((latest.kg - previous.kg).toStringAsFixed(3)) : null;
  return WeightSummary(latest, previous, change);
}

class CareStats {
  int due = 0, done = 0, skipped = 0, activeDays = 0, perfectDays = 0;
  final Map<String, int> byCategory = {};
  String start = '';
  double? get rate => due == 0 ? null : done / due;
}

/// Counts occurrences between two dates (inclusive). Only days up to [today] count as due.
CareStats careStats(Json data, String? petId, String from, String to, String today) {
  final stats = CareStats()..start = from;
  final entries = listOf(data, 'entries');
  for (var day = from; !after(day, to) && !after(day, today); day = addDays(day, 1)) {
    final rows = careForDay(data, petId, day);
    final done = rows.where((row) => row.done).toList();
    final due = rows.where((row) => !row.skipped).toList();
    stats.due += due.length;
    stats.done += done.length;
    stats.skipped += rows.length - due.length;
    if (done.isNotEmpty || entries.any((e) => e['date'] == day && (petId == null || e['petId'] == petId))) stats.activeDays++;
    if (due.isNotEmpty && done.length == due.length) stats.perfectDays++;
    for (final row in done) {
      final category = row.reminder['category'] as String;
      stats.byCategory[category] = (stats.byCategory[category] ?? 0) + 1;
    }
  }
  return stats;
}

List<CareStats> weeklyRates(Json data, String? petId, String today, [int weeks = 8, int first = 1]) {
  final current = weekStart(today, first);
  return [
    for (var i = 0; i < weeks; i++)
      careStats(data, petId, addDays(current, -7 * (weeks - 1 - i)), addDays(addDays(current, -7 * (weeks - 1 - i)), 6), today),
  ];
}

/// Days in a row (ending yesterday, or today if all done) on which every due task was done.
int consistency(Json data, String? petId, String today) {
  var count = 0;
  final todayRows = careForDay(data, petId, today).where((row) => !row.skipped).toList();
  var day = todayRows.isNotEmpty && todayRows.every((row) => row.done) ? today : addDays(today, -1);
  for (var i = 0; i < 365; i++, day = addDays(day, -1)) {
    final rows = careForDay(data, petId, day).where((row) => !row.skipped).toList();
    if (rows.isEmpty) {
      if (i > 60) break;
      continue;
    }
    if (!rows.every((row) => row.done)) break;
    count++;
  }
  return count;
}

/// Plain sentences derived from records. Never health advice.
List<String> wellnessNotes(Json data, Json pet, String today) {
  final notes = <String>[];
  final week = weekStart(today, prefs.weekStart);
  final petId = pet['id'] as String;
  final name = pet['name'] as String;
  final stats = careStats(data, petId, week, addDays(week, 6), today);
  final walks = (stats.byCategory['walk'] ?? 0) +
      listOf(data, 'entries')
          .where((e) => e['petId'] == petId && e['kind'] == 'exercise' && !before(e['date'] as String, week) && !after(e['date'] as String, today))
          .length;
  if (walks > 0) notes.add('$name has completed ${plural(walks, 'walk or exercise session', 'walks and exercise sessions')} this week.');
  final series = weightSeries(data, petId);
  if (series.isNotEmpty) {
    final days = diffDays(series.last.date, today);
    notes.add(days == 0 ? 'A weight was recorded today.' : 'The last weight entry was ${plural(days, 'day')} ago.');
  } else {
    notes.add('No weight has been recorded for $name yet.');
  }
  var grooming = 0;
  for (var day = today; !after(day, addDays(week, 6)); day = addDays(day, 1)) {
    grooming += careForDay(data, petId, day).where((row) => row.reminder['category'] == 'grooming' && !row.done).length;
  }
  if (grooming > 0) notes.add('${plural(grooming, 'grooming activity', 'grooming activities')} still scheduled this week.');
  if (stats.rate != null) notes.add('${(stats.rate! * 100).round()}% of this week’s tasks so far are done.');
  return notes;
}

/// A dated item: a vaccination due, an appointment or a milestone.
class DatedItem {
  const DatedItem({
    required this.id,
    required this.date,
    required this.icon,
    required this.petId,
    required this.title,
    required this.kind,
    this.time,
    this.reminderId,
    this.entryId,
  });
  final String id, date, icon, petId, title, kind;
  final String? time, reminderId, entryId;
}

/// Vaccines due, appointments, birthdays and adoption anniversaries.
List<DatedItem> upcomingDates(Json data, String? petId, String today, [int days = 30]) {
  final end = addDays(today, days);
  final pets = listOf(data, 'pets').where((pet) => pet['archived'] != true && (petId == null || pet['id'] == petId)).toList();
  final ids = pets.map((pet) => pet['id']).toSet();
  final items = <DatedItem>[];
  for (final entry in listOf(data, 'entries')) {
    final nextDue = str(entry['nextDue']);
    if (ids.contains(entry['petId']) && entry['kind'] == 'vaccine' && nextDue.isNotEmpty && !after(nextDue, end) &&
        !before(nextDue, addDays(today, -14))) {
      items.add(DatedItem(
        id: 'vaccine:${entry['id']}', date: nextDue, icon: 'vaccine', petId: entry['petId'] as String,
        title: '${truthy(entry['vaccine']) ? entry['vaccine'] : 'Vaccination'} due', kind: 'vaccine', entryId: entry['id'] as String,
      ));
    }
  }
  final outcomes = data['outcomes'] as Map;
  for (final reminder in listOf(data, 'reminders')) {
    if (!ids.contains(reminder['petId']) || !['vet', 'vaccine'].contains(reminder['category'])) continue;
    for (final date in occurrences(reminder, today, 3, days + 1)) {
      final outcome = (outcomes[reminder['id']] as Map?)?[date] as Map?;
      if (outcome?['done'] == true || truthy(outcome?['replaced'])) continue;
      items.add(DatedItem(
        id: 'appt:${reminder['id']}:$date', date: date, time: reminder['time'] as String,
        icon: categories[reminder['category']]!.icon, petId: reminder['petId'] as String, title: reminder['title'] as String,
        kind: 'appointment', reminderId: reminder['id'] as String,
      ));
    }
  }
  for (final pet in pets) {
    items.addAll(nextMilestones(pet, today).where((m) => !after(m.date, end)));
  }
  items.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : (a.time ?? '').compareTo(b.time ?? '');
  });
  return items;
}

String _anniversary(String start, int year) {
  final leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
  return start.substring(5) == '02-29' && !leap ? '$year-02-28' : '$year${start.substring(4)}';
}

const _milestoneFields = [('birthday', 'birthday', 'gift'), ('adoption', 'adoption anniversary', 'star')];

/// The next birthday and adoption anniversary on or after today.
List<DatedItem> nextMilestones(Json pet, String today) {
  final result = <DatedItem>[];
  for (final (field, word, icon) in _milestoneFields) {
    final start = str(pet[field]);
    if (start.isEmpty || after(start, today)) continue;
    final year = int.parse(today.substring(0, 4));
    for (final y in [year, year + 1]) {
      final date = _anniversary(start, y);
      final years = y - int.parse(start.substring(0, 4));
      if (!before(date, today) && years > 0) {
        result.add(DatedItem(
          id: '$field:${pet['id']}:$y', date: date, icon: icon, petId: pet['id'] as String, kind: 'milestone',
          title: '${pet['name']}’s ${ordinal(years)} $word',
        ));
        break;
      }
    }
  }
  return result;
}

/// Every birthday and anniversary from the start date up to today, for the memories timeline.
List<DatedItem> pastMilestones(Json pet, String today) {
  final result = <DatedItem>[];
  for (final (field, word, icon) in _milestoneFields) {
    final start = str(pet[field]);
    if (start.isEmpty || after(start, today)) continue;
    final petId = pet['id'] as String;
    if (field == 'adoption') {
      result.add(DatedItem(id: '$field:$petId:start', date: start, icon: 'heart', petId: petId, kind: 'milestone', title: '${pet['name']} came home'));
    }
    final first = int.parse(start.substring(0, 4));
    for (var y = first + 1;; y++) {
      final date = _anniversary(start, y);
      if (after(date, today)) break;
      result.add(DatedItem(id: '$field:$petId:$y', date: date, icon: icon, petId: petId, kind: 'milestone', title: '${pet['name']}’s ${ordinal(y - first)} $word'));
    }
  }
  return result;
}

/// An in-app notification. Ids are stable so read state survives recomputing them.
class InboxItem {
  const InboxItem({
    required this.id,
    required this.group,
    required this.icon,
    required this.tone,
    required this.petId,
    required this.date,
    required this.title,
    required this.body,
    required this.href,
    required this.read,
  });
  final String id, group, icon, tone, petId, date, title, body, href;
  final bool read;
}

List<InboxItem> notifications(Json data, String today, [DateTime? now]) {
  final notify = (data['settings'] as Map)['notify'] as Map;
  final read = ((data['inbox'] as Map)['read'] as Map);
  final petName = {for (final pet in listOf(data, 'pets')) pet['id']: pet['name']};
  final items = <InboxItem>[];
  InboxItem make(String id, String group, String icon, String tone, String petId, String date, String title, String body, String href) =>
      InboxItem(id: id, group: group, icon: icon, tone: tone, petId: petId, date: date, title: title, body: body, href: href, read: read[id] == true);
  if (notify['overdue'] == true || notify['upcoming'] == true) {
    for (final day in [addDays(today, -1), today]) {
      for (final row in careForDay(data, null, day)) {
        final status = rowStatus(row, day, now);
        final petId = row.reminder['petId'] as String;
        final title = '${row.reminder['title']} for ${petName[petId]}';
        if (status == 'overdue' && notify['overdue'] == true) {
          items.add(make('overdue:${row.id}:${row.originalDay}', 'overdue', 'clock', 'peach', petId, day, title,
              'Was due ${day == today ? '' : 'yesterday '}at ${formatTime(row.time)}.', '/calendar/$day'));
        } else if (status == 'upcoming' && day == today && notify['upcoming'] == true) {
          items.add(make('today:${row.id}:${row.originalDay}', 'today', categories[row.reminder['category']]!.icon, 'mint', petId, day, title,
              'Today at ${formatTime(row.time)}.', '/today'));
        }
      }
    }
  }
  for (final item in upcomingDates(data, null, today, 14)) {
    if (item.kind == 'vaccine' && notify['vaccines'] != true) continue;
    if (item.kind == 'milestone' && notify['milestones'] != true) continue;
    if (item.kind == 'appointment' && (notify['upcoming'] != true || item.date == today)) continue;
    if (item.kind == 'appointment' && listOf(data, 'reminders').any((r) => r['id'] == item.reminderId && r['bookingId'] != null)) continue;
    final milestone = item.kind == 'milestone';
    items.add(make(
      item.id, milestone ? 'milestones' : 'upcoming', item.icon, milestone ? 'butter' : 'lilac', item.petId, item.date,
      milestone ? item.title : '${item.title} for ${petName[item.petId]}',
      '${formatDate(item.date, 'long')}${item.time != null ? ' at ${formatTime(item.time!)}' : ''} (${relativeDay(item.date, today)}).',
      item.kind == 'vaccine' ? '/wellness' : milestone ? '/moments' : '/calendar/${item.date}',
    ));
  }
  if (notify['bookings'] != false) {
    final providers = {for (final provider in listOf(data, 'providers')) provider['id']: provider['name']};
    for (final booking in listOf(data, 'bookings')) {
      final date = booking['date'] as String;
      if (booking['status'] != 'booked' || before(date, today) || after(date, addDays(today, 2)) || !petName.containsKey(booking['petId'])) continue;
      items.add(make(
        'booking:${booking['id']}:$date', 'bookings', 'calendar', 'butter', booking['petId'] as String, date,
        '${booking['service']} for ${petName[booking['petId']]}',
        '${_capital(relativeDay(date, today))} at ${formatTime(booking['time'] as String)}${providers[booking['providerId']] != null ? ', ${providers[booking['providerId']]}' : ''}.',
        '/bookings',
      ));
    }
  }
  return items;
}

class ExpenseSummary {
  const ExpenseSummary(this.list, this.byCategory, this.total);
  final List<Json> list;
  final Map<String, double> byCategory;
  final double total;
}

ExpenseSummary expenseSummary(Json data, String? petId, String month) {
  final prefix = monthStart(month).substring(0, 7);
  final list = listOf(data, 'expenses')
      .where((item) => (petId == null || item['petId'] == petId) && (item['date'] as String).startsWith(prefix))
      .toList()
    ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  final byCategory = {for (final key in expenseCategories.keys) key: 0.0};
  var total = 0.0;
  for (final item in list) {
    final amount = (item['amount'] as num).toDouble();
    byCategory[item['category'] as String] = byCategory[item['category']]! + amount;
    total += amount;
  }
  return ExpenseSummary(list, byCategory, (total * 100).round() / 100);
}

/// A search hit. [route] opens a page; [action] and [id] open an editor.
class SearchResult {
  const SearchResult({required this.group, required this.icon, required this.title, required this.detail, this.route, this.action, this.id});
  final String group, icon, title, detail;
  final String? route, action, id;
}

/// Search across everything the user wrote.
List<SearchResult> search(Json data, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  bool has(List<Object?> values) => values.any((v) => v is String && v.toLowerCase().contains(q));
  final petName = {for (final pet in listOf(data, 'pets')) pet['id']: pet['name'] as String};
  final results = <SearchResult>[];
  for (final pet in listOf(data, 'pets')) {
    if (has([pet['name'], pet['breed'], pet['species'], pet['traits'], pet['favorites'], pet['allergies'], pet['medical'], pet['microchip'], pet['clinic']])) {
      final kind = truthy(pet['breed']) ? pet['breed'] : pet['species'];
      results.add(SearchResult(
        group: 'Pets', icon: 'paw', title: pet['name'] as String,
        detail: [kind, if (pet['archived'] == true) 'archived'].whereType<String>().where((s) => s.isNotEmpty).join(', '),
        route: '/pet/${pet['id']}',
      ));
    }
  }
  for (final item in listOf(data, 'reminders')) {
    final category = categories[item['category']]!;
    if (has([item['title'], item['notes'], category.label])) {
      results.add(SearchResult(group: 'Reminders', icon: category.icon, title: item['title'] as String,
          detail: '${petName[item['petId']]}, ${formatTime(item['time'] as String)}', action: 'reminder-edit', id: item['id'] as String));
    }
  }
  for (final entry in listOf(data, 'entries')) {
    final kind = entry['kind'] as String;
    if (has([entry['notes'], entry['clinic'], entry['vet'], entry['reason'], entry['vaccine'], entry['medication'], entry['detail'],
      kind == 'weight' ? formatWeight(entry['weight'] as num) : ''])) {
      final title = [entry['reason'], entry['vaccine'], entry['medication'], entry['notes']].firstWhere(truthy, orElse: () => kind) as String;
      results.add(SearchResult(
        group: kind == 'vet' ? 'Vet visits' : kind == 'vaccine' ? 'Vaccinations' : 'Journal', icon: kind == 'weight' ? 'weight' : kind,
        title: title, detail: '${petName[entry['petId']]}, ${formatDate(entry['date'] as String)}', action: 'entry-edit', id: entry['id'] as String,
      ));
    }
  }
  for (final memory in listOf(data, 'memories')) {
    if (has([memory['title'], memory['notes'], memory['alt'], ...((memory['tags'] as List?) ?? const [])])) {
      results.add(SearchResult(group: 'Moments', icon: 'memories', title: memory['title'] as String, route: '/moment/${memory['id']}',
          detail: '${petName[memory['petId']]}, ${formatDate(memory['date'] as String)}', action: 'memory-edit', id: memory['id'] as String));
    }
  }
  for (final expense in listOf(data, 'expenses')) {
    final label = expenseCategories[expense['category']]!;
    if (has([expense['notes'], label])) {
      results.add(SearchResult(group: 'Expenses', icon: 'expenses', title: truthy(expense['notes']) ? expense['notes'] as String : label,
          detail: '${petName[expense['petId']]}, ${formatDate(expense['date'] as String)}', action: 'expense-edit', id: expense['id'] as String));
    }
  }
  for (final provider in listOf(data, 'providers')) {
    if (has([provider['name'], provider['address'], provider['notes'], provider['hours'], ...servicesOfProvider(provider).map((s) => s['name'])])) {
      results.add(SearchResult(group: 'Services', icon: 'services', title: provider['name'] as String,
          detail: [providerKindLabel(provider), provider['address']].where(truthy).join(', '), route: '/provider/${provider['id']}'));
    }
  }
  return results.take(40).toList();
}

String _capital(String text) => text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
List<Map> servicesOfProvider(Json provider) => [for (final item in (provider['services'] as List?) ?? const []) item as Map];
String providerKindLabel(Json provider) => const {
      'vet': 'Vet', 'grooming': 'Grooming', 'walking': 'Walking', 'sitting': 'Sitting', 'training': 'Training',
    }[provider['kind']] ??
    'Other';
