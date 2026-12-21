// Routing and the app chrome: sidebar or bottom tabs, top bar, banners, toast and the search shortcut.
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'art.dart';
import 'editors.dart';
import 'logic/care.dart';
import 'screens/calendar.dart';
import 'screens/pets.dart';
import 'screens/records.dart';
import 'screens/settings.dart';
import 'screens/today.dart';
import 'screens/welcome.dart';
import 'screens/wellness.dart';
import 'state.dart';
import 'theme.dart';
import 'widgets.dart';

GoRouter buildRouter(AppState state) {
  Page<void> page(GoRouterState route, Widget child) => state.reducedMotion
      ? NoTransitionPage(key: route.pageKey, child: child)
      : CustomTransitionPage(
          key: route.pageKey,
          child: child,
          transitionDuration: Motion.page,
          reverseTransitionDuration: Duration.zero,
          transitionsBuilder: (_, animation, _, child) {
            final t = CurvedAnimation(parent: animation, curve: Motion.easeOut);
            return FadeTransition(
              opacity: t,
              child: AnimatedBuilder(animation: t, builder: (_, child) => Transform.translate(offset: Offset(0, 10 * (1 - t.value)), child: child), child: child),
            );
          },
        );

  // Pages about one pet show the pet list until there is a pet, as in the web app.
  GoRoute screen(String path, Widget Function(GoRouterState) build, {bool needsPet = true}) => GoRoute(
        path: path,
        pageBuilder: (_, route) => page(
          route,
          _Scroll(child: needsPet ? Builder(builder: (context) => AppScope.of(context).activePet == null ? const PetsScreen() : build(route)) : build(route)),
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
        builder: (_, route, child) => Shell(location: route.matchedLocation, child: child),
        routes: [
          screen('/today', (_) => const TodayScreen()),
          screen('/calendar', (_) => const CalendarScreen()),
          screen('/wellness', (_) => const WellnessScreen()),
          screen('/summary', (_) => const SummaryScreen()),
          screen('/pets', (_) => const PetsScreen(), needsPet: false),
          screen('/pet/:id', (route) => PetProfileScreen(id: route.pathParameters['id']!), needsPet: false),
          screen('/memories', (_) => const MemoriesScreen()),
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
  const _Scroll({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final narrow = screenWidth(context) <= 899;
    final side = narrow ? 16.0 : (screenWidth(context) * .034).clamp(20, 52).toDouble();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(side, 0, side, narrow ? 96 : 64),
      child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1280 - 104), child: child)),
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
  ('Care', [('today', 'Today', 'today'), ('calendar', 'Calendar', 'calendar'), ('wellness', 'Wellness', 'wellness')]),
  ('Your pets', [('pets', 'Pets', 'paw'), ('memories', 'Memories', 'memories')]),
  ('Records', [('insights', 'Insights', 'insights'), ('expenses', 'Expenses', 'expenses')]),
];
const _primary = {'today', 'calendar', 'wellness', 'pets'};

class Shell extends StatefulWidget {
  const Shell({super.key, required this.location, required this.child});
  final String location;
  final Widget child;
  @override
  State<Shell> createState() => _ShellState();
}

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
    final current = page == 'pet' ? 'pets' : page == 'summary' ? 'wellness' : page;
    final narrow = screenWidth(context) <= 899;
    final side = narrow ? 16.0 : (screenWidth(context) * .034).clamp(20, 52).toDouble();
    final workspace = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: EdgeInsets.fromLTRB(side, narrow ? 10 : 18, side, 0),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1280 - 104),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _TopBar(current: current, narrow: narrow, onSearch: () {
                _paletteOpen = true;
                openPalette(context).whenComplete(() => _paletteOpen = false);
              }),
              SizedBox(height: narrow ? 14 : 18),
              if (state.mode == 'demo') ...[_DemoBanner(), const Gap(18)],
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
            ? Column(children: [Expanded(child: workspace), _BottomNav(current: current)])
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
    final p = context.pal;
    final (accent, accentInk) = Accent.of(context);
    final items = [for (final (_, group) in _nav) ...group].where((item) => _primary.contains(item.$1));
    return Container(
      padding: EdgeInsets.fromLTRB(8, 6, 8, 6 + MediaQuery.paddingOf(context).bottom),
      decoration: BoxDecoration(color: p.ground.withValues(alpha: .94), border: Border(top: BorderSide(color: p.line))),
      child: Semantics(
        container: true,
        label: 'Main',
        child: Row(children: [
          for (final (id, label, icon) in items)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _NavLink(
                  selected: current == id,
                  label: label,
                  onTap: () => context.go('/$id'),
                  builder: (_) => ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AnimatedContainer(
                        duration: Motion.content,
                        width: 44,
                        height: 28,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(color: current == id ? accent : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                        child: PawIcon(icon, color: current == id ? accentInk : p.ink2, stroke: current == id ? 2.1 : 1.75),
                      ),
                      const Gap(2),
                      Text(label, style: sansStyle(11.8, weight: FontWeight.w600, color: current == id ? p.ink : p.ink2)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.current, required this.narrow, required this.onSearch});
  final String current;
  final bool narrow;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    final p = context.pal;
    final pet = state.activePet;
    final pets = state.visiblePets;
    final tools = Row(mainAxisSize: MainAxisSize.min, children: [
      if (pet != null) ...[
        Flexible(
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 6, 4),
            decoration: BoxDecoration(color: p.paper, border: Border.all(color: p.line), borderRadius: BorderRadius.circular(999)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Avatar(pet, size: 34),
              const Gap(8),
              Flexible(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: narrow ? 120 : 190),
                  child: Semantics(
                    label: 'Active pet',
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: pet['id'] as String,
                        isExpanded: true,
                        isDense: true,
                        borderRadius: BorderRadius.circular(14),
                        dropdownColor: p.paper,
                        icon: PawIcon('down', size: 18, color: p.ink2),
                        style: sansStyle(16, weight: FontWeight.w700, color: p.ink),
                        items: [
                          for (final item in pets)
                            DropdownMenuItem(value: item['id'] as String, child: Text(str(item['name']), overflow: TextOverflow.ellipsis)),
                        ],
                        onChanged: (id) {
                          if (id != null && id != pet['id']) state.activatePet(id);
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const Gap(8),
      ],
      narrow
          ? IconBtn('search', label: 'Search', onPressed: onSearch)
          : _SearchButton(onPressed: onSearch, shortcut: state.browser.isMac ? 'Cmd K' : 'Ctrl K'),
      const Gap(8),
      IconBtn('bell', label: 'Inbox', badge: state.unread, current: current == 'inbox', onPressed: () => context.go('/inbox')),
      if (!narrow) ...[const Gap(8), IconBtn('settings', label: 'Settings', current: current == 'settings', onPressed: () => context.go('/settings'))],
      if (narrow) ...[const Gap(8), IconBtn('more', label: 'More pages', onPressed: () => openMore(context))],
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(color: p.butter, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(padding: const EdgeInsets.only(top: 2), child: PawIcon('paw', color: p.butterInk)),
        const Gap(10),
        Expanded(
          child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 4, children: [
            Text('You are exploring Milo’s sample data. Your own pets are kept separately.', style: sansStyle(14.7, color: p.butterInk)),
            LinkBtn('Leave the sample', onPressed: () => leaveSample(context)),
          ]),
        ),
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
        bottom: (narrow && state.data != null && !state.needsOnboarding ? 84 : 24) + MediaQuery.paddingOf(context).bottom,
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
