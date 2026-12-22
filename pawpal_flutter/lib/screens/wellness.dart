// Wellness: weight chart, notes from the records, vaccinations, vet visits and the searchable journal.
// Also the printable summary for the vet or a pet sitter.
import 'dart:convert';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../copy.dart';
import '../editors.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../pawpal_design.dart';
import 'health.dart' show WeeklySummaryCard;
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

String _details(Json entry) => [
      str(entry['clinic']),
      str(entry['vet']),
      if (str(entry['dose']).isNotEmpty) 'Dose noted: ${entry['dose']}',
      if (str(entry['nextDue']).isNotEmpty) 'Next due ${formatDate(entry['nextDue'] as String)}',
      if (str(entry['followUp']).isNotEmpty) 'Follow-up ${formatDate(entry['followUp'] as String)}',
      if (entry['cost'] is num && entry['cost'] != 0) formatMoney(entry['cost'] as num),
    ].where((s) => s.isNotEmpty).join('. ');

class WellnessScreen extends StatefulWidget {
  const WellnessScreen({super.key});
  @override
  State<WellnessScreen> createState() => _WellnessScreenState();
}

class _WellnessScreenState extends State<WellnessScreen> {
  late final _query = TextEditingController(text: AppScope.read(context).wellnessQuery);

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final petId = pet['id'] as String;
    final data = state.data!;
    final today = state.today;
    final series = weightSeries(data, petId);
    final unit = prefs.unit;
    final notes = wellnessNotes(data, pet, today);
    final entries = listOf(data, 'entries').where((entry) => entry['petId'] == petId);
    final vaccines = entries.where((entry) => entry['kind'] == 'vaccine').toList()
      ..sort((a, b) => (str(a['nextDue']).isEmpty ? '9' : a['nextDue'] as String).compareTo(str(b['nextDue']).isEmpty ? '9' : b['nextDue'] as String));
    final visits = (entries.where((entry) => entry['kind'] == 'vet').toList()..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String))).take(3).toList();
    final follow = upcomingDates(data, petId, today, 60).where((item) => item.kind == 'appointment').toList();
    final width = screenWidth(context);

    final recent = series.reversed.take(4).toList().reversed.toList();
    final isRecent = state.wellnessRange == 'recent';
    final plotted = isRecent ? recent : inRange(series, state.wellnessRange, today);
    final weightPanel = DesignWeightCard(
      points: plotted,
      title: '${pet['name']}’s weight',
      range: PopupMenuButton<String>(
        tooltip: 'Weight time range',
        initialValue: isRecent ? 'recent' : state.wellnessRange,
        onSelected: (value) {
          state.wellnessRange = value;
          state.refresh();
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'recent', child: Text('Recent logs')),
          for (final range in ranges.entries) PopupMenuItem(value: range.key, child: Text(range.value)),
        ],
        child: StatusChip(isRecent ? 'Recent logs' : ranges[state.wellnessRange] ?? 'Time range'),
      ),
    );
    final documents = entries.fold<int>(0, (count, entry) => count + ((entry['attachments'] as List?)?.length ?? 0));
    final recordPreview = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Health records'),
      if (visits.firstOrNull case final visit?) ...[
        DesignRow('vet', str(visit['reason']).isEmpty ? 'Vet visit' : str(visit['reason']),
          detail: [str(visit['clinic']), formatDate(visit['date'] as String)].where((s) => s.isNotEmpty).join(' · '),
          tone: 'blue', onTap: () => editEntry(context, entry: visit)),
        const Gap(7),
      ],
      if (vaccines.firstOrNull case final vaccine?) ...[
        DesignRow('vaccine', str(vaccine['vaccine']).isEmpty ? 'Vaccination' : str(vaccine['vaccine']),
          detail: str(vaccine['nextDue']).isEmpty ? formatDate(vaccine['date'] as String)
            : 'Next due ${formatDate(vaccine['nextDue'] as String)}',
          tone: 'butter', onTap: () => editEntry(context, entry: vaccine)),
        const Gap(7),
      ],
      DesignRow('records', 'Health documents', detail: plural(documents, 'file'), tone: 'lilac',
        onTap: () => context.push('/records?type=docs&pet=${Uri.encodeQueryComponent(petId)}')),
    ]);

    final notesPanel = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const H2('From your records'),
      const Gap(2),
      const Muted('Counted from the entries and tasks you saved. Not medical advice.', size: 13.8),
      const Gap(12),
      for (final note in notes)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 3), child: PawIcon('sparkle', size: 18, color: p.forest)),
            const Gap(10),
            Expanded(child: Text(note)),
          ]),
        ),
    ]);

    final vaccinePanel = RuledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Vaccinations'),
        const Gap(10),
        if (vaccines.isEmpty)
          const Muted('No vaccinations recorded.')
        else
          for (final entry in vaccines.take(4))
            DateRow(
              icon: 'vaccine',
              tone: 'lilac',
              title: str(entry['vaccine']).isEmpty ? 'Vaccination' : entry['vaccine'] as String,
              detail: 'Given ${formatDate(entry['date'] as String)}${str(entry['nextDue']).isNotEmpty ? '. Next due ${formatDate(entry['nextDue'] as String)} (${relativeDay(entry['nextDue'] as String, today)})' : ''}',
            ),
        const Gap(10),
        Btn('Add vaccination', icon: 'plus', small: true, onPressed: () => editEntry(context, kind: 'vaccine')),
      ]),
    );

    final vetPanel = RuledPanel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const H2('Vet visits'),
        const Gap(10),
        if (visits.isEmpty)
          const Muted('No vet visits recorded.')
        else
          for (final entry in visits)
            DateRow(
              icon: 'vet',
              tone: 'lilac',
              title: str(entry['reason']).isEmpty ? 'Vet visit' : entry['reason'] as String,
              detail: '${formatDate(entry['date'] as String)}${str(entry['clinic']).isNotEmpty ? ', ${entry['clinic']}' : ''}',
            ),
        if (follow.isNotEmpty) ...[const Gap(6), Text('Next appointment: ${follow.first.title}, ${formatDate(follow.first.date)}.', style: sansStyle(13.8))],
        const Gap(10),
        Btn('Add vet visit', icon: 'plus', small: true, onPressed: () => editEntry(context, kind: 'vet')),
      ]),
    );

    final kinds = {'all': 'All entries', for (final e in entryTypes.entries) e.key: e.value.label};
    final searchField = TextField(
      controller: _query,
      onChanged: (v) {
        state.wellnessQuery = v;
        state.refresh();
      },
      style: sansStyle(16),
      decoration: InputDecoration(
        hintText: 'Search notes, clinics, vaccines',
        prefixIcon: Padding(padding: const EdgeInsets.only(left: 12, right: 8), child: PawIcon('search', color: p.ink2)),
        prefixIconConstraints: const BoxConstraints(minWidth: 42),
      ),
    );
    final kindSelect = Select<String>(
      label: 'Entry type',
      value: state.wellnessKind,
      options: kinds,
      onChanged: (v) {
        state.wellnessKind = v;
        state.refresh();
      },
    );
    final journal = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SectionHead('Journal'),
      if (width <= 640) ...[Semantics(label: 'Search the journal', child: searchField), const Gap(10), kindSelect]
      else
        Row(children: [Expanded(child: Semantics(label: 'Search the journal', child: searchField)), const Gap(10), SizedBox(width: 240, child: kindSelect)]),
      const Gap(18),
      _JournalList(pet: pet),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DesignHeader('Wellness', contextLabel: '${pet['name']} / Health journal',
        action: IconBtn('weight', label: 'Weight history', glyph: const DesignGlyph('weight'), onPressed: () => context.push('/weight'))),
      weightPanel,
      const Gap(14),
      Btn('Log weight', icon: 'plus', style: BtnStyle.primary, large: true, onPressed: () => editEntry(context, kind: 'weight')),
      const Gap(24),
      recordPreview,
      const Gap(24),
      Wrap(spacing: 8, runSpacing: 8, children: [
        Btn('Log entry', icon: 'plus', onPressed: () => editEntry(context)),
        Btn('Records', icon: 'records', onPressed: () => context.go('/records')),
        Btn('Print summary', icon: 'print', onPressed: () => context.go('/summary')),
        Segmented<String>(label: 'Weight unit', options: const {'kg': 'kg', 'lb': 'lb'}, value: unit, onChanged: state.setUnit),
      ]),
      const Gap(24),
      if (width > 1180) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(flex: 165, child: journal),
          const Gap(30),
          Expanded(flex: 100, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [WeeklySummaryCard(pet: pet), const Gap(22), notesPanel])),
        ]),
        const Gap(26),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 165, child: vaccinePanel), const Gap(30), Expanded(flex: 100, child: vetPanel)]),
      ] else ...[
         WeeklySummaryCard(pet: pet), const Gap(26), notesPanel, const Gap(26), vaccinePanel, const Gap(26), vetPanel,
      ],
      const Gap(26),
      if (width <= 1180) journal,
    ]);
  }
}

class _JournalList extends StatelessWidget {
  const _JournalList({required this.pet});
  final Json pet;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final q = state.wellnessQuery.trim().toLowerCase();
    final kind = state.wellnessKind;
    final indexed = listOf(state.data!, 'entries').indexed
        .where((e) => e.$2['petId'] == pet['id'] && (kind == 'all' || e.$2['kind'] == kind))
        .where((e) => q.isEmpty || [entryTitle(e.$2), e.$2['notes'], e.$2['clinic'], e.$2['vet']].any((v) => v is String && v.toLowerCase().contains(q)))
        .toList()
      ..sort((a, b) {
        final byDate = (b.$2['date'] as String).compareTo(a.$2['date'] as String);
        return byDate != 0 ? byDate : b.$1 - a.$1;
      });
    if (indexed.isEmpty) {
      return q.isNotEmpty || kind != 'all'
          ? const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Muted('No entries match. Try another word or type.'))
          : EmptyState(
              pet: pet,
              title: 'The journal is empty',
              body: 'Record weights, meals, moods and vet visits as they happen.',
              actionLabel: 'Log first entry',
              onAction: () => editEntry(context),
            );
    }
    final months = <String, List<Json>>{};
    for (final (_, entry) in indexed) {
      months.putIfAbsent((entry['date'] as String).substring(0, 7), () => []).add(entry);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final MapEntry(key: month, value: list) in months.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 22),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(header: true, child: Text(formatDate('$month-01', 'month'), style: sansStyle(14.4, weight: FontWeight.w700, color: context.pal.ink2))),
            const Gap(4),
            RecordList(items: [
              for (final entry in list)
                RecordItem(
                  leading: Tile(entry['kind'] as String, tone: entryTypes[entry['kind']]!.tone),
                  title: entryTitle(entry),
                  subtitle: '${formatDate(entry['date'] as String)}${entry['time'] != null ? ', ${entry['time']}' : ''}',
                  details: _details(entry),
                  notes: str(entry['notes']),
                  trailing: [
                    Btn('Edit', small: true, semanticLabel: 'Edit ${entryTitle(entry)}, ${formatDate(entry['date'] as String)}', onPressed: () => editEntry(context, entry: entry)),
                  ],
                ),
            ]),
          ]),
        ),
    ]);
  }
}

/// A row in a ruled list: leading tile or avatar, text, then buttons or an amount.
class RecordItem {
  const RecordItem({required this.leading, required this.title, required this.subtitle, this.details = '', this.notes = '', this.trailing = const []});
  final Widget leading;
  final String title, subtitle, details, notes;
  final List<Widget> trailing;
}

class RecordList extends StatelessWidget {
  const RecordList({super.key, required this.items});
  final List<RecordItem> items;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final narrow = isNarrow(context);
    return Column(children: [
      for (final (i, item) in items.indexed)
        Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line), bottom: i == items.length - 1 ? BorderSide(color: p.line) : BorderSide.none)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            item.leading,
            const Gap(14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(item.title, style: sansStyle(16, weight: FontWeight.w700, color: p.ink)),
                Muted(item.subtitle, size: 14),
                if (item.details.isNotEmpty) Text(item.details, style: sansStyle(14)),
                if (item.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(item.notes, style: sansStyle(15, color: p.ink))),
                if (narrow && item.trailing.isNotEmpty) ...[const Gap(8), Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: item.trailing)],
              ]),
            ),
            if (!narrow && item.trailing.isNotEmpty) ...[const Gap(14), Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: item.trailing)],
          ]),
        ),
    ]);
  }
}

// ---------- printable summary ----------

class SummaryScreen extends StatelessWidget {
  const SummaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final pet = state.activePet!;
    final sections = summarySections(state, pet);
    final p = context.pal;
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 820),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        PageHead('${pet['name']}: wellness summary',
            lede: 'Prepared ${formatDate(state.today)} from records kept in PawPal. Owner-entered information only.',
            actions: [
              Btn('Print', icon: 'print', style: BtnStyle.primary, onPressed: () => state.browser.printHtml(summaryHtml(state, pet))),
              Btn('Back to wellness', onPressed: () => context.go('/wellness')),
            ]),
        for (final (title, rows, bullets, empty) in sections)
          Padding(
            padding: const EdgeInsets.only(bottom: 22),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              H2(title),
              const Gap(8),
              if (rows.isEmpty && bullets.isEmpty) Text(empty),
              for (final (label, value) in rows)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.line))),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(flex: 34, child: Text(label, style: sansStyle(16, weight: FontWeight.w600, color: p.ink2))),
                    const Gap(10),
                    Expanded(flex: 66, child: Text(value)),
                  ]),
                ),
              for (final bullet in bullets) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text('•  $bullet')),
            ]),
          ),
        Muted(_entryCount(state, pet), size: 13.8),
      ]),
    );
  }
}

String _entryCount(AppState state, Json pet) {
  final since = addDays(state.today, -30);
  final n = listOf(state.data!, 'entries').where((e) => e['petId'] == pet['id'] && !before(e['date'] as String, since)).length;
  return 'Last 30 days: $n journal entries.';
}

/// (title, table rows, bullet items, text when empty)
List<(String, List<(String, String)>, List<String>, String)> summarySections(AppState state, Json pet) {
  final data = state.data!;
  final today = state.today;
  List<Json> pick(String kind) => listOf(data, 'entries').where((e) => e['petId'] == pet['id'] && e['kind'] == kind).toList()
    ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
  List<(String, String)> rows(List<(String, Object?)> items) => [for (final (k, v) in items) if (v is String && v.isNotEmpty) (k, v)];
  final weights = weightSeries(data, pet['id'] as String).reversed.take(8);
  final routine = listOf(data, 'reminders')
      .where((r) => r['petId'] == pet['id'] && (str(r['until']).isEmpty || !before(r['until'] as String, today)) && r['repeat'] != 'once');
  return [
    ('Profile', rows([
      ('Species', pet['species']), ('Breed', pet['breed']), ('Sex', pet['sex']),
      ('Birthday', str(pet['birthday']).isEmpty ? null : formatDate(pet['birthday'] as String)),
      ('Microchip', pet['microchip']), ('Allergies', pet['allergies']), ('Medical notes', pet['medical']),
      ('Usual clinic', pet['clinic']), ('Emergency contact', pet['emergency']),
    ]), const [], 'No profile details.'),
    ('Recent weights', [for (final w in weights) (formatDate(w.date), formatWeight(w.kg))], const [], 'No weights recorded.'),
    ('Vaccinations', [
      for (final e in pick('vaccine'))
        (formatDate(e['date'] as String), '${str(e['vaccine']).isEmpty ? 'Vaccination' : e['vaccine']}${str(e['nextDue']).isNotEmpty ? ', next due ${formatDate(e['nextDue'] as String)}' : ''}'),
    ], const [], 'None recorded.'),
    ('Vet visits', [
      for (final e in pick('vet').take(6)) (formatDate(e['date'] as String), [str(e['reason']), str(e['clinic']), str(e['notes'])].where((s) => s.isNotEmpty).join('. ')),
    ], const [], 'None recorded.'),
    ('Medication records', [
      for (final e in pick('medication').take(6))
        (formatDate(e['date'] as String), [str(e['medication']), if (str(e['dose']).isNotEmpty) 'dose noted by owner: ${e['dose']}'].where((s) => s.isNotEmpty).join(', ')),
    ], const [], 'None recorded.'),
    ('Routine', const [], [for (final r in routine) '${r['title']}: ${describeSchedule(r)}'], 'No repeating care.'),
  ];
}

/// The summary as a plain HTML page for printing, with no scripts and no outside resources.
String summaryHtml(AppState state, Json pet) {
  const html = HtmlEscape();
  final b = StringBuffer()
    ..write('<!doctype html><html lang="en"><head><meta charset="utf-8"><title>${html.convert('${pet['name']}: wellness summary')}</title>')
    ..write('<style>body{font:15px/1.5 system-ui,sans-serif;color:#000;margin:24px}h1{font:600 26px Georgia,serif;margin:0 0 6px}'
        'h2{font:600 18px Georgia,serif;margin:18px 0 6px}table{width:100%;border-collapse:collapse}th,td{text-align:left;vertical-align:top;'
        'padding:6px 10px 6px 0;border-bottom:1px solid #ccc}th{width:34%;font-weight:600;color:#444}section{break-inside:avoid}p.muted{color:#555}</style></head><body>')
    ..write('<h1>${html.convert('${pet['name']}: wellness summary')}</h1>')
    ..write('<p class="muted">Prepared ${html.convert(formatDate(state.today))} from records kept in PawPal. Owner-entered information only.</p>');
  for (final (title, rows, bullets, empty) in summarySections(state, pet)) {
    b.write('<section><h2>${html.convert(title)}</h2>');
    if (rows.isEmpty && bullets.isEmpty) b.write('<p>${html.convert(empty)}</p>');
    if (rows.isNotEmpty) {
      b.write('<table>');
      for (final (label, value) in rows) {
        b.write('<tr><th scope="row">${html.convert(label)}</th><td>${html.convert(value)}</td></tr>');
      }
      b.write('</table>');
    }
    if (bullets.isNotEmpty) b.write('<ul>${bullets.map((x) => '<li>${html.convert(x)}</li>').join()}</ul>');
    b.write('</section>');
  }
  b.write('<p class="muted">${html.convert(_entryCount(state, pet))}</p></body></html>');
  return b.toString();
}
