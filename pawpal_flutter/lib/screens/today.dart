// Today: greeting, hero, up next, the care timeline, quick actions, the week, wellness and coming dates.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../motion.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

const _greetings = {'morning': 'Good morning', 'afternoon': 'Good afternoon', 'evening': 'Good evening', 'night': 'Hello'};

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final pet = state.activePet!;
    final today = state.today;
    final now = state.now;
    final data = state.data!;
    final petId = pet['id'] as String;
    final rows = careForDay(data, petId, today);
    final pending = rows.where((row) => !row.done && !row.skipped).toList();
    final next = pending.where((row) => rowStatus(row, today, now) == 'overdue').firstOrNull ?? pending.firstOrNull;
    final name = str(state.settings['name']);
    final width = screenWidth(context);

    final hero = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Hero(pet: pet, rows: rows, pending: pending),
      SizedBox(height: width > 640 ? 22 : 12),
      _StatTiles(petId: petId),
    ]);
    final upNext = _UpNext(pet: pet, next: next);
    final timeline = _TimelinePanel(pet: pet, rows: rows);
    final quick = const _QuickActions();
    final week = _Week(petId: petId);
    final wellness = _WellnessCard(petId: petId);
    final dates = _Dates(petId: petId);

    Widget layout;
    if (width > 1180) {
      layout = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        hero,
        const Gap(22),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: timeline),
          const Gap(30),
          SizedBox(
            width: (width * .25).clamp(300, 350).toDouble(),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [upNext, const Gap(22), quick, const Gap(22), week, const Gap(22), wellness, const Gap(22), dates]),
          ),
        ]),
      ]);
    } else if (width > 640) {
      Widget pair(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const Gap(30), Expanded(child: b)]);
      layout = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        hero, const Gap(22), pair(upNext, quick), const Gap(22), timeline, const Gap(22), pair(week, wellness), const Gap(22), dates,
      ]);
    } else {
      layout = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, part) in [hero, upNext, timeline, quick, week, wellness, dates].indexed) ...[if (i > 0) const Gap(20), part],
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          H1('${_greetings[timeOfDay(now)]}${name.isNotEmpty ? ', $name' : ''}.'),
          const Gap(8),
          Lede(_subline(pet, rows, pending)),
        ]),
      ),
      layout,
    ]);
  }

  String _subline(Json pet, List<CareRow> rows, List<CareRow> pending) {
    final name = pet['name'];
    if (rows.isEmpty) return 'Nothing is planned for $name today.';
    if (pending.isEmpty) return 'All caught up. Enjoy some time together.';
    if (pending.length == 1) return 'Just one more thing for $name today.';
    final next = pending.first.reminder;
    if (next['category'] == 'walk') return '$name is ready for a walk.';
    if (next['category'] == 'meal') return '$name is looking forward to ${(next['title'] as String).toLowerCase()}.';
    return '${pending.length} things left for $name today.';
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.pet, required this.rows, required this.pending});
  final Json pet;
  final List<CareRow> rows, pending;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final width = screenWidth(context);
    final narrow = width <= 640;
    final due = rows.where((row) => !row.skipped).toList();
    final done = due.where((row) => row.done).length;
    final others = state.visiblePets.where((item) => item['id'] != pet['id']).take(4).toList();
    final facts = [str(pet['breed']).isNotEmpty ? pet['breed'] as String : pet['species'] as String?, ageText(pet['birthday'] as String?, state.today)]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .join(', ');
    final nameSize = width <= 380 ? 36.8 : (25.6 + .04 * width).clamp(43.2, 73.6).toDouble();
    final ink = p.mintInk;
    final tint = petTint(p, pet);
    final copy = Padding(
      padding: EdgeInsets.all(narrow ? 18 : (width * .032).clamp(22, 40).toDouble()),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(formatDate(state.today, 'long'), style: sansStyle(14.7, weight: FontWeight.w600, color: ink.withValues(alpha: .85))),
        const Gap(8),
        Semantics(header: true, child: Text(pet['name'] as String, style: serifStyle(nameSize, color: ink, height: .95, spacing: -.045))),
        if (facts.isNotEmpty) ...[const Gap(8), Text(facts, style: sansStyle(16, color: ink.withValues(alpha: .85)))],
        const Gap(18),
        Row(children: [
          Ring(
            value: due.isEmpty ? 0 : done / due.length,
            label: '$done of ${due.length} task${due.length == 1 ? '' : 's'} done',
            size: narrow ? 46 : 58,
            track: ink.withValues(alpha: .14),
          ),
          SizedBox(width: narrow ? 10 : 14),
          Flexible(
            child: ExcludeSemantics(
              child: due.isEmpty
                  ? Text('Nothing planned today', style: sansStyle(16, color: ink))
                  : Wrap(crossAxisAlignment: WrapCrossAlignment.end, children: [
                      CountUp(done, style: serifStyle(21.6, color: ink), format: (v) => '${v.round()} of ${due.length} '),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 1),
                        child: Text('${due.length == 1 ? 'task' : 'tasks'} done today', style: sansStyle(16, color: ink)),
                      ),
                    ]),
            ),
          ),
        ]),
        if (others.isNotEmpty) ...[
          const Gap(12),
          Semantics(
            label: 'Switch pet',
            container: true,
            child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              for (final other in others)
                Tooltip(
                  message: 'Switch to ${other['name']}',
                  child: Semantics(
                    button: true,
                    label: 'Switch to ${other['name']}',
                    excludeSemantics: true, onTap: () => state.activatePet(other['id'] as String),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: () => state.activatePet(other['id'] as String),
                      child: Container(
                        decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: p.ground, width: 2)),
                        child: Avatar(other),
                      ),
                    ),
                  ),
                ),
              IconBtn('plus', label: 'Add a pet', dashed: true, color: ink, onPressed: () => editPet(context)),
            ]),
          ),
        ],
      ]),
    );
    final art = LayoutBuilder(builder: (context, box) {
      final w = narrow ? box.maxWidth * .92 : (box.maxWidth * .78).clamp(0, 270).toDouble();
      final right = narrow ? 10.0 : (width * .04).clamp(18, 48).toDouble();
      return Stack(clipBehavior: Clip.none, children: [
        Positioned(
          left: -box.maxWidth * .4,
          width: box.maxWidth * 1.5,
          bottom: -box.maxHeight * .06,
          height: box.maxWidth * 1.5 * .75,
          child: ExcludeSemantics(child: CustomPaint(painter: HeroLeash(p.forest.withValues(alpha: .28)))),
        ),
        Positioned(
          right: right,
          bottom: 0,
          width: w,
          height: w * 1.25,
          child: _PatPortrait(
            pet: pet,
            mood: pending.isNotEmpty ? 'idle' : 'happy',
            background: Color.lerp(tint, p.ground, .6)!,
            celebrate: state.justDone != null,
          ),
        ),
      ]);
    });
    return Semantics(
      label: pet['name'] as String,
      container: true,
      explicitChildNodes: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(narrow ? 24 : 30),
        // The hero takes on the pet's colouring, and blends across when you switch pets.
        child: TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: tint),
          duration: state.reducedMotion ? Duration.zero : const Duration(milliseconds: 600),
          curve: Motion.easeOut,
          builder: (context, color, child) => ColoredBox(color: color!, child: child),
          child: LayoutBuilder(builder: (context, box) {
            final artWidth = box.maxWidth * (narrow ? .4 : 100 / 215);
            return Stack(children: [
              Positioned(top: 0, bottom: 0, right: 0, width: artWidth, child: art),
              Padding(
                padding: EdgeInsets.only(right: artWidth),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: narrow ? 220 : 290),
                  child: Align(alignment: Alignment.centerLeft, child: copy),
                ),
              ),
            ]);
          }),
        ),
      ),
    );
  }
}

/// The hero portrait. Tapping it gives the pet a pat: a hop and a few floating hearts.
class _PatPortrait extends StatefulWidget {
  const _PatPortrait({required this.pet, required this.mood, required this.background, required this.celebrate});
  final Json pet;
  final String mood;
  final Color background;
  final bool celebrate;
  @override
  State<_PatPortrait> createState() => _PatPortraitState();
}

class _PatPortraitState extends State<_PatPortrait> {
  int _pats = 0;

  void _pat() => setState(() => _pats++);

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: 'Give ${widget.pet['name']} a pat',
        excludeSemantics: true,
        onTap: _pat,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: _pat,
            child: PressScale(
              child: Stack(fit: StackFit.expand, children: [
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(999)),
                  child: PetPortrait(pet: widget.pet, mood: widget.mood, background: widget.background, celebrate: widget.celebrate, poke: _pats),
                ),
                Hearts(trigger: _pats, size: 26),
              ]),
            ),
          ),
        ),
      );
}

/// Three bento tiles under the hero: the care streak, this week's progress and this month's journal.
class _StatTiles extends StatelessWidget {
  const _StatTiles({required this.petId});
  final String petId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final today = state.today;
    final tight = screenWidth(context) <= 640;
    final streak = consistency(data, petId, today);
    final week = careStats(data, petId, weekStart(today, (state.settings['weekStart'] as num).toInt()), today, today);
    final percent = week.rate == null ? null : (week.rate! * 100).round();
    final logged = listOf(data, 'entries').where((e) => e['petId'] == petId && !before(e['date'] as String, monthStart(today))).length;
    return Grid(columns: 3, gap: tight ? 8 : 16, children: [
      _Stat(
        tone: 'butter',
        icon: 'sparkle',
        value: streak,
        label: streak == 0 ? 'Finish today to start a streak' : streak == 1 ? 'day in a row' : 'days in a row',
        spoken: streak == 0 ? 'No streak yet: finish today’s care to start one' : '$streak ${streak == 1 ? 'day' : 'days'} in a row with all care done',
      ),
      _Stat(
        tone: 'mint',
        icon: 'check',
        value: percent,
        suffix: '%',
        label: 'done this week',
        spoken: percent == null ? 'Nothing due yet this week' : '$percent percent of this week’s care done',
        ring: week.rate,
      ),
      _Stat(
        tone: 'lilac',
        icon: 'note',
        value: logged,
        label: logged == 1 ? 'entry this month' : 'entries this month',
        spoken: '$logged journal ${logged == 1 ? 'entry' : 'entries'} this month',
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.tone, required this.icon, required this.value, required this.label, required this.spoken, this.suffix = '', this.ring});
  final String tone, icon, label, spoken, suffix;
  final int? value;
  final double? ring;

  @override
  Widget build(BuildContext context) {
    final (bg, ink) = context.pal.tone(tone);
    final tight = screenWidth(context) <= 640;
    final number = serifStyle(tight ? 26 : 36, color: ink, height: 1);
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: Container(
        constraints: BoxConstraints(minHeight: tight ? 96 : 118),
        padding: EdgeInsets.all(tight ? 12 : 18),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(tight ? 20 : 24)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: value == null
                  ? Text('–', style: number)
                  : CountUp(value!, style: number, format: (v) => '${v.round()}$suffix'),
            ),
            if (ring != null && !tight)
              Ring(value: ring!, label: '', size: 34, track: ink.withValues(alpha: .14))
            else
              PawIcon(icon, size: tight ? 18 : 22, color: ink.withValues(alpha: .8)),
          ]),
          SizedBox(height: tight ? 6 : 10),
          Text(label, style: sansStyle(tight ? 12.8 : 14.4, weight: FontWeight.w600, color: ink, height: 1.25)),
        ]),
      ),
    );
  }
}

class _UpNext extends StatelessWidget {
  const _UpNext({required this.pet, required this.next});
  final Json pet;
  final CareRow? next;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final today = state.today;
    final next = this.next;
    if (next == null) {
      final tomorrow = addDays(today, 1);
      final first = careForDay(state.data!, pet['id'] as String, tomorrow).firstOrNull;
      final they = pet['sex'] == 'female' ? 'she' : pet['sex'] == 'male' ? 'he' : 'they';
      final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          DrawnCheck(size: 40, color: p.butterInk, label: 'All done'),
          const Gap(10),
          Expanded(child: H2('All done for today', color: p.butterInk)),
        ]),
        if (careForDay(state.data!, pet['id'] as String, today).isNotEmpty) PawTrail(count: 7, height: 40, color: p.butterInk.withValues(alpha: .55)),
        const Gap(6),
        Text('${pet['name']} has everything $they needed today.${first != null ? ' Tomorrow starts with ${first.reminder['title']} at ${formatTime(first.time)}.' : ''}',
            style: sansStyle(16, color: p.butterInk)),
        const Gap(12),
        Wrap(spacing: 10, runSpacing: 10, children: [
          Btn('Add a moment', icon: 'memories', onPressed: () => editMemory(context)),
          Btn('Plan tomorrow', icon: 'calendar', onPressed: () => context.go('/calendar/$tomorrow')),
        ]),
      ]);
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: p.butter, borderRadius: BorderRadius.circular(24)),
        child: Row(children: [
          Companion(pet: pet, mood: 'sleep', label: '${pet['name']} resting', size: 110),
          const Gap(12),
          Expanded(child: text),
        ]),
      );
    }
    final status = rowStatus(next, today, state.now);
    final minutes = minutesUntil(today, next.time, state.now);
    final category = categories[next.reminder['category']] ?? categories['other']!;
    final when = status == 'overdue' ? 'Was due ${relativeMinutes(minutes)}' : minutes.abs() < 1 ? 'Due now' : 'Due ${relativeMinutes(minutes)}';
    return _Arrive(
      id: next.key,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: p.paper,
          border: Border.all(color: p.line),
          borderRadius: BorderRadius.circular(24),
          boxShadow: [BoxShadow(color: p.ink.withValues(alpha: p.dark ? .3 : .08), blurRadius: 24, offset: const Offset(0, 8), spreadRadius: -12)],
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(header: true, child: Text('Up next', style: sansStyle(14.4, weight: FontWeight.w600, color: p.ink2))),
          const Gap(12),
          Row(children: [
            Tile(category.icon, tone: category.tone, size: 52),
            const Gap(14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(next.reminder['title'] as String, style: serifStyle(23.2, color: p.ink)),
                Wrap(spacing: 10, runSpacing: 4, children: [
                  Text(formatTime(next.time), style: sansStyle(16, weight: FontWeight.w600, color: p.ink)),
                  Text(when, style: sansStyle(16, weight: status == 'overdue' ? FontWeight.w600 : FontWeight.w400, color: status == 'overdue' ? p.overdue : p.ink2)),
                ]),
              ]),
            ),
          ]),
          if (str(next.reminder['notes']).isNotEmpty) ...[const Gap(12), Text(next.reminder['notes'] as String, style: sansStyle(14.7, color: p.ink2))],
          const Gap(12),
          Wrap(spacing: 10, runSpacing: 10, children: [
            Btn('Mark done', icon: 'check', style: BtnStyle.primary, onPressed: () => state.toggleTask(next.id, next.originalDay)),
            Btn('Snooze 10 min', icon: 'snooze', onPressed: () => state.snooze(next.id, next.originalDay, 10)),
          ]),
        ]),
      ),
    );
  }
}

/// Rises into place when [id] changes, as the next task arrives after one is done.
class _Arrive extends StatefulWidget {
  const _Arrive({required this.id, required this.child});
  final String id;
  final Widget child;
  @override
  State<_Arrive> createState() => _ArriveState();
}

class _ArriveState extends State<_Arrive> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Motion.content, value: 1);

  @override
  void didUpdateWidget(_Arrive old) {
    super.didUpdateWidget(old);
    if (old.id != widget.id && !AppScope.maybeReduced(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = Motion.easeOut.transform(_c.value);
          return Opacity(opacity: .01 + .99 * t, child: Transform.translate(offset: Offset(0, 10 * (1 - t)), child: child));
        },
        child: widget.child,
      );
}

class _TimelinePanel extends StatelessWidget {
  const _TimelinePanel({required this.pet, required this.rows});
  final Json pet;
  final List<CareRow> rows;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final today = state.today;
    final collapse = state.settings['collapseDone'] == true;
    final done = rows.where((row) => row.done || row.skipped).length;
    final shown = collapse ? rows.where((row) => !row.done && !row.skipped).toList() : rows;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SectionHead('Care timeline', actions: [
        if (rows.isNotEmpty)
          isNarrow(context)
              ? IconBtn('list', label: 'Manage today', onPressed: () => context.go('/today/manage'))
              : Btn('Manage', icon: 'list', semanticLabel: 'Manage today', onPressed: () => context.go('/today/manage')),
        Btn('Add', icon: 'plus', semanticLabel: 'Add reminder', onPressed: () => editReminder(context)),
      ]),
      if (rows.isEmpty)
        EmptyState(
          pet: pet,
          title: 'Nothing planned yet',
          body: 'Add meals, walks or medicine and ${pet['name']}’s day appears here.',
          actionLabel: 'Add reminder',
          onAction: () => editReminder(context),
        )
      else ...[
        Timeline(
          rows: shown,
          day: today,
          parts: true,
          label: '${pet['name']}’s care today',
          onOpen: (row) => openTask(context, row.id, row.originalDay, today),
        ),
        if (done > 0)
          Align(
            alignment: Alignment.centerLeft,
            child: Semantics(
              expanded: !collapse,
              child: LinkBtn(collapse ? 'Show $done completed' : 'Hide $done completed', icon: collapse ? 'down' : 'check', onPressed: state.toggleCollapseDone),
            ),
          ),
      ],
    ]);
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final actions = <(String, String, VoidCallback)>[
      ('calendar', 'Add reminder', () => editReminder(context)),
      ('weight', 'Log weight', () => editEntry(context, kind: 'weight')),
      ('note', 'Add care note', () => editEntry(context, kind: 'note')),
      ('meal', 'Record feeding', () => state.quickRecord('meal')),
      ('walk', 'Record walk', () => state.quickRecord('walk')),
      ('vet', 'Add vet visit', () => editEntry(context, kind: 'vet')),
    ];
    return Semantics(
      label: 'Quick actions',
      container: true,
      explicitChildNodes: true,
      child: Grid(
        columns: screenWidth(context) <= 380 ? 2 : 3,
        gap: 8,
        children: [
          for (final (icon, label, run) in actions)
            PressScale(
              child: _HoverLift(
                builder: (hovered) => Material(
                  color: p.paper,
                  shape: RoundedRectangleBorder(side: BorderSide(color: hovered ? p.forest : p.line), borderRadius: BorderRadius.circular(16)),
                  child: InkWell(
                    onTap: run,
                    borderRadius: BorderRadius.circular(16),
                    hoverColor: Colors.transparent,
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 84),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                      alignment: Alignment.center,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        PawIcon(icon, size: 24, color: p.forest),
                        const Gap(6),
                        Text(label, textAlign: TextAlign.center, style: sansStyle(13.4, weight: FontWeight.w600, color: p.ink, height: 1.2)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HoverLift extends StatefulWidget {
  const _HoverLift({required this.builder});
  final Widget Function(bool hovered) builder;
  @override
  State<_HoverLift> createState() => _HoverLiftState();
}

class _HoverLiftState extends State<_HoverLift> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: AnimatedSlide(offset: Offset(0, _hover ? -.025 : 0), duration: Motion.press, child: widget.builder(_hover)),
      );
}

class _Week extends StatelessWidget {
  const _Week({required this.petId});
  final String petId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final (accent, accentInk) = Accent.of(context);
    final today = state.today;
    final first = weekStart(today, (state.settings['weekStart'] as num).toInt());
    final days = [for (var i = 0; i < 7; i++) addDays(first, i)];
    final states = [
      for (final day in days)
        () {
          final rows = careForDay(state.data!, petId, day).where((row) => !row.skipped).toList();
          final done = rows.where((row) => row.done).length;
          final kind = rows.isEmpty ? 'none' : done == rows.length ? 'full' : done > 0 ? 'part' : before(day, today) ? 'missed' : 'open';
          return (day, rows.length, done, kind);
        }(),
    ];
    final past = states.where((s) => !after(s.$1, today));
    final completed = past.fold(0, (sum, s) => sum + s.$3);
    final due = past.fold(0, (sum, s) => sum + s.$2);
    return RuledPanel(
      top: 18,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [const Expanded(child: H2('This week')), LinkBtn('Calendar', icon: 'calendar', underline: false, onPressed: () => context.go('/calendar'))]),
        const Gap(4),
        Muted(due > 0 ? '$completed of $due task${due == 1 ? '' : 's'} done so far.' : 'No care planned so far this week.'),
        const Gap(12),
        Stack(children: [
          Positioned(left: 0, right: 0, top: 34 - 13, child: PawPathLine(count: 7, reached: days.indexOf(today) + 1, height: 26, nodes: false)),
          Row(children: [
            for (final (day, total, done, kind) in states)
              Expanded(
                child: Semantics(
                  link: true,
                  label: '${formatDate(day, 'long')}: ${total > 0 ? '$done of $total done' : 'nothing planned'}',
                  excludeSemantics: true, onTap: () => context.go('/calendar/$day'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => context.go('/calendar/$day'),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 64),
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      decoration: day == today ? BoxDecoration(color: accent, borderRadius: BorderRadius.circular(12)) : null,
                      child: Column(children: [
                        Text(formatDate(day, 'narrow'), style: sansStyle(12.2, color: day == today ? accentInk : p.ink2)),
                        Text('${int.parse(day.substring(8))}', style: sansStyle(15.2, weight: FontWeight.w700, color: day == today ? accentInk : p.ink)),
                        const Gap(2),
                        _Dot(kind),
                      ]),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      ]),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.kind);
  final String kind;
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(13), painter: _DotPainter(kind, context.pal));
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.kind, this.p);
  final String kind;
  final Palette p;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 5.5;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(c, r, Paint()..color = kind == 'full' ? p.leash : p.ground);
    if (kind == 'part') canvas.drawArc(rect, -1.5708, 3.1416, true, Paint()..color = p.leash);
    final border = kind == 'full' || kind == 'part' ? p.leash : kind == 'missed' ? p.overdue : p.leashAhead;
    final ring = Path()..addOval(rect);
    canvas.drawPath(kind == 'none' ? dashed(ring, .01, 3.5) : ring, strokePaint(border, 2));
  }

  @override
  bool shouldRepaint(_DotPainter old) => old.kind != kind || old.p != p;
}

class _WellnessCard extends StatelessWidget {
  const _WellnessCard({required this.petId});
  final String petId;

  static const _labels = {
    'meal': 'Feeding', 'water': 'Water', 'exercise': 'Exercise', 'mood': 'Mood', 'appetite': 'Appetite', 'grooming': 'Grooming',
    'note': 'Care note', 'vet': 'Vet visit', 'vaccine': 'Vaccination', 'medication': 'Medication',
  };

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final today = state.today;
    final series = weightSeries(state.data!, petId);
    final summary = weightSummary(series);
    final latest = summary.latest;
    final entries = listOf(state.data!, 'entries').where((entry) => entry['petId'] == petId && entry['kind'] != 'weight').toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final last = entries.firstOrNull;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: p.lilac, borderRadius: BorderRadius.circular(24)),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: p.lilacInk),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [Expanded(child: H2('Wellness', color: p.lilacInk)), LinkBtn('Journal', underline: false, onPressed: () => context.go('/wellness'))]),
          const Gap(4),
          if (latest != null)
            Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(formatWeight(latest.kg), style: serifStyle(32, color: p.lilacInk, height: 1.05)),
                  Muted(summary.change == null ? 'Recorded ${relativeDay(latest.date, today)}' : '${formatWeightChange(summary.change!)} since the previous entry'),
                ]),
              ),
              Sparkline(inRange(series, '90', today)),
            ])
          else ...[
            const Muted('No weight recorded yet.'),
            const Gap(8),
            Align(alignment: Alignment.centerLeft, child: Btn('Log weight', icon: 'weight', onPressed: () => editEntry(context, kind: 'weight'))),
          ],
          if (last != null) ...[
            const Gap(8),
            Container(
              padding: const EdgeInsets.only(top: 10),
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.lilacInk.withValues(alpha: .15)))),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(padding: const EdgeInsets.only(top: 2), child: PawIcon(last['kind'] as String, size: 18, color: p.lilacInk)),
                const Gap(8),
                Expanded(
                  child: Text('${_labels[last['kind']]} ${relativeDay(last['date'] as String, today)}${str(last['notes']).isNotEmpty ? ': ${last['notes']}' : ''}',
                      style: sansStyle(14.4, color: p.lilacInk)),
                ),
              ]),
            ),
          ],
        ]),
      ),
    );
  }
}

class _Dates extends StatelessWidget {
  const _Dates({required this.petId});
  final String petId;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final today = state.today;
    final items = upcomingDates(state.data!, petId, today, 45).take(4).toList();
    return RuledPanel(
      top: 18,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const H2('Coming up'),
        const Gap(4),
        if (items.isEmpty)
          const Muted('No vet visits, vaccinations or birthdays in the next six weeks.')
        else
          for (final item in items)
            DateRow(
              icon: item.icon,
              tone: item.kind == 'milestone' ? 'butter' : 'lilac',
              title: item.title,
              detail: '${formatDate(item.date, 'short')}${item.time != null ? ', ${formatTime(item.time!)}' : ''} (${relativeDay(item.date, today)})',
            ),
      ]),
    );
  }
}
