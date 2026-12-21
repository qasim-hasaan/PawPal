// Persistence: one JSON value per mode in localStorage, plus migration and validation.
import { categories, defaultSettings, isDateKey, isTime, weekday } from './care.mjs'

export const keys = { real: 'pawpal:care:v2', legacy: 'pawpal:care:v1', demo: 'pawpal:demo:v2', mode: 'pawpal:mode' }
const repeatsAllowed = new Set(['once', 'daily', 'weekly', 'interval', 'monthly'])
export const entryKinds = new Set(['weight', 'meal', 'water', 'exercise', 'mood', 'appetite', 'grooming', 'note', 'vet', 'vaccine', 'medication'])
export const expenseCategories = { food: 'Food', vet: 'Vet visits', grooming: 'Grooming', medication: 'Medication', accessories: 'Accessories', other: 'Other' }

// Returns the first problem found, or null when the data is usable.
export function validateData(data) {
  if (!data || typeof data !== 'object') return 'The file does not contain PawPal data.'
  if (data.version !== 2) return `Unsupported data version: ${data.version ?? 'none'}.`
  for (const list of ['pets', 'reminders', 'entries', 'expenses', 'memories']) {
    if (!Array.isArray(data[list])) return `The ${list} list is missing.`
    if (data[list].some((item) => !item || typeof item.id !== 'string' || !item.id)) return `An item in ${list} has no id.`
    if (new Set(data[list].map((item) => item.id)).size !== data[list].length) return `Two items in ${list} share an id.`
  }
  if (!data.outcomes || typeof data.outcomes !== 'object' || Array.isArray(data.outcomes)) return 'Task history is missing.'
  if (!data.settings || typeof data.settings !== 'object') return 'Settings are missing.'
  const petIds = new Set(data.pets.map((pet) => pet.id))
  for (const pet of data.pets) if (typeof pet.name !== 'string' || !pet.name.trim()) return 'A pet has no name.'
  for (const item of data.reminders) {
    if (!petIds.has(item.petId)) return `Reminder "${item.title}" belongs to a pet that does not exist.`
    if (typeof item.title !== 'string' || !isDateKey(item.date) || !isTime(item.time)) return `Reminder "${item.title}" has an invalid date or time.`
    if (!repeatsAllowed.has(item.repeat) || !categories[item.category]) return `Reminder "${item.title}" has an unknown repeat or category.`
    if (item.until && !isDateKey(item.until)) return `Reminder "${item.title}" has an invalid end date.`
  }
  for (const item of [...data.entries, ...data.expenses, ...data.memories]) {
    if (!petIds.has(item.petId)) return 'A record belongs to a pet that does not exist.'
    if (!isDateKey(item.date)) return 'A record has an invalid date.'
  }
  for (const entry of data.entries) {
    if (!entryKinds.has(entry.kind)) return `Unknown journal entry type: ${entry.kind}.`
    if (entry.kind === 'weight' && !(Number.isFinite(entry.weight) && entry.weight > 0)) return 'A weight entry has no valid weight.'
  }
  for (const expense of data.expenses) {
    if (!Number.isFinite(expense.amount) || expense.amount < 0 || !expenseCategories[expense.category]) return 'An expense has an invalid amount or category.'
  }
  if (data.activePetId !== null && data.activePetId !== undefined && !petIds.has(data.activePetId)) return 'The active pet does not exist.'
  return null
}

// Version 1 (the first release) to version 2. Keeps every id, date and record as it was.
export function migrateV1(old) {
  if (old?.version !== 1 || !Array.isArray(old.pets) || !Array.isArray(old.reminders)
      || !Array.isArray(old.entries) || !old.outcomes || typeof old.outcomes !== 'object') {
    throw new Error('Unsupported PawPal data')
  }
  return {
    version: 2,
    settings: { ...defaultSettings(), onboarded: true },
    activePetId: old.activePetId ?? null,
    pets: old.pets.map((pet) => ({ ...pet })),
    reminders: old.reminders.map((item) => item.repeat === 'weekly' ? { ...item, days: [weekday(item.date)] } : { ...item }),
    outcomes: structuredClone(old.outcomes),
    entries: old.entries.map((entry) => ({ ...entry })),
    expenses: [],
    memories: [],
    inbox: { read: {} },
  }
}

function parse(text) {
  const data = JSON.parse(text)
  data.settings = { ...defaultSettings(), ...data.settings, notify: { ...defaultSettings().notify, ...data.settings?.notify } }
  data.inbox ??= { read: {} }
  const problem = validateData(data)
  if (problem) throw new Error(problem)
  return data
}

// Returns { data, migrated } or { data: null } when nothing is saved. Throws on unreadable data.
export function loadCare(storage = localStorage, key = keys.real) {
  const saved = storage.getItem(key)
  if (saved !== null) return { data: parse(saved), migrated: false }
  if (key === keys.real) {
    const legacy = storage.getItem(keys.legacy)
    if (legacy !== null) {
      const data = migrateV1(JSON.parse(legacy))
      const problem = validateData(data)
      if (problem) throw new Error(problem)
      return { data, migrated: true }
    }
  }
  return { data: null, migrated: false }
}

export function saveCare(data, storage = localStorage, key = keys.real) {
  storage.setItem(key, JSON.stringify(data))
}

// Keeps unreadable data under a new key before starting fresh, so nothing is lost.
export function setAsideUnreadable(storage = localStorage, key = keys.real) {
  const raw = storage.getItem(key)
  if (raw === null) return null
  const copy = `${key}:unreadable:${Date.now()}`
  storage.setItem(copy, raw)
  storage.removeItem(key)
  return copy
}
