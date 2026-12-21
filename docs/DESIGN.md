# PawPal 2.0 design

## Direction

PawPal should feel like a calm notebook kept by someone who loves their pet, not a medical dashboard and not a game. Three choices carry that:

1. **The PawPath.** The day's tasks hang on a leash line. Done tasks are joined by a solid, drawn segment; tasks still ahead hang on a dotted line. Ticking a task draws the next segment. The same line appears in onboarding progress, the week strip and Memories. This is the one bold element; everything around it stays quiet.
2. **The pet is present.** Each pet gets an original illustrated companion (dog, cat, rabbit, bird, or a generic small animal), coloured from the pet's colour field. It idles, blinks and reacts to finished days. Pet photos sit in an arch, like a pet door. Motion can be reduced or turned off, and the companion stops animating when the tab is hidden.
3. **Colour means section, not decoration.** Each area has one tint, used for its panels and its sidebar state: mint for Today, peach for Calendar, lilac for Wellness, butter for Pets, Memories and Expenses. Overdue uses a burnt orange, never red alarm styling.

## Tokens

| Group | Values |
| --- | --- |
| Ground and ink (light) | ground `#fffaf2`, paper `#ffffff`, ink `#161d1b`, secondary ink `#56635c` |
| Greens | pine `#153e35`, forest `#236451`, mint `#ddf3e6` |
| Warm tints | apricot `#ffc79f`, peach `#ffd8bd`, butter `#fff0bc`, lilac `#eae3ff`, each with a dark ink that passes AA on it |
| Dark theme | ground `#1a1c19`, paper `#23261f`, ink `#f2ede3`, tints become deep versions of the same hues |
| Type | Fraunces 600 for display and headings, DM Sans 400–700 for everything else, self-hosted. Headings use `clamp()` sizes |
| Radius | 10, 16, 24 px; portraits use an arch (`999px 999px 22px 22px`) |
| Motion | 120 ms micro, 160 ms press, 240 ms content, 300 ms sheet, 340 ms page, 600 ms progress, 900 ms celebration; ease-out, ease-in and a soft spring |

Motion rules:

- Animations only answer something the user did (tick, open, switch), plus one page entrance.
- Minor re-renders do not replay entrances.
- Page changes use the View Transitions API when the browser has it and motion is allowed; otherwise they switch instantly.
- `prefers-reduced-motion` and the Motion setting turn off every animation. Final states are in the base styles, so nothing is left half-drawn.

## Layout

- **Phones (up to 899 px):** four primary tabs at the bottom (Today, Calendar, Wellness, Pets), plus a More sheet for Memories, Insights, Expenses, Inbox and Settings. Dialogs open as bottom sheets with the save button pinned.
- **Tablets and desktops:** a sidebar grouped as Care, Your pets and Records. Today becomes a two-column grid: timeline on the left, next task, quick actions and summaries on the right.
- Tested from 320 to 1920 px wide with no horizontal scrolling. Print styles turn the Wellness summary into a one-page record.

## Copy

- Plain, warm, specific. Nothing scolds: a missed task says "Was due 20 min ago", and an empty day says what to do next.
- Statements counted from records ("56% of this week's tasks so far are done") are labelled "Counted from the entries and tasks you saved. Not medical advice." Nothing is called AI, and nothing gives a diagnosis, a dose or a treatment.
- The inbox says plainly that PawPal cannot alert you when it is closed.

## Features by screen

See the README for the full list. In summary:

- **Today:** hero, up next, timeline with overdue, snoozed, moved, skipped and done states, collapsible completed tasks, quick actions, week strip, wellness snapshot, upcoming dates, and an all-done state.
- **Calendar:** day, week and month views, filters by pet and category.
- **Wellness:** weight chart, journal, vaccinations, vet visits with linked follow-ups, printable summary.
- **Pets:** profiles, photo cropping, archive and restore, delete.
- **Other screens:** Memories, Insights, Expenses, Inbox, Settings, search palette, and five-step onboarding.

## Research

What I read, and what each source changed:

- **Finch** (reviews and critique: yourstory.com, slate.com, screensdesign.com showcase, ixd.prattsi.org critique). A pet that stays present and a no-shame tone. This led to the companion, the gentle overdue copy and the celebration on a finished day.
- **Things 3** (macstories.net review, culturedcode.com/things/features, blakecrosley.com guide). Today grouped by time of day; colour used for meaning; one quiet list. This led to the morning, afternoon and evening grouping and section tints.
- **Apple Health** (support.apple.com Health guide; discussions.apple.com thread 252516201). Summary first, then trends with a range selector. Users complain that a flat-looking range hides real change. This led to the 7d–all ranges and a padded y-axis so small weight changes stay visible.
- **11pets:** only the App Store listing (apps.apple.com). It confirmed health records, vaccinations and medication tracking as expected features.
- **View Transitions:** developer.chrome.com (same-document view transitions), web.dev (view transitions in SPAs), MDN View Transition API. Feature-detect, and handle reduced motion.

Not inspected: PetDesk, Headspace, Mobbin, Dribbble and the other design galleries named in the brief. I could not reach their app screens, so no design decision here is based on them.
