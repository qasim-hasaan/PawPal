# Asset credits

PawPal loads nothing from other sites at runtime. Every file below ships in `public/assets/` or is drawn in code.

| Asset | Source | Licence | Notes |
| --- | --- | --- | --- |
| `fraunces.woff2` | Fraunces, © 2018 The Fraunces Project Authors (github.com/undercasetype/Fraunces) | SIL Open Font License 1.1, text in `fraunces-OFL.txt` | Display and headings, weight 600, self-hosted |
| `dm-sans.woff2` | DM Sans, © 2014 The DM Sans Project Authors (github.com/googlefonts/dm-fonts) | SIL Open Font License 1.1, text in `dm-sans-OFL.txt` | Body text, weights 400–700 |
| `milo.webp` | Already in the project before the redesign, from the original PawPal design export in `design/stitch/` | Not recorded in the repository | Photo of the sample dog Milo |
| `welcome.webp` | Same as above | Not recorded in the repository | Welcome screen photo |
| `pawpal-192.png`, `pawpal-512.png` | Already in the project before the redesign | Project's own app icon | Favicon and install icons |
| Icons (about 60) | Drawn for PawPal in `public/src/art.mjs` | Part of this project | Stroke icons, no icon library used |
| Pet companions, PawPath line, charts | Drawn for PawPal in `public/src/art.mjs` and `public/src/charts.mjs` | Part of this project | Inline SVG generated in code |

No stock photos, icon packs or illustrations were downloaded during the redesign.

**To check before a public release:** the repository does not record who made `milo.webp` and `welcome.webp` or under what terms. They came with the original design export. Confirm you have the right to publish them, or replace them. The sample pet falls back to the illustrated companion if `milo.webp` is removed and the reference in `art.mjs` is dropped.
