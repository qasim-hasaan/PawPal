import assert from 'node:assert/strict'
import test from 'node:test'
import { addDays, careForDay, dateKey, demoData, localDate, occursOn, removePet, setOutcome, snoozeUntil, weekStart } from '../public/src/care.mjs'
import { loadCare, saveCare } from '../public/src/storage.mjs'
import { wellnessView } from '../public/src/views.mjs'

const day = '2026-12-22'

test('calendar dates and recurrence are local and cross months and years', () => {
  assert.equal(weekStart('2027-01-03'), '2026-12-28')
  assert.equal(addDays('2026-12-31', 1), '2027-01-01')
  assert.equal(careForDay(demoData(day), 'milo', addDays(day, 7)).length, 3)
  assert.equal(careForDay(demoData(day), 'milo', addDays(day, 1)).length, 2)
  assert.equal(occursOn({ date: day, repeat: 'once' }, addDays(day, 1)), false)
  assert.equal(occursOn({ date: day, repeat: 'daily' }, addDays(day, -1)), false)
})

test('completion, undo and snooze only affect the chosen occurrence', () => {
  const data = demoData(day)
  const tomorrow = addDays(day, 1)
  setOutcome(data, 'walk', day, { done: true })
  assert.equal(careForDay(data, 'milo', day).find((row) => row.reminder.id === 'walk').done, true)
  assert.equal(careForDay(data, 'milo', tomorrow).find((row) => row.reminder.id === 'walk').done, false)
  setOutcome(data, 'walk', day, { done: false, snoozedUntil: localDate(tomorrow, '00:10').toISOString() })
  assert.equal(careForDay(data, 'milo', day).some((row) => row.reminder.id === 'walk'), false)
  const walks = careForDay(data, 'milo', tomorrow).filter((row) => row.reminder.id === 'walk')
  assert.deepEqual(walks.map((row) => [row.originalDay, row.time, row.snoozed]), [[day, '00:10', true], [tomorrow, '08:30', false]])
})

test('a snoozed occurrence disappears when the reminder no longer happens on its original day', () => {
  const data = demoData(day)
  const tomorrow = addDays(day, 1)
  data.reminders.push({ id: 'pill', petId: 'milo', title: 'Pill', date: day, time: '23:55', repeat: 'once', category: 'health' })
  setOutcome(data, 'pill', day, { snoozedUntil: localDate(tomorrow, '00:05').toISOString() })
  const pills = (key) => careForDay(data, 'milo', key).filter((row) => row.reminder.id === 'pill').length
  assert.equal(pills(tomorrow), 1)
  data.reminders.find((item) => item.id === 'pill').date = addDays(day, 7)
  assert.equal(pills(tomorrow), 0)
  assert.equal(pills(addDays(day, 7)), 1)
})

test('snooze adds time to the later of now and the time already shown', () => {
  const now = localDate(day, '10:00').getTime()
  assert.equal(snoozeUntil(undefined, day, '12:00', 10, now).getTime(), localDate(day, '12:10').getTime())
  assert.equal(snoozeUntil(undefined, day, '08:00', 30, now).getTime(), localDate(day, '10:30').getTime())
  const outcome = { snoozedUntil: localDate(day, '11:00').toISOString() }
  assert.equal(snoozeUntil(outcome, day, '08:00', 10, now).getTime(), localDate(day, '11:10').getTime())
})

test('the weight logged last on the same date is the latest weight', () => {
  const data = demoData(day)
  data.entries.push({ id: 'a', petId: 'milo', kind: 'weight', date: day, weight: 28, notes: '' })
  data.entries.push({ id: 'b', petId: 'milo', kind: 'weight', date: day, weight: 29, notes: '' })
  const html = wellnessView(data, data.pets[0])
  assert.match(html, /29 <span>kg<\/span>/)
  assert.match(html, /\+1 kg since previous entry/)
})

test('removing a pet only removes its own reminders and journal', () => {
  const data = demoData(day)
  data.pets.push({ id: 'luna', name: 'Luna' })
  data.reminders.push({ id: 'luna-meal', petId: 'luna' })
  data.entries.push({ id: 'luna-weight', petId: 'luna' })
  removePet(data, 'milo')
  assert.equal(data.activePetId, 'luna')
  assert.deepEqual(data.reminders.map((item) => item.id), ['luna-meal'])
  assert.deepEqual(data.entries.map((item) => item.id), ['luna-weight'])
  assert.deepEqual(data.outcomes, {})
})

test('the data store persists care and surfaces invalid data without replacing it', () => {
  const values = new Map()
  const storage = { getItem: (key) => values.get(key) ?? null, setItem: (key, value) => values.set(key, value) }
  assert.equal(loadCare(storage).reminders[0].date, dateKey())
  const data = demoData(day)
  setOutcome(data, 'walk', day, { done: true })
  saveCare(data, storage)
  assert.deepEqual(loadCare(storage), data)
  const key = [...values.keys()][0]
  values.set(key, '{"version":2}')
  assert.throws(() => loadCare(storage), /Unsupported/)
  assert.equal(values.get(key), '{"version":2}')
})
