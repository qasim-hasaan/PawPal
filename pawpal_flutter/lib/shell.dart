// Routing and the app chrome: sidebar or bottom tabs, top bar, banners, toast and the search shortcut.
import 'package:animations/animations.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'editors.dart';
import 'logic/care.dart';
import 'motion.dart';
import 'pawpal_design.dart';
import 'screens/task.dart';
import 'screens/calendar.dart';
import 'screens/health.dart';
import 'screens/moments.dart';
import 'screens/pets.dart';
import 'screens/profile.dart';
import 'screens/records.dart';
import 'screens/services.dart';
import 'screens/settings.dart';
import 'screens/today.dart';
import 'screens/welcome.dart';
import 'screens/wellness.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

/// Pages reached from the sidebar or tabs. Moving between them fades through; anything deeper slides in.
const _roots = {
  '/today', '/calendar', '/wellness', '/records', '/pets', '/moments', '/services', '/bookings',
  '/profile', '/insights', '/expenses', '/inbox', '/settings',
};

GoRouter buildRouter(AppState state) {
  // Material motion patterns from Google's animations package: fade through between peers, shared axis into detail.
  Page<void> page(GoRouterState route, Widget child) => state.reducedMotion
      ? NoTransitionPage(key: route.pageKey, child: child)
      : CustomTransitionPage(
          key: route.pageKey,
          child: child,
          transitionDuration: const Duration(milliseconds: 360),
          reverseTransitionDuration: Duration.zero,
          transitionsBuilder: (_, animation, secondary, child) => _roots.contains(route.matchedLocation)
              ? FadeThroughTransition(animation: animation, secondaryAnimation: secondary, fillColor: Colors.transparent, child: child)
              : SharedAxisTransition(
                  animation: animation,
                  secondaryAnimation: secondary,
                  transitionType: SharedAxisTransitionType.horizontal,
                  fillColor: Colors.transparent,
                  child: child,
                ),
        );

  // Pages about one pet show the pet list until there is a pet, as in the web app.
  GoRoute screen(String path, Widget Function(GoRouterState) build, {bool needsPet = true}) => GoRoute(
        path: path,
        pageBuilder: (_, route) => page(
          route,
          _Scroll(detail: _designDetail(route.matchedLocation), child: needsPet ? Builder(builder: (context) => AppScope.of(context).activePet == null ? const PetsScreen() : build(route)) : build(route)),
        ),
      );

  return GoRouter(
    initialLocation: '/today',
    refreshListenable: state,
    onException: (_, _, router) => router.go('/today'),
    redirect: (_, route) {
      if (state.data == null) return null; // the shell shows the recovery screen
      final at = route.matchedLocation;
      if (state.needsOnboarding && at != '/welcome') return '/welcome';
      if (at == '/welcome' && !state.needsOnboarding && !state.onboardingReady) return '/today';
      return null;
    },
    routes: [
      GoRoute(path: '/', redirect: (_, _) => '/today'),
      GoRoute(path: '/memories', redirect: (_, _) => '/moments'),
      GoRoute(
        path: '/welcome',
        pageBuilder: (_, route) => page(route, const _Bare(child: OnboardingScreen())),
      ),
      GoRoute(
        path: '/calendar/:day',
        redirect: (_, route) {
          final day = route.pathParameters['day'];
          if (day != null && isDateKey(day)) state.calendarDay = day;
          return '/calendar';
        },
      ),
      ShellRoute(
        // Not matchedLocation: for a pushed page that stays on the page underneath.
        builder: (_, route, child) => Shell(location: route.uri.path, child: child),
        routes: [
          screen('/today', (_) => const TodayScreen()),
          screen('/task/:id/:day/:view', (route) => TaskDetailScreen(
            id: route.pathParameters['id']!, day: route.pathParameters['day']!,
            viewDay: route.pathParameters['view']!)),
          screen('/today/manage', (_) => const ManageTodayScreen()),
          screen('/calendar', (_) => const CalendarScreen()),
          screen('/wellness', (_) => const WellnessScreen()),
          screen('/weight', (route) => WeightHistoryScreen(petId: route.uri.queryParameters['pet'])),
          screen('/records', (route) => RecordsScreen(
            key: ValueKey(route.uri.query), documents: route.uri.queryParameters['type'] == 'docs',
            petId: route.uri.queryParameters['pet'])),
          screen('/summary', (_) => const SummaryScreen()),
          screen('/pets', (_) => const PetsScreen(), needsPet: false),
          screen('/pet/:id', (route) => PetProfileScreen(id: route.pathParameters['id']!), needsPet: false),
          screen('/moments', (route) => MomentsScreen(key: ValueKey(route.uri.queryParameters['pet']), petId: route.uri.queryParameters['pet'])),
          screen('/moments/discover', (_) => const DiscoverScreen()),
          screen('/moments/tag/:tag', (route) => MomentsScreen(key: ValueKey(route.pathParameters['tag']), tag: route.pathParameters['tag'])),
          screen('/moment/:id', (route) => MomentScreen(id: route.pathParameters['id']!)),
          screen('/services', (_) => const ServicesScreen(), needsPet: false),
          screen('/provider/:id', (route) => ProviderScreen(id: route.pathParameters['id']!), needsPet: false),
          screen('/bookings', (_) => const BookingsScreen(), needsPet: false),
          screen('/booking/:id', (route) => BookingDetailScreen(id: route.pathParameters['id']!), needsPet: false),
          screen('/profile', (_) => const ProfileScreen(), needsPet: false),
          screen('/insights', (_) => const InsightsScreen()),
          screen('/expenses', (_) => const ExpensesScreen()),
          screen('/inbox', (_) => const InboxScreen(), needsPet: false),
          screen('/settings', (_) => const SettingsScreen(), needsPet: false),
        ],
      ),
    ],
  );
}

/// The page name used for the accent colour and the current nav item.
String pageOf(String location) {
  final name = location.split('/').where((part) => part.isNotEmpty).firstOrNull ?? 'today';
  return name;
}

class _Scroll extends StatelessWidget {
  const _Scroll({required this.child, required this.detail});
  final Widget child;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final narrow = screenWidth(context) <= 899;
    final side = narrow ? 20.0 : (screenWidth(context) * .034).clamp(20, 52).toDouble();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(side, 0, side, narrow && !detail ? 94 + MediaQuery.paddingOf(context).bottom : 36), // clears the floating tab bar
      child: Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: detail ? 740 : 1280 - 104), child: child)),
    );
  }
}

/// Onboarding: no chrome, centred, scrolls on small screens.
class _Bare extends StatelessWidget {
  const _Bare({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return Material(
      color: context.pal.ground,
      child: state.data == null
          ? const RecoveryScreen()
          : SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 32, 20, 48), child: child),
    );
  }
}

const _nav = [
  ('Care', [('today', 'Today', 'today'), ('calendar', 'Calendar', 'calendar'), ('wellness', 'Wellness', 'wellness'), ('records', 'Records', 'records')]),
  ('Your pets', [('pets', 'Pets', 'paw'), ('moments', 'Moments', 'memories')]),
  ('Services', [('services', 'Services', 'services'), ('bookings', 'Bookings', 'calendar')]),
  ('Looking back', [('insights', 'Insights', 'insights'), ('expenses', 'Expenses', 'expenses')]),
  ('You', [('profile', 'Profile', 'user')]),
];
const _tabs = [('today', 'Today', 'today'), ('wellness', 'Wellness', 'wellness'), ('moments', 'Moments', 'memories'), ('services', 'Services', 'services'), ('profile', 'Profile', 'user')];

/// The sidebar item a page belongs to.
String _sideOf(String page) => switch (page) {
      'pet' => 'pets',
      'task' => 'today',
      'booking' => 'bookings',
      'summary' || 'weight' => 'wellness',
      'moment' => 'moments',
      'provider' => 'services',
      _ => page,
    };

/// The bottom tab a page belongs to on narrow screens.
String _tabOf(String page) => switch (page) {
      'today' || 'calendar' => 'today',
      'wellness' || 'summary' || 'weight' || 'records' => 'wellness',
      'moments' || 'moment' => 'moments',
      'services' || 'provider' || 'bookings' => 'services',
      'inbox' => '',
      _ => 'profile',
    };

class Shell extends StatefulWidget {
  const Shell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  State<Shell> createState() => _ShellState();
}

bool _designDetail(String location) =>
    const {'task', 'weight', 'moment', 'booking', 'pet'}.contains(pageOf(location));

class _ShellState extends State<Shell> {
  static bool _paletteOpen = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    final keys = HardwareKeyboard.instance;
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.keyK || !(keys.isControlPressed || keys.isMetaPressed)) return false;
    if (!mounted || AppScope.read(context).data == null) return false;
    if (_paletteOpen) {
      Navigator.of(context, rootNavigator: true).pop();
      return true;
    }
    if (ModalRoute.of(context)?.isCurrent == false) return false; // another dialog is open
    _paletteOpen = true;
    openPalette(context).whenComplete(() => _paletteOpen = false);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (state.data == null) return Material(color: context.pal.ground, child: const RecoveryScreen());
    final p = context.pal;
    final page = pageOf(widget.location);
    final current = _sideOf(page);
    final narrow = screenWidth(context) <= 899;
    final side = narrow ? 20.0 : (screenWidth(context) * .034).clamp(20, 52).toDouble();
    final detail = _designDetail(widget.location);
    final compact = narrow && (detail || isNarrow(context) && const {
      '/today', '/wellness', '/moments', '/services', '/profile',
    }.contains(widget.location));
    final workspace = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(side, narrow ? 10 : 18, side, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280 - 104),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (!compact) _TopBar(current: current, narrow: narrow, onSearch: () {
                _paletteOpen = true;
                openPalette(context).whenComplete(() => _paletteOpen = false);
              }),
              if (compact && widget.location == '/today') ...[
                Row(children: [
                  Container(width: 28, height: 28, alignment: Alignment.center,
                    decoration: const BoxDecoration(color: designLime, shape: BoxShape.circle),
                    child: const DesignGlyph('brand', color: designForest)),
                  const Gap(7),
                  Text('PawPal', style: sansStyle(18, weight: FontWeight.w800)),
                  const Spacer(),
                  IconBtn('bell', label: 'Inbox', glyph: const DesignGlyph('bell'), badge: state.unread, onPressed: () => context.push('/inbox')),
                ]),
                const Gap(5),
              ] else SizedBox(height: compact ? 6 : narrow ? 14 : 18),
              if (state.mode == 'demo' && !detail) ...[_DemoBanner(), const Gap(10)],
              const _OfflineBanner(),
              if (state.storageError != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(color: p.errorBg, borderRadius: BorderRadius.circular(16)),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      PawIcon('alert', color: p.error),
                      const Gap(10),
                      Expanded(child: Text(state.storageError!, style: sansStyle(15, color: p.error, weight: FontWeight.w600))),
                    ]),
                  ),
                ),
                const Gap(18),
              ],
            ]),
          ),
        ),
      ),
      Expanded(child: widget.child),
    ]);
    return Accent(
      tone: accentFor(page),
      child: Material(
        color: p.ground,
        child: narrow
            // The tab bar floats over the page, so content scrolls on beneath its glass.
            ? SafeArea(bottom: false, child: Stack(children: [
                Positioned.fill(child: workspace),
                if (!detail) Positioned(left: 0, right: 0, bottom: 0, child: _BottomNav(current: _tabOf(page))),
              ]))
            : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [_Sidebar(current: current), Expanded(child: workspace)]),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({this.size = 36, this.fontSize = 24.8, this.compact = false});
  final double size, fontSize;
  final bool compact; // narrow top bar: no side padding, and only the logo below 420 px so the pet picker fits
  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        label: 'PawPal, Today',
        excludeSemantics: true, onTap: () => context.go('/today'),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => context.go('/today'),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: compact ? 0 : 10, vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/images/pawpal-192.png', width: size, height: size)),
              if (!compact || screenWidth(context) >= 420) ...[
                const Gap(10),
                Text('PawPal', style: serifStyle(fontSize, height: 1, spacing: -.02)),
              ],
            ]),
          ),
        ),
      );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.current});
  final String current;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    final (accent, accentInk) = Accent.of(context);
    return Container(
      width: 236,
      padding: const EdgeInsets.fromLTRB(16, 26, 16, 26),
      decoration: BoxDecoration(
        color: Color.lerp(p.ground, p.sand, .55),
        border: Border(right: BorderSide(color: p.line)),
      ),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Brand(),
          const Gap(28),
          Semantics(
            container: true,
            label: 'Main',
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, (group, items)) in _nav.indexed) ...[
                if (i > 0) const Gap(22),
                Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 4), child: Text(group, style: sansStyle(12.8, weight: FontWeight.w600, color: p.ink2))),
                for (final (id, label, icon) in items)
                  _NavLink(
                    selected: current == id,
                    label: label,
                    onTap: () => context.go('/$id'),
                    builder: (hovered) => AnimatedContainer(
                      duration: Motion.micro,
                      constraints: const BoxConstraints(minHeight: 44),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      margin: const EdgeInsets.only(bottom: 2),
                      decoration: BoxDecoration(
                        color: current == id ? accent : hovered ? accent.withValues(alpha: .5) : null,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(children: [
                        PawIcon(icon, color: current == id ? accentInk : hovered ? p.ink : p.ink2, stroke: current == id ? 2.1 : 1.75),
                        const Gap(12),
                        Text(label, style: sansStyle(16, weight: FontWeight.w600, color: current == id ? accentInk : hovered ? p.ink : p.ink2)),
                      ]),
                    ),
                  ),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

class _NavLink extends StatefulWidget {
  const _NavLink({required this.selected, required this.label, required this.onTap, required this.builder});
  final bool selected;
  final String label;
  final VoidCallback onTap;
  final Widget Function(bool hovered) builder;
  @override
  State<_NavLink> createState() => _NavLinkState();
}

class _NavLinkState extends State<_NavLink> {
  bool _hovered = false;
  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        selected: widget.selected,
        label: widget.selected ? '${widget.label}, current page' : widget.label,
        excludeSemantics: true, onTap: widget.onTap,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (value) => setState(() => _hovered = value),
          borderRadius: BorderRadius.circular(14),
          hoverColor: Colors.transparent,
          splashColor: Colors.transparent,
          child: widget.builder(_hovered),
        ),
      );
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.current});
  final String current;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final index = _tabs.indexWhere((tab) => tab.$1 == current);
    final radius = BorderRadius.circular(33);
    final bar = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
      decoration: BoxDecoration(color: designForest, borderRadius: radius),
      child: Semantics(
        container: true,
        label: 'Main',
        child: LayoutBuilder(builder: (context, box) {
          final width = box.maxWidth / _tabs.length;
          return SizedBox(
            height: 56,
            child: Stack(children: [
              if (index >= 0) _Pill(left: width * index + 1, width: width - 2, color: designLime, still: state.reducedMotion),
              Row(children: [
                for (final (id, label, icon) in _tabs)
                  Expanded(
                    child: _NavLink(
                      selected: current == id,
                      label: label,
                      onTap: () => context.go('/$id'),
                      builder: (_) => Column(mainAxisAlignment: MainAxisAlignment.start, children: [
                        SizedBox(
                          height: 33,
                          child: Center(
                            child: AnimatedScale(
                              scale: current == id ? 1.1 : 1,
                              duration: state.reducedMotion ? Duration.zero : Motion.content,
                              curve: Motion.spring,
                              child: DesignGlyph(icon, selected: current == id, color: current == id ? designForest : Colors.white),
                            ),
                          ),
                        ),
                        Text(label,
                            maxLines: 1,
                            overflow: TextOverflow.fade,
                            softWrap: false,
                            style: sansStyle(10.5, weight: FontWeight.w600, color: current == id ? designForest : Colors.white)),
                      ]),
                    ),
                  ),
              ]),
            ]),
          );
        }),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 12 + MediaQuery.paddingOf(context).bottom),
      child: Center(child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: ClipRRect(borderRadius: radius, child: bar),
      )),
    );
  }
}

/// The tab bar's highlight. Its two ends ride separate springs: the leading end darts ahead and the
/// trailing end catches up, so the pill stretches as it travels and settles with a small bounce.
class _Pill extends StatefulWidget {
  const _Pill({required this.left, required this.width, required this.color, required this.still});
  final double left, width;
  final Color color;
  final bool still;
  @override
  State<_Pill> createState() => _PillState();
}

class _PillState extends State<_Pill> with TickerProviderStateMixin {
  late final _start = AnimationController.unbounded(vsync: this, value: widget.left);
  late final _end = AnimationController.unbounded(vsync: this, value: widget.left + widget.width);

  @override
  void didUpdateWidget(_Pill old) {
    super.didUpdateWidget(old);
    final left = widget.left, right = widget.left + widget.width;
    if (left == old.left && widget.width == old.width) return;
    if (widget.still || widget.width != old.width) {
      _start.value = left;
      _end.value = right;
      return;
    }
    final forward = left > old.left;
    void go(AnimationController c, double to, bool leading) =>
        c.animateWith(SpringSimulation(leading ? Springs.expressiveFastSpatial : Springs.expressiveSlowSpatial, c.value, to, c.velocity));
    go(_start, left, !forward);
    go(_end, right, forward);
  }

  @override
  void dispose() {
    _start.dispose();
    _end.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_start, _end]),
        builder: (context, _) => Positioned(
          left: _start.value,
          width: (_end.value - _start.value).clamp(widget.width * .6, double.infinity),
          top: 0,
          height: 56,
          child: DecoratedBox(decoration: BoxDecoration(color: widget.color, borderRadius: BorderRadius.circular(99))),
        ),
      );
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    return Grow(
      alignment: Alignment.topCenter,
      child: state.online
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(color: p.sand, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(16)),
                  child: Row(children: [
                    PawIcon('offline', color: p.ink),
                    const Gap(10),
                    Expanded(child: Text('You’re offline. PawPal keeps working and saves on this device.', style: sansStyle(14.7, color: p.ink))),
                  ]),
                ),
              ),
            ),
    );
  }
}

/// The active pet, as a button that opens the pet switcher.
class _PetButton extends StatelessWidget {
  const _PetButton({required this.pet, required this.narrow});
  final Json pet;
  final bool narrow;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      label: 'Active pet: ${pet['name']}. Switch pet',
      excludeSemantics: true,
      onTap: () => openPetSwitcher(context),
      child: PressScale(
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => openPetSwitcher(context),
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
            decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Avatar(pet, size: 34),
              const Gap(8),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: narrow ? 96 : 170),
                child: Text(str(pet['name']), overflow: TextOverflow.ellipsis, style: sansStyle(16, weight: FontWeight.w700)),
              ),
              const Gap(4),
              PawIcon('down', size: 18, color: p.ink2),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Switch pet (a5): each pet with today's progress, a check on the active one, and Add pet.
Future<void> openPetSwitcher(BuildContext context) => openEditor(
      context,
      Builder(builder: (context) {
        final state = AppScope.of(context);
        final p = context.pal;
        final active = state.activePet?['id'];
        return Editor(
          title: 'Switch pet',
          submitLabel: null,
          extras: [
            Btn('Add pet', icon: 'plus', onPressed: () {
              Navigator.of(context).pop();
              editPet(context);
            }),
            Btn('All pets', onPressed: () {
              Navigator.of(context).pop();
              context.go('/pets');
            }),
          ],
          body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (final pet in state.visiblePets)
              () {
                final rows = careForDay(state.data!, pet['id'] as String, state.today);
                final done = rows.where((row) => row.done).length;
                final on = pet['id'] == active;
                final detail = [
                  if (str(pet['breed']).isNotEmpty) str(pet['breed']),
                  rows.isEmpty ? 'No reminders today' : '$done of ${rows.length} done',
                ].join(', ');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Semantics(
                    button: true,
                    selected: on,
                    label: '${pet['name']}, $detail${on ? ', active' : ''}',
                    excludeSemantics: true,
                    onTap: () {
                      if (!on) state.activatePet(pet['id'] as String);
                      Navigator.of(context).pop();
                    },
                    child: Material(
                      color: on ? p.mint : p.paper,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: BorderSide(color: on ? p.mintInk.withValues(alpha: .3) : p.line)),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () {
                          if (!on) state.activatePet(pet['id'] as String);
                          Navigator.of(context).pop();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(children: [
                            Avatar(pet, size: 48),
                            const Gap(12),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(pet['name'] as String, style: sansStyle(17, weight: FontWeight.w700, color: on ? p.mintInk : p.ink)),
                                Text(detail, style: sansStyle(14.4, color: on ? p.mintInk : p.ink2)),
                                if (rows.isNotEmpty) ...[
                                  const Gap(6),
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(99),
                                    child: TweenAnimationBuilder<double>(
                                      tween: Tween(begin: 0, end: done / rows.length),
                                      duration: state.reducedMotion ? Duration.zero : Motion.progress,
                                      curve: Motion.easeOut,
                                      builder: (_, v, _) => LinearProgressIndicator(value: v, minHeight: 5, backgroundColor: p.line, color: p.forest),
                                    ),
                                  ),
                                ],
                              ]),
                            ),
                            const Gap(10),
                            on ? PawIcon('check', color: p.mintInk) : PawIcon('right', color: p.ink2),
                          ]),
                        ),
                      ),
                    ),
                  ),
                );
              }(),
            const Gap(4),
            const Muted('Each pet keeps its own progress while you switch.', size: 13.6),
          ]),
        );
      }),
    );

class _TopBar extends StatelessWidget {
  const _TopBar({required this.current, required this.narrow, required this.onSearch});
  final String current;
  final bool narrow;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final pet = state.activePet;
    final tools = Row(mainAxisSize: MainAxisSize.min, children: [
      if (pet != null) ...[Flexible(child: _PetButton(pet: pet, narrow: narrow)), const Gap(8)],
      narrow
          ? IconBtn('search', label: 'Search', onPressed: onSearch)
          : _SearchButton(onPressed: onSearch, shortcut: state.browser.isMac ? 'Cmd K' : 'Ctrl K'),
      const Gap(8),
      // The bell toggles: a second press returns to the page it was opened from, or Today if there is none.
      IconBtn('bell', label: current == 'inbox' ? 'Close inbox' : 'Inbox', badge: state.unread, current: current == 'inbox',
          onPressed: () => current != 'inbox' ? context.push('/inbox') : context.canPop() ? context.pop() : context.go('/today')),
      if (!narrow) ...[const Gap(8), IconBtn('settings', label: 'Settings', current: current == 'settings', onPressed: () => context.go('/settings'))],
    ]);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Row(children: [
        if (narrow) const _Brand(size: 32, fontSize: 20.8, compact: true),
        const Spacer(),
        Flexible(flex: 100, child: Align(alignment: Alignment.centerRight, child: tools)),
      ]),
    );
  }
}

class _SearchButton extends StatelessWidget {
  const _SearchButton({required this.onPressed, required this.shortcut});
  final VoidCallback onPressed;
  final String shortcut;
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Semantics(
      button: true,
      label: 'Search, shortcut $shortcut',
      excludeSemantics: true, onTap: onPressed,
      child: PressScale(
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(999),
          child: Container(
            constraints: const BoxConstraints(minHeight: 44, minWidth: 210),
            padding: const EdgeInsets.fromLTRB(14, 0, 10, 0),
            decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              PawIcon('search', color: p.ink2),
              const Gap(10),
              Text('Search', style: sansStyle(16, weight: FontWeight.w500, color: p.ink2)),
              const Gap(40),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(color: p.sand, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(8)),
                child: Text(shortcut, style: sansStyle(12.5, weight: FontWeight.w600, color: p.ink2)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _DemoBanner extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.pal;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(color: p.mint, borderRadius: BorderRadius.circular(16)),
      child: Row(children: [
        PawIcon('paw', color: p.mintInk),
        const Gap(8),
        Expanded(child: Text('You are exploring Milo’s sample data.',
          style: sansStyle(13, weight: FontWeight.w600, color: p.mintInk))),
        const Gap(6),
        Flexible(child: TextButton(style: TextButton.styleFrom(minimumSize: const Size(44, 44), padding: const EdgeInsets.symmetric(horizontal: 4), foregroundColor: p.mintInk), onPressed: () => leaveSample(context), child: const Text('Leave the sample', textAlign: TextAlign.center))),
      ]),
    );
  }
}

/// The status message with Undo, above everything else at the bottom centre.
class ToastLayer extends StatelessWidget {
  const ToastLayer({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final toast = state.toast;
    final narrow = screenWidth(context) <= 899;
    return Stack(children: [
      child,
      Positioned(
        left: 16,
        right: 16,
        bottom: (narrow && state.data != null && !state.needsOnboarding ? 92 : 24) + MediaQuery.paddingOf(context).bottom,
        child: Center(
          child: Semantics(
            liveRegion: true,
            container: true,
            child: AnimatedSwitcher(
              duration: state.reducedMotion ? Duration.zero : Motion.content,
              switchInCurve: Motion.easeOut,
              switchOutCurve: Motion.easeIn,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(position: Tween(begin: const Offset(0, .4), end: Offset.zero).animate(animation), child: child),
              ),
              child: toast == null
                  ? const SizedBox.shrink()
                  : Material(
                      key: ObjectKey(toast),
                      color: p.ink,
                      elevation: 12,
                      shadowColor: Colors.black54,
                      borderRadius: BorderRadius.circular(16),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 560),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Flexible(child: Text(toast.message, style: sansStyle(15.5, weight: FontWeight.w500, color: p.ground))),
                            if (toast.snapshot != null) ...[
                              const Gap(16),
                              TextButton(
                                onPressed: state.undo,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(0, 40),
                                  padding: const EdgeInsets.symmetric(horizontal: 12),
                                  backgroundColor: p.ground.withValues(alpha: .16),
                                  foregroundColor: p.ground,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                child: Text('Undo', style: sansStyle(15, weight: FontWeight.w700, color: p.ground)),
                              ),
                            ],
                          ]),
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
    ]);
  }
}
