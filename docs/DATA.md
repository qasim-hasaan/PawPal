# PawPal data: storage, migration, backup and recovery

PawPal keeps all data in the browser it runs in. Nothing is sent to a server. Clearing the site's data in the browser deletes it, so export backups.

## Where data lives

| Place | Key or name | Holds |
| --- | --- | --- |
| localStorage | `pawpal:care:v2` | Your pets, reminders, task history, journal, expenses, memories, settings (one JSON value) |
| localStorage | `pawpal:care:v1` | Data from the first release. Read for migration and never changed. Only "Delete all data" removes it, so deleted data cannot come back through migration |
| localStorage | `pawpal:demo:v2` | Milo's sample data. Created on "Explore with Milo" and kept after "Leave the sample", so returning resumes where you were. "Delete all data" while in the sample resets it to the starting state |
| localStorage | `pawpal:mode` | `demo` while exploring the sample; absent otherwise |
| localStorage | `pawpal:care:v2:unreadable:<time>` | A copy of data that could not be read, kept when you choose "Start fresh" |
| IndexedDB | database `pawpal-media`, store `photos` | Pet and memory photos as image Blobs, keyed by the `photoId` stored on the record |

## The version 2 record

```json
{
  "version": 2,
  "settings": { "name": "", "theme": "system", "motion": "system", "dateFormat": "mdy", "clock": "12",
                "unit": "kg", "currency": "USD", "weekStart": 1, "collapseDone": false, "onboarded": true,
                "notify": { "overdue": true, "upcoming": true, "vaccines": true, "milestones": true } },
  "activePetId": "id or null",
  "pets":      [{ "id", "name", "species", "breed?", "birthday?", "adoption?", "sex?", "color?", "photoId?", "archived?", "...optional profile fields" }],
  "reminders": [{ "id", "petId", "title", "date", "time", "repeat", "days", "every", "until", "category", "notes" }],
  "outcomes":  { "<reminderId>": { "<YYYY-MM-DD>": { "done?", "skipped?", "snoozedUntil?", "moved?", "replaced?" } } },
  "entries":   [{ "id", "petId", "kind", "date", "...fields for the kind", "followUpReminderId?" }],
  "expenses":  [{ "id", "petId", "date", "category", "amount", "notes", "entryId?" }],
  "memories":  [{ "id", "petId", "date", "title", "notes", "photoId?" }],
  "inbox":     { "read": { "<item id>": true } }
}
```

- Dates are local calendar days (`YYYY-MM-DD`); times are `HH:MM`. Weights are stored in kilograms whatever unit is shown.
- `repeat` is `once`, `daily`, `weekly` (with `days`, 0 = Sunday), `interval` (every `every` days) or `monthly` (same day of month, clamped to short months). `until` is an optional last day.
- An outcome belongs to one occurrence, named by its original day. "Move" stores the new time in `moved`; "edit this occurrence" marks the day `replaced` and adds a one-time reminder; "edit this and future" ends the old series the day before and starts a new one.

## Saving

Every change copies the data, applies the change, checks the copy with the same validator used on load, writes it, then swaps it in. If the write fails (for example, storage is full) the screen keeps the last saved state and a banner says what went wrong. If the check fails, nothing is written. PawPal never saves data it would refuse to load.

Other open tabs listen for the browser's `storage` event and reload from storage, so a change made in one tab shows in the others and a stale tab cannot overwrite it.

## Migration from version 1

On load, if `pawpal:care:v2` is empty and `pawpal:care:v1` exists, PawPal converts it:

- Every id, date, pet, reminder, outcome and journal entry is kept as it was.
- Weekly reminders get `days` set to the weekday of their start date (version 1 repeated weekly on that day).
- Settings start from the defaults with `onboarded: true`, so existing users never see the setup screens.
- Expenses, memories and inbox state start empty.

The converted data is validated, then written to `pawpal:care:v2`. The version 1 value is left untouched, so an older copy of the app still works and a downgrade loses nothing. Tests: `version 1 data migrates with every id, record and relationship intact` in `tests/data.test.mjs`.

## Backups

**Export** (Settings → Export backup) downloads `pawpal-backup-YYYY-MM-DD.json`:

```json
{ "app": "PawPal", "format": 1, "exportedAt": "ISO time", "data": { "version": 2, "...": "..." },
  "photos": { "<photoId>": "data:image/webp;base64,..." } }
```

**Restore** (Settings → Restore from backup) does the following:

1. Rejects files that are not JSON, not from PawPal, or in an unknown format, with a message saying which.
2. Migrates version 1 data inside a backup.
3. Runs the full validator. It checks ids, references to pets, dates, times, repeat rules, categories, weights and amounts.
4. Checks every photo is a WebP, JPEG or PNG data URL under about 6 MB.
5. Shows a summary (pets by name, counts, photos, any missing photos) and requires a tick before replacing.
6. Stores photos first. If that fails, nothing is replaced.

## When saved data cannot be read

If the saved JSON is damaged, from an unknown version, or fails validation, PawPal does not overwrite it. It shows a recovery screen that names the problem and offers three ways out:

- **Download the saved data**: the raw text, so it can be repaired by hand.
- **Restore from a backup**.
- **Start fresh and keep a copy**: the unreadable value moves to `pawpal:care:v2:unreadable:<time>`, and PawPal starts empty.

## Privacy

There are no analytics, trackers, accounts, remote fonts or third-party requests. The only network requests are for the app's own files. The service worker caches only the app's own files, so pet records never pass through it.
