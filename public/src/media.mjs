// Photos live in IndexedDB as Blobs, not in localStorage.
const DB = 'pawpal-media'
const STORE = 'photos'
const urls = new Map()
let opening

function db() {
  opening ??= new Promise((resolve, reject) => {
    const request = indexedDB.open(DB, 1)
    request.onupgradeneeded = () => request.result.createObjectStore(STORE)
    request.onsuccess = () => resolve(request.result)
    request.onerror = () => { opening = null; reject(request.error) }
  })
  return opening
}

async function run(mode, work) {
  const database = await db()
  return new Promise((resolve, reject) => {
    const tx = database.transaction(STORE, mode)
    const request = work(tx.objectStore(STORE))
    tx.oncomplete = () => resolve(request?.result)
    tx.onerror = tx.onabort = () => reject(tx.error ?? new Error('Photo storage failed'))
  })
}

export const putPhoto = (id, blob) => run('readwrite', (store) => store.put(blob, id))
export const getPhoto = (id) => run('readonly', (store) => store.get(id))
export const photoKeys = () => run('readonly', (store) => store.getAllKeys())
export async function deletePhoto(id) {
  if (!id) return
  if (urls.has(id)) { URL.revokeObjectURL(urls.get(id)); urls.delete(id) }
  await run('readwrite', (store) => store.delete(id))
}

export async function photoURL(id) {
  if (urls.has(id)) return urls.get(id)
  const blob = await getPhoto(id)
  if (!blob) return null
  const url = URL.createObjectURL(blob)
  urls.set(id, url)
  return url
}

// Fills every <img data-photo="id"> in `root`. Missing photos leave the illustration underneath visible.
export async function hydratePhotos(root) {
  for (const img of root.querySelectorAll('img[data-photo]')) {
    try {
      const url = await photoURL(img.dataset.photo)
      if (url && img.isConnected) {
        img.onload = () => img.classList.add('loaded')
        img.src = url
      }
    } catch { /* storage blocked: keep the illustration */ }
  }
}

export async function loadImage(file) {
  if (!file.type.startsWith('image/')) throw new Error('Choose an image file (JPEG, PNG, WebP or HEIC converted by your device).')
  if (file.size > 25_000_000) throw new Error('This image is larger than 25 MB. Choose a smaller one.')
  try {
    return await createImageBitmap(file)
  } catch {
    throw new Error('This image could not be opened. Try a JPEG or PNG.')
  }
}

// Square crop: zoom >= 1, x and y from 0 to 1 pick which part of the overflow stays.
export function drawCrop(canvas, image, { zoom = 1, x = 0.5, y = 0.5 } = {}) {
  const size = canvas.width
  const side = Math.min(image.width, image.height) / zoom
  const sx = (image.width - side) * x
  const sy = (image.height - side) * y
  const ctx = canvas.getContext('2d')
  ctx.clearRect(0, 0, size, size)
  ctx.drawImage(image, sx, sy, side, side, 0, 0, size, size)
}

export async function cropToBlob(image, crop, size = 720) {
  const canvas = document.createElement('canvas')
  canvas.width = canvas.height = size
  drawCrop(canvas, image, crop)
  const blob = await new Promise((resolve) => canvas.toBlob(resolve, 'image/webp', 0.82))
  if (blob?.type === 'image/webp') return blob
  return new Promise((resolve) => canvas.toBlob(resolve, 'image/jpeg', 0.85))
}

export const blobToDataURL = (blob) => new Promise((resolve, reject) => {
  const reader = new FileReader()
  reader.onload = () => resolve(reader.result)
  reader.onerror = () => reject(reader.error)
  reader.readAsDataURL(blob)
})

export const dataURLToBlob = async (url) => (await fetch(url)).blob()

export async function storageInfo() {
  const estimate = await navigator.storage?.estimate?.().catch(() => null)
  const persisted = await navigator.storage?.persisted?.().catch(() => false)
  return { usage: estimate?.usage ?? null, quota: estimate?.quota ?? null, persisted: Boolean(persisted) }
}
