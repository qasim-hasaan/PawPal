// Summaries computed only from stored records: weights, care stats, notifications, dates, search.
import { addDays, careForDay, categories, diffDays, localDate, monthStart, occurrences, rowStatus, weekStart } from './care.mjs'
import { formatDate, formatTime, formatWeight, relativeDay } from './format.mjs'
import { expenseCategories } from './storage.mjs'

// Weights oldest first. Entries on the same date keep the order they were added, so the last one is the latest.
export function weightSeries(data, petId) {
  return data.entries
    .map((entry, index) => ({ entry, index }))
    .filter(({ entry }) => entry.petId === petId && entry.kind === 'weight')
    .sort((a, b) => a.entry.date.localeCompare(b.entry.date) || a.index - b.index)
    .map(({ entry }) => ({ id: entry.id, date: entry.date, kg: entry.weight }))
}

export const ranges = { 7: '7 days', 30: '30 days', 90: '90 days', 365: '1 year', all: 'All' }
export function inRange(series, range, today) {
  if (range === 'all') return series
  const from = addDays(today, -Number(range) + 1)
  return series.filter((point) => point.date >= from && point.date <= today)
}

export function weightSummary(series) {
  const latest = series.at(-1)
  const previous = series.at(-2)
  return { latest, previous, change: latest && previous ? Number((latest.kg - previous.kg).toFixed(3)) : null }
}

// Counts occurrences between two dates (inclusive). Only days up to `today` count as due.
export function careStats(data, petId, from, to, today) {
  const stats = { due: 0, done: 0, skipped: 0, byCategory: {}, activeDays: 0, perfectDays: 0 }
  for (let day = from; day <= to && day <= today; day = addDays(day, 1)) {
    const rows = careForDay(data, petId, day)
    const done = rows.filter((row) => row.done)
    const due = rows.filter((row) => !row.skipped)
    stats.due += due.length
    stats.done += done.length
    stats.skipped += rows.length - due.length
    if (done.length || data.entries.some((entry) => entry.date === day && (!petId || entry.petId === petId))) stats.activeDays++
    if (due.length && done.length === due.length) stats.perfectDays++
    for (const row of done) stats.byCategory[row.reminder.category] = (stats.byCategory[row.reminder.category] ?? 0) + 1
  }
  stats.rate = stats.due ? stats.done / stats.due : null
  return stats
}

export function weeklyRates(data, petId, today, weeks = 8, first = 1) {
  const current = weekStart(today, first)
  return Array.from({ length: weeks }, (_, index) => {
    const start = addDays(current, -7 * (weeks - 1 - index))
    return { start, ...careStats(data, petId, start, addDays(start, 6), today) }
  })
}

// Days in a row (ending yesterday, or today if all done) on which every due task was done.
export function consistency(data, petId, today) {
  let count = 0
  const todayRows = careForDay(data, petId, today).filter((row) => !row.skipped)
  let day = todayRows.length && todayRows.every((row) => row.done) ? today : addDays(today, -1)
  for (let i = 0; i < 365; i++, day = addDays(day, -1)) {
    const rows = careForDay(data, petId, day).filter((row) => !row.skipped)
    if (!rows.length) { if (i > 60) break; continue }
    if (!rows.every((row) => row.done)) break
    count++
  }
  return count
}

const plural = (n, word, many = `${word}s`) => `${n} ${n === 1 ? word : many}`

// Plain sentences derived from records. Never health advice.
export function wellnessNotes(data, pet, today) {
  const notes = []
  const week = weekStart(today)
  const stats = careStats(data, pet.id, week, addDays(week, 6), today)
  const walks = (stats.byCategory.walk ?? 0) + data.entries.filter((entry) => entry.petId === pet.id && entry.kind === 'exercise' && entry.date >= week && entry.date <= today).length
  if (walks) notes.push(`${pet.name} has completed ${plural(walks, 'walk or exercise session', 'walks and exercise sessions')} this week.`)
  const series = weightSeries(data, pet.id)
  if (series.length) {
    const days = diffDays(series.at(-1).date, today)
    notes.push(days === 0 ? 'A weight was recorded today.' : `The last weight entry was ${plural(days, 'day')} ago.`)
  } else notes.push(`No weight has been recorded for ${pet.name} yet.`)
  const grooming = []
  for (let day = today; day <= addDays(week, 6); day = addDays(day, 1)) {
    grooming.push(...careForDay(data, pet.id, day).filter((row) => row.reminder.category === 'grooming' && !row.done))
  }
  if (grooming.length) notes.push(`${plural(grooming.length, 'grooming activity', 'grooming activities')} still scheduled this week.`)
  if (stats.rate !== null) notes.push(`${Math.round(stats.rate * 100)}% of this week’s tasks so far are done.`)
  return notes
}

// Vaccines due, vet follow-ups and appointments, birthdays and adoption anniversaries.
export function upcomingDates(data, petId, today, days = 30) {
  const end = addDays(today, days)
  const pets = data.pets.filter((pet) => !pet.archived && (!petId || pet.id === petId))
  const ids = new Set(pets.map((pet) => pet.id))
  const items = []
  for (const entry of data.entries) {
    if (ids.has(entry.petId) && entry.kind === 'vaccine' && entry.nextDue && entry.nextDue <= end && entry.nextDue >= addDays(today, -14)) {
      items.push({ id: `vaccine:${entry.id}`, date: entry.nextDue, icon: 'vaccine', petId: entry.petId, title: `${entry.vaccine || 'Vaccination'} due`, kind: 'vaccine', entryId: entry.id })
    }
  }
  for (const reminder of data.reminders) {
    if (!ids.has(reminder.petId) || !['vet', 'vaccine'].includes(reminder.category)) continue
    for (const date of occurrences(reminder, today, 3, days + 1)) {
      if (data.outcomes[reminder.id]?.[date]?.done || data.outcomes[reminder.id]?.[date]?.replaced) continue
      items.push({ id: `appt:${reminder.id}:${date}`, date, time: reminder.time, icon: categories[reminder.category].icon, petId: reminder.petId, title: reminder.title, kind: 'appointment', reminderId: reminder.id })
    }
  }
  for (const pet of pets) for (const milestone of nextMilestones(pet, today)) if (milestone.date <= end) items.push(milestone)
  return items.sort((a, b) => a.date.localeCompare(b.date) || (a.time ?? '').localeCompare(b.time ?? ''))
}

// The next birthday and adoption anniversary on or after today.
export function nextMilestones(pet, today) {
  const result = []
  for (const [field, word, icon] of [['birthday', 'birthday', 'gift'], ['adoption', 'adoption anniversary', 'star']]) {
    const start = pet[field]
    if (!start || start > today) continue
    const year = Number(today.slice(0, 4))
    for (const y of [year, year + 1]) {
      const date = anniversary(start, y)
      const years = y - Number(start.slice(0, 4))
      if (date >= today && years > 0) {
        result.push({ id: `${field}:${pet.id}:${y}`, date, icon, petId: pet.id, kind: 'milestone', title: `${pet.name}’s ${ordinalYears(years)} ${word}` })
        break
      }
    }
  }
  return result
}

// Every birthday and anniversary from the start date up to today, for the memories timeline.
export function pastMilestones(pet, today) {
  const result = []
  for (const [field, word, icon] of [['birthday', 'birthday', 'gift'], ['adoption', 'adoption anniversary', 'star']]) {
    const start = pet[field]
    if (!start || start > today) continue
    if (field === 'adoption') result.push({ id: `${field}:${pet.id}:start`, date: start, icon: 'heart', petId: pet.id, title: `${pet.name} came home`, milestone: true })
    for (let y = Number(start.slice(0, 4)) + 1; ; y++) {
      const date = anniversary(start, y)
      if (date > today) break
      result.push({ id: `${field}:${pet.id}:${y}`, date, icon, petId: pet.id, title: `${pet.name}’s ${ordinalYears(y - Number(start.slice(0, 4)))} ${word}`, milestone: true })
    }
  }
  return result
}

const anniversary = (start, year) => start.slice(5) === '02-29' && !(year % 4 === 0 && (year % 100 !== 0 || year % 400 === 0))
  ? `${year}-02-28` : `${year}${start.slice(4)}`
function ordinalYears(n) {
  const s = ['th', 'st', 'nd', 'rd']
  const v = n % 100
  return `${n}${s[(v - 20) % 10] || s[v] || s[0]}`
}

// In-app notifications. Ids are stable so read state survives re-computing them.
export function notifications(data, today, now = new Date()) {
  const settings = data.settings.notify
  const petName = Object.fromEntries(data.pets.map((pet) => [pet.id, pet.name]))
  const items = []
  if (settings.overdue || settings.upcoming) {
    for (const day of [addDays(today, -1), today]) {
      for (const row of careForDay(data, null, day)) {
        const status = rowStatus(row, day, now)
        if (status === 'overdue' && settings.overdue) {
          items.push({ id: `overdue:${row.reminder.id}:${row.originalDay}`, group: 'overdue', icon: 'clock', tone: 'peach', petId: row.reminder.petId, date: day,
            title: `${row.reminder.title} for ${petName[row.reminder.petId]}`, body: `Was due ${day === today ? '' : 'yesterday '}at ${formatTime(row.time)}.`, href: `#calendar/${day}` })
        } else if (status === 'upcoming' && day === today && settings.upcoming) {
          items.push({ id: `today:${row.reminder.id}:${row.originalDay}`, group: 'today', icon: categories[row.reminder.category].icon, tone: 'mint', petId: row.reminder.petId, date: day,
            title: `${row.reminder.title} for ${petName[row.reminder.petId]}`, body: `Today at ${formatTime(row.time)}.`, href: '#today' })
        }
      }
    }
  }
  for (const item of upcomingDates(data, null, today, 14)) {
    if (item.kind === 'vaccine' && !settings.vaccines) continue
    if (item.kind === 'milestone' && !settings.milestones) continue
    if (item.kind === 'appointment' && !settings.upcoming) continue
    if (item.kind === 'appointment' && item.date === today) continue
    items.push({ id: item.id, group: item.kind === 'milestone' ? 'milestones' : 'upcoming', icon: item.icon, tone: item.kind === 'milestone' ? 'butter' : 'lilac', petId: item.petId, date: item.date,
      title: item.kind === 'milestone' ? item.title : `${item.title} for ${petName[item.petId]}`,
      body: `${formatDate(item.date, 'long')}${item.time ? ` at ${formatTime(item.time)}` : ''} (${relativeDay(item.date, today)}).`,
      href: item.kind === 'vaccine' ? '#wellness' : item.kind === 'milestone' ? '#memories' : `#calendar/${item.date}` })
  }
  return items.map((item) => ({ ...item, read: Boolean(data.inbox.read[item.id]) }))
}

export function expenseSummary(data, petId, month) {
  const from = monthStart(month)
  const list = data.expenses.filter((item) => (!petId || item.petId === petId) && item.date.slice(0, 7) === from.slice(0, 7))
  const byCategory = Object.fromEntries(Object.keys(expenseCategories).map((key) => [key, 0]))
  for (const item of list) byCategory[item.category] += item.amount
  const total = list.reduce((sum, item) => sum + item.amount, 0)
  return { list: list.sort((a, b) => b.date.localeCompare(a.date)), byCategory, total: Math.round(total * 100) / 100 }
}

// Search across everything the user wrote. Results carry an action the app knows how to open.
export function search(data, query) {
  const q = query.trim().toLowerCase()
  if (!q) return []
  const has = (...values) => values.some((value) => typeof value === 'string' && value.toLowerCase().includes(q))
  const petName = Object.fromEntries(data.pets.map((pet) => [pet.id, pet.name]))
  const results = []
  for (const pet of data.pets) if (has(pet.name, pet.breed, pet.species, pet.traits, pet.favorites, pet.allergies, pet.medical, pet.microchip, pet.clinic)) {
    results.push({ group: 'Pets', icon: 'paw', title: pet.name, detail: [pet.breed || pet.species, pet.archived ? 'archived' : ''].filter(Boolean).join(', '), href: `#pet/${pet.id}` })
  }
  for (const item of data.reminders) if (has(item.title, item.notes, categories[item.category].label)) {
    results.push({ group: 'Reminders', icon: categories[item.category].icon, title: item.title, detail: `${petName[item.petId]}, ${formatTime(item.time)}`, action: 'reminder-edit', id: item.id })
  }
  for (const entry of data.entries) if (has(entry.notes, entry.clinic, entry.vet, entry.reason, entry.vaccine, entry.medication, entry.detail, entry.kind === 'weight' ? formatWeight(entry.weight) : '')) {
    results.push({ group: entry.kind === 'vet' ? 'Vet visits' : entry.kind === 'vaccine' ? 'Vaccinations' : 'Journal', icon: entry.kind === 'weight' ? 'weight' : entry.kind, title: entry.reason || entry.vaccine || entry.medication || entry.notes || entry.kind, detail: `${petName[entry.petId]}, ${formatDate(entry.date)}`, action: 'entry-edit', id: entry.id })
  }
  for (const memory of data.memories) if (has(memory.title, memory.notes)) {
    results.push({ group: 'Memories', icon: 'memories', title: memory.title, detail: `${petName[memory.petId]}, ${formatDate(memory.date)}`, action: 'memory-edit', id: memory.id })
  }
  for (const expense of data.expenses) if (has(expense.notes, expenseCategories[expense.category])) {
    results.push({ group: 'Expenses', icon: 'expenses', title: expense.notes || expenseCategories[expense.category], detail: `${petName[expense.petId]}, ${formatDate(expense.date)}`, action: 'expense-edit', id: expense.id })
  }
  return results.slice(0, 40)
}

export const isPast = (day, time, now = new Date()) => localDate(day, time) < now
