import assert from 'node:assert/strict'
import { readFileSync, readdirSync } from 'node:fs'
import test from 'node:test'
import { buildBackup, readBackup } from '../public/src/backup.mjs'
import { addDays, careForDay, demoData, setOutcome } from '../public/src/care.mjs'
import { consistency, expenseSummary, inRange, notifications, search, upcomingDates, weightSeries, weightSummary, wellnessNotes } from '../public/src/insights.mjs'
import { keys, loadCare, migrateV1, saveCare, setAsideUnreadable, validateData } from '../public/src/storage.mjs'
import { wellnessView } from '../public/src/views/wellness.mjs'

const day = '2026-12-22'
const memoryStorage = () => {
  const values = new Map()
  return { values, getItem: (k) => values.get(k) ?? null, setItem: (k, v) => values.set(k, String(v)), removeItem: (k) => values.delete(k) }
}

// The exact shape the first release saved.
const v1 = {
  version: 1, activePetId: 'milo',
  pets: [{ id: 'milo', name: 'Milo', species: 'Dog', breed: 'Golden retriever', sample: true }, { id: 'luna', name: 'Luna', species: 'Cat', breed: '' }],
  reminders: [
    { id: 'walk', title: 'Morning walk', petId: 'milo', date: '2026-12-01', time: '08:30', repeat: 'daily', category: 'walk', notes: '' },
    { id: 'brush', title: 'Brush coat', petId: 'milo', date: '2026-12-01', time: '17:00', repeat: 'weekly', category: 'grooming', notes: '' },
  ],
  outcomes: { walk: { '2026-12-20': { done: true }, '2026-12-21': { snoozedUntil: new Date(2026, 11, 22, 0, 10).toISOString() } } },
  entries: [{ id: 'w', petId: 'milo', kind: 'weight', date: '2026-12-20', weight: 28.4, notes: '' }, { id: 'n', petId: 'luna', kind: 'note', date: '2026-12-21', notes: 'Shy' }],
}

test('version 1 data migrates with every id, record and relationship intact', () => {
  const storage = memoryStorage()
  storage.setItem(keys.legacy, JSON.stringify(v1))
  const { data, migrated } = loadCare(storage)
  assert.equal(migrated, true)
  assert.equal(validateData(data), null)
  assert.equal(data.settings.onboarded, true, 'existing users skip onboarding')
  assert.deepEqual(data.pets, v1.pets)
  assert.deepEqual(data.outcomes, v1.outcomes)
  assert.deepEqual(data.entries, v1.entries)
  assert.equal(data.activePetId, 'milo')
  assert.deepEqual(data.reminders.find((r) => r.id === 'brush').days, [2], 'weekly keeps its weekday (Dec 1, 2026 is a Tuesday)')
  assert.equal(careForDay(data, 'milo', '2026-12-22').filter((row) => row.reminder.id === 'walk').length, 2, 'snoozed occurrence still lands on the right day')
  assert.equal(storage.getItem(keys.legacy), JSON.stringify(v1), 'the old copy is never touched')
})

test('saved data round-trips; unreadable data is reported and never overwritten', () => {
  const storage = memoryStorage()
  assert.equal(loadCare(storage).data, null, 'a new user has nothing saved')
  const data = demoData(day)
  saveCare(data, storage)
  assert.deepEqual(loadCare(storage).data, data)
  storage.setItem(keys.real, '{"version":9}')
  assert.throws(() => loadCare(storage), /Unsupported data version/)
  storage.setItem(keys.real, '{broken')
  assert.throws(() => loadCare(storage))
  assert.equal(storage.getItem(keys.real), '{broken')
  const copy = setAsideUnreadable(storage)
  assert.equal(storage.getItem(copy), '{broken')
  assert.equal(storage.getItem(keys.real), null)
})

test('the demo lives under its own key and never touches real data', () => {
  const storage = memoryStorage()
  saveCare(demoData(day), storage, keys.demo)
  assert.equal(storage.getItem(keys.real), null)
  assert.equal(loadCare(storage, keys.demo).data.pets[0].id, 'milo')
})

test('validation rejects records that point at missing pets or have bad values', () => {
  const data = demoData(day)
  assert.equal(validateData(data), null)
  assert.match(validateData({ ...data, reminders: [{ ...data.reminders[0], petId: 'ghost' }] }), /does not exist/)
  assert.match(validateData({ ...data, entries: [{ ...data.entries[0], weight: -1 }] }), /weight/)
  assert.match(validateData({ ...data, expenses: [{ ...data.expenses[0], amount: 'ten' }] }), /expense/)
  assert.match(validateData({ ...data, pets: [...data.pets, { ...data.pets[0] }] }), /share an id/)
})

test('backups export, validate and restore every relationship and photo', () => {
  const data = demoData(day)
  data.pets[0].photoId = 'ph1'
  const file = JSON.stringify(buildBackup(data, { ph1: 'data:image/webp;base64,AAAA' }, new Date('2026-12-22T10:00:00Z')))
  const restored = readBackup(file)
  assert.deepEqual(restored.data, data)
  assert.equal(restored.photos.ph1, 'data:image/webp;base64,AAAA')
  assert.equal(restored.summary.pets, 1)
  assert.equal(restored.summary.missingPhotos, 0)
  assert.equal(careForDay(restored.data, 'milo', day).length, careForDay(data, 'milo', day).length)
})

test('invalid or incomplete backups are refused with a reason', () => {
  assert.throws(() => readBackup('not json'), /not valid JSON/)
  assert.throws(() => readBackup('{"app":"Other"}'), /not a PawPal backup/)
  assert.throws(() => readBackup(JSON.stringify({ app: 'PawPal', format: 99 })), /format 99/)
  const broken = buildBackup({ ...demoData(day), reminders: [{ id: 'x', petId: 'ghost', title: 'x', date: day, time: '08:00', repeat: 'once', category: 'other' }] })
  assert.throws(() => readBackup(JSON.stringify(broken)), /damaged/)
  assert.throws(() => readBackup(JSON.stringify(buildBackup(demoData(day), { a: 'javascript:alert(1)' }))), /Photo a/)
  const old = readBackup(JSON.stringify({ app: 'PawPal', format: 1, data: v1 }))
  assert.equal(old.data.version, 2, 'a backup holding version 1 data is migrated')
})

test('weights: same-day entries keep order, ranges never invent points', () => {
  const data = demoData(day)
  data.entries.push({ id: 'a', petId: 'milo', kind: 'weight', date: day, weight: 28 }, { id: 'b', petId: 'milo', kind: 'weight', date: day, weight: 29 })
  const series = weightSeries(data, 'milo')
  const { latest, previous, change } = weightSummary(series)
  assert.deepEqual([latest.kg, previous.kg, change], [29, 28, 1])
  assert.equal(inRange(series, 7, day).length, 3)
  assert.equal(inRange(series, 'all', day).length, series.length)
  assert.deepEqual(weightSummary([]), { latest: undefined, previous: undefined, change: null })
  const html = wellnessView(data, data.pets[0], { range: '90', kind: 'all', q: '' }, day)
  assert.match(html, /29 kg/)
  assert.match(html, /\+1 kg since the previous entry/)
})

test('insights and notes are counted from real records only', () => {
  const data = demoData(day)
  const notes = wellnessNotes(data, data.pets[0], day)
  assert.ok(notes.some((note) => /last weight entry was 2 days ago/.test(note)), notes.join(' | '))
  assert.ok(!notes.join(' ').match(/diagnos|should|recommend/i))
  const empty = demoData(day)
  empty.entries = []
  assert.ok(wellnessNotes(empty, empty.pets[0], day).includes('No weight has been recorded for Milo yet.'))
  for (const [id, offset] of [['breakfast', 0], ['walk', 0], ['water', 0], ['dinner', 0], ['walk', -4], ['water', -2]]) setOutcome(data, id, addDays(day, offset), { done: true })
  const streak = consistency(data, 'milo', day)
  assert.ok(streak >= 1)
})

test('notifications cover overdue care, appointments, vaccines and milestones with stable ids', () => {
  const data = demoData(day)
  const now = new Date(2026, 11, 22, 10, 0)
  const items = notifications(data, day, now)
  assert.ok(items.some((item) => item.id === `overdue:walk:${day}`))
  assert.ok(items.some((item) => item.group === 'upcoming' && /check-up/.test(item.title)))
  assert.ok(upcomingDates(data, 'milo', day, 30).some((item) => item.kind === 'vaccine'))
  assert.ok(upcomingDates(data, 'milo', day, 30).some((item) => item.kind === 'milestone'))
  data.inbox.read[`overdue:walk:${day}`] = true
  assert.equal(notifications(data, day, now).find((item) => item.id === `overdue:walk:${day}`).read, true)
  data.settings.notify.overdue = false
  assert.equal(notifications(data, day, now).some((item) => item.id.startsWith('overdue')), false)
})

test('expenses total by month and category', () => {
  const data = demoData(day)
  data.expenses.push({ id: 'z', petId: 'milo', date: '2026-12-01', category: 'food', amount: 10.1 }, { id: 'y', petId: 'milo', date: '2026-11-30', category: 'food', amount: 99 })
  const summary = expenseSummary(data, 'milo', '2026-12-15')
  const inMonth = data.expenses.filter((item) => item.date.startsWith('2026-12'))
  assert.equal(summary.total, Math.round(inMonth.reduce((s, item) => s + item.amount, 0) * 100) / 100)
  assert.equal(summary.byCategory.food, inMonth.filter((item) => item.category === 'food').reduce((s, item) => s + item.amount, 0))
  assert.equal(expenseSummary(data, 'milo', '2025-01-01').total, 0)
})

test('search finds pets, reminders, journal entries, memories and expenses', () => {
  const data = demoData(day)
  assert.ok(search(data, 'milo').some((item) => item.group === 'Pets'))
  assert.ok(search(data, 'walk').some((item) => item.group === 'Reminders'))
  assert.ok(search(data, 'ear').some((item) => item.group === 'Vet visits'))
  assert.ok(search(data, 'rabies').some((item) => item.group === 'Vaccinations'))
  assert.ok(search(data, 'lake').some((item) => item.group === 'Memories'))
  assert.ok(search(data, 'kibble').some((item) => item.group === 'Expenses'))
  assert.deepEqual(search(data, '   '), [])
})

test('the service worker caches every file the app needs offline', () => {
  const sw = readFileSync(new URL('../public/sw.js', import.meta.url), 'utf8')
  const files = (dir) => readdirSync(new URL(`../public/${dir}/`, import.meta.url), { withFileTypes: true })
    .flatMap((entry) => entry.isDirectory() ? files(`${dir}/${entry.name}`) : [`./${dir}/${entry.name}`])
  for (const file of [...files('src'), ...files('assets').filter((name) => !name.endsWith('.txt'))]) {
    assert.ok(sw.includes(`'${file}'`), `${file} is missing from the service worker shell`)
  }
})
