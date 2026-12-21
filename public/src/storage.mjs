import { demoData } from './care.mjs'

const storageKey = 'pawpal:care:v1'

export function loadCare(storage = localStorage) {
  const saved = storage.getItem(storageKey)
  if (saved === null) return demoData()
  const data = JSON.parse(saved)
  if (data?.version !== 1 || !Array.isArray(data.pets) || !Array.isArray(data.reminders)
      || !Array.isArray(data.entries) || !data.outcomes || typeof data.outcomes !== 'object') {
    throw new Error('Unsupported PawPal data')
  }
  return data
}

export function saveCare(data, storage = localStorage) {
  storage.setItem(storageKey, JSON.stringify(data))
}
