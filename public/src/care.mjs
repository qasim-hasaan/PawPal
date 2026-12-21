// Care rules: dates, recurrence, occurrences and their outcomes. No browser APIs, so it is testable.

export const categories = {
  meal: { label: 'Feeding', icon: 'meal', tone: 'peach' },
  water: { label: 'Water', icon: 'water', tone: 'mint' },
  walk: { label: 'Walking', icon: 'walk', tone: 'mint' },
  exercise: { label: 'Exercise', icon: 'exercise', tone: 'mint' },
  grooming: { label: 'Grooming', icon: 'grooming', tone: 'butter' },
  medication: { label: 'Medication', icon: 'medication', tone: 'lilac' },
  vaccine: { label: 'Vaccination', icon: 'vaccine', tone: 'lilac' },
  vet: { label: 'Vet appointment', icon: 'vet', tone: 'lilac' },
  training: { label: 'Training', icon: 'training', tone: 'butter' },
  play: { label: 'Playtime', icon: 'play', tone: 'peach' },
  health: { label: 'Health check', icon: 'health', tone: 'lilac' },
  other: { label: 'Other', icon: 'other', tone: 'paper' },
}

export const repeats = { once: 'Does not repeat', daily: 'Every day', weekly: 'Selected weekdays', interval: 'Every few days', monthly: 'Every month' }

const pad = (value) => String(value).padStart(2, '0')
export const dateKey = (date = new Date()) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`

export function localDate(key, time = '12:00') {
  const [year, month, day] = key.split('-').map(Number)
  const [hour, minute] = time.split(':').map(Number)
  return new Date(year, month - 1, day, hour, minute)
}

export const clockTime = (date) => `${pad(date.getHours())}:${pad(date.getMinutes())}`
export const isDateKey = (value) => typeof value === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(value)
export const isTime = (value) => typeof value === 'string' && /^\d{2}:\d{2}$/.test(value)

export function addDays(key, days) {
  const date = localDate(key)
  date.setDate(date.getDate() + days)
  return dateKey(date)
}

const utc = (key) => { const [y, m, d] = key.split('-').map(Number); return Date.UTC(y, m - 1, d) }
export const diffDays = (from, to) => Math.round((utc(to) - utc(from)) / 86_400_000)
export const weekday = (key) => localDate(key).getDay()
export const daysInMonth = (year, month) => new Date(year, month, 0).getDate()

export function weekStart(key, first = 1) {
  return addDays(key, -((weekday(key) - first + 7) % 7))
}

export const monthStart = (key) => `${key.slice(0, 8)}01`

export function addMonths(key, months) {
  const [y, m, d] = key.split('-').map(Number)
  const index = y * 12 + (m - 1) + months
  const year = Math.floor(index / 12)
  const month = index % 12 + 1
  return `${year}-${pad(month)}-${pad(Math.min(d, daysInMonth(year, month)))}`
}

export function occursOn(reminder, day) {
  if (day < reminder.date || (reminder.until && day > reminder.until)) return false
  switch (reminder.repeat) {
    case 'daily': return true
    case 'interval': return diffDays(reminder.date, day) % Math.max(1, reminder.every || 1) === 0
    case 'weekly': return (reminder.days?.length ? reminder.days : [weekday(reminder.date)]).includes(weekday(day))
    case 'monthly': {
      const [y, m, d] = day.split('-').map(Number)
      const wanted = Number(reminder.date.slice(8))
      return d === Math.min(wanted, daysInMonth(y, m))
    }
    default: return day === reminder.date
  }
}

// The next days a reminder happens, starting at `from`. Stops after `limit` days of searching.
export function occurrences(reminder, from, count = 1, limit = 400) {
  const days = []
  let day = from < reminder.date ? reminder.date : from
  for (let i = 0; i < limit && days.length < count; i++, day = addDays(day, 1)) {
    if (reminder.until && day > reminder.until) break
    if (occursOn(reminder, day)) days.push(day)
  }
  return days
}

const activePets = (data) => new Set(data.pets.filter((pet) => !pet.archived).map((pet) => pet.id))

// One row per occurrence shown on `day`. petId null means every pet that is not archived.
export function careForDay(data, petId, day) {
  const visible = petId ? null : activePets(data)
  const rows = []
  for (const reminder of data.reminders) {
    if (petId ? reminder.petId !== petId : !visible.has(reminder.petId)) continue
    const outcomes = data.outcomes[reminder.id] ?? {}
    const addOccurrence = (originalDay, outcome = {}) => {
      if (outcome.replaced) return
      const later = outcome.snoozedUntil && new Date(outcome.snoozedUntil)
      const shownDay = later ? dateKey(later) : originalDay
      if (shownDay === day) rows.push({
        reminder, originalDay, done: Boolean(outcome.done), skipped: Boolean(outcome.skipped),
        snoozed: Boolean(later) && !outcome.moved, moved: Boolean(later && outcome.moved),
        time: later ? clockTime(later) : reminder.time,
      })
    }
    if (occursOn(reminder, day)) addOccurrence(day, outcomes[day])
    for (const [originalDay, outcome] of Object.entries(outcomes)) {
      if (originalDay !== day && outcome.snoozedUntil && occursOn(reminder, originalDay)) addOccurrence(originalDay, outcome)
    }
  }
  return rows.sort((a, b) => a.time.localeCompare(b.time) || a.reminder.title.localeCompare(b.reminder.title))
}

export function rowStatus(row, day, now = new Date()) {
  if (row.done) return 'done'
  if (row.skipped) return 'skipped'
  return localDate(day, row.time) < now ? 'overdue' : 'upcoming'
}

// Snoozing adds time to whichever is later: now, or the time already shown.
export function snoozeUntil(outcome, day, time, minutes, now = Date.now()) {
  const scheduled = outcome?.snoozedUntil ? new Date(outcome.snoozedUntil) : localDate(day, time)
  return new Date(Math.max(now, scheduled.getTime()) + minutes * 60_000)
}

export function setOutcome(data, reminderId, day, change) {
  const outcomes = data.outcomes[reminderId] ??= {}
  const next = { ...outcomes[day], ...change }
  for (const key of Object.keys(next)) if (next[key] === undefined || next[key] === false) delete next[key]
  if (Object.keys(next).length) outcomes[day] = next
  else delete outcomes[day]
}

// Edit one occurrence: hide it from the series and add a one-time copy with the changes.
export function editOccurrence(data, id, day, next, newId) {
  const done = data.outcomes[id]?.[day]?.done
  setOutcome(data, id, day, { replaced: newId, snoozedUntil: undefined, moved: undefined })
  data.reminders.push({ ...next, id: newId, repeat: 'once', days: [], every: 1, until: '', fromSeries: id })
  if (done) setOutcome(data, newId, next.date, { done: true })
}

// Edit this and later occurrences: end the old series the day before and start a new one.
// Records before `fromDay` stay with the old series; later ones move with the new series.
export function editFuture(data, id, fromDay, next, newId) {
  const old = data.reminders.find((item) => item.id === id)
  if (!old || fromDay <= old.date) {
    data.reminders = data.reminders.map((item) => item.id === id ? { ...next, id } : item)
    return id
  }
  const outcomes = data.outcomes[id] ?? {}
  const moved = {}
  for (const [day, outcome] of Object.entries(outcomes)) {
    if (day >= fromDay) { moved[day] = outcome; delete outcomes[day] }
  }
  old.until = addDays(fromDay, -1)
  data.reminders.push({ ...next, id: newId, date: next.date < fromDay ? fromDay : next.date })
  if (Object.keys(moved).length) data.outcomes[newId] = moved
  return newId
}

// Another reminder for the same pet, with the same name and time, on a shared day in the next 60 days.
export function findDuplicate(data, candidate, ignoreId) {
  const title = candidate.title.trim().toLowerCase()
  const days = occurrences(candidate, candidate.date, 60, 400).filter((day) => diffDays(candidate.date, day) <= 60)
  return data.reminders.find((item) => item.id !== ignoreId && item.petId === candidate.petId
    && item.time === candidate.time && item.title.trim().toLowerCase() === title
    && days.some((day) => occursOn(item, day)))
}

export function removeReminder(data, id) {
  data.reminders = data.reminders.filter((item) => item.id !== id)
  delete data.outcomes[id]
}

export function removeEntry(data, id) {
  const entry = data.entries.find((item) => item.id === id)
  if (entry?.followUpReminderId) removeReminder(data, entry.followUpReminderId)
  data.entries = data.entries.filter((item) => item.id !== id)
  data.expenses = data.expenses.filter((item) => item.entryId !== id)
}

export function removePet(data, id) {
  for (const reminder of data.reminders.filter((item) => item.petId === id)) removeReminder(data, reminder.id)
  data.pets = data.pets.filter((pet) => pet.id !== id)
  data.entries = data.entries.filter((entry) => entry.petId !== id)
  data.expenses = data.expenses.filter((item) => item.petId !== id)
  data.memories = data.memories.filter((item) => item.petId !== id)
  if (data.activePetId === id) data.activePetId = data.pets.find((pet) => !pet.archived)?.id ?? null
}

export function defaultSettings() {
  return {
    name: '', theme: 'system', dateFormat: 'mdy', clock: '12', unit: 'kg', currency: 'USD', weekStart: 1,
    motion: 'system', collapseDone: false, onboarded: false,
    notify: { overdue: true, upcoming: true, vaccines: true, milestones: true },
  }
}

export function emptyData() {
  return { version: 2, settings: defaultSettings(), activePetId: null, pets: [], reminders: [], outcomes: {}, entries: [], expenses: [], memories: [], inbox: { read: {} } }
}

export function demoData(today = dateKey()) {
  const day = (offset) => addDays(today, offset)
  const data = emptyData()
  data.settings.onboarded = true
  data.settings.name = 'friend'
  data.activePetId = 'milo'
  data.pets = [{
    id: 'milo', name: 'Milo', species: 'Dog', breed: 'Golden retriever', sample: true, sex: 'male',
    color: 'Golden', birthday: addMonths(day(9), -12 * 4), adoption: addMonths(day(-40), -12 * 3),
    traits: 'Gentle, nosy, terrified of the vacuum', favorites: 'Lake swims, tennis balls, carrots',
  }]
  data.reminders = [
    { id: 'breakfast', title: 'Breakfast', petId: 'milo', date: day(-30), time: '07:00', repeat: 'daily', category: 'meal', notes: '1 cup of kibble.' },
    { id: 'walk', title: 'Morning walk', petId: 'milo', date: day(-30), time: '08:30', repeat: 'daily', category: 'walk', notes: 'Bring a water bottle for Milo.' },
    { id: 'water', title: 'Fresh water', petId: 'milo', date: day(-30), time: '12:00', repeat: 'daily', category: 'water', notes: '' },
    { id: 'dinner', title: 'Dinner', petId: 'milo', date: day(-30), time: '18:00', repeat: 'daily', category: 'meal', notes: '' },
    { id: 'brush', title: 'Brush coat', petId: 'milo', date: day(-30), time: '19:30', repeat: 'weekly', days: [1, 4], category: 'grooming', notes: '' },
    { id: 'heartworm', title: 'Heartworm chew', petId: 'milo', date: day(-3), time: '09:00', repeat: 'monthly', category: 'medication', notes: 'As prescribed by the vet.' },
    { id: 'checkup', title: 'Annual check-up', petId: 'milo', date: day(9), time: '10:30', repeat: 'once', category: 'vet', notes: 'Bring vaccination card.' },
  ]
  for (let offset = -6; offset <= 0; offset++) {
    for (const id of ['breakfast', 'walk', 'water', 'dinner']) {
      if (offset === 0 && id !== 'breakfast') continue
      if ((offset === -4 && id === 'walk') || (offset === -2 && id === 'water')) continue
      setOutcome(data, id, day(offset), { done: true })
    }
  }
  data.entries = [
    { id: 'w1', petId: 'milo', kind: 'weight', date: day(-120), weight: 27.2, notes: '' },
    { id: 'w2', petId: 'milo', kind: 'weight', date: day(-88), weight: 27.6, notes: '' },
    { id: 'w3', petId: 'milo', kind: 'weight', date: day(-57), weight: 27.9, notes: '' },
    { id: 'w4', petId: 'milo', kind: 'weight', date: day(-30), weight: 28.1, notes: '' },
    { id: 'w5', petId: 'milo', kind: 'weight', date: day(-14), weight: 28, notes: '' },
    { id: 'w6', petId: 'milo', kind: 'weight', date: day(-2), weight: 28.4, notes: 'After a long weekend of treats.' },
    { id: 'v1', petId: 'milo', kind: 'vet', date: day(-45), clinic: 'Sample clinic', vet: 'Dr. Example', reason: 'Itchy ear', notes: 'Ear cleaned. Owner to check again in a month.' },
    { id: 'x1', petId: 'milo', kind: 'vaccine', date: day(-345), vaccine: 'Rabies', clinic: 'Sample clinic', nextDue: day(20), notes: '' },
    { id: 'm1', petId: 'milo', kind: 'mood', date: day(-1), level: 'great', notes: 'Zoomies after the bath.' },
    { id: 'e1', petId: 'milo', kind: 'exercise', date: day(-1), minutes: 45, notes: 'Long walk by the lake.' },
  ]
  data.expenses = [
    { id: 'ex1', petId: 'milo', date: day(-5), category: 'food', amount: 54, notes: 'Kibble, 12 kg bag' },
    { id: 'ex2', petId: 'milo', date: day(-20), category: 'grooming', amount: 35, notes: 'Bath and nail trim' },
    { id: 'ex3', petId: 'milo', date: day(-45), category: 'vet', amount: 80, notes: 'Ear check', entryId: 'v1' },
  ]
  data.memories = [
    { id: 'mem1', petId: 'milo', date: day(-30), title: 'First swim at the lake', notes: 'He refused to come out for twenty minutes.' },
    { id: 'mem2', petId: 'milo', date: day(-75), title: 'Learned to shake hands', notes: 'Only for carrots.' },
  ]
  return data
}
