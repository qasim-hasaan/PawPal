// Health records across pets, the weight history with corrections, "Manage today", and the weekly summary card.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../copy.dart';
import '../editors.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/local.dart';
import '../motion.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

// ---------- records: visits, vaccinations, medications and documents ----------

const _recordKinds = {'vet', 'vaccine', 'medication'};

class RecordsScreen extends StatefulWidget {
  const RecordsScreen({super.key});
  @override
  State<RecordsScreen> createState() => _RecordsScreenState();
}

class _RecordsScreenState extends State<RecordsScreen> {
  final _query = TextEditingController();
  String _pet = 'all', _type = 'all', _period = 'all';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _open(AppState state, Json file) async {
    final bytes = await state.photo(file['id'] as String);
    if (bytes == null) return state.notify('${file['name']} is missing from this device. Restore a backup that includes it.');
    state.browser.openBytes(bytes.bytes, bytes.type);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pets = state.visiblePets;
    final petIds = {for (final pet in pets) pet['id']};
    if (_pet != 'all' && !petIds.contains(_pet)) _pet = 'all';
    final q = _query.text.trim().toLowerCase();
    final from = switch (_period) { '30' => addDays(state.today, -30), 'year' => '${state.today.substring(0, 4)}-01-01', _ => '0000' };
    final all = listOf(state.data!, 'entries').where((e) => _recordKinds.contains(e['kind']) && petIds.contains(e['petId'])).toList();
    final list = all.where((e) {
      if (_pet != 'all' && e['petId'] != _pet) return false;
      if (before(e['date'] as String, from)) return false;
      final files = (e['attachments'] as List?) ?? const [];
      if (_type == 'docs' ? files.isEmpty : _type != 'all' && e['kind'] != _type) return false;
      if (q.isEmpty) return true;
      return [entryTitle(e), e['notes'], e['clinic'], e['vet'], e['dose'], for (final f in files) (f as Map)['name']].any((v) => v is String && v.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final filtered = q.isNotEmpty || _pet != 'all' || _type != 'all' || _period != 'all';

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Records',
          lede: 'Vet visits, vaccinations and medications for all your pets, with their documents.',
          actions: [
            Btn('Add record', icon: 'plus', style: BtnStyle.primary, onPressed: () => editEntry(context, kind: 'vet')),
            Btn('Print summary', icon: 'print', onPressed: () => context.go('/summary')),
          ]),
      SearchBox(controller: _query, label: 'Search records', hint: 'Rabies, Greenleaf, lab_results.pdf', onChanged: (_) => setState(() {})),
      const Gap(12),
      Wrap(spacing: 12, runSpacing: 12, children: [
        if (pets.length > 1)
          SizedBox(width: 200, child: Select(label: 'Pet', value: _pet, options: {'all': 'All pets', for (final pet in pets) pet['id'] as String: pet['name'] as String}, onChanged: (v) => setState(() => _pet = v))),
        SizedBox(width: 200, child: Select(label: 'Period', value: _period, options: {'all': 'All time', 'year': 'This year', '30': 'Last 30 days'}, onChanged: (v) => setState(() => _period = v))),
      ]),
      const Gap(12),
      PillRow(label: 'Record type', children: [
        for (final (id, label, icon) in const [('all', 'All', 'list'), ('vet', 'Visits', 'vet'), ('vaccine', 'Vaccinations', 'vaccine'), ('medication', 'Medications', 'medication'), ('docs', 'Documents', 'file')])
          FilterPill(label, icon: icon, selected: _type == id, onTap: () => setState(() => _type = id)),
      ]),
      const Gap(16),
      if (all.isEmpty)
        EmptyState(
          pet: state.activePet,
          title: 'No health records yet',
          body: 'Add a vet visit, a vaccination or a medication. You can attach the certificate or lab results as a PDF or photo.',
          actionLabel: 'Add record',
          onAction: () => editEntry(context, kind: 'vet'),
        )
      else if (list.isEmpty)
        EmptyState(
          title: 'No records match',
          body: 'Try another word, pet, type or period.',
          showArt: false,
          icon: 'search',
          actionLabel: 'Clear filters',
          onAction: () => setState(() {
            _query.clear();
            _pet = _type = _period = 'all';
          }),
        )
      else ...[
        Semantics(liveRegion: true, child: Muted(filtered ? '${plural(list.length, 'record')} match' : plural(list.length, 'record'), size: 14.4)),
        const Gap(8),
        for (final e in list)
          () {
            final pet = state.petById(e['petId'] as String?);
            final files = [for (final f in (e['attachments'] as List?) ?? const []) (f as Map).cast<String, dynamic>()];
            final due = e['kind'] == 'vaccine' ? str(e['nextDue']) : '';
            final title = entryTitle(e);
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 16),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Tile(e['kind'] as String, tone: entryTypes[e['kind']]!.tone),
                const Gap(14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      Text(title, style: sansStyle(16.5, weight: FontWeight.w700)),
                      if (due.isNotEmpty)
                        StatusChip(before(due, state.today) ? 'Was due ${formatDate(due, 'short')}' : 'Due ${formatDate(due, 'short')}',
                            tone: before(due, state.today) ? 'peach' : 'lilac', icon: 'calendar'),
                    ]),
                    Muted([str(pet?['name']), str(e['clinic']), str(e['vet']), formatDate(e['date'] as String, 'long')].where((s) => s.isNotEmpty).join(', '), size: 14.4),
                    if (str(e['dose']).isNotEmpty) Text('Dose noted: ${e['dose']}', style: sansStyle(14.4)),
                    if (truthy(e['notes'])) Padding(padding: const EdgeInsets.only(top: 4), child: Text(e['notes'] as String, style: sansStyle(15))),
                    if (files.isNotEmpty) ...[
                      const Gap(8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        for (final f in files)
                          Btn('${f['name']}', icon: f['type'] == 'application/pdf' ? 'file' : 'camera', small: true, semanticLabel: 'Open ${f['name']}, ${fileSize(f['size'] as num? ?? 0)}', onPressed: () => _open(state, f)),
                      ]),
                    ],
                  ]),
                ),
                IconBtn('edit', quiet: true, label: 'Edit $title', onPressed: () => editEntry(context, entry: e)),
                IconBtn('trash', quiet: true, label: 'Delete $title', onPressed: () => confirm(context,
                    title: 'Remove this record?',
                    text: 'This deletes the record${files.isEmpty ? '' : ' and its ${files.length == 1 ? 'attachment' : 'attachments'}'} from ${pet?['name'] ?? 'your pet'}’s history. You can undo for a few seconds.',
                    label: 'Remove',
                    run: () => state.deleteEntry(e['id'] as String))),
              ]),
            );
          }(),
      ],
    ]);
  }
}

// ---------- weight history ----------

class WeightHistoryScreen extends StatefulWidget {
  const WeightHistoryScreen({super.key});
  @override
  State<WeightHistoryScreen> createState() => _WeightHistoryScreenState();
}

class _WeightHistoryScreenState extends State<WeightHistoryScreen> {
  String? _selected;
  final _fix = TextEditingController();
  String? _message;

  @override
  void dispose() {
    _fix.dispose();
    super.dispose();
  }

  void _select(WeightPoint point) => setState(() {
        _selected = point.id;
        _fix.text = trimNumber(toUnit(point.kg, prefs.unit), 2);
        _message = null;
      });

  void _correct(AppState state, Json entry) {
    final unit = prefs.unit;
    final value = num.tryParse(_fix.text.trim().replaceAll(',', '.'));
    final kg = value == null ? 0 : fromUnit(value, unit);
    if (value == null || kg < .2 || kg > 120) {
      return setState(() => _message = 'Enter a weight between ${trimNumber(toUnit(.2, unit), 1)} and ${trimNumber(toUnit(120, unit), 0)} $unit.');
    }
    final ok = state.commit((draft) {
      for (final item in listOf(draft, 'entries')) {
        if (item['id'] == entry['id']) item['weight'] = num.parse(kg.toStringAsFixed(3));
      }
    }, message: 'Weight corrected', undo: true);
    setState(() => _message = ok ? 'Entry updated and the trend redrawn.' : (state.storageError ?? 'PawPal could not save this change.'));
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final data = state.data!;
    final unit = prefs.unit;
    final series = weightSeries(data, pet['id'] as String);
    final entries = {for (final e in listOf(data, 'entries')) e['id']: e};
    final selected = entries[_selected];
    final last30 = inRange(series, '30', state.today);
    final change30 = last30.length >= 2 ? last30.last.kg - last30.first.kg : null;
    final pets = state.visiblePets;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Wellness', '/wellness'),
      PageHead('Weight history', lede: 'Every weight you recorded for ${pet['name']}. Tap a point to see the entry and correct it.', actions: [
        Btn('Log weight', icon: 'plus', style: BtnStyle.primary, onPressed: () => editEntry(context, kind: 'weight')),
        Segmented<String>(label: 'Weight unit', options: const {'kg': 'kg', 'lb': 'lb'}, value: unit, onChanged: state.setUnit),
      ]),
      if (pets.length > 1) ...[
        PillRow(label: 'Pet', children: [
          for (final item in pets)
            FilterPill(item['name'] as String, selected: item['id'] == pet['id'], onTap: () {
              setState(() => _selected = null);
              state.activatePet(item['id'] as String);
            }),
        ]),
        const Gap(16),
      ],
      if (series.isEmpty)
        EmptyState(pet: pet, title: 'No weights yet', body: 'Weigh ${pet['name']} and record it here. The trend appears from the second weight.', actionLabel: 'Log weight', onAction: () => editEntry(context, kind: 'weight'))
      else ...[
        ToneCard(
          tone: 'lilac',
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Wrap(spacing: 16, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.end, children: [
              CountUp(toUnit(series.last.kg, unit), style: serifStyle(40, color: p.lilacInk, height: 1), format: (v) => '${trimNumber(v, 1)} $unit'),
              if (change30 != null)
                Text('${formatWeightChange(change30)} in 30 days', style: sansStyle(16, weight: FontWeight.w600, color: p.lilacInk)),
            ]),
            const Gap(4),
            Text('Latest, ${formatDate(series.last.date, 'long')}', style: sansStyle(14.4, color: p.lilacInk)),
            const Gap(14),
            if (series.length == 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${pet['name']}’s weight trend', style: serifStyle(20, color: p.lilacInk)),
                  const Gap(4),
                  Text('Add a second weight to see a trend. Days without a weight are never drawn as zero.', style: sansStyle(15.5, color: p.lilacInk)),
                  const Gap(12),
                  Btn('Log second weight', icon: 'plus', small: true, onPressed: () => editEntry(context, kind: 'weight')),
                ]),
              )
            else
              WeightChart(points: series, unit: unit, title: '${pet['name']}’s weight, all time', onSelect: _select),
          ]),
        ),
        Grow(
          alignment: Alignment.topCenter,
          child: selected == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 18),
                  child: RuledPanel(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const H3('Source entry'),
                      const Gap(4),
                      Muted('${formatDate(selected['date'] as String, 'long')}${selected['time'] != null ? ', ${formatTime(selected['time'] as String)}' : ''}', size: 15),
                      if (truthy(selected['notes'])) Text(selected['notes'] as String),
                      const Gap(12),
                      Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.end, children: [
                        SizedBox(width: 200, child: Field(label: 'Correct weight ($unit)', child: Input(controller: _fix, label: 'Correct weight ($unit)', number: true, maxLength: 8))),
                        Btn('Update', icon: 'check', style: BtnStyle.primary, onPressed: () => _correct(state, selected)),
                        Btn('Edit entry', icon: 'edit', onPressed: () => editEntry(context, entry: selected)),
                      ]),
                      if (_message != null) ...[
                        const Gap(8),
                        Semantics(liveRegion: true, child: Row(children: [
                          PawIcon(_message!.startsWith('Entry updated') ? 'check' : 'warning', size: 18, color: _message!.startsWith('Entry updated') ? p.forest : p.error),
                          const Gap(6),
                          Flexible(child: Text(_message!, style: sansStyle(15, weight: FontWeight.w600, color: _message!.startsWith('Entry updated') ? p.forest : p.error))),
                        ])),
                      ],
                    ]),
                  ),
                ),
        ),
        const Gap(26),
        const SectionHead('All entries'),
        for (final point in series.reversed)
          Container(
            decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
            child: InkWell(
              onTap: () => _select(point),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(formatDate(point.date, 'long'), style: sansStyle(15.5, weight: point.id == _selected ? FontWeight.w700 : FontWeight.w500)),
                      if (truthy(entries[point.id]?['notes'])) Muted(entries[point.id]!['notes'] as String, size: 14),
                    ]),
                  ),
                  Text(formatWeight(point.kg), style: sansStyle(16, weight: FontWeight.w700)),
                  IconBtn('edit', quiet: true, label: 'Edit the weight from ${formatDate(point.date)}', onPressed: () {
                    final entry = entries[point.id];
                    if (entry != null) editEntry(context, entry: entry);
                  }),
                ]),
              ),
            ),
          ),
      ],
    ]);
  }
}

// ---------- manage today ----------

class ManageTodayScreen extends StatelessWidget {
  const ManageTodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final today = state.today;
    final rows = careForDay(state.data!, pet['id'] as String, today);
    String status(CareRow row) => row.done ? 'done' : row.skipped ? 'skipped' : row.snoozed ? 'snoozed' : rowStatus(row, today, state.now);
    final counts = <String, int>{};
    for (final row in rows) {
      counts[status(row)] = (counts[status(row)] ?? 0) + 1;
    }
    final summary = [for (final s in const ['done', 'overdue', 'snoozed', 'skipped', 'upcoming']) if (counts[s] != null) '${counts[s]} $s'].join(', ');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Today', '/today'),
      PageHead('Manage today', lede: 'Every task for ${pet['name']} today, with what you can change.', actions: [
        Btn('Add', icon: 'plus', style: BtnStyle.primary, semanticLabel: 'Add reminder', onPressed: () => editReminder(context)),
      ]),
      if (rows.isEmpty)
        EmptyState(pet: pet, title: 'Nothing planned today', body: 'Add a reminder and it appears here.', actionLabel: 'Add reminder', onAction: () => editReminder(context))
      else ...[
        ToneCard(
          tone: 'mint',
          child: Row(children: [
            Tile('list', tone: 'mint'),
            const Gap(14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${pet['name']}’s day', style: serifStyle(20, color: p.mintInk)),
                Text(summary, style: sansStyle(15.5, color: p.mintInk)),
              ]),
            ),
          ]),
        ),
        const Gap(18),
        for (final (i, row) in rows.indexed)
          Rise(
            index: i,
            child: () {
              final s = status(row);
              final title = row.reminder['title'] as String;
              final (icon, tone, label) = switch (s) {
                'done' => ('check', 'mint', 'Done, kept in history'),
                'overdue' => ('warning', 'peach', 'Overdue by ${relativeMinutes(-state.now.difference(localDate(today, row.time)).inMinutes).replaceFirst(' ago', '')}'),
                'snoozed' => ('snooze', 'butter', 'Snoozed'),
                'skipped' => ('skip', 'paper', 'Skipped today'),
                _ => ('clock', 'lilac', 'Upcoming, ${_lower(describeSchedule(row.reminder))}'),
              };
              return Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Tile(icon, tone: tone),
                  const Gap(14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: sansStyle(16.5, weight: FontWeight.w700, color: s == 'skipped' ? p.ink2 : p.ink)),
                      Muted('${formatTime(row.time)}, $label', size: 14.4),
                      const Gap(8),
                      Wrap(spacing: 8, runSpacing: 8, children: [
                        if (s == 'done') Btn('Undo', icon: 'restore', small: true, semanticLabel: 'Mark $title not done', onPressed: () => state.toggleTask(row.id, row.originalDay)),
                        if (s == 'skipped') Btn('Undo skip', icon: 'restore', small: true, onPressed: () => state.skipTask(row.id, row.originalDay)),
                        if (s == 'overdue' || s == 'snoozed' || s == 'upcoming') Btn('Done', icon: 'check', small: true, semanticLabel: 'Mark $title done', onPressed: () => state.toggleTask(row.id, row.originalDay)),
                        if (s == 'overdue') Btn('Snooze 10 min', icon: 'snooze', small: true, onPressed: () => state.snooze(row.id, row.originalDay, 10)),
                        if (s == 'overdue' || s == 'snoozed') Btn('Reschedule', icon: 'move', small: true, onPressed: () => openTask(context, row.id, row.originalDay, today)),
                        if (s == 'overdue' || s == 'upcoming') Btn('Skip', icon: 'skip', small: true, onPressed: () => state.skipTask(row.id, row.originalDay)),
                        if (s != 'skipped') Btn('Edit', icon: 'edit', small: true, semanticLabel: 'Edit $title', onPressed: () => editReminder(context, reminder: row.reminder, occurrence: row.originalDay)),
                      ]),
                    ]),
                  ),
                ]),
              );
            }(),
          ),
        const Gap(12),
        const Muted('Editing a repeating reminder asks whether to change just today or today and later. Completed history stays as it is.', size: 13.6),
      ],
    ]);
  }
}

// ---------- weekly summary (counted from records, not AI) ----------

class WeeklySummaryCard extends StatefulWidget {
  const WeeklySummaryCard({super.key, required this.pet});
  final Json pet;
  @override
  State<WeeklySummaryCard> createState() => _WeeklySummaryCardState();
}

class _WeeklySummaryCardState extends State<WeeklySummaryCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = widget.pet;
    final petId = pet['id'] as String;
    final summary = weeklySummary(state.data!, petId, state.today);
    if (state.summaryHidden(petId, summary.key)) return const SizedBox.shrink();
    final range = '${formatDate(summary.start, 'short')} and ${formatDate(summary.end, 'short')}';
    if (!summary.enough) {
      return RuledPanel(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Tile('insights', tone: 'lilac'),
          const Gap(14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const H3('Not enough walks yet for a weekly summary'),
              const Gap(4),
              Text('${pet['name']} has ${plural(summary.walks, 'walk')} recorded between $range. Record at least 2 in a week to see a summary.'),
              const Gap(10),
              Btn('Log exercise for ${pet['name']}', icon: 'plus', small: true, onPressed: () => editEntry(context, kind: 'exercise')),
            ]),
          ),
        ]),
      );
    }
    final minutes = summary.minutes;
    return ToneCard(
      tone: 'lilac',
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          PawIcon('list', size: 18, color: p.lilacInk),
          const Gap(8),
          Expanded(child: Text('Weekly summary, counted from your records', style: sansStyle(13.6, weight: FontWeight.w700, color: p.lilacInk))),
          LinkBtn('Dismiss', onPressed: () => state.hideSummary(petId, summary.key)),
        ]),
        const Gap(8),
        Text.rich(
          TextSpan(children: [
            TextSpan(text: '${pet['name']} has '),
            WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: CountUp(summary.walks, style: serifStyle(24, color: p.lilacInk))),
            TextSpan(text: summary.walks == 1 ? ' walk' : ' walks'),
            const TextSpan(text: ' recorded in the last 7 days'),
          ]),
          style: serifStyle(24, color: p.lilacInk, height: 1.25),
        ),
        const Gap(6),
        Text(
          'Counted from ${plural(summary.walks, 'completed walk or exercise record')} between $range'
          '${minutes > 0 ? ', $minutes minutes where a length was recorded' : ''}. '
          'It describes what was recorded only and is not a health assessment.',
          style: sansStyle(15, color: p.lilacInk),
        ),
        const Gap(10),
        Align(alignment: Alignment.centerLeft, child: Btn(_open ? 'Hide entries' : 'View entries', small: true, icon: _open ? 'down' : 'list', onPressed: () => setState(() => _open = !_open))),
        Grow(
          alignment: Alignment.topCenter,
          child: !_open
              ? const SizedBox(width: double.infinity)
              : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Gap(10),
                  for (final item in summary.items)
                    Container(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lilacInk.withValues(alpha: .2)))),
                      child: Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(item.title, style: sansStyle(15, weight: FontWeight.w600, color: p.lilacInk)),
                            Text('${formatDate(item.date, 'short')}${item.time != null ? ', ${formatTime(item.time!)}' : ''}', style: sansStyle(13.6, color: p.lilacInk)),
                          ]),
                        ),
                        if (item.minutes != null) Text('${item.minutes} min', style: sansStyle(14.4, weight: FontWeight.w600, color: p.lilacInk)),
                      ]),
                    ),
                ]),
        ),
      ]),
    );
  }
}

/// "Every day at 8:30 AM." becomes "every day at 8:30 AM", to sit inside a sentence.
String _lower(String text) {
  final trimmed = text.endsWith('.') ? text.substring(0, text.length - 1) : text;
  return trimmed.isEmpty ? trimmed : trimmed[0].toLowerCase() + trimmed.substring(1);
}
