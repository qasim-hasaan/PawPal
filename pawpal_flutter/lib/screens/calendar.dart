// Calendar: day, week and month views, filters, the agenda for the chosen day and upcoming appointments.
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class CalendarScreen extends StatelessWidget {
  const CalendarScreen({super.key});

  List<CareRow> _rows(AppState state, String petId, String day) {
    final rows = careForDay(state.data!, state.calendarPet == 'all' ? null : petId, day);
    return state.calendarCategory == 'all' ? rows : rows.where((row) => row.reminder['category'] == state.calendarCategory).toList();
  }

  String _summary(AppState state, String petId) {
    final view = state.calendarView, selected = state.calendarDay, today = state.today;
    final first = (state.settings['weekStart'] as num).toInt();
    var from = selected, to = selected;
    if (view == 'week') {
      from = weekStart(selected, first);
      to = addDays(from, 6);
    }
    if (view == 'month') {
      from = monthStart(selected);
      to = addDays(addMonths(from, 1), -1);
    }
    var due = 0, done = 0, planned = 0;
    for (var day = from; !after(day, to); day = addDays(day, 1)) {
      final rows = _rows(state, petId, day).where((row) => !row.skipped).toList();
      if (!after(day, today)) {
        due += rows.length;
        done += rows.where((row) => row.done).length;
      } else {
        planned += rows.length;
      }
    }
    final parts = [if (due > 0) '$done of $due task${due == 1 ? '' : 's'} done', if (planned > 0) '$planned still planned'];
    return parts.isNotEmpty ? '${parts.join(', ')} ${view == 'day' ? 'on this day' : 'this $view'}.' : 'Nothing planned this $view.';
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final petId = pet['id'] as String;
    final today = state.today;
    final selected = state.calendarDay;
    final view = state.calendarView;
    final allPets = state.calendarPet == 'all';
    final first = (state.settings['weekStart'] as num).toInt();
    final rows = _rows(state, petId, selected);
    final step = view == 'month' ? 'month' : view == 'week' ? 'week' : 'day';
    final title = view == 'month'
        ? formatDate(selected, 'month')
        : view == 'day'
            ? formatDate(selected, 'long')
            : '${formatDate(weekStart(selected, first), 'short')} to ${formatDate(addDays(weekStart(selected, first), 6), 'short')}';
    final width = screenWidth(context);
    final narrow = width <= 640;

    void go(int offset) {
      state.calendarDay = view == 'month' ? addMonths(selected, offset) : addDays(selected, view == 'week' ? 7 * offset : offset);
      state.refresh();
    }

    void pick(String day) {
      state.calendarDay = day;
      state.refresh();
    }

    final filters = [
      Field(
        label: 'Pet',
        color: p.peachInk,
        child: Select(
          label: 'Pet',
          value: allPets ? 'all' : 'active',
          options: {'active': '${pet['name']} (active pet)', if (state.visiblePets.length > 1) 'all': 'All pets'},
          onChanged: (v) {
            state.calendarPet = v;
            state.refresh();
          },
        ),
      ),
      Field(
        label: 'Category',
        color: p.peachInk,
        child: Select(
          label: 'Category',
          value: state.calendarCategory,
          options: {'all': 'All categories', for (final e in categories.entries) e.key: e.value.label},
          onChanged: (v) {
            state.calendarCategory = v;
            state.refresh();
          },
        ),
      ),
      Field(label: 'Go to date', color: p.peachInk, child: DateInput(label: 'Go to date', value: selected, onChanged: pick)),
    ];

    final panel = Container(
      padding: EdgeInsets.all((width * .02).clamp(14, 22).toDouble()),
      decoration: BoxDecoration(color: p.peach, borderRadius: BorderRadius.circular(26)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            IconBtn('left', label: 'Previous $step', onPressed: () => go(-1)),
            const Gap(8),
            Flexible(child: Semantics(liveRegion: true, child: H2(title, color: p.peachInk, size: 20))),
            const Gap(8),
            IconBtn('right', label: 'Next $step', onPressed: () => go(1)),
          ]),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (selected != today) Btn('Today', small: true, onPressed: () => pick(today)),
            Segmented<String>(
              label: 'Calendar view',
              options: const {'day': 'Day', 'week': 'Week', 'month': 'Month'},
              value: view,
              onChanged: (v) {
                state.calendarView = v;
                state.refresh();
              },
            ),
          ]),
        ]),
        const Gap(16),
        if (view == 'week')
          Row(children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const Gap(4),
              Expanded(child: _DayCell(day: addDays(weekStart(selected, first), i), rows: _rows(state, petId, addDays(weekStart(selected, first), i)), week: true, onTap: pick)),
            ],
          ]),
        if (view == 'month') _month(context, state, petId, first, pick),
        const Gap(16),
        narrow
            ? Column(children: [for (final (i, f) in filters.indexed) ...[if (i > 0) const Gap(10), f]])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final (i, f) in filters.indexed) ...[if (i > 0) const Gap(10), Expanded(child: f)]]),
      ]),
    );

    final appointments = upcomingDates(state.data!, allPets ? null : petId, today, 60).where((item) => item.kind != 'milestone').take(5).toList();
    final agenda = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead(selected == today ? 'Today' : formatDate(selected, 'long'),
          actions: [Btn('Add', icon: 'plus', semanticLabel: 'Add reminder on this day', onPressed: () => editReminder(context, day: selected))]),
      if (rows.isNotEmpty)
        Timeline(
          rows: rows,
          day: selected,
          showPet: allPets,
          label: 'Care on ${formatDate(selected, 'long')}',
          onOpen: (row) => openTask(context, row.id, row.originalDay, selected),
        )
      else
        EmptyState(
          pet: pet,
          mood: 'idle',
          title: state.calendarCategory == 'all' ? 'A free day' : 'Nothing in this category',
          body: before(selected, today) ? 'Nothing was planned on this day.' : 'Nothing is planned yet. Add a reminder for this day.',
          actionLabel: before(selected, today) ? null : 'Add reminder',
          onAction: () => editReminder(context, day: selected),
        ),
      const Gap(26),
      RuledPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const H3('Upcoming appointments'),
          const Gap(6),
          if (appointments.isEmpty)
            const Muted('No vet visits or vaccinations in the next two months.')
          else
            for (final item in appointments)
              DateRow(
                icon: item.icon,
                tone: 'lilac',
                title: item.title,
                detail: '${formatDate(item.date, 'short')}${item.time != null ? ', ${formatTime(item.time!)}' : ''} (${relativeDay(item.date, today)})',
                trailing: LinkBtn('Show day', underline: false, onPressed: () => pick(item.date)),
              ),
        ]),
      ),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Calendar', lede: '${allPets ? 'Care for all your pets' : '${pet['name']}’s care plan'}. ${_summary(state, petId)}'),
      if (width > 1180)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 12, child: panel), const Gap(28), Expanded(flex: 10, child: agenda)])
      else ...[panel, const Gap(28), agenda],
    ]);
  }

  Widget _month(BuildContext context, AppState state, String petId, int first, void Function(String) pick) {
    final p = context.pal;
    final selected = state.calendarDay;
    final month = selected.substring(0, 7);
    final start = weekStart(monthStart(selected), first);
    final lead = (weekday(monthStart(selected)) - first + 7) % 7;
    final parts = selected.split('-').map(int.parse).toList();
    final weeks = ((lead + daysInMonth(parts[0], parts[1])) / 7).ceil();
    return Column(children: [
      ExcludeSemantics(
        child: Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(formatDate(addDays(start, i), 'narrow'), textAlign: TextAlign.center, style: sansStyle(12.5, weight: FontWeight.w600, color: p.peachInk.withValues(alpha: .8))),
              ),
            ),
        ]),
      ),
      for (var w = 0; w < weeks; w++)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const Gap(4),
              Expanded(
                child: Builder(builder: (context) {
                  final day = addDays(start, w * 7 + i);
                  return _DayCell(day: day, rows: _rows(state, petId, day), outside: day.substring(0, 7) != month, onTap: pick);
                }),
              ),
            ],
          ]),
        ),
    ]);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.rows, required this.onTap, this.week = false, this.outside = false});
  final String day;
  final List<CareRow> rows;
  final bool week, outside;
  final void Function(String) onTap;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final narrow = isNarrow(context);
    final due = rows.where((row) => !row.skipped).toList();
    final done = due.where((row) => row.done).length;
    final overdue = rows.any((row) => rowStatus(row, day, state.now) == 'overdue');
    final full = due.isNotEmpty && done == due.length;
    final selected = day == state.calendarDay;
    final isToday = day == state.today;
    final fg = selected ? p.onPine : p.ink;
    final soft = selected ? p.onPine : p.ink2;
    final describe = due.isEmpty ? 'nothing planned' : '$done of ${due.length} done${overdue ? ', some overdue' : ''}';
    return Opacity(
      opacity: outside ? .45 : 1,
      child: Semantics(
        button: true,
        selected: selected,
        label: '${formatDate(day, 'long')}, $describe${isToday ? ', today' : ''}',
        excludeSemantics: true, onTap: () => onTap(day),
        child: PressScale(
          child: Material(
            color: selected ? p.pine : p.paper.withValues(alpha: .75),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: isToday ? p.pine : Colors.transparent)),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              hoverColor: p.paper,
              onTap: () => onTap(day),
              child: Container(
                constraints: BoxConstraints(minHeight: week ? (narrow ? 74 : 92) : (narrow ? 54 : 66)),
                padding: EdgeInsets.fromLTRB(2, week ? 10 : 6, 2, 6),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (week) Text(formatDate(day, 'weekday'), style: sansStyle(11.8, color: soft)),
                  Text('${int.parse(day.substring(8))}', style: sansStyle(16.3, weight: FontWeight.w700, color: fg)),
                  SizedBox(
                    height: 16,
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (due.isNotEmpty) Text('${due.length}', style: sansStyle(11.5, weight: FontWeight.w600, color: soft)),
                      if (overdue)
                        PawIcon('clock', size: 13, stroke: 2.4, color: selected ? p.onPine : p.overdue)
                      else if (full)
                        PawIcon('check', size: 13, stroke: 2.4, color: selected ? p.onPine : p.forest),
                    ]),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
