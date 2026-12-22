# Flutter app: motion and app feel

## Intent

Make the Flutter app feel like a polished installed app, not a tidy website: physics-based motion, an app-like shell, a livelier Today screen. Follow 2026 directions (Material 3 Expressive springs, a restrained Liquid Glass layer for navigation, bento tiles) while keeping PawPal's own identity.

## Goals

- Spring motion system: press squash with bounce, stretchy tab pill, settling cards.
- App-like shell: animated loading screen, floating translucent tab bar, Material page transitions.
- Today: pet-tinted hero that changes smoothly on pet switch, pat-the-pet interaction, count-up numbers, a row of stat tiles (bento) including a care streak.
- Swipe a task right to mark it done; it springs back if released early.
- Smooth light/dark theme change.

## Non-goals and anti-goals

- No changes to the JavaScript app.
- No network calls, analytics, AI claims or medical conclusions. The streak is a plain count.
- No motion when reduced motion is on; the glass bar is solid in high-contrast mode.
- No downloaded animation files (Lottie/Rive) with unverified licences.

## Approaches considered

1. **Evolve the current identity with trend-borrowed motion (picked).** Keeps the warm palette and PawPath; adds springs, glass nav, bento tiles. The user approved this.
2. Full Material 3 Expressive restyle: loses PawPal's identity and most existing screens' look.
3. Full Liquid Glass restyle: readability problems over busy content, and heavy blur cost on Flutter web.

## Decided

- Flutter app only.
- Add Google's `animations` package (open source, flutter/packages on GitHub, BSD-3) for fade-through and shared-axis page transitions. Springs use Flutter's built-in `SpringSimulation`.
- Tabs use fade-through; detail pages slide on the shared horizontal axis.
- Streak: consecutive days, ending today or yesterday, on which every non-skipped task was done. Days with nothing planned are skipped, not counted, and do not break it.

## Left to the builder

Exact spring constants, tile copy, blur strength, loading-screen artwork (drawn in CSS/SVG, no downloaded assets).
