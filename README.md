# PawPal

A mobile-first pet-care planner and wellness journal by Qasim Hasaan, based on the original PawPal design. You can install it as a web app from a supported browser and use it offline after the first load.

## Run locally

Use Node.js 22 or later. No packages or accounts are required.

```sh
npm start
npm test
```

Open [http://localhost:4174](http://localhost:4174). To try the app, use Milo’s sample schedule. To start with your own pet, open **Pets** and choose **Add pet**. You can also delete the sample pet from its edit screen.

## What works

- Add and edit pet profiles and switch between them.
- Create one-time, daily or weekly reminders. Browse them on Today and Calendar. Complete, undo or snooze each occurrence independently.
- Log weights, care notes, vet visits and vaccinations in each pet’s Wellness journal.
- Save changes on the current device and reopen the core screens offline after the service worker has cached the app. Hosting the `public/` folder over HTTPS enables installation on supported devices.

Snoozing changes the scheduled time shown in PawPal. Push alerts, online accounts and device sync, community and provider bookings need additional services.

## Folder structure

- `public/` contains the deployable app. The layout and views live in `public/src/`, including care scheduling and storage modules. Photos and icons are in `public/assets/`.
- `scripts/` contains the local static server. It serves only `public/` and listens on localhost.
- `tests/` covers recurrence, completion, snooze, pet deletion and data persistence.
- `design/stitch/` preserves the original Stitch screens, images, handoff and design system. The app uses the original reference photos for the sample pet and empty state.

Fraunces and DM Sans are distributed under their accompanying SIL Open Font License files in `public/assets/`.
