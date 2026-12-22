# PawPal 2.0 redesign checklist

Merged into `main`. The checkpoint before any change is commit `4b915fb`. To look at it: `git switch --detach 4b915fb` (and `git switch main` to come back).

## Done

- [x] Checkpoint: git initialised, baseline committed (7/7 tests passing)
- [x] Research: Finch, Things 3, Apple Health, 11pets (App Store only), View Transitions. PetDesk, Headspace and galleries not reachable (see docs/DESIGN.md)
- [x] Design system: tokens, light and dark themes, Fraunces + DM Sans, motion tokens, section tints
- [x] PawPath leash timeline and progress, celebration on completion
- [x] Pet companion illustrations for five species, with moods; respects reduced motion and pauses in hidden tabs
- [x] Data v2: validation, v1 migration (v1 kept), demo data under its own key, multi-tab sync, validate-before-save
- [x] Recurrence: once, daily, weekdays, interval, monthly, end date; snooze, move, skip; edit one, future or all; duplicate warning; schedule sentence
- [x] Today rebuild: greeting, hero, up next, timeline states, collapsible completed tasks, quick actions, week, wellness, upcoming dates, all done
- [x] Calendar: day, week and month views, pet and category filters, all pets, appointments
- [x] Wellness: weight chart with ranges and units, journal (11 types, search, filter), vaccinations, vet follow-ups with linked reminder and expense, printable summary, record-based notes
- [x] Pets: extended profiles, photo crop and compress into IndexedDB, archive and restore, confirmed delete
- [x] Onboarding: five steps, skippable, never shown to existing users
- [x] Memories, Insights, Expenses, Inbox, Settings, Ctrl/Cmd+K search
- [x] Backup format 1 with photos, validated restore with summary and confirmation; recovery screen for unreadable data
- [x] Service worker covers every file (enforced by a test)
- [x] Unit tests: 27 passing
- [x] Browser workflows: 51 of 51 checks, including a real offline reload with the server stopped
- [x] Responsive: 320–1920 px, no overflow
- [x] Lighthouse measured: mobile 97/100/100/100, desktop 100/100/100/100; accessibility 100 on every screen with data
- [x] Docs: README, docs/DESIGN.md, docs/DATA.md, docs/TEST_RESULTS.md, ASSET_CREDITS.md, PROJECT_OVERVIEW.txt

## Fixed during browser review

- Onboarding skipped its last step, because saving re-rendered before the "ready" flag was set
- The bare `.primary` class clashed with nav links: inactive tabs showed as filled mint blocks
- Saving could store data the loader refuses (an empty expense category). Every save is now validated first
- A skipped view transition logged an unhandled `AbortError`
- Pet cards were too narrow; "optional" field labels broke onto their own line; input text inherited bold labels
- The mobile topbar cut the pet name to one letter: the wordmark now hides below 520 px
- The calendar timeline kept its wide time column on phones, so names broke mid-word
- Inbox listed earlier missed tasks under "Today": there is now an "Overdue" group
- Storage showed "10240.5 MB" (now GB) and several counts read "1 pets", "1 days" or "0 of 0 tasks"
- Lighthouse: mobile Performance went from 87 to 97 through gzip in the dev server, `modulepreload`, and no sidebar flash on a first visit. The fade-in now starts at opacity .01 so Chrome records first paint

## Not done (out of scope or needs services)

- [ ] Background or push notifications (need a push server)
- [ ] Cloud sync and accounts
- [ ] Several times per reminder
- [ ] Community and Services screens from the original design
- [ ] Testing on real iOS and Android devices, Firefox, and screen readers
- [ ] Confirming the licence of `milo.webp` and `welcome.webp`

## Flutter web port (`pawpal_flutter/`)

- [x] Flutter 3.50.4 installed in `C:\src\flutter`; web only; the JavaScript app is kept unchanged
- [x] Logic ported with the same data and backup format: recurrence, storage validation and v1 migration, backup, insights, search
- [x] Every screen: onboarding (5 steps), recovery, Today, Calendar, Wellness, print summary, Pets, pet profile, Memories, Insights, Expenses, Inbox, Settings
- [x] Every dialog: pet (photo crop), reminder (scope, duplicate warning), task (snooze, move, skip), journal (linked follow-up and expense), expense, memory, restore, search palette (Ctrl/Cmd+K), More sheet
- [x] Shell: sidebar above 899 px, bottom tabs and More sheet below; top bar with pet picker, search, inbox badge; demo and storage-error banners; toast with Undo; page transitions off when motion is reduced
- [x] Animated companion (blink, tail, hop, tilt, sleep) and the PawPath leash timeline
- [x] Offline: own service worker (`web/sw.js`); Flutter's worker is deprecated
- [x] Tests: 34 passing (26 logic, 8 widget: onboarding, sample pet, undo, screen-reader tap, multi-tab sync, recovery, backup restore, narrow layout)
- [x] Browser checks on the release build in headless Chrome: 11 screens at 1440 px, 3 at 390 px, light and dark; only `localhost` requests, no console errors; a task ticked in the browser was still saved after a reload; offline reload after stopping the server made 0 requests and the app started
- [x] Lighthouse (release build): Accessibility 100, SEO 100, Best Practices 82 mobile / 81 desktop. Performance has no score: Lighthouse finds no LCP element on a canvas (NO_LCP). First Contentful Paint 6.6 s on simulated mobile, 0.3 s desktop; 3.6 MB transferred

Fixed during the Flutter review:

- Screen readers could not activate task checkboxes, icon buttons, nav links, day cells, date and time fields or choice chips: the wrapping `Semantics` hid the button's tap action. Each wrapper now carries the tap (and Clear for optional dates). A widget test covers it
- The welcome photo column got 1/106 of the width (flex typo)
- Onboarding text fields had no Material ancestor; pet screens crashed for one frame when the last pet went away; the narrow top bar overflowed at 390 px

Not done in the Flutter port:

- [ ] Best Practices: the deprecated `Intl.v8BreakIterator` comes from Flutter's engine; source maps are not shipped
- [ ] Testing with real screen readers, Firefox, Safari and phones

## Flutter: the rest of the design folder (`design/stitch`)

Built in the Flutter app only. Online features were rebuilt as local versions: nothing is posted, fetched or paid for.

- [x] a5 Pet switcher: a sheet with each pet's progress today ("1 of 4 done"), a check on the active pet, Add pet
- [x] b4 Pet details step: breed or "not sure", birthday or estimated age, optional weight (saved as the first weight entry), care priorities that preselect the routine, short note
- [x] b5 Alerts prompt in the routine step: Enable alerts or Not now, with the browser's answer explained
- [x] Welcome: "I already have a backup" restores straight away
- [x] c2/c3 Reminder alert time (none, at the time, 10, 30 or 60 min before) and a summary line ("For Milo, every day at 6:00 PM, alert 10 min before")
- [x] c4 Manage today: counts by status and the right actions per task (undo, done, snooze, reschedule, skip, edit)
- [x] c5 Inbox settings sheet and a Bookings group
- [x] d2 Journal entry: optional time, exercise ticks off an open walk, weight limited to 0.2–120 kg, optional photo, PDF or image documents (10 MB each) on vet, vaccine and medication records
- [x] d3 Records: every pet's visits, vaccinations, medications and documents, with search, pet, period and type filters; documents open in a new tab
- [x] d4 Weight history: tap a point to see its entry and correct it; all entries; a single-entry state
- [x] d5 Weekly summary on Wellness and Insights: counted from records, says it is not a health assessment and not AI, lists the entries, can be dismissed with Undo; "not enough entries yet" state
- [x] e1–e4 Moments (replaces Memories): a feed with pet, saved and tag filters, a composer prompt, "On this day", milestones; search by words and tags; a detail page; a composer with caption, story, photo description, tags, preview and a draft that survives closing. Share uses the system share sheet, or copies the caption where sharing is not available
- [x] f1–f6 Services: your own providers (vet, groomer, walker, sitter, trainer, other) with services and prices; search, filters, sort, saved; provider page with call, website and OpenStreetMap directions (opened only when pressed); booking in three steps with a conflict warning, a reminder on Today and an .ics file; My bookings with reschedule, cancel, mark done (optionally adding the price to expenses), book again
- [x] g1 Profile hub: name, pets, bookings, saved moments and providers, records, weight, insights, expenses, calendar, inbox, settings, help about your data
- [x] g3 Settings: alerts with every permission state, quiet hours, text size (100/115/130%), booking notices
- [x] h1 System states: offline banner, photo loading shimmer, empty and no-result states with a way out, notification-denied path
- [x] Navigation: five bottom tabs (Today, Wellness, Moments, Services, Profile) with a sliding indicator; sidebar groups Care, Your pets, Services, Looking back, You
- [x] Motion, all still when motion is reduced: page fade and rise, shared photo transitions (Hero), staggered feed, drawn check on booking and all-done, paw-print trail, bookmark pop, count-up numbers, sliding tab pill, growing panels
- [x] Data stays compatible with the JavaScript app: providers, bookings and new fields are optional; documents go in a backup `files` key that the JavaScript app ignores
- [x] Tests: 44 passing (33 logic, 11 widget, including booking, moment draft and share, alerts and the new onboarding)
- [x] Release build checked in headless Chrome: 15 pages at 1440 px and 5 at 390 px; only `localhost` requests, no console errors

Fixed during this review:

- `AnimatedSize` with a zero duration (reduced motion) re-laid itself out during layout and threw; replaced by `Grow`, which skips the animation when motion is reduced
- Profile's name field was created lazily inside `dispose()` and threw when leaving the page

Left out on purpose:

- [ ] b2 accounts, g4 referrals, g5 Premium: no server, no payments
- [ ] Community replies, follows, polls, contests and guides (e3–e5): they need other people and a server; Moments is a private journal instead
- [ ] Provider search by location and map view (f2): no location access or map service; providers are the ones you add
- [ ] Alerts when every PawPal tab is closed: needs a push server

## Flutter: motion and app feel

Design and plan: `docs/superpowers/specs/2026-12-22-motion-and-app-feel-design.md` and `docs/superpowers/plans/2026-12-22-motion-and-app-feel.md`. Everything is still when reduced motion is on.

- [x] Spring physics from material_ui's Material 3 Expressive tokens: buttons squash and bounce back, keeping the finger's speed
- [x] Page transitions from Google's `animations` package: fade through between tab pages, shared horizontal axis into detail pages
- [x] Floating frosted-glass tab bar whose pill stretches between tabs (its two ends ride different springs); solid in high-contrast mode; labels keep contrast over photos
- [x] Swipe a task right to tick or untick it, with resistance past the commit point and a spring return
- [x] Today: the hero takes on the pet's colouring and blends on pet switch; tap the pet for a hop and floating hearts; the done count counts up
- [x] Today: three bento tiles: care streak (a plain count, encouraging copy at zero), percent done this week with a ring, journal entries this month
- [x] Light and dark themes fade into each other
- [x] Loading screen while the app downloads: app icon and walking paw prints in CSS, removed after the first frame or if start-up fails
- [x] Tests: 47 passing (34 logic, 13 widget; new: streak rule, swipe to complete, patting and tile labels)
- [x] Release build checked in headless Chrome at 1440 and 390 px, light and dark, including a held swipe and a tab change; only `localhost` requests, no console errors

Left out: haptic ticks (Chrome blocks `navigator.vibrate` until the first tap and logs an error), Lottie or Rive animation files (licences could not be confirmed), and a container transform from cards into pages (it does not fit go_router's page model).
