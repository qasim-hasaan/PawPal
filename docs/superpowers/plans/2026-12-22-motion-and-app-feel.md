# Motion and app feel Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the Flutter app spring motion, an app-like shell and a livelier Today screen.

**Architecture:** Motion tokens and reusable motion widgets live in `lib/theme.dart` and `lib/motion.dart`; the shell (`lib/shell.dart`) gets the transitions and the floating bar; Today (`lib/screens/today.dart`) gets the tiles and hero changes; the streak rule is pure logic in `lib/logic/insights.dart`.

**Tech Stack:** Flutter 3.50.4 web, `material_ui`, go_router, `animations` (new, BSD-3, flutter/packages).

**Spec:** `docs/superpowers/specs/2026-12-22-motion-and-app-feel-design.md`

## Global Constraints

- Flutter app only; the JS app in `public/` is not touched.
- No network calls, analytics, AI claims or medical conclusions.
- Everything still when `AppScope.maybeReduced(context)` is true (the test stub has reduced motion on).
- Glass bar is opaque when `MediaQuery.highContrastOf(context)` is true.
- Build stays CDN-free: `flutter build web --no-web-resources-cdn`.

## Review Focus

- Swipe on a future day's task (cannot be toggled): no swipe at all.
- Swiping a done task: marks it not done (same as the check button), no crash.
- Streak with no tasks ever: 0, and today unfinished does not break yesterday's streak.
- Floating bar must not cover the last item of a page or the toast.
- Loading screen must disappear even if `runApp` throws (remove it in `finally`).

---

### Task 1: Spring tokens, spring press, smooth theme change

**Files:** Modify `lib/theme.dart`, `lib/widgets.dart` (PressScale), `lib/main.dart`.

**Interfaces — Produces:** `class Springs { static const snappy, bouncy, gentle; }` (SpringDescription) in theme.dart; `Palette.lerp` interpolates every colour.

- [ ] Add `Springs` (snappy: mass 1, stiffness 520, damping 30; bouncy: 1/380/16; gentle: 1/180/22).
- [ ] `Palette.lerp` uses `Color.lerp` for each field (dark flag switches at .5); `themeAnimationDuration` 320 ms.
- [ ] `PressScale`: unbounded controller; down → spring to .94 (snappy), up/cancel → spring to 1 (bouncy) with current velocity; no scaling when reduced.
- [ ] `flutter analyze` clean, `flutter test` green. Commit.

### Task 2: Care streak and stat tiles on Today

**Files:** Modify `lib/logic/insights.dart`, `lib/screens/today.dart`; Test `test/logic_test.dart`.

**Interfaces — Produces:** `int careStreak(Json data, String petId, String today)`.

- [ ] Failing test `care streak counts finished days and skips empty ones`: with a daily reminder started 5 days before today, every occurrence done on the 4 days before today and today not done → `careStreak == 4`; mark today done → 5; leave yesterday undone → 0 when today is not done, 1 when today is done; no reminders → 0.
- [ ] Implement: walk back from today up to 366 days; a day with no non-skipped rows is skipped; a fully done day adds 1; an unfinished day stops the count, except today, which is only skipped.
- [ ] `_StatTiles` on Today under the hero at every width (Grid of 3): Day streak (CountUp), This week (percent done so far, with a small Ring), Logged this month (journal entries for the pet in the current month). Wide (>1180) layout: hero and Up next side by side, tiles, then timeline and the side column.
- [ ] Tests green. Commit.

### Task 3: Hero tint, pat-the-pet, count-up

**Files:** Modify `lib/art.dart` (Companion), `lib/screens/today.dart` (_Hero).

**Interfaces — Produces:** `Color petTint(Palette p, Json? pet)` in art.dart; `Companion.poke` (int; a change plays a hop and floating hearts).

- [ ] `petTint`: `Color.lerp(p.mint, fur, p.dark ? .14 : .2)`; hero background animates to it (TweenAnimationBuilder<Color?>, 600 ms; instant when reduced).
- [ ] Hero portrait is a button "Give {name} a pat"; tapping increments `poke`. Hearts: three `heart` icons that rise and fade over 1.2 s.
- [ ] Hero "x of y" uses `CountUp`.
- [ ] Widget test: tapping "Give Milo a pat" does not throw. Commit.

### Task 4: Swipe to complete

**Files:** Modify `lib/widgets.dart` (TaskRow, new `SwipeToToggle`); Test `test/app_test.dart`.

**Interfaces — Produces:** `SwipeToToggle({required Widget child, required bool done, required VoidCallback onToggle, bool enabled})`.

- [ ] Failing widget test `swiping a task right marks it done`: drag the first Today task body 300 px right; the toast "…done" appears / the row shows Done.
- [ ] Implement: horizontal drag moves the child; behind it a forest panel with a check and "Done" (or "Not done"); release past 40 % of width (or fling > 700 px/s) calls `onToggle`; then springs back to 0 (gentle). Enabled only when the row can be toggled and is not skipped.
- [ ] Tests green. Commit.

### Task 5: App shell: transitions, floating glass bar, loading screen

**Files:** Modify `pubspec.yaml`, `lib/shell.dart`, `web/index.html`, `web/flutter_bootstrap.js`.

- [ ] `flutter pub add animations`.
- [ ] Route pages: tab roots (`/today /calendar /wellness /pets /moments /services /profile /insights /expenses /inbox /settings /records /bookings`) use `FadeThroughTransition`; other routes `SharedAxisTransition(horizontal)`; 360 ms; reduced keeps `NoTransitionPage`.
- [ ] `_BottomNav` floats: 12 px margin, radius 28, `BackdropFilter` blur 18 over `paper` at .78 alpha, hairline border, soft shadow; opaque when high contrast. Shell narrow layout stacks it over the page; page bottom padding and toast offset clear it.
- [ ] Pill stretches: left and right edges animate on separate springs (leading edge snappy, trailing edge gentle).
- [ ] Loading screen in `index.html`: app icon with paw prints stepping in a loop (CSS), ground colours for light/dark, no animation under `prefers-reduced-motion`; `flutter_bootstrap.js` loads with `onEntrypointLoaded`, runs the app and fades the screen out in `finally`.
- [ ] analyze, test, build web. Commit.

### Task 6: Verify in Chrome and update docs

- [ ] Build, serve `build/web`, headless Chrome screenshots: Today at 1440 and 390 (light), 390 dark, Wellness 390; check console errors are empty and no requests leave localhost.
- [ ] Update `pawpal_flutter/README.md` (motion, dependency, test count), `PROGRESS.md`, `PROJECT_OVERVIEW.txt`.
- [ ] Commit and push.
