# PawPal

A private pet-care planner and wellness journal by Qasim Hasaan, based on the original PawPal design. It runs in the browser, keeps everything on your device, installs as an app and works offline after the first visit.

There is no backend, no account, no sync and no analytics. PawPal makes no requests to other sites.

This repository holds two versions of the app. They read the same data and the same backup files:

| | Web app (`public/`) | Flutter app (`pawpal_flutter/`) |
| --- | --- | --- |
| Built with | Vanilla JavaScript modules, no framework, no build step, no dependencies | Flutter 3.50 for the web |
| Screens | Today, Calendar, Wellness, Pets, Memories, Insights, Expenses, Inbox, Settings, Search | Everything in the web app, plus Services and bookings, Moments, Profile, Records with documents, Weight history, Manage today, a weekly summary and alerts while the app is open |
| Motion | CSS transitions, the PawPath line drawing in | Spring physics (Material 3 Expressive), page transitions, a floating glass tab bar, swipe to complete, a living pet companion |
| Tests | 27 unit tests (`node:test`) | 51 tests (34 logic, 17 widget) |
| First load | Small: static files and two self-hosted fonts | About 3.6 MB compressed (CanvasKit plus the app) |

The web app is the reference version. The Flutter app adds the screens from the design that the web app does not have.

## Quick start

```sh
git clone https://github.com/qasim-hasaan/PawPal.git
cd PawPal
```

### Web app

Needs Node.js 22 or later. There is nothing to install.

```sh
npm start   # serves public/ at http://localhost:4174
npm test    # 27 unit tests
```

To deploy, host the `public/` folder as static files over HTTPS. Turn on gzip or brotli for text files on the host (the local server already does).

### Flutter app

Needs the Flutter SDK 3.50 or later.

```sh
cd pawpal_flutter
flutter pub get
flutter run -d chrome                     # development
flutter test                              # 51 tests
flutter build web --no-web-resources-cdn  # release build in build/web
```

Keep `--no-web-resources-cdn`. Without it, Flutter downloads CanvasKit from Google's CDN at runtime. See [pawpal_flutter/README.md](pawpal_flutter/README.md) for the code layout and the differences between the two apps.

### First run

PawPal opens with a short setup: your name, your pet, a few details and a starting routine. You can skip every step after the first. To look around first, choose **Explore with Milo**. The sample dog's data lives under its own storage key and never mixes with your own pets.

## What it does

- **Today:** a greeting, the active pet's portrait, the next task and a timeline split into morning, afternoon and evening. The timeline is drawn as a leash line ("PawPath"), and ticking a task draws the next segment. Done tasks collapse.
- **Calendar:** day, week and month views. Filter by pet and category, jump to a date, and see overdue markers and how much of each day is done.
- **Reminders:** repeat once, daily, on chosen weekdays, every N days or monthly, with an optional end date. Each occurrence can be done, undone, snoozed, moved, skipped or edited. An edit can apply to this occurrence only, to this and later ones, or to the whole series. A plain-language preview shows the schedule, for example "Every Monday and Thursday at 7:30 PM".
- **Wellness:** a weight chart in kg or lb that plots only the weights you recorded, plus a journal with 11 entry types. Vet visits can add a follow-up reminder and an expense. Vaccinations track their next due date.
- **Pets:** profiles with optional details: birthday, adoption day, microchip, vet, allergies and medical notes. Photos are cropped and compressed on the device. You can archive and restore a pet.
- **Memories and Moments:** saved moments, plus birthdays and adoption anniversaries worked out from each profile. The Flutter app adds tags, drafts and sharing.
- **Insights and Expenses:** weekly completion, monthly totals, and spending by month and category in your currency.
- **Inbox:** overdue tasks, today's tasks, appointments, vaccinations due and milestones. Press the bell again to go back to the page you were on.
- **Services and bookings** (Flutter): your own list of vets, groomers and sitters. Book a visit, reschedule it, mark it complete, or download it as a calendar file (`.ics`).
- **Search:** Ctrl+K (⌘K on a Mac) searches pets, reminders, the journal, memories and expenses.
- **Settings:** theme (light by default, dark or match device), motion (match device, reduced or full), date and time formats, units, currency, first day of the week, backup and restore, and deleting all data.
- **Print:** Wellness → Print summary gives a one-page record to take to the vet.

Notes such as "The last weight entry was 2 days ago" are counted from your own records. They are plain rules, not AI, and PawPal gives no medical advice.

## Your data

Everything stays in your browser. Data is kept in `localStorage`, and photos in IndexedDB. If saved data cannot be read, PawPal never overwrites it: it shows a recovery screen instead. You can export a backup file at any time and restore it in either app.

[docs/DATA.md](docs/DATA.md) describes the storage format, the migration from the first release and the backup format.

## Measured results

From [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md), measured on Windows 11 in headless Chrome:

- **Lighthouse 12, web app, first visit:** mobile Performance 97, Accessibility 100, Best practices 100, SEO 100. Desktop scored 100 in all four.
- **Every web app screen with sample data:** Accessibility 100 and Best practices 100.
- **Responsive check:** no horizontal overflow at any of ten widths from 320 to 1920 px.
- **Browser workflows:** 51 of 51 scripted checks pass, with no console errors.

A Lighthouse score of 100 is not a full WCAG audit. Screen-reader testing on real devices has not been done.

## Known limitations

- **No background notifications.** Reminders and alerts appear only while PawPal is open. Background alerts would need a push server.
- **No sync or accounts.** To move your data to another browser, export a backup and restore it there.
- **Tested in desktop Chrome only,** with mobile screens emulated. Not yet tested in Safari, Firefox or on real phones.
- **Two photos of unknown origin.** The licences of `milo.webp` and `welcome.webp` are not recorded. See [ASSET_CREDITS.md](ASSET_CREDITS.md).

## Project layout

```text
public/            the web app (deploy this folder as it is)
  index.html       page shell, dialogs, font preloads
  sw.js            offline cache
  src/             state, recurrence engine, storage, backup, insights, charts, art
  src/views/       one module per screen, plus forms and onboarding
  assets/          fonts with licences, icons, two photos
pawpal_flutter/    the Flutter web app (see its README)
scripts/serve.mjs  local static server (localhost only)
tests/             unit tests for the web app
docs/              design, data and test notes
design/stitch/     the original design export (reference only)
```

## Documents

- [docs/DESIGN.md](docs/DESIGN.md): design system, features and research sources
- [docs/DATA.md](docs/DATA.md): storage, migration, backup and recovery
- [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md): unit, browser, responsive and Lighthouse results
- [ASSET_CREDITS.md](ASSET_CREDITS.md): fonts, images and icons, with their licences
- [PROGRESS.md](PROGRESS.md): the redesign checklist and what was left out
- [PROJECT_OVERVIEW.txt](PROJECT_OVERVIEW.txt): a file-by-file description of the repository

## Licence

No licence has been chosen yet, so the code is all rights reserved by default. The bundled fonts, Fraunces and DM Sans, are under the SIL Open Font License 1.1 (see [ASSET_CREDITS.md](ASSET_CREDITS.md)).
