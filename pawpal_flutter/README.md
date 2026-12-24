# PawPal (Flutter web)

A Flutter port of the PawPal web app in `../public`. It has the same screens and features and stores data in the same format, so the two apps can read each other's data and backups. The JavaScript app is still the reference version.

## Run

You need the Flutter SDK (3.50 or later; this project was built with 3.50.4 and Dart 3.14.4).

```sh
flutter pub get
flutter run -d chrome                     # development
flutter test                              # 51 tests: 34 logic, 17 widget
flutter build web --no-web-resources-cdn  # release build in build/web
```

`--no-web-resources-cdn` matters. Without it, Flutter downloads CanvasKit from Google's CDN at runtime. With it, the build makes no requests to other sites. To deploy, host `build/web` as static files over HTTPS.

## Layout

```text
lib/main.dart              app start, theme, toast layer
lib/shell.dart             routes (go_router) with Material page transitions, sidebar, floating glass tab bar, top bar, banners, Ctrl/Cmd+K
lib/state.dart             AppState: loading, saving with validation, undo, multi-tab sync, every action
lib/theme.dart             colours, type and motion tokens from styles.css; light and dark
lib/art.dart               icons, the animated pet companion, PawPath line, photos
lib/widgets.dart           shared widgets: buttons, leash timeline, charts, form fields
lib/editors.dart           dialogs: pet, reminder, task, journal (with documents), expense, moment, restore, search
lib/kit.dart               small shared pieces: filter pills, search box, status chips, back link, save toggle
lib/motion.dart            shimmer, drawn check, pop, count-up, paw trail, hearts, staggered rise, grow; all still when motion is reduced
lib/copy.dart              labels and lists shared by screens
lib/screens/               one file per screen group, plus onboarding and recovery
lib/logic/                 ports of care, format, storage, backup and insights, plus local.dart (providers,
                           bookings, calendar files, tags, weekly summary, alerts); no Flutter imports
lib/browser/               localStorage, IndexedDB, file picker, crop, download, print
                           (browser_web.dart in the browser, browser_stub.dart in tests)
web/sw.js                  offline cache (network first, cache as fallback)
web/flutter_bootstrap.js   starts the app and registers sw.js
assets/                    Fraunces and DM Sans (OFL), the two photos, the app icon
test/                      logic, app, compact layout and chart scrub tests
```

## Motion

Motion that answers a touch runs on Material 3 Expressive springs (`Springs` in `material_ui`), so it keeps the finger's speed and settles with a small bounce:

- **Press:** buttons squash slightly on a spring and bounce back.
- **Tab bar:** a floating frosted-glass bar. Its pill stretches as it moves, because its two ends ride different springs. In high-contrast mode the bar is solid.
- **Swipe to complete:** swipe a task right to tick it, or untick it. Let go early and it springs back. The check button stays for keyboards and screen readers.
- **Page transitions:** they come from Google's `animations` package (BSD-3, github.com/flutter/packages). Pages reached from the tabs or sidebar fade through, and detail pages slide in on a shared horizontal axis.
- **Today:**
  - the hero takes on the pet's colouring and blends across when you switch pets;
  - tapping the pet gives it a pat, with a hop and floating hearts;
  - the done count counts up;
  - three tiles show the care streak, this week's progress and this month's journal entries. The streak is a plain count of days with all care done.
- **Theme:** switching between light and dark fades instead of jumping.
- **Loading screen:** `web/index.html` shows the app icon and walking paw prints while the app downloads. `flutter_bootstrap.js` fades it out after the first frame, and also if start-up fails.

When reduced motion is on, the transitions, springs and drawing are all off. The loading screen respects `prefers-reduced-motion`.

## Data

The app uses the same storage keys as the web app: `pawpal:care:v2`, `pawpal:demo:v2` and `pawpal:mode`, with the v1 key migrated as before. Photos are stored in IndexedDB `pawpal-media`. Backups use the same file format, so a backup from one app restores in the other. On the same origin, both apps share their data. See `../docs/DATA.md`.

## Differences from the JavaScript app

- **Rendering:** Flutter draws onto a canvas. Text cannot be selected, and screen readers use Flutter's accessibility tree, which turns on when a screen reader is detected or when "Enable accessibility" is activated.
- **Size:** the first load is about 3.6 MB compressed (CanvasKit plus the compiled app). The web app is much smaller.
- **Offline:** `web/sw.js` caches what the browser loaded on the first visit. Flutter's own service worker is deprecated, so it is not used.
- **Print:** the printable summary is plain HTML in a hidden frame, so the printout is real text.
- **Lighthouse:** Performance has no score, because Lighthouse finds no Largest Contentful Paint element on a canvas (NO_LCP).
- **Extra screens:** the Flutter app also has Services and bookings, Moments (with tags, sharing and drafts), Profile, Records with documents, Weight history, Manage today, the weekly summary and alerts while open. The data they add (`providers`, `bookings`, optional fields, and documents in backups under `files`) is ignored by the JavaScript app, which keeps it untouched.
- **Alerts:** shown by the browser while a PawPal tab is open, for reminders that have an alert time, outside quiet hours. There is no push server, so nothing arrives when every tab is closed.
