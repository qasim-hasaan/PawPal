// Moments: a private photo journal for each pet. Nothing is posted anywhere; Share hands one moment
// to the device's share sheet, only when you press it.
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/insights.dart';
import '../logic/local.dart';
import '../motion.dart';
import '../pawpal_design.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

Json? momentById(Json data, String? id) => listOf(data, 'memories').where((m) => m['id'] == id).firstOrNull;

/// Shares one moment through the system share sheet, with its photo when the device allows files.
Future<void> shareMoment(AppState state, Json moment) async {
  final pet = state.petById(moment['petId'] as String?);
  final title = '${pet?['name'] ?? 'My pet'}: ${moment['title']}';
  final text = [title, if (truthy(moment['notes'])) moment['notes'], formatDate(moment['date'] as String, 'long')].join('\n');
  final photo = moment['photoId'] == null ? null : await state.photo(moment['photoId'] as String);
  final result = await state.browser.share(title: title, text: text, photo: photo);
  if (result == 'shared') return state.notify('Shared');
  if (result == 'canceled') return;
  state.notify(await state.browser.copyText(text) ? 'This browser cannot share, so the caption was copied instead' : 'This browser cannot share or copy');
}

// ---------- feed ----------

class MomentsScreen extends StatefulWidget {
  const MomentsScreen({super.key, this.tag, this.petId});
  final String? tag, petId;
  @override
  State<MomentsScreen> createState() => _MomentsScreenState();
}

class _MomentsScreenState extends State<MomentsScreen> {
  late String _pet = widget.petId ?? 'all';
  bool _saved = false;
  late String? _tag = widget.tag;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final data = state.data!;
    final pets = state.visiblePets;
    final petIds = {for (final pet in pets) pet['id']};
    if (_pet != 'all' && !petIds.contains(_pet)) _pet = 'all';
    final moments = listOf(data, 'memories').where((m) {
      if (!petIds.contains(m['petId'])) return false;
      if (_pet != 'all' && m['petId'] != _pet) return false;
      if (_saved && m['saved'] != true) return false;
      if (_tag != null && !tagsOf(m).contains(_tag)) return false;
      return true;
    }).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final filtered = _saved || _tag != null;
    final milestones = filtered
        ? const <(Json, DatedItem)>[]
        : [
            for (final pet in pets)
              if (_pet == 'all' || pet['id'] == _pet)
                for (final m in pastMilestones(pet, state.today)) (pet, m),
          ];
    final feed = <(String, Widget)>[
      for (final m in moments) (m['date'] as String, MomentCard(moment: m)),
      for (final (pet, m) in milestones) (m.date, _MilestoneCard(pet: pet, item: m)),
    ]..sort((a, b) => b.$1.compareTo(a.$1));
    final tags = tagCounts(data, _pet == 'all' ? null : _pet);
    final memories = onThisDay(data, state.today, _pet == 'all' ? null : _pet).where((m) => petIds.contains(m['petId'])).toList();
    final wide = screenWidth(context) >= 1100;

    final side = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (memories.isNotEmpty) ...[_OnThisDay(moments: memories), const Gap(20)],
      if (tags.isNotEmpty) ...[
        const H3('Your tags'),
        const Gap(10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (tag, count) in tags.take(14)) FilterPill('#$tag', count: count, selected: _tag == tag, onTap: () => setState(() => _tag = _tag == tag ? null : tag)),
        ]),
        const Gap(12),
        Align(alignment: Alignment.centerLeft, child: LinkBtn('Search moments', icon: 'search', onPressed: () => context.go('/moments/discover'))),
      ],
    ]);


    if (isNarrow(context)) {
      final chosen = _pet == 'all' ? state.activePet : state.petById(_pet);
      final featured = moments.firstOrNull;
      final groups = <String, List<Json>>{};
      for (final moment in moments) {
        final month = formatDate(moment['date'] as String, 'month');
        (groups[month] ??= []).add(moment);
      }
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        DesignHeader('Moments', contextLabel: '${chosen?['name'] ?? 'PawPal'} / Private journal',
          action: IconBtn('lock', label: 'Moment privacy', glyph: const Icon(Icons.lock_outline, size: 16),
            onPressed: () => showMessage(context, 'Private journal', ['Moments are stored on this device. Sharing sends a copy only when you choose.']))),
        if (pets.length > 1 || filtered) ...[
          PillRow(label: 'Filter moments', children: [
            if (pets.length > 1) ...[
              FilterPill('All pets', selected: _pet == 'all', onTap: () => setState(() => _pet = 'all')),
              for (final pet in pets)
                FilterPill(str(pet['name']), selected: _pet == pet['id'], onTap: () => setState(() => _pet = pet['id'] as String)),
            ],
            FilterPill('Saved', icon: 'bookmark', selected: _saved, onTap: () => setState(() => _saved = !_saved)),
            if (_tag != null) FilterPill('#$_tag', icon: 'close', selected: true, onTap: () => setState(() => _tag = null)),
          ]),
          const Gap(12),
        ],
        if (featured != null) ...[
          _JournalTile(moment: featured, featured: true),
          for (final group in groups.entries)
            if (group.value.any((item) => item != featured)) ...[
              const Gap(20),
              SectionHead(group.key, actions: [Muted(plural(group.value.length, 'memory', 'memories'), size: 13)]),
              Grid(columns: 2, gap: 10, runGap: 14, children: [
                for (final item in group.value)
                  if (item != featured) _JournalTile(moment: item),
              ]),
            ],
        ] else
          EmptyState(pet: chosen, title: filtered ? 'No matching moments' : 'No moments yet',
            body: filtered ? 'Try another filter.' : 'Save a favourite photo or a note about your pet.',
            showArt: !filtered,
            actionLabel: filtered ? 'Clear filters' : null,
            onAction: filtered ? () => setState(() { _saved = false; _tag = null; }) : null),
        const Gap(20),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: designLime, foregroundColor: designForest,
            minimumSize: const Size(0, 50)),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add a moment'),
          onPressed: () => editMemory(context, null, chosen?['id'] as String?),
        ),
        if (!filtered)
          Align(alignment: Alignment.centerLeft, child: LinkBtn('Saved moments', icon: 'bookmark',
            onPressed: () => setState(() => _saved = true))),
        if (milestones.isNotEmpty) ...[
          const Gap(20),
          const SectionHead('Milestones'),
          for (final (pet, milestone) in milestones) _MilestoneCard(pet: pet, item: milestone),
        ],
        const Gap(12),
        if (tags.isEmpty) Align(alignment: Alignment.centerLeft, child: LinkBtn('Search moments', icon: 'search',
          onPressed: () => context.go('/moments/discover'))),
        side,
      ]);
    }

    final main = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _Composer(pet: _pet == 'all' ? state.activePet : state.petById(_pet)),
      const Gap(16),
      PillRow(label: 'Filter moments', children: [
        if (pets.length > 1) ...[
          FilterPill('All pets', selected: _pet == 'all', onTap: () => setState(() => _pet = 'all')),
          for (final pet in pets) FilterPill(pet['name'] as String, selected: _pet == pet['id'], onTap: () => setState(() => _pet = pet['id'] as String)),
        ],
        FilterPill('Saved', icon: 'bookmark', selected: _saved, onTap: () => setState(() => _saved = !_saved)),
        if (_tag != null) FilterPill('#$_tag', icon: 'close', selected: true, onTap: () => setState(() => _tag = null)),
      ]),
      const Gap(16),
      if (!wide && memories.isNotEmpty) ...[_OnThisDay(moments: memories), const Gap(16)],
      if (feed.isEmpty)
        filtered
            ? EmptyState(
                title: _saved ? 'Nothing saved yet' : 'No moments tagged #$_tag',
                body: _saved ? 'Press the bookmark on a moment to keep it here.' : 'Try another tag, or clear the filter.',
                showArt: false,
                icon: 'filter',
                actionLabel: 'Clear filters',
                onAction: () => setState(() {
                  _saved = false;
                  _tag = null;
                }),
              )
            : EmptyState(
                pet: state.activePet,
                mood: 'happy',
                title: 'No moments yet',
                body: 'Keep a first swim, a new trick or a favourite photo. Moments stay on this device unless you share one.',
                actionLabel: 'Add a moment',
                onAction: () => editMemory(context),
              )
      else
        for (final (i, (_, card)) in feed.indexed) Rise(index: i, child: Padding(padding: const EdgeInsets.only(bottom: 16), child: card)),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PageHead('Moments',
          lede: 'A private photo journal for your pets, with birthdays and anniversaries from their profiles.',
          actions: [
            Btn('Add a moment', icon: 'plus', style: BtnStyle.primary, onPressed: () => editMemory(context)),
            Btn('Search', icon: 'search', onPressed: () => context.go('/moments/discover')),
          ]),
      if (wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Align(alignment: Alignment.topLeft, child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 680), child: main))),
          const Gap(40),
          SizedBox(width: 300, child: side),
        ])
      else ...[
        main,
        if (tags.isNotEmpty) ...[const Gap(12), side],
      ],
    ]);
  }
}


class _JournalTile extends StatelessWidget {
  const _JournalTile({required this.moment, this.featured = false});
  final Json moment;
  final bool featured;

  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final id = moment['id'] as String;
    final title = str(moment['title']);
    final date = formatDate(moment['date'] as String, 'short');
    final photo = moment['photoId'] as String?;
    final notes = str(moment['notes']);
    return Material(
      color: featured ? designForest : Colors.transparent,
      borderRadius: BorderRadius.circular(featured ? 24 : 17),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/moment/${Uri.encodeComponent(id)}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: featured ? BorderRadius.zero : BorderRadius.circular(17),
            child: AspectRatio(
              aspectRatio: featured ? 362 / 232 : 176 / 112,
              child: ColoredBox(
                color: p.sand,
                child: photo == null
                    ? CustomPaint(
                        painter: _JournalCoverPainter(
                          variant: featured ? 0 : 1 + id.codeUnits.fold(0, (parity, unit) => (parity + unit) % 2),
                          dark: p.dark,
                        ),
                      )
                    : Hero(tag: 'moment-$id', child: StoredPhoto(id: photo, semanticLabel: str(moment['alt']).isEmpty ? title : str(moment['alt']))),
              ),
            ),
          ),
          Padding(
            padding: featured ? const EdgeInsets.all(16) : const EdgeInsets.only(top: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (featured) Text(date.toUpperCase(), style: sansStyle(12, weight: FontWeight.w700, color: designLime)),
              Text(title, style: designTitleStyle(featured ? 24 : 17, color: featured ? Colors.white : p.ink)),
              if (featured && notes.isNotEmpty) ...[const Gap(4), Muted(notes, size: 14, color: Colors.white)],
              if (!featured) Muted(date, size: 13),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// A decorative lake scene for journal entries that have no photo.
class _JournalCoverPainter extends CustomPainter {
  const _JournalCoverPainter({required this.variant, required this.dark});

  final int variant;
  final bool dark;

  static const _palettes = [
    (sky: Color(0xFFB5DAEF), horizon: Color(0xFFF0F3D9), ridge: Color(0xFF79A792),
      hill: Color(0xFFB7DCC2), water: Color(0xFF6DA8BB), pine: Color(0xFF326853)),
    (sky: Color(0xFFE4C9DC), horizon: Color(0xFFFFE9C6), ridge: Color(0xFF9A929F),
      hill: Color(0xFFC4D5A5), water: Color(0xFF829BBC), pine: Color(0xFF526C68)),
    (sky: Color(0xFFAEDFD8), horizon: Color(0xFFE9F1C2), ridge: Color(0xFF75A1A2),
      hill: Color(0xFFBDDDB0), water: Color(0xFF659E9D), pine: Color(0xFF316454)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final palette = _palettes[variant];
    const bounds = Rect.fromLTWH(0, 0, 360, 230);
    const sun = Color(0xFFFFCD73);
    const sunCenter = Offset(264, 58);
    final fill = Paint();
    Color tone(Color color) => dark ? Color.lerp(color, const Color(0xFF102A36), .49)! : color;

    canvas.save();
    canvas.scale(size.width / bounds.width, size.height / bounds.height);
    canvas.drawRect(bounds, fill..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.center,
      colors: [tone(palette.sky), tone(palette.horizon)],
    ).createShader(bounds));
    fill.shader = null;
    canvas.drawCircle(sunCenter, 40, fill..color = sun.withValues(alpha: .24));
    canvas.drawCircle(sunCenter, 29, fill..color = sun);

    canvas.drawPath(Path()
      ..moveTo(0, 102)
      ..cubicTo(44, 59, 68, 66, 115, 100)
      ..cubicTo(166, 136, 171, 75, 217, 81)
      ..cubicTo(263, 87, 311, 116, 360, 84)
      ..lineTo(360, 155)
      ..lineTo(0, 155)
      ..close(), fill..color = tone(palette.ridge));
    canvas.drawPath(Path()
      ..moveTo(0, 119)
      ..cubicTo(86, 87, 113, 143, 188, 125)
      ..cubicTo(251, 110, 299, 131, 360, 108)
      ..lineTo(360, 170)
      ..lineTo(0, 170)
      ..close(), fill..color = tone(palette.hill));

    const lake = Rect.fromLTWH(0, 146, 360, 84);
    canvas.drawRect(lake, fill..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [tone(palette.hill), tone(palette.water)],
    ).createShader(lake));
    fill.shader = null;
    final ripples = strokePaint(const Color(0xFFEAF5EB).withValues(alpha: .7), 1.35);
    for (final (left, y, width) in const [
      (23.0, 160.0, 34.0), (60.0, 174.0, 48.0), (142.0, 165.0, 21.0),
      (153.0, 190.0, 37.0), (210.0, 213.0, 36.0), (280.0, 201.0, 49.0),
      (102.0, 187.0, 12.0), (322.0, 180.0, 23.0),
    ]) {
      canvas.drawLine(Offset(left, y), Offset(left + width, y), ripples);
    }
    ripples.color = sun.withValues(alpha: .75);
    canvas.drawLine(const Offset(239, 171), const Offset(272, 171), ripples);
    canvas.drawLine(const Offset(222, 183), const Offset(283, 183), ripples);
    canvas.drawLine(const Offset(249, 195), const Offset(275, 195), ripples);

    fill.color = tone(palette.pine);
    canvas.drawPath(Path()
      ..moveTo(216, 148)
      ..cubicTo(265, 148, 303, 110, 360, 118)
      ..lineTo(360, 150)
      ..cubicTo(311, 166, 266, 167, 216, 148)
      ..close(), fill);
    for (final (x, y, height) in const [
      (273.0, 145.0, 20.0), (288.0, 139.0, 28.0), (308.0, 136.0, 24.0),
      (329.0, 132.0, 35.0), (348.0, 130.0, 26.0),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.scale(height / 30);
      canvas.drawPath(_pine, fill);
      canvas.restore();
    }

    canvas.drawPath(Path()
      ..moveTo(0, 197)
      ..cubicTo(56, 171, 93, 199, 133, 209)
      ..cubicTo(175, 222, 216, 216, 249, 230)
      ..lineTo(0, 230)
      ..close(), fill..color = tone(const Color(0xFF285747)));
    fill.color = sun.withValues(alpha: .86);
    for (final (x, y, scale) in const [
      (29.0, 218.0, 1.2), (60.0, 204.0, 1.0), (86.0, 212.0, .84),
    ]) {
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(.55);
      canvas.scale(scale);
      canvas.drawOval(const Rect.fromLTWH(-4.4, -1, 8.8, 6.5), fill);
      canvas.drawCircle(const Offset(-5, -3.5), 1.55, fill);
      canvas.drawCircle(const Offset(-1.8, -5.8), 1.65, fill);
      canvas.drawCircle(const Offset(1.8, -5.8), 1.65, fill);
      canvas.drawCircle(const Offset(5, -3.5), 1.55, fill);
      canvas.restore();
    }
    canvas.restore();
  }

  static final _pine = Path()
    ..moveTo(0, -30)
    ..lineTo(5, -19)
    ..lineTo(3, -19)
    ..lineTo(7, -12)
    ..lineTo(4, -12)
    ..lineTo(10, -4)
    ..lineTo(1.5, -4)
    ..lineTo(1.5, 0)
    ..lineTo(-1.5, 0)
    ..lineTo(-1.5, -4)
    ..lineTo(-10, -4)
    ..lineTo(-4, -12)
    ..lineTo(-7, -12)
    ..lineTo(-3, -19)
    ..lineTo(-5, -19)
    ..close();

  @override
  bool shouldRepaint(_JournalCoverPainter oldDelegate) =>
      oldDelegate.variant != variant || oldDelegate.dark != dark;
}

class _Composer extends StatelessWidget {
  const _Composer({required this.pet});
  final Json? pet;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final label = pet == null ? 'Add a moment' : 'Add a moment with ${pet!['name']}';
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: () => editMemory(context, null, pet?['id'] as String?),
      child: PressScale(
        child: Material(
          color: p.paper,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22), side: BorderSide(color: p.line)),
          child: InkWell(
            borderRadius: BorderRadius.circular(22),
            onTap: () => editMemory(context, null, pet?['id'] as String?),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Avatar(pet, size: 44),
                const Gap(12),
                Expanded(child: Text(pet == null ? 'What happened today?' : 'What did ${pet!['name']} do today?', style: sansStyle(16, color: p.ink2))),
                Tile('camera', tone: 'butter', size: 40),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnThisDay extends StatelessWidget {
  const _OnThisDay({required this.moments});
  final List<Json> moments;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final first = moments.first;
    final years = int.parse(state.today.substring(0, 4)) - int.parse((first['date'] as String).substring(0, 4));
    return ToneCard(
      tone: 'butter',
      child: InkWell(
        onTap: () => context.go('/moment/${first['id']}'),
        child: Row(children: [
          if (first['photoId'] != null)
            ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox.square(dimension: 64, child: StoredPhoto(id: first['photoId'] as String, semanticLabel: str(first['alt']).isEmpty ? first['title'] as String : first['alt'] as String)))
          else
            Tile('history', tone: 'butter', size: 56),
          const Gap(14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('On this day, ${plural(years, 'year')} ago', style: sansStyle(13.6, weight: FontWeight.w700, color: p.butterInk)),
              Text(first['title'] as String, style: serifStyle(19, color: p.butterInk, height: 1.2)),
              if (moments.length > 1) Text('and ${plural(moments.length - 1, 'more moment')}', style: sansStyle(13.8, color: p.butterInk)),
            ]),
          ),
          PawIcon('right', color: p.butterInk),
        ]),
      ),
    );
  }
}

class _MilestoneCard extends StatelessWidget {
  const _MilestoneCard({required this.pet, required this.item});
  final Json pet;
  final DatedItem item;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(color: p.butter.withValues(alpha: .55), borderRadius: BorderRadius.circular(22)),
      child: Row(children: [
        Tile(item.icon, tone: 'butter'),
        const Gap(14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.title, style: sansStyle(16, weight: FontWeight.w700, color: p.butterInk)),
            Text('${pet['name']}, ${formatDate(item.date, 'long')}', style: sansStyle(14.4, color: p.butterInk)),
          ]),
        ),
      ]),
    );
  }
}

/// One moment in the feed: photo, caption, tags, and save, share and edit.
class MomentCard extends StatelessWidget {
  const MomentCard({super.key, required this.moment});
  final Json moment;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.petById(moment['petId'] as String?);
    final id = moment['id'] as String;
    final photo = moment['photoId'] as String?;
    final tags = tagsOf(moment);
    final title = moment['title'] as String;
    void open() => context.go('/moment/$id');
    return Material(
      color: p.paper,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24), side: BorderSide(color: p.line)),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
          child: Row(children: [
            Avatar(pet, size: 40),
            const Gap(10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(str(pet?['name']), style: sansStyle(15.5, weight: FontWeight.w700)),
                Muted(relativeDay(moment['date'] as String, state.today) == formatDate(moment['date'] as String, 'long')
                    ? formatDate(moment['date'] as String, 'long')
                    : '${relativeDay(moment['date'] as String, state.today)}, ${formatDate(moment['date'] as String, 'short')}', size: 13.8),
              ]),
            ),
            IconBtn('edit', quiet: true, label: 'Edit $title', onPressed: () => editMemory(context, moment)),
          ]),
        ),
        if (photo != null)
          Semantics(
            button: true,
            label: 'Open $title',
            onTap: open,
            child: InkWell(
              onTap: open,
              child: Hero(
                tag: 'moment-$id',
                child: AspectRatio(
                  aspectRatio: 4 / 3,
                  child: ColoredBox(color: p.sand, child: StoredPhoto(id: photo, semanticLabel: str(moment['alt']).isEmpty ? title : moment['alt'] as String)),
                ),
              ),
            ),
          ),
        InkWell(
          onTap: open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: serifStyle(21, height: 1.2)),
              if (truthy(moment['notes'])) ...[
                const Gap(4),
                Text(moment['notes'] as String, maxLines: 3, overflow: TextOverflow.ellipsis, style: sansStyle(15.5, color: p.ink)),
              ],
              if (tags.isNotEmpty) ...[
                const Gap(8),
                Wrap(spacing: 8, runSpacing: 4, children: [for (final tag in tags) Text('#$tag', style: sansStyle(14.4, weight: FontWeight.w600, color: p.forest))]),
              ],
            ]),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(children: [
            SaveToggle(saved: moment['saved'] == true, label: title, onPressed: () => state.toggleSavedMoment(id)),
            IconBtn('share', quiet: true, label: 'Share $title', onPressed: () => shareMoment(state, moment)),
            const Spacer(),
            LinkBtn('Open', onPressed: open),
          ]),
        ),
      ]),
    );
  }
}

// ---------- search by words and tags ----------

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});
  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final _query = TextEditingController();
  String? _tag;
  String _pet = 'all';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final data = state.data!;
    final pets = state.visiblePets;
    final petIds = {for (final pet in pets) pet['id']};
    final q = _query.text.trim().toLowerCase().replaceAll('#', '');
    final all = listOf(data, 'memories').where((m) => petIds.contains(m['petId'])).toList();
    final results = all.where((m) {
      if (_pet != 'all' && m['petId'] != _pet) return false;
      if (_tag != null && !tagsOf(m).contains(_tag)) return false;
      if (q.isEmpty) return true;
      return [m['title'], m['notes'], m['alt'], ...tagsOf(m)].any((v) => v is String && v.toLowerCase().contains(q));
    }).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final tags = tagCounts(data, _pet == 'all' ? null : _pet);
    final searching = q.isNotEmpty || _tag != null || _pet != 'all';
    final width = screenWidth(context);
    final columns = width > 1100 ? 4 : width > 700 ? 3 : 2;
    void clear() => setState(() {
          _query.clear();
          _tag = null;
          _pet = 'all';
        });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Moments', '/moments'),
      PageHead('Search moments', lede: 'Find moments by words, tags or pet.', actions: [if (searching) Btn('Clear filters', icon: 'close', onPressed: clear)]),
      SearchBox(controller: _query, label: 'Search moments', hint: 'Lake, birthday, #walks', onChanged: (_) => setState(() {})),
      const Gap(12),
      if (pets.length > 1) ...[
        PillRow(label: 'Pet', children: [
          FilterPill('All pets', selected: _pet == 'all', onTap: () => setState(() => _pet = 'all')),
          for (final pet in pets) FilterPill(pet['name'] as String, selected: _pet == pet['id'], onTap: () => setState(() => _pet = pet['id'] as String)),
        ]),
        const Gap(12),
      ],
      if (tags.isNotEmpty) ...[
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (tag, count) in tags) FilterPill('#$tag', count: count, selected: _tag == tag, onTap: () => setState(() => _tag = _tag == tag ? null : tag)),
        ]),
        const Gap(16),
      ],
      Semantics(liveRegion: true, child: Muted(searching ? plural(results.length, 'moment') : 'All ${plural(results.length, 'moment')}', size: 14.4)),
      const Gap(12),
      if (all.isEmpty)
        EmptyState(title: 'No moments yet', body: 'Add a moment and it shows up here.', actionLabel: 'Add a moment', onAction: () => editMemory(context), pet: state.activePet)
      else if (results.isEmpty)
        EmptyState(title: 'No moments match', body: 'Nothing matches “${_query.text.trim()}”${_tag != null ? ' with #$_tag' : ''}.', showArt: false, icon: 'search', actionLabel: 'Clear filters', onAction: clear)
      else
        Grid(columns: columns, gap: 12, children: [
          for (final m in results)
            Semantics(
              button: true,
              label: '${m['title']}, ${formatDate(m['date'] as String, 'long')}',
              excludeSemantics: true,
              onTap: () => context.go('/moment/${m['id']}'),
              child: PressScale(
                child: Material(
                  color: p.paper,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: p.line)),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => context.go('/moment/${m['id']}'),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      AspectRatio(
                        aspectRatio: 1,
                        child: m['photoId'] != null
                            ? Hero(tag: 'moment-${m['id']}', child: ColoredBox(color: p.sand, child: StoredPhoto(id: m['photoId'] as String, semanticLabel: '')))
                            : ColoredBox(color: p.butter, child: Center(child: PawIcon('memories', size: 36, color: p.butterInk))),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(10),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(m['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(14.6, weight: FontWeight.w700)),
                          Muted(formatDate(m['date'] as String, 'short'), size: 13),
                        ]),
                      ),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
    ]);
  }
}

// ---------- one moment ----------

class MomentScreen extends StatelessWidget {
  const MomentScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final data = state.data!;
    final moment = momentById(data, id);
    if (moment == null) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const BackLink('Moments', '/moments'),
        EmptyState(title: 'This moment is no longer here', body: 'It was deleted, perhaps in another tab.', actionLabel: 'Back to Moments', icon: 'left', onAction: () => context.go('/moments')),
      ]);
    }
    final pet = state.petById(moment['petId'] as String?);
    final title = moment['title'] as String;
    final photo = moment['photoId'] as String?;
    final tags = tagsOf(moment);
    final more = listOf(data, 'memories').where((m) => m['petId'] == moment['petId'] && m['id'] != id).toList()
      ..sort((a, b) => (b['date'] as String).compareTo(a['date'] as String));
    final wide = screenWidth(context) >= 980;
    final photoLabel = str(moment['alt']).isEmpty ? title : str(moment['alt']);
    final image = photo == null
        ? null
        : _MomentPhoto(
            photoId: photo,
            heroTag: 'moment-$id',
            label: photoLabel,
            aspectRatio: wide ? 4 / 3 : 362 / 409,
          );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(formatDate(moment['date'] as String, 'long').toUpperCase(),
        style: sansStyle(12, weight: FontWeight.w700, color: p.ink2)),
      if (truthy(moment['notes'])) ...[const Gap(12), Text(moment['notes'] as String, style: designTitleStyle(26, color: p.ink))],
      const Gap(20),
      Row(children: [
        Container(width: 44, height: 44, alignment: Alignment.center,
          decoration: BoxDecoration(shape: BoxShape.circle, color: p.mint),
          child: Icon(Icons.lock_outline, size: 16, color: p.pine)),
        const Gap(12),
        const Expanded(child: Muted('Private · Only visible to you', size: 14)),
      ]),
      if (tags.isNotEmpty) ...[
        const Gap(16),
        Wrap(spacing: 8, runSpacing: 8, children: [for (final tag in tags) FilterPill('#$tag', selected: false, onTap: () => context.go('/moments/tag/${Uri.encodeComponent(tag)}'))]),
      ],
      const Gap(20),
      Wrap(spacing: 10, runSpacing: 10, children: [
        Btn(moment['saved'] == true ? 'Saved' : 'Save', icon: moment['saved'] == true ? 'bookmarked' : 'bookmark', onPressed: () => state.toggleSavedMoment(id)),
        Btn('Share', icon: 'share', onPressed: () => shareMoment(state, moment)),
        Btn('Edit', icon: 'edit', onPressed: () => editMemory(context, moment)),
        Btn('Delete', icon: 'trash', style: BtnStyle.danger, onPressed: () async {
          final router = GoRouter.of(context);
          final deleted = await confirm(context,
              title: 'Delete this moment?', text: photo != null ? 'The moment and its photo are deleted.' : 'The moment is deleted.', run: () => state.deleteMemory(id));
          if (deleted) router.go('/moments');
        }),
      ]),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const DesignBack('Moments', '/moments'),
      DesignHeader(title),
      if (image != null && wide)
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(flex: 6, child: image), const Gap(40), Expanded(flex: 5, child: text)])
      else ...[
        if (image != null) ...[image, const Gap(20)],
        ConstrainedBox(constraints: const BoxConstraints(maxWidth: 720), child: text),
      ],
      if (more.isNotEmpty) ...[
        const Gap(36),
        SectionHead('More with ${pet?['name'] ?? 'this pet'}'),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: more.take(12).length,
            separatorBuilder: (_, _) => const Gap(12),
            itemBuilder: (context, i) {
              final m = more[i];
              return SizedBox(
                width: 150,
                child: Semantics(
                  button: true,
                  label: m['title'] as String,
                  excludeSemantics: true,
                  onTap: () => context.go('/moment/${m['id']}'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => context.go('/moment/${m['id']}'),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Stack(fit: StackFit.expand, children: [
                        if (m['photoId'] != null)
                          ColoredBox(color: p.sand, child: StoredPhoto(id: m['photoId'] as String, semanticLabel: ''))
                        else
                          ColoredBox(color: p.butter),
                        DecoratedBox(
                          decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black.withValues(alpha: .6)])),
                        ),
                        Positioned(
                          left: 10,
                          right: 10,
                          bottom: 8,
                          child: Text(m['title'] as String, maxLines: 2, overflow: TextOverflow.ellipsis, style: sansStyle(13.6, weight: FontWeight.w700, color: Colors.white)),
                        ),
                      ]),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    ]);
  }
}

class _MomentPhoto extends StatelessWidget {
  const _MomentPhoto({
    required this.photoId,
    required this.heroTag,
    required this.label,
    required this.aspectRatio,
  });

  final String photoId, heroTag, label;
  final double aspectRatio;

  void _open(BuildContext context) {
    final reduced = AppScope.maybeReduced(context) ||
        MediaQuery.disableAnimationsOf(context);
    final duration = reduced ? Duration.zero : Motion.content;
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        fullscreenDialog: true,
        transitionDuration: duration,
        reverseTransitionDuration: duration,
        pageBuilder: (_, _, _) => _MomentPhotoViewer(photoId: photoId, label: label),
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    void open() => _open(context);
    return Semantics(
      button: true,
      label: 'Open photo: $label',
      onTap: open,
      excludeSemantics: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Stack(
          children: [
            Hero(
              tag: heroTag,
              child: AspectRatio(
                aspectRatio: aspectRatio,
                child: ColoredBox(
                  color: context.pal.sand,
                  child: StoredPhoto(id: photoId, semanticLabel: label),
                ),
              ),
            ),
            Positioned.fill(
              child: Material(
                type: MaterialType.transparency,
                child: InkWell(onTap: open),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MomentPhotoViewer extends StatefulWidget {
  const _MomentPhotoViewer({required this.photoId, required this.label});

  final String photoId, label;

  @override
  State<_MomentPhotoViewer> createState() => _MomentPhotoViewerState();
}

class _MomentPhotoViewerState extends State<_MomentPhotoViewer>
    with SingleTickerProviderStateMixin {
  late final _photo = AppScope.read(context).photo(widget.photoId);
  final _transform = TransformationController();
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: Motion.content,
  )
    ..addListener(() {
      _transform.value = _zoomTween.transform(Curves.easeOut.transform(_zoom.value));
    });
  late Matrix4Tween _zoomTween;
  Offset? _doubleTapPoint;

  bool get _zoomed => _transform.value.getMaxScaleOnAxis() > 1.01;

  bool get _reduced => AppScope.maybeReduced(context) ||
      MediaQuery.disableAnimationsOf(context);

  @override
  void dispose() {
    _zoom.dispose();
    _transform.dispose();
    super.dispose();
  }

  void _toggleZoom(Offset focalPoint, Size viewport) {
    _zoom.stop();
    final next = Matrix4.identity();
    if (!_zoomed) {
      const scale = 2.5;
      final scenePoint = _transform.toScene(focalPoint);
      final left = focalPoint.dx - scenePoint.dx * scale;
      final top = focalPoint.dy - scenePoint.dy * scale;
      next
        ..scaleByDouble(scale, scale, scale, 1)
        ..setTranslationRaw(
          left.clamp(viewport.width * (1 - scale), 0.0).toDouble(),
          top.clamp(viewport.height * (1 - scale), 0.0).toDouble(),
          0,
        );
    }
    if (_reduced) {
      _transform.value = next;
    } else {
      _zoomTween = Matrix4Tween(begin: _transform.value, end: next);
      _zoom.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduced = _reduced;
    void close() => Navigator.of(context).pop();
    const unavailable = Center(child: Muted('This photo is unavailable.'));
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): close},
      child: Scaffold(
        backgroundColor: context.pal.ground,
        appBar: AppBar(
          title: const Text('Photo viewer'),
          backgroundColor: context.pal.ground,
          foregroundColor: context.pal.ink,
          leading: IconButton(
            autofocus: true,
            tooltip: 'Close photo viewer',
            onPressed: close,
            icon: const Icon(Icons.close),
          ),
        ),
        body: SafeArea(
          top: false,
          child: FutureBuilder(
            future: _photo,
            builder: (context, snapshot) {
              final photo = snapshot.data;
              if (photo == null) {
                return snapshot.connectionState == ConnectionState.done
                    ? unavailable
                    : const Center(child: Muted('Loading photo…'));
              }
              return LayoutBuilder(
                builder: (context, constraints) {
                  final viewport = constraints.biggest;
                  final center = viewport.center(Offset.zero);
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        onDoubleTapDown: (details) => _doubleTapPoint = details.localPosition,
                        onDoubleTap: () => _toggleZoom(_doubleTapPoint ?? center, viewport),
                        child: InteractiveViewer(
                          transformationController: _transform,
                          maxScale: 4,
                          onInteractionStart: (_) => _zoom.stop(),
                          // Use strong damping so reduced-motion gestures settle at release.
                          interactionEndFrictionCoefficient: reduced ? 1e-80 : 0.0000135,
                          child: SizedBox.expand(
                            child: Image.memory(
                              photo.bytes,
                              fit: BoxFit.contain,
                              semanticLabel: widget.label,
                              errorBuilder: (_, _, _) => unavailable,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 16,
                        bottom: 16,
                        child: ValueListenableBuilder(
                          valueListenable: _transform,
                          builder: (context, _, _) => IconButton.filledTonal(
                            tooltip: _zoomed ? 'Reset zoom' : 'Zoom in',
                            onPressed: () => _toggleZoom(center, viewport),
                            icon: Icon(_zoomed ? Icons.zoom_out : Icons.zoom_in),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}
