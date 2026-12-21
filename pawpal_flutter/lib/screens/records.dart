// Memories, Insights, Expenses and the Inbox.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/storage.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'wellness.dart' show RecordItem, RecordList;

class MemoriesScreen extends StatelessWidget {
  const MemoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final today = state.today;
    final items = <(String, Json?, DatedItem?)>[
      for (final memory in listOf(state.data!, 'memories').where((m) => m['petId'] == pet['id'])) (memory['date'] as String, memory, null),
      for (final milestone in pastMilestones(pet, today)) (milestone.date, null, milestone),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final years = <String, List<(String, Json?, DatedItem?)>>{};
    for (final item in items) {
      years.putIfAbsent(item.$1.substring(0, 4), () => []).add(item);
    }
    final narrow = isNarrow(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Memories',
          lede: 'Special moments with ${pet['name']}, with birthdays and anniversaries from the profile.',
          actions: [Btn('Save a memory', icon: 'plus', style: BtnStyle.primary, onPressed: () => editMemory(context))]),
      if (items.isEmpty)
        EmptyState(
          pet: pet,
          mood: 'happy',
          title: 'No memories yet',
          body: 'Save a first swim, a new trick or a favourite photo of ${pet['name']}.',
          actionLabel: 'Save a memory',
          onAction: () => editMemory(context),
        ),
      for (final MapEntry(key: year, value: list) in years.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 30),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            H2(year, size: 25.6),
            const Gap(14),
            LeashColumn(gap: 18, entries: [
              for (final (date, memory, milestone) in list)
                LeashEntry(
                  id: memory?['id'] as String? ?? milestone!.id,
                  builder: (key) {
                    final node = LeashNode(key: key, status: 'upcoming', fill: p.butter, border: p.butterInk.withValues(alpha: .45));
                    if (milestone != null) {
                      return Row(children: [
                        SizedBox(width: 26, child: Center(child: node)),
                        const Gap(16),
                        Tile(milestone.icon, tone: 'butter'),
                        const Gap(16),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(milestone.title, style: sansStyle(16, weight: FontWeight.w700)),
                            Muted(formatDate(date, 'long')),
                          ]),
                        ),
                      ]);
                    }
                    final photo = memory!['photoId'] as String?;
                    final caption = Padding(
                      padding: const EdgeInsets.only(right: 40),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(memory['title'] as String, style: serifStyle(20, color: p.ink, height: 1.2)),
                        const Gap(4),
                        Muted(formatDate(date, 'long')),
                        if (str(memory['notes']).isNotEmpty) ...[const Gap(4), Text(memory['notes'] as String)],
                      ]),
                    );
                    final image = photo == null
                        ? null
                        : ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: AspectRatio(aspectRatio: 4 / 3, child: ColoredBox(color: p.sand, child: StoredPhoto(id: photo, semanticLabel: memory['title'] as String))),
                          );
                    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      SizedBox(width: 26, child: Padding(padding: const EdgeInsets.only(top: 16), child: Center(child: node))),
                      const Gap(16),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 620),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(24)),
                            child: Stack(children: [
                              image == null
                                  ? caption
                                  : narrow
                                      ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [image, const Gap(12), caption])
                                      : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [SizedBox(width: 220, child: image), const Gap(12), Expanded(child: caption)]),
                              Positioned(
                                top: -8,
                                right: -8,
                                child: IconBtn('edit', quiet: true, label: 'Edit ${memory['title']}', onPressed: () => editMemory(context, memory)),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    ]);
                  },
                ),
            ]),
          ]),
        ),
    ]);
  }
}

class InsightsScreen extends StatelessWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final petId = pet['id'] as String;
    final data = state.data!;
    final today = state.today;
    final first = (state.settings['weekStart'] as num).toInt();
    final weeks = weeklyRates(data, petId, today, 8, first);
    final thisWeek = weeks.last;
    final month = careStats(data, petId, monthStart(today), today, today);
    final streak = consistency(data, petId, today);
    final upcoming = careStats(data, petId, addDays(today, 1), addDays(today, 7), addDays(today, 7));
    final bars = (month.byCategory.entries.toList()..sort((a, b) => b.value - a.value))
        .map((e) => ((categories[e.key] ?? categories['other']!).label, e.value.toDouble(), '${e.value}'))
        .toList();
    final still = AppScope.maybeReduced(context);
    String pct(double? rate) => '${((rate ?? 0) * 100).round()}%';

    final panels = <Widget>[
      ToneCard(
        tone: 'mint',
        radius: 24,
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H2('This week', color: p.mintInk),
          const Gap(12),
          thisWeek.due > 0
              ? Text.rich(TextSpan(children: [
                  TextSpan(text: '${thisWeek.done} of ${thisWeek.due}', style: serifStyle(24, color: p.mintInk)),
                  TextSpan(text: ' task${thisWeek.due == 1 ? '' : 's'} done so far (${pct(thisWeek.rate)}).', style: sansStyle(17.6, color: p.mintInk)),
                ]))
              : Text('No tasks were due yet this week.', style: sansStyle(17.6, color: p.mintInk)),
          const Gap(12),
          Muted(streak > 0 ? '$streak day${streak == 1 ? '' : 's'} in a row with every task done.' : 'Finish every task in a day to start a run of complete days.'),
        ]),
      ),
      RuledPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('Completion by week'),
          const Gap(12),
          Semantics(
            label: 'Completion rate for the last 8 weeks: ${weeks.map((w) => '${formatDate(w.start, 'short')} ${w.rate == null ? 'no tasks' : pct(w.rate)}').join(', ')}',
            image: true,
            child: ExcludeSemantics(
              child: SizedBox(
                height: 170,
                child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (final (i, week) in weeks.indexed) ...[
                    if (i > 0) SizedBox(width: screenWidth(context) <= 380 ? 4 : 8),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(begin: still ? 1 : 0, end: 1),
                              duration: Motion.progress,
                              curve: Motion.easeOut,
                              builder: (context, t, _) => FractionallySizedBox(
                                heightFactor: (week.rate == null ? 0 : (week.rate! < .02 ? .02 : week.rate!)) * t,
                                child: Container(
                                  constraints: const BoxConstraints(minHeight: 3),
                                  decoration: BoxDecoration(color: p.forest, borderRadius: const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(3))),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const Gap(6),
                        Text(formatDate(week.start, 'short'), maxLines: 1, overflow: TextOverflow.clip, softWrap: false, style: sansStyle(11.2, color: p.ink2)),
                      ]),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
      RuledPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H2(formatDate(today, 'month')),
          const Gap(12),
          Glance([(month.done, 'task done', 'tasks done'), (month.activeDays, 'active day', 'active days'), (month.perfectDays, 'day with everything done', 'days with everything done')]),
          const Gap(12),
          if (bars.isEmpty) const Muted('No tasks done this month yet.') else ...[const H3('Done by category'), const Gap(8), BarRows(bars)],
        ]),
      ),
      RuledPanel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const H2('Next 7 days'),
          const Gap(12),
          Text.rich(TextSpan(children: [
            TextSpan(text: '${upcoming.due}', style: serifStyle(24)),
            TextSpan(text: ' task${upcoming.due == 1 ? '' : 's'} planned.', style: sansStyle(17.6)),
          ])),
          const Gap(12),
          Btn('Open calendar', icon: 'calendar', onPressed: () => context.go('/calendar')),
        ]),
      ),
    ];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Insights', lede: 'How ${pet['name']}’s care has gone, counted from the tasks you marked done. Nothing here is estimated.'),
      screenWidth(context) > 899
          ? Grid(columns: 2, gap: 32, runGap: 26, children: panels)
          : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final (i, panel) in panels.indexed) ...[if (i > 0) const Gap(26), panel]]),
    ]);
  }
}

class ExpensesScreen extends StatelessWidget {
  const ExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet!;
    final month = state.expenseMonth;
    final summary = expenseSummary(state.data!, pet['id'] as String, month);
    final all = expenseSummary(state.data!, null, month);
    final bars = [for (final e in summary.byCategory.entries) if (e.value > 0) (expenseCategories[e.key]!, e.value.toDouble(), formatMoney(e.value))];
    void step(int offset) {
      state.expenseMonth = addMonths(month, offset);
      state.refresh();
    }

    final count = summary.list.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Expenses',
          lede: 'What you have spent on ${pet['name']}. Amounts in ${prefs.currency}; change the currency in Settings.',
          actions: [Btn('Add expense', icon: 'plus', style: BtnStyle.primary, onPressed: () => editExpense(context))]),
      ToneCard(
        tone: 'butter',
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            IconBtn('left', label: 'Previous month', onPressed: () => step(-1)),
            const Gap(8),
            Flexible(child: Semantics(liveRegion: true, child: H2(formatDate(monthStart(month), 'month'), color: p.butterInk, size: 20))),
            const Gap(8),
            IconBtn('right', label: 'Next month', onPressed: () => step(1)),
          ]),
          const Gap(10),
          Text(formatMoney(summary.total), style: serifStyle((25.6 + .014 * screenWidth(context)).clamp(32, 43.2).toDouble(), color: p.butterInk, height: 1.05)),
          const Gap(10),
          Muted('$count expense${count == 1 ? '' : 's'} for ${pet['name']}${state.pets.length > 1 ? '. All pets: ${formatMoney(all.total)}.' : '.'}'),
          if (bars.isNotEmpty) ...[const Gap(10), BarRows(bars, tone: 'butter')],
        ]),
      ),
      const Gap(26),
      const SectionHead('History'),
      if (summary.list.isEmpty)
        const Muted('No expenses recorded this month.')
      else
        RecordList(items: [
          for (final item in summary.list)
            RecordItem(
              leading: const Tile('expenses', tone: 'butter'),
              title: str(item['notes']).isNotEmpty ? item['notes'] as String : expenseCategories[item['category']]!,
              subtitle: '${expenseCategories[item['category']]}, ${formatDate(item['date'] as String)}${item['entryId'] != null ? ', from a vet visit' : ''}',
              trailing: [
                Text(formatMoney(item['amount'] as num), style: sansStyle(16, weight: FontWeight.w700)),
                Btn('Edit',
                    small: true,
                    semanticLabel: 'Edit ${str(item['notes']).isNotEmpty ? item['notes'] : expenseCategories[item['category']]}',
                    onPressed: () => editExpense(context, item)),
              ],
            ),
        ]),
    ]);
  }
}

const _groups = {'overdue': 'Overdue', 'today': 'Today', 'upcoming': 'Upcoming', 'milestones': 'Milestones'};

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final items = state.inbox;
    final unread = items.where((item) => !item.read).length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Inbox',
          lede: '${unread > 0 ? '$unread unread.' : 'You are all caught up.'} PawPal shows these while the app is open. It does not send alerts when it is closed.',
          actions: [
            if (unread > 0) Btn('Mark all as read', icon: 'check', onPressed: state.markAllRead),
            Btn('Choose what appears', icon: 'settings', onPressed: () => context.go('/settings')),
          ]),
      if (items.isEmpty)
        EmptyState(pet: state.petById(state.data!['activePetId'] as String?), mood: 'sleep', title: 'Nothing new', body: 'Overdue tasks, appointments, vaccinations and birthdays appear here.'),
      for (final MapEntry(key: key, value: label) in _groups.entries)
        if (items.any((item) => item.group == key))
          Padding(
            padding: const EdgeInsets.only(bottom: 26),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              H2(label),
              const Gap(8),
              for (final item in items.where((item) => item.group == key))
                Opacity(
                  opacity: item.read ? .7 : 1,
                  child: Semantics(
                    link: true,
                    label: '${item.title}. ${item.body}${item.read ? '' : '. Unread'}',
                    excludeSemantics: true, onTap: () { state.markRead(item.id); context.go(item.href); },
                    child: InkWell(
                      hoverColor: Accent.of(context).$1.withValues(alpha: .4),
                      onTap: () {
                        state.markRead(item.id);
                        context.go(item.href);
                      },
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 64),
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
                        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
                        child: Row(children: [
                          Tile(item.icon, tone: item.tone),
                          const Gap(14),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(item.title, style: sansStyle(16, weight: FontWeight.w700)),
                              Muted(item.body, size: 14),
                            ]),
                          ),
                          if (!item.read) ...[const Gap(14), Container(width: 10, height: 10, decoration: BoxDecoration(color: p.forest, shape: BoxShape.circle))],
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
    ]);
  }
}
