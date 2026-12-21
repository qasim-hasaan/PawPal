---
name: "Paw Pal"
description: "Warm personal pet journal meets organized daily planner for busy pet owners aged 20–30."
---

## Overview

Paw Pal is a mobile pet care companion designed for busy young adults (20–30) who treat their pets as family. Its brand promise is **“Simplify Pet Care, Strengthen the Bond.”**

The visual language blends the warmth of a personal pet journal with the clarity of a well-organized daily planner. Every screen balances generous warm ivory breathing room, crisp white task surfaces, soft pastel accents (pale mint, apricot, lilac) for gentle categorization, and deep pine reserved strictly for primary actions and high-contrast ink.

Signature brand details:
- **Continuous curved leash motif:** Forms the loop of the "P" in the Paw Pal wordmark and reappears as the vertical timeline line connecting today's care tasks. Completed tasks turn their hollow node into a filled check, and the line stays clear of text.
- **Candid pet photography:** Naturally lit, consistent crops of the same pet across every screen.
- **Restraint:** Avoid repeated bordered boxes, excessive paw prints, glass/blur effects, and decorative charts. Reserve hand-drawn illustrations for welcome, empty, and celebration states.

## Colors

Paw Pal uses a light-mode palette anchored by Warm Ivory (`#FFFAF2`) as the canvas ground and Deep Pine (`#153E35`) for primary actions and crisp ink. White (`#FFFFFF`) elevates primary cards and bottom sheets, while Pale Mint (`#DDF3E6`), Apricot (`#FFC79F`), and Lilac (`#EAE3FF`) provide gentle, accessible pastel accents with dark ink on pastels. Errors use `#A12D31` paired with an icon and clear explanation.

```yaml
colors:
  warm-ivory: "#FFFAF2"
  deep-pine: "#153E35"
  on-deep-pine: "#FFFFFF"
  pale-mint: "#DDF3E6"
  on-pale-mint: "#0C372E"
  apricot: "#FFC79F"
  on-apricot: "#2F1400"
  lilac: "#EAE3FF"
  on-lilac: "#1C192D"
  primary: "#153E35"
  on-primary: "#FFFFFF"
  primary-container: "#DDF3E6"
  on-primary-container: "#0C372E"
  secondary: "#FFC79F"
  on-secondary: "#2F1400"
  tertiary: "#EAE3FF"
  on-tertiary: "#1C192D"
  surface: "#FFFAF2"
  surface-card: "#FFFFFF"
  surface-container-low: "#F5F0E8"
  surface-container: "#EBF3EE"
  on-surface: "#161D1B"
  on-surface-variant: "#414846"
  outline: "#8A928F"
  outline-variant: "#DCE4E0"
  error: "#A12D31"
  on-error: "#FFFFFF"
  error-container: "#FFEDEB"
  on-error-container: "#410006"
```

## Typography

Headings pair rounded, confident **Fraunces** (30–34 px for screen greetings and hero titles, 20–24 px for section headers) with **DM Sans** at 16 px for body copy and 14 px for supporting labels. All dates, times, counts, and measurements use `tabular-nums`.

```yaml
typography:
  display-lg:
    fontFamily: "Fraunces"
    fontSize: 34px
    fontWeight: 600
    lineHeight: 40px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Fraunces"
    fontSize: 30px
    fontWeight: 600
    lineHeight: 36px
    letterSpacing: -0.3px
  headline-lg:
    fontFamily: "Fraunces"
    fontSize: 24px
    fontWeight: 600
    lineHeight: 30px
    letterSpacing: -0.2px
  headline-md:
    fontFamily: "Fraunces"
    fontSize: 20px
    fontWeight: 600
    lineHeight: 26px
    letterSpacing: -0.1px
  title-md:
    fontFamily: "DM Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  body-lg:
    fontFamily: "DM Sans"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "DM Sans"
    fontSize: 16px
    fontWeight: 500
    lineHeight: 22px
    letterSpacing: 0px
  label-lg:
    fontFamily: "DM Sans"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  label-md:
    fontFamily: "DM Sans"
    fontSize: 14px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
  label-sm:
    fontFamily: "DM Sans"
    fontSize: 12px
    fontWeight: 500
    lineHeight: 16px
    letterSpacing: 0.1px
```

## Layout & Spacing

Designed at 390 × 844 px with safe areas, 20 px side margins, a 4 px spacing base, and 16–24 px section gaps. Tested across 360 px and 430 px mobile widths. Long pages scroll cleanly with actions kept clear of the keyboard and bottom navigation.

Navigation uses five labeled tabs in order: **Today**, **Wellness**, **Community**, **Services**, **Profile**, with 24 px outline icons (filled when active) and visible active text. Detail views use a back arrow; temporary sheets use a close control and drag handle; forms use an explicit Save action and hide root tabs during focused creation flows.

```yaml
spacing:
  xs: 4px
  sm: 8px
  md: 12px
  lg: 16px
  page-margin: 20px
  xl: 24px
  2xl: 32px
```

## Elevation & Depth

Hierarchy is conveyed through warm tonal surface contrast (Warm Ivory `#FFFAF2` ground vs. crisp White `#FFFFFF` surfaces and Pale Mint `#DDF3E6` hero panels) and subtle hairline outlines (`#DCE4E0`) rather than heavy drop shadows. Bottom sheets use a clean scrim (`rgba(22, 29, 27, 0.36)`) with no glassmorphism or backdrop blur.

## Shapes

Surfaces and cards use 16 px corners (`rounded-lg`), inner chips and segments use 8–12 px corners, and primary buttons (52 px height), pills, and avatars use full pill rounding (`rounded-full`).

```yaml
rounded:
  sm: 8px
  DEFAULT: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is warm, responsive, and purposeful. Task completions and pill toggles land in 120 ms, while bottom sheets enter smoothly in 240 ms with a decelerating curve. Nothing loops or moves purely for decoration.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Warm, encouraging, and clear—like a trusted friend who helps you stay on top of pet care without guilt. Never clinical or preachy.
- **Capitalisation:** Sentence case across headings, buttons, tabs, and labels ("Good morning, Maya", "Mark done", "Add reminder").
- **Terminology:** Always refer to Milo and Luna by name; show which pet a change affects before committing it.
- **Actions:** Verb-first, outcome-clear labels ("Mark done", "Log wellness", "Add reminder", "Save").
- **Numbers & dates:** Use `tabular-nums` for all times ("7:30 AM", "8:30 AM"), dates ("Mon 14"), and progress counts ("1 of 4 done").

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Modal** → `@components/modal.html` — `modal-standard`, `modal-alert`, `modal-drawer`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
- **Typography** → `@components/typography.html` — `typography-display`, `typography-body`, `typography-label`
