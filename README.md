# PawPal

A pet-care planner and wellness journal by Qasim Hasaan, based on the original PawPal design. It runs in the browser, keeps everything on the device, installs as a web app and works offline after the first visit.

## Run locally

Use Node.js 22 or later. There are no packages to install and no accounts.

```sh
npm start   # serves public/ at http://localhost:4174
npm test    # 27 unit tests with node:test
```

On a first visit PawPal shows a five-step setup (every step after the first can be skipped). To look around first, choose **Explore with Milo**: the sample dog's data lives under its own storage key and never mixes with your pets.

To deploy, host the `public/` folder as static files over HTTPS. There is no build step. Turn on gzip or brotli for text files on the host; the local server does this itself.

## What it does

- **Today**: a greeting, the active pet's portrait, the next task, and a timeline grouped into morning, afternoon and evening. Completed tasks collapse. The timeline is drawn as a leash line ("PawPath"): ticking a task draws the next segment. Quick actions, a week strip, a wellness snapshot and upcoming dates sit alongside.
- **Calendar**: day, week and month views, filters by pet (or all pets) and category, a jump-to-date field, overdue markers, upcoming appointments and per-day completion.
- **Reminders**: repeats once, daily, on chosen weekdays, every N days or monthly, with an optional end date. Each occurrence can be done, undone, snoozed (10, 30 or 60 min, or custom), moved, skipped or edited. An edit can apply to this occurrence, this and later ones, or the entire series. A plain-language preview shows the schedule ("Every Monday and Thursday at 7:30 PM"), and PawPal warns before saving a duplicate.
- **Wellness**: a weight chart (7 days, 30 days, 90 days, 1 year, all) in kg or lb that plots only recorded points. A journal covers 11 entry types with search and filters. Vet visits can create a linked follow-up reminder and a linked expense. Vaccinations track their next due date. Notes such as "The last weight entry was 2 days ago" are counted from your records; they are not AI and give no medical advice.
- **Pets**: profiles with optional details (sex, colour, birthday, adoption day, microchip, vet, allergies, medical notes, favourites). Photos are cropped and compressed on the device and stored in IndexedDB. Pets can be archived and restored, or deleted after a confirmation.
- **Memories**: saved moments plus birthdays and adoption anniversaries computed from the profile.
- **Insights**: weekly completion, monthly totals and done-by-category counts.
- **Expenses**: entries by month and category, with totals in your currency.
- **Inbox**: overdue tasks, today's tasks, appointments, vaccinations due and milestones. These show while the app is open; PawPal cannot alert you when it is closed.
- **Search**: Ctrl+K (⌘K on a Mac) opens a palette across pets, reminders, journal, memories and expenses.
- **Settings**: name, theme (match device, light, dark), motion (match device, reduced, full), date and time formats, weight unit, currency, first day of the week, which items appear in the inbox, backup and restore, the sample pet, and deleting all data.
- **Print**: Wellness → Print summary gives a one-page record to take to a vet.

## Flutter version

`pawpal_flutter/` is a Flutter web port of the same app, with every screen and feature. It uses the same storage keys and backup format, so data and backups move between the two apps. See [pawpal_flutter/README.md](pawpal_flutter/README.md) for how to run, test and build it, and for how it differs from this version.

## Your data

Everything stays in this browser. PawPal has no server, no analytics and no third-party requests. See [docs/DATA.md](docs/DATA.md) for the storage format, the migration from the first release, the backup file format and what happens when saved data cannot be read.

## Folder structure

```text
public/            the deployable app
  index.html       page shell, dialogs, font preloads
  sw.js            offline cache (network first, cache as fallback)
  src/app.mjs      state, routing, events, dialogs, saving
  src/care.mjs     dates and the recurrence engine
  src/storage.mjs  validation and migration
  src/backup.mjs   backup export and import checks
  src/insights.mjs weight series, stats, inbox items, search
  src/format.mjs   dates, times, units, money, schedule sentences
  src/media.mjs    IndexedDB photo store and cropping
  src/art.mjs      icons, the pet companion, PawPath
  src/charts.mjs   SVG weight chart, sparkline, bars, ring
  src/ui.mjs       shared HTML helpers
  src/views/       one module per screen, plus forms and onboarding
  assets/          fonts with licences, icons, two photos
scripts/serve.mjs  local static server (localhost only)
pawpal_flutter/    the Flutter web port (see its README)
tests/             unit tests
docs/              design, data and test notes
design/stitch/     the original Stitch design export (reference only)
```

## Documents

- [docs/DESIGN.md](docs/DESIGN.md): design system, features and research sources
- [docs/DATA.md](docs/DATA.md): storage, migration, backup and recovery
- [docs/TEST_RESULTS.md](docs/TEST_RESULTS.md): unit, browser, responsive and Lighthouse results, plus known limitations
- [ASSET_CREDITS.md](ASSET_CREDITS.md): fonts, images and icons
- [PROGRESS.md](PROGRESS.md): the redesign checklist
- [PROJECT_OVERVIEW.txt](PROJECT_OVERVIEW.txt): a file-by-file description of the folder
