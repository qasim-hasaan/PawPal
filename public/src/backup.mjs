// Backup files: build, check and summarise. Reading and writing photos is done by the caller.
import { defaultSettings } from './care.mjs'
import { migrateV1, validateData } from './storage.mjs'

export const BACKUP_FORMAT = 1
const MAX_PHOTO_CHARS = 8_000_000

export function buildBackup(data, photos = {}, now = new Date()) {
  return { app: 'PawPal', format: BACKUP_FORMAT, exportedAt: now.toISOString(), data, photos }
}

// Returns { data, photos, summary } or throws an Error whose message explains what is wrong.
export function readBackup(text) {
  let file
  try {
    file = JSON.parse(text)
  } catch {
    throw new Error('This file is not a PawPal backup: it is not valid JSON.')
  }
  if (file?.app !== 'PawPal') throw new Error('This file is not a PawPal backup.')
  if (file.format !== BACKUP_FORMAT) throw new Error(`This backup uses format ${file.format}, which this version of PawPal cannot read.`)
  let data = file.data
  if (data?.version === 1) data = migrateV1(data)
  if (data && typeof data === 'object') {
    data.settings = { ...defaultSettings(), ...data.settings, notify: { ...defaultSettings().notify, ...data.settings?.notify } }
    data.inbox ??= { read: {} }
  }
  const problem = validateData(data)
  if (problem) throw new Error(`The backup is incomplete or damaged. ${problem}`)
  const photos = file.photos ?? {}
  if (typeof photos !== 'object' || Array.isArray(photos)) throw new Error('The photos in this backup are damaged.')
  for (const [id, value] of Object.entries(photos)) {
    if (typeof value !== 'string' || !/^data:image\/(webp|jpeg|png);base64,/.test(value) || value.length > MAX_PHOTO_CHARS) {
      throw new Error(`Photo ${id} in this backup is damaged or too large.`)
    }
  }
  const referenced = photoIds(data)
  const missing = [...referenced].filter((id) => !photos[id])
  return {
    data, photos,
    summary: {
      exportedAt: file.exportedAt, pets: data.pets.length, reminders: data.reminders.length, entries: data.entries.length,
      expenses: data.expenses.length, memories: data.memories.length, photos: Object.keys(photos).length, missingPhotos: missing.length,
      petNames: data.pets.map((pet) => pet.name),
    },
  }
}

export function photoIds(data) {
  return new Set([...data.pets.map((pet) => pet.photoId), ...data.memories.map((memory) => memory.photoId)].filter(Boolean))
}
