// Moments: a private photo journal for each pet. Nothing is posted anywhere; Share hands one moment
// to the device's share sheet, only when you press it.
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
  const MomentsScreen({super.key, this.tag});
  final String? tag;
  @override
  State<MomentsScreen> createState() => _MomentsScreenState();
}

class _MomentsScreenState extends State<MomentsScreen> {
  String _pet = 'all';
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
    final age = pet == null ? '' : ageText(pet['birthday'] as String?, moment['date'] as String);

    final image = photo == null
        ? null
        : ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Hero(
              tag: 'moment-$id',
              child: AspectRatio(aspectRatio: 4 / 3, child: ColoredBox(color: p.sand, child: StoredPhoto(id: photo, semanticLabel: str(moment['alt']).isEmpty ? title : moment['alt'] as String))),
            ),
          );
    final text = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Avatar(pet, size: 44),
        const Gap(10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(str(pet?['name']), style: sansStyle(16, weight: FontWeight.w700)),
            Muted([if (age.isNotEmpty) '$age then', str(pet?['breed'])].where((s) => s.isNotEmpty).join(', '), size: 14),
          ]),
        ),
      ]),
      const Gap(16),
      H1(title),
      const Gap(6),
      Muted(formatDate(moment['date'] as String, 'long'), size: 15),
      if (truthy(moment['notes'])) ...[const Gap(14), Text(moment['notes'] as String, style: serifStyle(18.5, height: 1.55))],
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
      const Gap(10),
      const Muted('Only on this device. Share sends a copy through your device, only when you choose.', size: 13.6),
    ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const BackLink('Moments', '/moments'),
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
