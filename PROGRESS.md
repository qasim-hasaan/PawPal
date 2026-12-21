# PawPal 2.0 redesign checklist

Branch `redesign`. The checkpoint before any change is commit `4b915fb` on `main`. To go back: `git switch main`.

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
