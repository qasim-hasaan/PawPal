export const categories = {
  walk: { label: 'Exercise', mark: '↗', color: 'mint' },
  meal: { label: 'Feeding', mark: '◈', color: 'peach' },
  health: { label: 'Health', mark: '+', color: 'lilac' },
  grooming: { label: 'Grooming', mark: '✦', color: 'mint' },
  other: { label: 'Other', mark: '·', color: 'peach' },
}

const pad = (value) => String(value).padStart(2, '0')
export const dateKey = (date = new Date()) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`

export function localDate(key, time = '12:00') {
  const [year, month, day] = key.split('-').map(Number)
  const [hour, minute] = time.split(':').map(Number)
  return new Date(year, month - 1, day, hour, minute)
}

export function addDays(key, days) {
  const date = localDate(key)
  date.setDate(date.getDate() + days)
  return dateKey(date)
}

export function weekStart(key) {
  const daysSinceMonday = (localDate(key).getDay() + 6) % 7
  return addDays(key, -daysSinceMonday)
}

export const formatDay = (key, options = { weekday: 'long', month: 'long', day: 'numeric' }) =>
  localDate(key).toLocaleDateString('en-US', options)

const clockTime = (date) => `${pad(date.getHours())}:${pad(date.getMinutes())}`
export const formatTime = (time) =>
  localDate('2025-01-01', time).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' })

export function occursOn(reminder, day) {
  if (day === reminder.date) return true
  if (day < reminder.date || reminder.repeat === 'once') return false
  return reminder.repeat === 'daily' || localDate(day).getDay() === localDate(reminder.date).getDay()
}

export function careForDay(data, petId, day) {
  const rows = []
  for (const reminder of data.reminders.filter((item) => item.petId === petId)) {
    const outcomes = data.outcomes[reminder.id] ?? {}
    const addOccurrence = (originalDay, outcome = {}) => {
      const later = outcome.snoozedUntil && new Date(outcome.snoozedUntil)
      const shownDay = later ? dateKey(later) : originalDay
      if (shownDay === day) rows.push({
        reminder, originalDay, done: Boolean(outcome.done),
        snoozed: Boolean(later), time: later ? clockTime(later) : reminder.time,
      })
    }
    if (occursOn(reminder, day)) addOccurrence(day, outcomes[day])
    for (const [originalDay, outcome] of Object.entries(outcomes)) {
      if (originalDay !== day && outcome.snoozedUntil && occursOn(reminder, originalDay)) addOccurrence(originalDay, outcome)
    }
  }
  return rows.sort((a, b) => a.time.localeCompare(b.time))
}

// Snoozing adds time to whichever is later: now, or the time already shown.
export function snoozeUntil(outcome, day, time, minutes, now = Date.now()) {
  const scheduled = outcome?.snoozedUntil ? new Date(outcome.snoozedUntil) : localDate(day, time)
  return new Date(Math.max(now, scheduled.getTime()) + minutes * 60_000)
}

export function setOutcome(data, reminderId, day, change) {
  const outcomes = data.outcomes[reminderId] ??= {}
  outcomes[day] = { ...outcomes[day], ...change }
}

export function removeReminder(data, id) {
  data.reminders = data.reminders.filter((item) => item.id !== id)
  delete data.outcomes[id]
}

export function removePet(data, id) {
  for (const reminder of data.reminders.filter((item) => item.petId === id)) {
    removeReminder(data, reminder.id)
  }
  data.pets = data.pets.filter((pet) => pet.id !== id)
  data.entries = data.entries.filter((entry) => entry.petId !== id)
  if (data.activePetId === id) data.activePetId = data.pets[0]?.id ?? null
}

export function demoData(today = dateKey()) {
  return {
    version: 1,
    activePetId: 'milo',
    pets: [{ id: 'milo', name: 'Milo', species: 'Dog', breed: 'Golden retriever', sample: true }],
    reminders: [
      { id: 'breakfast', title: 'Breakfast', petId: 'milo', date: today, time: '07:00', repeat: 'daily', category: 'meal', notes: '' },
      { id: 'walk', title: 'Morning walk', petId: 'milo', date: today, time: '08:30', repeat: 'daily', category: 'walk', notes: 'Bring a water bottle for Milo.' },
      { id: 'brush', title: 'Brush coat', petId: 'milo', date: today, time: '17:00', repeat: 'weekly', category: 'grooming', notes: '' },
    ],
    outcomes: { breakfast: { [today]: { done: true } } },
    entries: [
      { id: 'weight-old', petId: 'milo', kind: 'weight', date: addDays(today, -14), weight: 28, notes: '' },
      { id: 'weight-recent', petId: 'milo', kind: 'weight', date: addDays(today, -2), weight: 28.4, notes: '' },
    ],
  }
}
