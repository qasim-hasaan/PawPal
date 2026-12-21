# Test results, 22 December 2026

All numbers below were measured on this machine: Windows 11, Node 26.14.0, Chrome (headless, new mode), and the local server from `npm start`.

## Unit tests

`npm test`: **27 of 27 pass** (`tests/care.test.mjs` 15, `tests/data.test.mjs` 12).

Covered:

- **Recurrence:** once, daily, weekly days, interval, monthly with short months, end dates.
- **Occurrence actions:** snooze, including past midnight with no ghost copy; move; skip; editing this occurrence, this and future, or the whole series; duplicate detection.
- **Data:** cascade deletes; v1 migration with ids and relationships kept and the v1 copy untouched; unreadable data never overwritten; demo key kept separate; validation.
- **Backups:** export, import, a v1 backup, damaged photos, missing photos.
- **Weights:** same-day order and ranges.
- **Insights and inbox:** inbox item ids, expense totals, search.
- **Offline:** every file in `src/` and `assets/` is in the service worker's cache list.

## Browser workflows

These ran in headless Chrome through the DevTools Protocol. The driver scripts are not part of the repository. **51 of 51 checks pass**, with no console errors or uncaught exceptions on any page.

| # | Workflow | Result |
| --- | --- | --- |
| 1 | Onboarding: fresh profile → five steps → Today greets by name; pet and five reminders saved | Pass |
| 2 | Add, edit (entire series), complete, toast with Undo, undo, snooze 10 min, "Snoozed to" label | Pass |
| 3 | Snooze across midnight: clock fixed at 23:50, snooze 30 min, reopen at 00:25. The task shows once, as overdue | Pass |
| 4 | Edit this and future (series splits, today keeps old time); edit this occurrence only | Pass |
| 5 | Add a second pet, switch from the picker, Today follows | Pass |
| 6 | Three weights → chart has exactly 3 points; edit a weight; kg/lb switch | Pass |
| 7 | Vet visit with follow-up date and cost → linked reminder and expense; deleting the visit removes both | Pass |
| 8 | Photo upload with crop → saved in IndexedDB → still shown after reload | Pass |
| 9 | Expenses: two entries total $19.75 for the month | Pass |
| 10 | Backup export (data + photo) → tamper with storage → restore from the recovery screen → reminders identical | Pass |
| 11 | Archive (active pet moves on), restore, delete permanently after confirmation (records and photo gone) | Pass |
| 12 | Two tabs: a change in one shows in the other; the second tab's edit does not undo the first | Pass |
| 13 | Offline: load once, **stop the server**, reload → app, fonts and photo all served from cache | Pass |
| 14 | Theme: light and dark each persist across reloads | Pass |
| 15 | Reduced motion from the device setting → `data-motion="reduced"`, no running animations | Pass |
| 16 | Corrupt JSON in storage → recovery screen, data left byte-for-byte; "Start fresh" keeps a copy | Pass |
| – | Ctrl+K palette finds a reminder | Pass |
| – | v1 data in storage → no onboarding, reminders shown, v1 value unchanged | Pass |

## Responsive check

Widths tested: 320, 360, 375, 390, 430, 768, 1024, 1280, 1440 and 1920 px. Pages: Today, Calendar (week and month), Wellness, Pets, pet profile, Memories, Insights, Expenses, Inbox, Settings, the printable summary, and the reminder editor. A script checked every element for anything wider than the viewport: **no horizontal overflow at any width.** Screenshots at 320, 390, 1280, 1440 and 1920 were reviewed by eye. Fixes made from that review are in [PROGRESS.md](../PROGRESS.md).

## Lighthouse 12

Run against the first-visit page with a fresh profile, measured after the fixes. The mobile and desktop runs were each repeated, and both runs gave the same scores.

| Preset | Performance | Accessibility | Best practices | SEO | FCP | LCP | TBT | CLS | Speed index |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Mobile (simulated slow 4G, 4× CPU) | 97 | 100 | 100 | 100 | 1.5 s | 2.6 s | 0 ms | 0 | 1.5 s |
| Desktop | 100 | 100 | 100 | 100 | 0.4 s | 0.6 s | 0 ms | 0 | 0.4 s |

Before the fixes, mobile Performance was 87. Three changes raised it:

- gzip in the local server
- `modulepreload` for every module
- no layout shift on the first visit

### Every screen with data

Lighthouse was also run against a Chrome profile holding the sample data, on Today, Calendar, Wellness, Pets, the pet profile, Memories, Insights, Expenses, Inbox, Settings and the printable summary. **Every screen scored Accessibility 100 and Best practices 100.**

One experimental, unweighted audit (label-content-name-mismatch, WCAG 2.5.3) flags the day cells on Today's week strip and in the Calendar. They show an abbreviated day (`M 21`), while their accessible name spells it out (`Monday, December 21: 4 of 5 done`). I kept this on purpose: the full name is what a screen reader user needs, and it keeps the day number a speech user would say.

A score of 100 is not a full WCAG 2.2 AA audit. Testing with NVDA, VoiceOver or TalkBack, and a manual keyboard-only pass on real devices, have not been done.

## Known limitations

- **No background notifications.** The inbox works only while PawPal is open. Background alerts need a push server, which this app does not have.
- **No sync or accounts.** Data lives in one browser; moving it means exporting and restoring a backup.
- **One time per reminder.** "Twice a day" means two reminders.
- **Missed tasks from earlier days** appear in the Inbox under Overdue and on their calendar day, not on Today's timeline.
- **Community and Services screens** from the original design were not built.
- **Not tested on real devices** (iOS Safari, Android Chrome) or in Firefox. All runs used desktop Chrome, with mobile emulated.
- **Two photos of unknown origin.** The licences of `milo.webp` and `welcome.webp` are not recorded; see [ASSET_CREDITS.md](../ASSET_CREDITS.md).
