// Profile: your name, and one place to reach pets, bookings, saved things, records and settings.
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../art.dart';
import '../editors.dart';
import '../pawpal_design.dart';
import '../kit.dart';
import '../logic/care.dart';
import '../logic/format.dart';
import '../logic/local.dart';
import '../motion.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _editing = false;
  String? _open;
  String _savedTab = 'moments';
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _saveName(AppState state) {
    final name = _name.text.trim();
    if (state.setSetting('name', name)) setState(() => _editing = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final data = state.data!;
    final name = str(state.settings['name']);
    final pets = state.visiblePets;
    final bookings = listOf(data, 'bookings').where((b) => state.petById(b['petId'] as String?) != null).toList();
    final upcoming = bookings.where((b) => const ['today', 'upcoming'].contains(bookingStatus(b, state.today, state.now))).toList()
      ..sort((a, b) => '${a['date']}${a['time']}'.compareTo('${b['date']}${b['time']}'));
    final past = bookings.where((b) => !upcoming.contains(b)).toList()..sort((a, b) => '${b['date']}'.compareTo('${a['date']}'));
    final savedMoments = listOf(data, 'memories').where((m) => m['saved'] == true && pets.any((pet) => pet['id'] == m['petId'])).toList();
    final savedProviders = listOf(data, 'providers').where((m) => m['saved'] == true).toList();
    final reduced = state.reducedMotion;

    Widget tile(String id, String icon, String title, String detail, {String? route, Widget? body, String tone = 'mint'}) {
      final open = _open == id;
      void tap() => body != null ? setState(() => _open = open ? null : id) : context.go(route!);
      return Container(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: p.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(
            button: true,
            expanded: body != null ? open : null,
            label: '$title, $detail',
            excludeSemantics: true,
            onTap: tap,
            child: InkWell(
              onTap: tap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                child: Row(children: [
                  AnimatedContainer(
                    duration: reduced ? Duration.zero : Motion.content,
                    curve: Motion.easeOut,
                    width: 36, height: 36,
                    decoration: BoxDecoration(
                      color: open ? designLime : switch (tone) {
                        'butter' => p.butter, 'lilac' => p.lilac, 'peach' => p.peach, _ => p.mint,
                      },
                      borderRadius: BorderRadius.circular(open ? 12 : 18),
                    ),
                    alignment: Alignment.center,
                    child: DesignGlyph(icon, color: open ? designForest : p.ink),
                  ),
                  const Gap(14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(title, style: sansStyle(16.5, weight: FontWeight.w700)),
                      if (open || id == 'bookings' || id == 'saved' || id == 'inbox') Muted(detail, size: 13),
                    ]),
                  ),
                  AnimatedRotation(
                    turns: body != null && open ? .5 : 0,
                    duration: reduced ? Duration.zero : Motion.content,
                    child: PawIcon(body != null ? 'down' : 'right', color: p.ink2),
                  ),
                ]),
              ),
            ),
          ),
          if (body != null)
            Grow(
              alignment: Alignment.topCenter,
              child: open ? Padding(padding: const EdgeInsets.fromLTRB(4, 0, 4, 16), child: body) : const SizedBox(width: double.infinity),
            ),
        ]),
      );
    }

    Widget line(String text, String sub, VoidCallback onTap, {Widget? trailing}) => InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: sansStyle(15.5, weight: FontWeight.w600)),
                  Muted(sub, size: 13.8),
                ]),
              ),
              ?trailing,
            ]),
          ),
        );

    final bookingsBody = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (bookings.isEmpty) const Muted('No bookings yet. Book a visit from Services.'),
      for (final b in [...upcoming.take(3), ...past.take(2)])
        line(
          '${providerById(data, b['providerId'] as String?)?['name'] ?? b['providerName'] ?? 'Provider removed'}',
          '${b['service']}, ${formatDate(b['date'] as String, 'short')} at ${formatTime(b['time'] as String)}',
          () => context.push('/booking/${Uri.encodeComponent(b['id'] as String)}'),
          trailing: StatusChip(
            switch (bookingStatus(b, state.today, state.now)) { 'completed' => 'Completed', 'canceled' => 'Canceled', 'past' => 'Needs an update', _ => 'Upcoming' },
            tone: upcoming.contains(b) ? 'butter' : 'paper',
          ),
        ),
      const Gap(6),
      Align(alignment: Alignment.centerLeft, child: Btn('Manage bookings', small: true, onPressed: () => context.go('/bookings'))),
    ]);

    final savedBody = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Align(
        alignment: Alignment.centerLeft,
        child: Segmented<String>(
          label: 'Saved',
          value: _savedTab,
          options: {'moments': 'Moments (${savedMoments.length})', 'providers': 'Providers (${savedProviders.length})'},
          onChanged: (v) => setState(() => _savedTab = v),
        ),
      ),
      const Gap(8),
      if (_savedTab == 'moments') ...[
        if (savedMoments.isEmpty) const Muted('Press the bookmark on a moment to keep it here.'),
        for (final m in savedMoments.take(6)) line('${state.petById(m['petId'] as String?)?['name']}: “${m['title']}”', formatDate(m['date'] as String, 'long'), () => context.go('/moment/${m['id']}')),
      ] else ...[
        if (savedProviders.isEmpty) const Muted('Press the bookmark on a provider to keep it here.'),
        for (final pr in savedProviders.take(6)) line(pr['name'] as String, [kindOf(pr).label == 'Vets' ? 'Vet' : kindOf(pr).label, str(pr['address'])].where((s) => s.isNotEmpty).join(', '), () => context.go('/provider/${pr['id']}')),
      ],
    ]);

    final head = Row(children: [
      Container(
        width: 64,
        height: 64,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.butter, shape: BoxShape.circle),
        clipBehavior: Clip.antiAlias,
        child: state.mode == 'demo' ? Image.asset('assets/images/pawpal-02-62d8c764660a2394.png', width: 64, height: 64, fit: BoxFit.cover, excludeFromSemantics: true)
          : name.isEmpty ? PawIcon('user', size: 28, color: p.butterInk)
          : Text(name.characters.first.toUpperCase(), style: designTitleStyle(28, color: p.butterInk)),
      ),
      const Gap(16),
      Expanded(
        child: _editing
            ? Row(children: [
                Expanded(child: Input(controller: _name, label: 'Your name', maxLength: 40, autofocus: true, onSubmitted: (_) => _saveName(state))),
                const Gap(8),
                Btn('Save', style: BtnStyle.primary, onPressed: () => _saveName(state)),
              ])
            : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                H2(name.isEmpty ? 'Your profile' : name, size: 22),
                Muted(pets.isEmpty ? 'No pets yet' : 'Caring for ${listText([for (final pet in pets) pet['name'] as String])}', size: 15.5),
              ]),
      ),
      if (!_editing)
        Btn('Edit name', icon: 'edit', small: true, onPressed: () => setState(() {
          _name.text = name;
          _editing = true;
        })),
    ]);


    final active = state.activePet;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DesignHeader('Profile', contextLabel: 'PawPal / Your account',
        action: IconBtn('settings', label: 'Settings', glyph: const DesignGlyph('settings'), onPressed: () => context.go('/settings'))),
      Material(
        color: p.mint,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.all(15), child: head),
      ),
      const Gap(22),
      SectionHead('My pets', actions: [
        Btn('Add pet', icon: 'plus', small: true, onPressed: () => editPet(context)),
      ]),
      if (active != null)
        Material(
          color: designForest,
          borderRadius: BorderRadius.circular(21),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.push('/pet/${Uri.encodeComponent(active['id'] as String)}'),
            child: IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  H2(str(active['name']), color: Colors.white),
                  const Gap(4),
                  Text([str(active['breed']), ageText(active['birthday'] as String?, state.today)]
                    .where((s) => s.isNotEmpty).join(' · '), style: sansStyle(14, color: Colors.white)),
                  const Gap(6),
                  Text('Pet profile  →', style: sansStyle(13.5, color: designLime, weight: FontWeight.w700)),
                ]),
              )),
              SizedBox(width: screenWidth(context) <= 380 ? 88 : 114, height: 104,
                child: Stack(children: [Positioned.fill(child: PetPortrait(pet: active, mood: 'happy'))])),
            ])),
          ),
        ),
      Align(alignment: Alignment.centerLeft, child: LinkBtn('Manage pets', onPressed: () => context.go('/pets'))),
      const Gap(18),
      const SectionHead('Care library'),
      Material(
        color: p.paper, borderRadius: BorderRadius.circular(22), clipBehavior: Clip.antiAlias,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Column(children: [
      tile('bookings', 'calendar', 'Bookings', '${upcoming.length} upcoming, ${past.length} past', body: bookingsBody, tone: 'butter'),
      tile('saved', 'bookmark', 'Saved items', '${plural(savedMoments.length, 'moment')}, ${plural(savedProviders.length, 'provider')}', body: savedBody, tone: 'lilac'),
      tile('records', 'records', 'Health records', 'Visits, vaccinations, medications and documents', route: '/records', tone: 'lilac'),
      tile('weight', 'weight', 'Weight history', 'Every weight, with corrections', route: '/weight', tone: 'lilac'),
      tile('insights', 'insights', 'Care insights', 'How the routine went, counted from your records', route: '/insights'),
        ])),
      ),
      const Gap(20),
      const SectionHead('More'),
      DesignRow('search', 'Search PawPal', onTap: () => openPalette(context)),
      tile('expenses', 'expenses', 'Expenses', 'What you spent on care', route: '/expenses', tone: 'butter'),
      tile('calendar', 'calendar', 'Calendar', 'The month at a glance', route: '/calendar', tone: 'peach'),
      tile('inbox', 'bell', 'Inbox', state.unread > 0 ? plural(state.unread, 'unread item') : 'All caught up', route: '/inbox'),
      tile('settings', 'settings', 'Settings', 'Alerts, appearance, backups and your data', route: '/settings'),
      tile('help', 'info', 'Help and your data', 'Where PawPal keeps things, and what it never does', tone: 'mint', body: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final text in const [
          'Everything you enter stays in this browser on this device. There is no account and nothing is uploaded.',
          'Export a backup from Settings to move to another device or keep a copy. Backups include photos and documents.',
          'Share and Directions open other apps only when you press them.',
          'Weekly summaries and wellness notes are counted from your records. They are not medical advice, and they are not AI.',
          'Press Ctrl K (Cmd K on a Mac) anywhere to search.',
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 3), child: PawIcon('paw', size: 16, color: p.forest)),
              const Gap(10),
              Expanded(child: Text(text)),
            ]),
          ),
        Btn('Open Settings', small: true, onPressed: () => context.go('/settings')),
      ])),
      Container(height: 1, color: p.line),
    ]);
  }
}
