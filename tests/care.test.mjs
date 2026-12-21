import assert from 'node:assert/strict'
import test from 'node:test'
import {
  addDays, addMonths, careForDay, dateKey, demoData, editFuture, editOccurrence, emptyData, findDuplicate,
  localDate, occurrences, occursOn, removeEntry, removePet, rowStatus, setOutcome, snoozeUntil, weekStart,
} from '../public/src/care.mjs'
import { describeSchedule, formatWeight, setPrefs } from '../public/src/format.mjs'

const day = '2026-12-22' // a Tuesday

function withPet() {
  const data = emptyData()
  data.pets.push({ id: 'p', name: 'Pip' })
  data.activePetId = 'p'
  return data
}
const reminder = (extra) => ({ id: 'r', petId: 'p', title: 'Walk', date: day, time: '08:30', repeat: 'daily', category: 'walk', notes: '', ...extra })

test('calendar dates are local and cross months, years and leap days', () => {
  assert.equal(weekStart('2027-01-03'), '2026-12-28')
  assert.equal(weekStart('2027-01-03', 0), '2027-01-03')
  assert.equal(addDays('2026-12-31', 1), '2027-01-01')
  assert.equal(addMonths('2027-01-31', 1), '2027-02-28')
  assert.equal(addMonths('2028-01-31', 1), '2028-02-29')
  assert.equal(addMonths('2026-12-15', -12), '2025-12-15')
})

test('recurrence: once, daily, weekdays, interval, monthly and end dates', () => {
  assert.equal(occursOn(reminder({ repeat: 'once' }), addDays(day, 1)), false)
  assert.equal(occursOn(reminder(), addDays(day, -1)), false)
  const mwf = reminder({ repeat: 'weekly', days: [1, 3, 5] })
  assert.deepEqual(occurrences(mwf, day, 4), ['2026-12-23', '2026-12-25', '2026-12-28', '2026-12-30'])
  assert.equal(occursOn(reminder({ repeat: 'weekly' }), addDays(day, 7)), true, 'weekly without days uses the start weekday')
  const every3 = reminder({ repeat: 'interval', every: 3 })
  assert.deepEqual(occurrences(every3, day, 3), [day, '2026-12-25', '2026-12-28'])
  const monthly = reminder({ repeat: 'monthly', date: '2027-01-31' })
  assert.deepEqual(occurrences(monthly, '2027-01-01', 3), ['2027-01-31', '2027-02-28', '2027-03-31'])
  const ending = reminder({ until: addDays(day, 2) })
  assert.equal(occurrences(ending, day, 10).length, 3)
})

test('schedule preview reads naturally', () => {
  setPrefs({ clock: '12', dateFormat: 'mdy' })
  assert.equal(describeSchedule(reminder({ repeat: 'weekly', days: [1, 3, 5] })), 'Every Monday, Wednesday and Friday at 8:30 AM.')
  assert.equal(describeSchedule(reminder({ repeat: 'weekly', days: [1, 2, 3, 4, 5] })), 'Every weekday at 8:30 AM.')
  assert.equal(describeSchedule(reminder({ until: '2027-01-05' })), 'Every day at 8:30 AM, until Jan 5, 2027.')
  assert.equal(describeSchedule(reminder({ repeat: 'monthly', date: '2027-01-31', time: '20:00' })), 'Every month on the 31st (or the last day of shorter months) at 8:00 PM.')
  setPrefs({ clock: '24' })
  assert.equal(describeSchedule(reminder({ repeat: 'once' })), 'Once, on Tuesday, December 22 at 08:30.')
  setPrefs({ clock: '12' })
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

test('setOutcome drops empty fields so undo leaves no trace', () => {
  const data = withPet()
  setOutcome(data, 'r', day, { done: true })
  setOutcome(data, 'r', day, { done: false })
  assert.deepEqual(data.outcomes.r, {})
})

test('a snoozed occurrence disappears when the reminder no longer happens on its original day', () => {
  const data = withPet()
  const tomorrow = addDays(day, 1)
  data.reminders.push(reminder({ id: 'pill', title: 'Pill', time: '23:55', repeat: 'once', category: 'medication' }))
  setOutcome(data, 'pill', day, { snoozedUntil: localDate(tomorrow, '00:05').toISOString() })
  const pills = (key) => careForDay(data, 'p', key).length
  assert.equal(pills(tomorrow), 1)
  data.reminders[0].date = addDays(day, 7)
  assert.equal(pills(tomorrow), 0)
  assert.equal(pills(addDays(day, 7)), 1)
})

test('snooze adds time to the later of now and the time already shown', () => {
  const now = localDate(day, '10:00').getTime()
  assert.equal(snoozeUntil(undefined, day, '12:00', 10, now).getTime(), localDate(day, '12:10').getTime())
  assert.equal(snoozeUntil(undefined, day, '08:00', 30, now).getTime(), localDate(day, '10:30').getTime())
  assert.equal(snoozeUntil({ snoozedUntil: localDate(day, '11:00').toISOString() }, day, '08:00', 10, now).getTime(), localDate(day, '11:10').getTime())
})

test('skip, move and status labels', () => {
  const data = withPet()
  data.reminders.push(reminder())
  setOutcome(data, 'r', day, { skipped: true })
  const [row] = careForDay(data, 'p', day)
  assert.equal(rowStatus(row, day, localDate(day, '09:00')), 'skipped')
  setOutcome(data, 'r', day, { skipped: undefined })
  assert.equal(rowStatus(careForDay(data, 'p', day)[0], day, localDate(day, '09:00')), 'overdue')
  assert.equal(rowStatus(careForDay(data, 'p', day)[0], day, localDate(day, '08:00')), 'upcoming')
  setOutcome(data, 'r', day, { snoozedUntil: localDate(addDays(day, 2), '15:00').toISOString(), moved: true })
  const moved = careForDay(data, 'p', addDays(day, 2)).find((item) => item.originalDay === day)
  assert.equal(moved.moved, true)
  assert.equal(moved.snoozed, false)
})

test('editing one occurrence keeps the series and history intact', () => {
  const data = withPet()
  data.reminders.push(reminder({ date: addDays(day, -5) }))
  setOutcome(data, 'r', addDays(day, -1), { done: true })
  editOccurrence(data, 'r', day, { ...reminder(), title: 'Long walk', time: '17:00' }, 'one-off')
  const today = careForDay(data, 'p', day)
  assert.deepEqual(today.map((row) => [row.reminder.title, row.time]), [['Long walk', '17:00']])
  assert.equal(careForDay(data, 'p', addDays(day, 1))[0].reminder.title, 'Walk')
  assert.equal(careForDay(data, 'p', addDays(day, -1))[0].done, true)
})

test('editing this and future occurrences preserves earlier completion records', () => {
  const data = withPet()
  data.reminders.push(reminder({ date: addDays(day, -10) }))
  setOutcome(data, 'r', addDays(day, -2), { done: true })
  setOutcome(data, 'r', addDays(day, 3), { skipped: true })
  const newId = editFuture(data, 'r', day, { ...reminder(), time: '09:15' }, 'r2')
  assert.equal(newId, 'r2')
  assert.equal(data.reminders.find((item) => item.id === 'r').until, addDays(day, -1))
  assert.equal(careForDay(data, 'p', addDays(day, -2))[0].done, true)
  assert.equal(careForDay(data, 'p', addDays(day, -2))[0].time, '08:30')
  assert.deepEqual(careForDay(data, 'p', day).map((row) => [row.reminder.id, row.time]), [['r2', '09:15']])
  assert.equal(careForDay(data, 'p', addDays(day, 3))[0].skipped, true, 'later records move with the new series')
})

test('duplicate reminders are detected only when they overlap', () => {
  const data = withPet()
  data.reminders.push(reminder({ repeat: 'weekly', days: [1] }))
  assert.ok(findDuplicate(data, reminder({ id: 'x', title: ' walk ', repeat: 'once', date: '2026-12-28' })))
  assert.equal(findDuplicate(data, reminder({ id: 'x', repeat: 'once', date: '2026-12-29' })), undefined)
  assert.equal(findDuplicate(data, reminder({ id: 'x', time: '09:00' })), undefined)
  assert.equal(findDuplicate(data, reminder(), 'r'), undefined, 'a reminder never duplicates itself')
})

test('removing a pet only removes its own records and picks a visible active pet', () => {
  const data = demoData(day)
  data.pets.push({ id: 'old', name: 'Old', archived: true }, { id: 'luna', name: 'Luna' })
  data.reminders.push(reminder({ id: 'luna-meal', petId: 'luna' }))
  data.entries.push({ id: 'luna-weight', petId: 'luna', kind: 'weight', date: day, weight: 4 })
  data.expenses.push({ id: 'luna-food', petId: 'luna', date: day, category: 'food', amount: 3 })
  removePet(data, 'milo')
  assert.equal(data.activePetId, 'luna')
  assert.deepEqual(data.reminders.map((item) => item.id), ['luna-meal'])
  assert.deepEqual(data.entries.map((item) => item.id), ['luna-weight'])
  assert.deepEqual(data.expenses.map((item) => item.id), ['luna-food'])
  assert.deepEqual(data.memories, [])
  assert.deepEqual(Object.keys(data.outcomes), [])
})

test('deleting a vet entry removes its linked reminder and expense', () => {
  const data = withPet()
  data.reminders.push(reminder({ id: 'follow', repeat: 'once' }))
  data.entries.push({ id: 'v', petId: 'p', kind: 'vet', date: day, followUpReminderId: 'follow' })
  data.expenses.push({ id: 'x', petId: 'p', date: day, category: 'vet', amount: 50, entryId: 'v' })
  removeEntry(data, 'v')
  assert.deepEqual([data.entries, data.reminders, data.expenses], [[], [], []])
})

test('archived pets are left out of all-pets views', () => {
  const data = withPet()
  data.pets.push({ id: 'q', name: 'Quill', archived: true })
  data.reminders.push(reminder(), reminder({ id: 'r2', petId: 'q' }))
  assert.equal(careForDay(data, null, day).length, 1)
  assert.equal(careForDay(data, 'q', day).length, 1, 'the pet itself still shows its records')
})

test('weights convert between units without losing precision', () => {
  assert.equal(formatWeight(28.4, 'kg'), '28.4 kg')
  assert.equal(formatWeight(28.4, 'lb'), '62.6 lb')
  assert.equal(dateKey(localDate(day, '23:59')), day)
})
