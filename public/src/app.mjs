// Controller: state, routing, saving, dialogs and every user action.
import {
  addDays, addMonths, careForDay, categories, clockTime, dateKey, defaultSettings, demoData, editFuture, editOccurrence,
  emptyData, findDuplicate, isDateKey, localDate, removeEntry, removePet, removeReminder, rowStatus, setOutcome, snoozeUntil,
} from './care.mjs'
import { companion, drawPawPaths, icon } from './art.mjs'
import { buildBackup, photoIds, readBackup } from './backup.mjs'
import { describeSchedule, formatDate, formatTime, fromUnit, setPrefs } from './format.mjs'
import { notifications, search } from './insights.mjs'
import { blobToDataURL, cropToBlob, dataURLToBlob, deletePhoto, drawCrop, getPhoto, hydratePhotos, loadImage, putPhoto, storageInfo } from './media.mjs'
import { expenseCategories, keys, loadCare, saveCare, setAsideUnreadable, validateData } from './storage.mjs'
import { avatar, button, escape, options } from './ui.mjs'
import { calendarView } from './views/calendar.mjs'
import { entryForm, expenseForm, memoryForm, petForm, reminderForm } from './views/forms.mjs'
import { expensesView, inboxView, insightsView, memoriesView, settingsView } from './views/more.mjs'
import { onboardingView, routineChoices } from './views/onboarding.mjs'
import { petProfileView, petsView } from './views/pets.mjs'
import { todayView } from './views/today.mjs'
import { journalList, summaryView, wellnessView } from './views/wellness.mjs'

const VERSION = '2.0.0'
const root = document.documentElement
const $ = (selector, scope = document) => scope.querySelector(selector)
const main = $('main')
const nav = $('#navigation')
const topbar = $('#topbar-tools')
const banner = $('#banner')
const dialog = $('#editor')
const palette = $('#palette')
const toast = $('#status')
const storageError = $('#storage-error')
const tip = $('#chart-tip')

let mode = readMode()
let data = null
let loadError = ''
let today = dateKey()
let lastPage = ''
let beforeInbox = '#today' // where the bell returns to when pressed again
let opener = null
let openerKey = null
let onSubmit = null
let onInput = null
let toastTimer
let storage = { usage: null, quota: null, persisted: false }
const crops = new WeakMap()
const ui = {
  calendar: { view: 'week', day: today, pet: 'active', category: 'all' },
  wellness: { range: '90', kind: 'all', q: '' },
  expenseMonth: today,
  onboarding: { step: 0, draft: {}, ready: false },
  justDone: null,
  celebrate: false,
}

function readMode() {
  try { return localStorage.getItem(keys.mode) === 'demo' ? 'demo' : 'real' } catch { return 'real' }
}
const storeKey = () => mode === 'demo' ? keys.demo : keys.real
const newId = () => crypto.randomUUID?.() ?? Array.from(crypto.getRandomValues(new Uint32Array(4)), (n) => n.toString(36)).join('-')
const activePet = () => data?.pets.find((pet) => pet.id === data.activePetId && !pet.archived) ?? data?.pets.find((pet) => !pet.archived) ?? null
const visiblePets = () => data.pets.filter((pet) => !pet.archived)

function load() {
  loadError = ''
  try {
    const result = loadCare(localStorage, storeKey())
    if (result.data) {
      data = result.data
      if (result.migrated) {
        try { saveCare(data, localStorage, storeKey()) } catch { /* keep working in memory; the old copy is untouched */ }
      }
    } else if (mode === 'demo') {
      data = demoData()
      saveCare(data, localStorage, storeKey())
    } else data = emptyData()
  } catch (error) {
    data = null
    loadError = error?.message ?? 'Unknown problem'
  }
}

// ---------- saving ----------

function showStorageError(message) {
  storageError.hidden = false
  storageError.innerHTML = `${icon('warning')}<span>${escape(message)}</span>`
}

// Applies a change to a copy, saves it, and only then makes it the current data.
function commit(change, { message, undo = false, justDone = null } = {}) {
  const before = data
  const draft = structuredClone(data)
  change(draft)
  const problem = validateData(draft) // never write data that the next load would refuse
  if (problem) {
    showStorageError(`PawPal did not save this change: ${problem}`)
    return false
  }
  try {
    saveCare(draft, localStorage, storeKey())
  } catch (error) {
    const full = error?.name === 'QuotaExceededError'
    showStorageError(full ? 'PawPal could not save: this browser’s storage is full. Export a backup, then delete old photos or records.' : 'PawPal could not save this change. Check that this browser allows site storage.')
    return false
  }
  data = draft
  storageError.hidden = true
  ui.justDone = justDone
  render()
  ui.justDone = null
  if (message) notify(message, undo ? before : null)
  return true
}

function restore(snapshot) {
  try {
    saveCare(snapshot, localStorage, storeKey())
  } catch {
    showStorageError('PawPal could not undo because saving failed.')
    return
  }
  data = snapshot
  render()
  notify('Undone')
}

function notify(message, snapshot = null) {
  clearTimeout(toastTimer)
  toast.innerHTML = `<span>${escape(message)}</span>${snapshot ? '<button type="button" class="toast-undo" data-action="undo">Undo</button>' : ''}`
  toast._snapshot = snapshot
  toast.hidden = false
  toast.classList.remove('leaving')
  toastTimer = setTimeout(() => {
    toast.classList.add('leaving')
    toastTimer = setTimeout(() => { toast.hidden = true; toast._snapshot = null }, 220)
  }, snapshot ? 6000 : 3500)
}

// ---------- appearance ----------

const media = { dark: matchMedia('(prefers-color-scheme: dark)'), reduce: matchMedia('(prefers-reduced-motion: reduce)') }
function applyAppearance() {
  const s = data?.settings ?? defaultSettings()
  const dark = s.theme === 'dark' || (s.theme === 'system' && media.dark.matches)
  root.dataset.theme = dark ? 'dark' : 'light'
  root.dataset.motion = s.motion === 'reduced' || (s.motion === 'system' && media.reduce.matches) ? 'reduced' : 'full'
  $('meta[name="theme-color"]').content = dark ? '#1b1d1a' : '#fffaf2'
}
const transition = (update) => {
  if (!document.startViewTransition || root.dataset.motion === 'reduced') return update()
  document.startViewTransition(update).ready.catch(() => {}) // a newer transition skips this one; that is expected
}

// ---------- rendering ----------

function route() {
  const [page, arg] = decodeURIComponent(location.hash.slice(1)).split('/')
  return { page: page || 'today', arg }
}

const navItems = [
  ['Care', [['today', 'Today', 'today'], ['calendar', 'Calendar', 'calendar'], ['wellness', 'Wellness', 'wellness']]],
  ['Your pets', [['pets', 'Pets', 'paw'], ['memories', 'Memories', 'memories']]],
  ['Records', [['insights', 'Insights', 'insights'], ['expenses', 'Expenses', 'expenses']]],
]
const primary = new Set(['today', 'calendar', 'wellness', 'pets'])

function renderChrome(page, pet) {
  const current = page === 'pet' || page === 'summary' ? (page === 'pet' ? 'pets' : 'wellness') : page
  nav.innerHTML = navItems.map(([group, items]) => `<div class="nav-group"><p class="nav-label">${group}</p>${items.map(([id, label, iconName]) =>
    `<a href="#${id}" class="${primary.has(id) ? 'primary' : 'secondary'}" ${current === id ? 'aria-current="page"' : ''}>${icon(iconName)}<span>${label}</span></a>`).join('')}</div>`).join('')
  const unread = notifications(data, today).filter((item) => !item.read).length
  const pets = visiblePets()
  topbar.innerHTML = `${pet ? `<label class="pet-picker">${avatar(pet)}<span class="sr-only">Active pet</span>
      <select id="active-pet">${options(Object.fromEntries(pets.map((item) => [item.id, item.name])), pet.id)}</select>${icon('down', 'picker-chevron')}</label>` : ''}
    <button class="search-button" type="button" data-action="search-open" aria-keyshortcuts="Control+K Meta+K">${icon('search')}<span>Search</span><kbd>${/Mac|iPhone|iPad/.test(navigator.platform) ? '⌘' : 'Ctrl'} K</kbd></button>
    <a class="icon-button bell${current === 'inbox' ? ' current' : ''}" href="${current === 'inbox' ? escape(beforeInbox) : '#inbox'}" aria-label="${current === 'inbox' ? 'Close inbox' : 'Inbox'}${unread ? `, ${unread} unread` : ''}" ${current === 'inbox' ? 'aria-current="page"' : ''}>${icon('bell')}${unread ? `<span class="badge" aria-hidden="true">${unread > 9 ? '9+' : unread}</span>` : ''}</a>
    <a class="icon-button settings-link${current === 'settings' ? ' current' : ''}" href="#settings" aria-label="Settings" ${current === 'settings' ? 'aria-current="page"' : ''}>${icon('settings')}</a>
    <button class="icon-button more-button" type="button" data-action="more-open" aria-label="More pages">${icon('more')}</button>`
  banner.hidden = mode !== 'demo'
  banner.innerHTML = mode === 'demo' ? `${icon('paw')}<span>You are exploring Milo’s sample data. Your own pets are kept separately.</span><button type="button" class="link-button" data-action="demo-exit">Leave the sample</button>` : ''
}

function pageHTML(page, arg, pet) {
  if (page === 'welcome') return onboardingView(ui.onboarding.ready ? 4 : ui.onboarding.step, ui.onboarding.draft)
  if (page === 'settings') return settingsView(data, { storage, mode, version: VERSION })
  if (page === 'inbox') return inboxView(data, notifications(data, today), today)
  if (page === 'pet') {
    const target = data.pets.find((item) => item.id === arg)
    return target ? petProfileView(data, target, today) : petsView(data, today)
  }
  if (page === 'pets' || !pet) return petsView(data, today)
  const now = new Date()
  switch (page) {
    case 'calendar': return calendarView(data, pet, { ...ui.calendar, petId: pet.id, weekStart: data.settings.weekStart }, ui.calendar.day, today, now)
    case 'wellness': return wellnessView(data, pet, ui.wellness, today)
    case 'summary': return summaryView(data, pet, today)
    case 'memories': return memoriesView(data, pet, today)
    case 'insights': return insightsView(data, pet, today)
    case 'expenses': return expensesView(data, pet, ui.expenseMonth)
    default: return todayView(data, pet, today, now)
  }
}

function renderRecovery() {
  nav.innerHTML = ''
  topbar.innerHTML = ''
  document.body.dataset.page = 'recovery'
  main.innerHTML = `<section class="recovery">${companion({ species: 'Dog' }, 'curious')}
    <h1>PawPal could not read its saved data</h1>
    <p class="lede">The data in this browser is damaged or from an unknown version (${escape(loadError)}). Nothing has been changed or deleted.</p>
    <div class="button-row">${button('Download the saved data', 'recovery-export', { iconName: 'download' })}${button('Restore from a backup', 'backup-import', { iconName: 'upload' })}${button('Start fresh and keep a copy', 'recovery-reset', { variant: 'danger' })}</div>
    <p class="muted small">Starting fresh moves the unreadable data to a separate storage key instead of deleting it.</p>
    <input type="file" id="backup-file" accept="application/json,.json" hidden></section>`
}

function render() {
  applyAppearance()
  if (!data) return renderRecovery()
  setPrefs(data.settings)
  let { page, arg } = route()
  const needsOnboarding = mode === 'real' && !data.settings.onboarded
  if (needsOnboarding && page !== 'welcome') { history.replaceState(null, '', '#welcome'); page = 'welcome' }
  if (!needsOnboarding && page === 'welcome' && !ui.onboarding.ready) { history.replaceState(null, '', '#today'); page = 'today' }
  if (page === 'calendar' && isDateKey(arg)) { ui.calendar.day = arg; history.replaceState(null, '', '#calendar') }
  const pet = activePet()
  document.body.dataset.page = page
  if (page !== 'inbox') beforeInbox = location.hash || '#today'
  if (page !== 'welcome') renderChrome(page, pet)
  const scroll = window.scrollY
  const keep = focusKey(document.activeElement)
  main.innerHTML = pageHTML(page, arg, pet)
  const changed = page !== lastPage || page === 'pet'
  if (changed) {
    main.classList.remove('enter')
    void main.offsetWidth
    main.classList.add('enter')
    window.scrollTo(0, 0)
  } else window.scrollTo(0, scroll)
  lastPage = page
  const heading = main.querySelector('h1')
  if (heading) heading.tabIndex = -1
  if (keep && !changed) main.querySelector(keep)?.focus({ preventScroll: true })
  hydratePhotos(document.body)
  drawPawPaths(main, ui.justDone)
  if (ui.justDone) celebrate(ui.justDone)
  if (page === 'settings') refreshStorageInfo()
  return changed
}

function celebrate(key) {
  const row = [...main.querySelectorAll('[data-row]')].find((item) => item.dataset.row === key)
  row?.classList.add('just-done')
  const portrait = main.querySelector('.hero-portrait .pal')
  portrait?.classList.add('celebrate')
  const next = main.querySelector('.up-next')
  next?.classList.add('arrived')
}

async function refreshStorageInfo() {
  const info = await storageInfo()
  if (info.usage !== storage.usage || info.persisted !== storage.persisted || info.quota !== storage.quota) {
    storage = info
    if (route().page === 'settings') render()
  }
}

const focusHeading = () => main.querySelector('h1')?.focus({ preventScroll: true })

// A selector that finds the same control again after the page is re-rendered.
function focusKey(el) {
  if (!el || el === document.body || !main.contains(el)) return null
  if (el.id) return `#${CSS.escape(el.id)}`
  const parts = ['action', 'setting', 'id', 'day', 'view', 'range', 'offset', 'unit', 'minutes', 'kind', 'href']
    .filter((key) => el.dataset?.[key] !== undefined).map((key) => `[data-${key}="${CSS.escape(el.dataset[key])}"]`)
  if (el.type === 'radio') parts.push(`[value="${CSS.escape(el.value)}"]`)
  return parts.length ? parts.join('') : null
}

// ---------- dialogs ----------

function openDialog({ title, body, submitLabel = 'Save', submit, extras = '', input = null, wide = false }) {
  if (!dialog.open) { opener = document.activeElement; openerKey = focusKey(opener) }
  dialog.classList.toggle('wide', wide)
  dialog.innerHTML = `<form method="dialog" novalidate>
    <div class="dialog-head"><h2 id="editor-title">${title}</h2>
      <button class="icon-button" type="button" data-action="close" aria-label="Close">${icon('close')}</button></div>
    <div class="dialog-body">${body}</div>
    <p class="form-error dialog-error" role="alert" hidden></p>
    ${submitLabel || extras ? `<div class="dialog-actions">${extras}<span class="spacer"></span>${submitLabel ? `<button class="button primary" type="submit">${submitLabel}</button>` : ''}</div>` : ''}
  </form>`
  onSubmit = submit
  onInput = input
  if (!dialog.open) dialog.showModal()
  const first = dialog.querySelector('.dialog-body input:not([type=hidden]):not([type=radio]), .dialog-body select, .dialog-body textarea')
  ;(matchMedia('(pointer: fine)').matches && first ? first : dialog.querySelector('[data-action="close"]'))?.focus()
  onInput?.(dialog.querySelector('form'), null)
}

function closeDialog() {
  if (!dialog.open) return
  if (root.dataset.motion === 'reduced') return dialog.close()
  dialog.classList.add('closing')
  setTimeout(() => { dialog.classList.remove('closing'); dialog.close() }, 160)
}

function confirmDialog({ title, text, label = 'Delete', confirmText = '', run }) {
  openDialog({
    title, submitLabel: label,
    body: `<p>${text}</p>${confirmText ? `<label class="check-inline"><input type="checkbox" name="sure"> ${confirmText}</label>` : ''}`,
    extras: button('Cancel', 'close'),
    submit: (fields) => {
      if (confirmText && !fields.get('sure')) return 'Tick the box to confirm.'
      return run()
    },
  })
  dialog.querySelector('[type=submit]').classList.replace('primary', 'danger')
}

function formError(message) {
  const box = dialog.open ? dialog.querySelector('.dialog-error') : main.querySelector('.form-error')
  if (!box) return
  box.textContent = message ?? ''
  box.hidden = !message
}

// ---------- photos in forms ----------

async function choosePhoto(input) {
  const field = input.closest('[data-photo-field]')
  const error = field.querySelector('.photo-error')
  error.hidden = true
  const file = input.files?.[0]
  if (!file) return
  try {
    const image = await loadImage(file)
    const state = { image, zoom: 1, x: 0.5, y: 0.5 }
    crops.set(field, state)
    const canvas = field.querySelector('canvas')
    canvas.hidden = false
    field.querySelector('.photo-current').hidden = true
    field.querySelector('.crop-controls').hidden = false
    for (const range of field.querySelectorAll('[data-crop]')) range.value = state[range.dataset.crop]
    drawCrop(canvas, image, state)
  } catch (problem) {
    error.textContent = problem.message
    error.hidden = false
  }
}

function adjustCrop(range) {
  const field = range.closest('[data-photo-field]')
  const state = crops.get(field)
  if (!state) return
  state[range.dataset.crop] = Number(range.value)
  drawCrop(field.querySelector('canvas'), state.image, state)
}

// Saves a newly chosen photo and returns its id; the caller deletes the old one after the data is saved.
async function storeChosenPhoto(scope) {
  const field = scope.querySelector('[data-photo-field]')
  const state = field && crops.get(field)
  if (!state) return null
  const blob = await cropToBlob(state.image, state)
  const id = newId()
  await putPhoto(id, blob)
  return id
}

// ---------- editors ----------

function editPet(pet) {
  openDialog({
    title: pet ? `Edit ${escape(pet.name)}` : 'Add a pet', submitLabel: pet ? 'Save profile' : 'Add pet', body: petForm(pet ?? {}),
    submit: async (fields, form) => {
      const name = fields.get('name').trim()
      if (!name) return 'Enter your pet’s name.'
      const birthday = fields.get('birthday')
      if (birthday && birthday > today) return 'The birthday cannot be in the future.'
      let photoId = pet?.photoId
      let newPhoto = null
      try {
        newPhoto = await storeChosenPhoto(form)
      } catch {
        return 'The photo could not be saved. Your browser may be blocking site storage.'
      }
      if (newPhoto) photoId = newPhoto
      else if (fields.get('removePhoto')) photoId = undefined
      const text = (key) => fields.get(key)?.trim() || undefined
      const next = {
        ...pet, id: pet?.id ?? newId(), name, species: fields.get('species'), breed: text('breed'), photoId,
        birthday: text('birthday'), sex: text('sex'), color: text('color'), adoption: text('adoption'), traits: text('traits'),
        favorites: text('favorites'), allergies: text('allergies'), medical: text('medical'), microchip: text('microchip'),
        emergency: text('emergency'), clinic: text('clinic'),
      }
      if (photoId && next.sample) delete next.sample
      const saved = commit((draft) => {
        draft.pets = pet ? draft.pets.map((item) => item.id === pet.id ? next : item) : [...draft.pets, next]
        if (!pet) draft.activePetId = next.id
      }, { message: pet ? 'Profile saved' : `${name} added` })
      if (!saved) { if (newPhoto) deletePhoto(newPhoto); return }
      if (pet?.photoId && pet.photoId !== photoId) deletePhoto(pet.photoId)
      closeDialog()
      if (!pet) location.hash = 'today'
    },
    extras: pet ? button('Delete', 'pet-delete', { variant: 'danger', iconName: 'trash', data: { id: pet.id } }) : '',
  })
}

function reminderFormInput(form) {
  const repeat = form.elements.repeat
  const scope = form.querySelector('[name=scope]:checked')?.value
  if (scope) {
    const radio = form.querySelector('[name=scope]:checked')
    const date = form.elements.date
    if (date.dataset.scope !== scope) {
      date.value = radio.dataset.date
      date.dataset.scope = scope
      form.querySelector('[data-date-label]').textContent = scope === 'all' ? 'Starts' : 'Date'
    }
    form.querySelector('[data-repeat-field]').hidden = scope === 'one'
  }
  const kind = scope === 'one' ? 'once' : repeat.value
  for (const el of form.querySelectorAll('[data-show-repeat]')) el.hidden = !el.dataset.showRepeat.split(' ').includes(kind)
  const preview = {
    date: form.elements.date.value || today, time: form.elements.time.value || '08:00', repeat: kind,
    days: [...form.querySelectorAll('[name=days]:checked')].map((box) => Number(box.value)), every: Number(form.elements.every.value) || 2,
    until: form.elements.until.value,
  }
  form.querySelector('.schedule-preview span').textContent = isDateKey(preview.date) ? describeSchedule(preview) : ''
  form.elements.confirmDuplicate.value = ''
}

function editReminder(reminder, occurrence) {
  const pet = activePet()
  const day = route().page === 'calendar' ? ui.calendar.day : today
  openDialog({
    title: reminder ? 'Edit reminder' : `New reminder${pet ? ` for ${escape(pet.name)}` : ''}`, submitLabel: 'Save reminder',
    body: reminderForm(reminder, { day: day < today ? today : day, pets: visiblePets(), petId: pet?.id, occurrence }),
    input: reminderFormInput,
    extras: reminder ? `${button('Delete', 'reminder-delete', { variant: 'danger', iconName: 'trash', data: { id: reminder.id } })}${button('Duplicate', 'reminder-duplicate', { iconName: 'copy', data: { id: reminder.id } })}` : '',
    submit: (fields, form) => {
      const title = fields.get('title').trim()
      if (!title) return 'Enter a reminder name.'
      const scope = fields.get('scope') ?? 'all'
      const repeat = scope === 'one' ? 'once' : fields.get('repeat')
      const date = fields.get('date')
      const time = fields.get('time')
      if (!isDateKey(date) || !time) return 'Choose a date and time.'
      const days = fields.getAll('days').map(Number).sort()
      if (repeat === 'weekly' && !days.length) return 'Choose at least one day of the week.'
      const every = Math.round(Number(fields.get('every')))
      if (repeat === 'interval' && !(every >= 2 && every <= 365)) return 'Choose a gap between 2 and 365 days.'
      const until = repeat === 'once' ? '' : fields.get('until')
      if (until && until < date) return 'The end date is before the start date.'
      const next = {
        id: reminder?.id ?? newId(), petId: reminder?.petId ?? fields.get('petId') ?? pet.id, title, date, time,
        category: fields.get('category'), repeat, days: repeat === 'weekly' ? days : [], every: repeat === 'interval' ? every : 1,
        until, notes: fields.get('notes').trim(),
      }
      if (reminder?.fromSeries) next.fromSeries = reminder.fromSeries
      const duplicate = !fields.get('confirmDuplicate') && scope !== 'one' && findDuplicate(data, next, reminder?.id)
      if (duplicate) {
        form.elements.confirmDuplicate.value = '1'
        return `“${duplicate.title}” at ${formatTime(duplicate.time)} is already planned on some of the same days. Save again to keep both.`
      }
      const saved = commit((draft) => {
        if (!reminder) draft.reminders.push(next)
        else if (reminder.repeat === 'once' || scope === 'all' || !occurrence) draft.reminders = draft.reminders.map((item) => item.id === reminder.id ? next : item)
        else if (scope === 'one') editOccurrence(draft, reminder.id, occurrence, { ...next, id: undefined }, newId())
        else editFuture(draft, reminder.id, occurrence, next, newId())
      }, { message: 'Reminder saved' })
      if (saved) closeDialog()
    },
  })
}

const entryInput = (form) => {
  const kind = form.elements.kind.value
  for (const el of form.querySelectorAll('[data-show-kind]')) {
    const show = el.dataset.showKind.split(' ').includes(kind)
    el.hidden = !show
    for (const control of el.querySelectorAll('input, select, textarea')) control.disabled = !show
    if (el.matches('input, select, textarea')) el.disabled = !show
  }
  form.querySelector('[data-notes-optional]').hidden = kind === 'note'
}

function editEntry(entry, kind) {
  const pet = activePet()
  const unit = data.settings.unit
  openDialog({
    title: entry ? 'Edit journal entry' : `Log for ${escape(pet.name)}`, submitLabel: 'Save entry',
    body: entryForm(entry, { kind, today, unit }), input: entryInput,
    extras: entry ? button('Delete', 'entry-delete', { variant: 'danger', iconName: 'trash', data: { id: entry.id } }) : '',
    submit: (fields) => {
      const k = fields.get('kind')
      const date = fields.get('date')
      if (!isDateKey(date)) return 'Choose a date.'
      if (date > today) return 'Journal entries cannot be in the future.'
      const notes = fields.get('notes').trim()
      const text = (key) => fields.get(key)?.trim() || undefined
      const next = { id: entry?.id ?? newId(), petId: entry?.petId ?? pet.id, kind: k, date, notes }
      if (entry?.time && entry.date === date) next.time = entry.time
      if (k === 'weight') {
        const value = Number(fields.get('weight'))
        if (!(value > 0)) return `Enter a weight in ${unit}.`
        next.weight = Number(fromUnit(value, unit).toFixed(3))
      }
      if (['meal', 'water', 'grooming'].includes(k)) next.detail = text('detail')
      if (k === 'exercise' && fields.get('minutes')) next.minutes = Math.round(Number(fields.get('minutes')))
      if (k === 'mood') next.level = fields.get('moodLevel')
      if (k === 'appetite') next.level = fields.get('appetiteLevel')
      if (k === 'vet') {
        next.reason = text('reason')
        if (!next.reason) return 'Enter the reason for the visit.'
        Object.assign(next, { clinic: text('clinic'), vet: text('vet'), followUp: text('followUp') })
        const cost = fields.get('cost')
        if (cost) { next.cost = Number(cost); if (!(next.cost >= 0)) return 'Enter a cost of 0 or more.' }
        if (next.followUp && next.followUp < date) return 'The follow-up date is before the visit.'
      }
      if (k === 'vaccine') {
        next.vaccine = text('vaccine')
        if (!next.vaccine) return 'Enter the vaccine name.'
        Object.assign(next, { clinic: text('clinic'), nextDue: text('nextDue') })
      }
      if (k === 'medication') {
        next.medication = text('medication')
        if (!next.medication) return 'Enter the medication name.'
        next.dose = text('dose')
      }
      if (k === 'note' && !notes) return 'Write the note.'
      const link = fields.get('linkReminder')
      const saved = commit((draft) => {
        const linkedId = entry?.followUpReminderId
        const due = k === 'vet' ? next.followUp : k === 'vaccine' ? next.nextDue : ''
        if (link && due) {
          const existing = draft.reminders.find((item) => item.id === linkedId)
          const reminder = {
            id: existing?.id ?? newId(), petId: next.petId, date: due, time: existing?.time ?? '09:00', repeat: 'once', days: [], every: 1, until: '',
            category: k === 'vet' ? 'vet' : 'vaccine', title: k === 'vet' ? `Vet follow-up: ${next.reason}` : `${next.vaccine} vaccination due`,
            notes: next.clinic ? `At ${next.clinic}.` : '', linkedEntryId: next.id,
          }
          draft.reminders = existing ? draft.reminders.map((item) => item.id === existing.id ? reminder : item) : [...draft.reminders, reminder]
          next.followUpReminderId = reminder.id
        } else if (linkedId) removeReminder(draft, linkedId)
        draft.entries = entry ? draft.entries.map((item) => item.id === entry.id ? next : item) : [...draft.entries, next]
        const linkedExpense = draft.expenses.find((item) => item.entryId === next.id)
        if (k === 'vet' && next.cost > 0) {
          const expense = { id: linkedExpense?.id ?? newId(), petId: next.petId, date, category: 'vet', amount: next.cost, notes: `Vet visit: ${next.reason}`, entryId: next.id }
          draft.expenses = linkedExpense ? draft.expenses.map((item) => item.id === linkedExpense.id ? expense : item) : [...draft.expenses, expense]
        } else if (linkedExpense) draft.expenses = draft.expenses.filter((item) => item !== linkedExpense)
      }, { message: 'Journal entry saved' })
      if (saved) closeDialog()
    },
  })
}

function editExpense(expense) {
  const pet = activePet()
  openDialog({
    title: expense ? 'Edit expense' : `Expense for ${escape(pet.name)}`, submitLabel: 'Save expense',
    body: expenseForm(expense, { today, currency: data.settings.currency }),
    extras: expense ? button('Delete', 'expense-delete', { variant: 'danger', iconName: 'trash', data: { id: expense.id } }) : '',
    submit: (fields) => {
      const amount = Number(fields.get('amount'))
      if (!fields.get('amount') || !(amount >= 0)) return 'Enter an amount of 0 or more.'
      if (!expenseCategories[fields.get('category')]) return 'Choose a category.'
      const date = fields.get('date')
      if (!isDateKey(date)) return 'Choose a date.'
      const next = { ...expense, id: expense?.id ?? newId(), petId: expense?.petId ?? pet.id, date, category: fields.get('category'), amount: Math.round(amount * 100) / 100, notes: fields.get('notes').trim() }
      if (commit((draft) => {
        draft.expenses = expense ? draft.expenses.map((item) => item.id === expense.id ? next : item) : [...draft.expenses, next]
        if (next.entryId) draft.entries = draft.entries.map((entry) => entry.id === next.entryId ? { ...entry, cost: next.amount } : entry)
      }, { message: 'Expense saved' })) {
        ui.expenseMonth = date
        closeDialog()
      }
    },
  })
}

function editMemory(memory) {
  const pet = activePet()
  openDialog({
    title: memory ? 'Edit memory' : `A memory with ${escape(pet.name)}`, submitLabel: 'Save memory', body: memoryForm(memory, { today }),
    extras: memory ? button('Delete', 'memory-delete', { variant: 'danger', iconName: 'trash', data: { id: memory.id } }) : '',
    submit: async (fields, form) => {
      const title = fields.get('title').trim()
      if (!title) return 'Give the memory a title.'
      const date = fields.get('date')
      if (!isDateKey(date) || date > today) return 'Choose a date up to today.'
      let newPhoto = null
      try { newPhoto = await storeChosenPhoto(form) } catch { return 'The photo could not be saved. Your browser may be blocking site storage.' }
      const photoId = newPhoto ?? (fields.get('removePhoto') ? undefined : memory?.photoId)
      const next = { ...memory, id: memory?.id ?? newId(), petId: memory?.petId ?? pet.id, date, title, notes: fields.get('notes').trim(), photoId }
      if (!commit((draft) => {
        draft.memories = memory ? draft.memories.map((item) => item.id === memory.id ? next : item) : [...draft.memories, next]
      }, { message: 'Memory saved' })) { if (newPhoto) deletePhoto(newPhoto); return }
      if (memory?.photoId && memory.photoId !== photoId) deletePhoto(memory.photoId)
      closeDialog()
      if (route().page !== 'memories') location.hash = 'memories'
    },
  })
}

function openTask(id, day) {
  const reminder = data.reminders.find((item) => item.id === id)
  if (!reminder) return
  const viewDay = route().page === 'calendar' ? ui.calendar.day : today
  const row = careForDay(data, reminder.petId, viewDay).find((item) => item.reminder.id === id && item.originalDay === day)
    ?? { reminder, originalDay: day, time: reminder.time, done: Boolean(data.outcomes[id]?.[day]?.done), skipped: Boolean(data.outcomes[id]?.[day]?.skipped) }
  const status = rowStatus(row, viewDay)
  const category = categories[reminder.category]
  const pet = data.pets.find((item) => item.id === reminder.petId)
  const attrs = (extra = {}) => ({ id, day, ...extra })
  const when = localDate(day, row.time)
  const local = `${dateKey(when)}T${clockTime(when)}`
  const pending = status === 'upcoming' || status === 'overdue'
  openDialog({
    title: escape(reminder.title), submitLabel: '',
    body: `<div class="task-sheet">
      <p class="task-sheet-meta">${icon(category.icon)}<span>${category.label} for ${escape(pet?.name ?? '')}</span></p>
      <p class="task-sheet-time"><strong>${formatTime(row.time)}</strong> ${formatDate(day === row.originalDay ? day : viewDay, 'long')}${status === 'overdue' ? '<span class="status status-overdue">Overdue</span>' : ''}${status === 'done' ? '<span class="status status-done">Done</span>' : ''}${status === 'skipped' ? '<span class="status">Skipped</span>' : ''}</p>
      <p class="muted">${escape(describeSchedule(reminder))}</p>
      ${reminder.notes ? `<p class="record-notes">${escape(reminder.notes)}</p>` : ''}
      ${day <= today && status !== 'skipped' ? button(status === 'done' ? 'Mark not done' : 'Mark done', 'task-toggle', { variant: status === 'done' ? 'outline' : 'primary', iconName: 'check', data: attrs() }) : ''}
      ${pending ? `<fieldset class="sheet-group"><legend>Snooze</legend><div class="button-row">
        ${[10, 30, 60].map((m) => button(m === 60 ? '1 hour' : `${m} min`, 'snooze', { variant: 'outline small', data: attrs({ minutes: m }) })).join('')}
        <label class="inline-number"><span class="sr-only">Custom minutes</span><input type="number" min="1" max="1440" value="15" id="snooze-minutes"> min</label>
        ${button('Snooze', 'snooze-custom', { variant: 'outline small', data: attrs() })}</div></fieldset>
        <fieldset class="sheet-group"><legend>Move this occurrence</legend><div class="button-row">
        <label class="inline-date"><span class="sr-only">New date and time</span><input type="datetime-local" id="move-to" value="${local}"></label>
        ${button('Move', 'task-move', { variant: 'outline small', iconName: 'move', data: attrs() })}</div></fieldset>` : ''}
    </div>`,
    extras: `${status === 'done' ? '' : button(status === 'skipped' ? 'Unskip' : 'Skip this time', 'task-skip', { iconName: 'skip', data: attrs() })}
      ${button('Edit', 'reminder-edit', { iconName: 'edit', data: attrs() })}`,
  })
}

// ---------- backup ----------

function download(name, text, type = 'application/json') {
  const url = URL.createObjectURL(new Blob([text], { type }))
  const link = Object.assign(document.createElement('a'), { href: url, download: name })
  document.body.append(link)
  link.click()
  link.remove()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

async function exportBackup() {
  const photos = {}
  let missing = 0
  for (const id of photoIds(data)) {
    try {
      const blob = await getPhoto(id)
      if (blob) photos[id] = await blobToDataURL(blob)
      else missing++
    } catch { missing++ }
  }
  download(`pawpal-backup-${today}.json`, JSON.stringify(buildBackup(data, photos)))
  notify(`Backup downloaded${missing ? `. ${missing} photo${missing === 1 ? '' : 's'} could not be read` : ''}`)
}

async function importBackup(file) {
  let backup
  try {
    backup = readBackup(await file.text())
  } catch (error) {
    openDialog({ title: 'This backup cannot be restored', submitLabel: '', body: `<p>${escape(error.message)}</p><p class="muted">Your current data has not been changed.</p>`, extras: button('Close', 'close') })
    return
  }
  const s = backup.summary
  openDialog({
    title: 'Restore this backup?', submitLabel: 'Replace my data',
    body: `<p>Backup from ${s.exportedAt ? escape(new Date(s.exportedAt).toLocaleString()) : 'an unknown date'}:</p>
      <ul class="glance"><li><strong>${s.pets}</strong> ${s.pets === 1 ? 'pet' : 'pets'}${s.petNames.length ? ` (${escape(s.petNames.join(', '))})` : ''}</li>${[[s.reminders, 'reminder', 'reminders'], [s.entries, 'journal entry', 'journal entries'], [s.memories, 'memory', 'memories'], [s.expenses, 'expense', 'expenses'], [s.photos, 'photo', 'photos']].map(([n, one, many]) => `<li><strong>${n}</strong> ${n === 1 ? one : many}</li>`).join('')}</ul>
      ${s.missingPhotos ? `<p class="small">${s.missingPhotos} photo${s.missingPhotos === 1 ? ' is' : 's are'} missing from the file; those pets show an illustration instead.</p>` : ''}
      <p><strong>This replaces everything currently in PawPal${mode === 'demo' ? ' (you will leave the sample)' : ''}.</strong> Export a backup of the current data first if you might need it.</p>
      <label class="check-inline"><input type="checkbox" name="sure"> I want to replace my current data</label>`,
    extras: button('Cancel', 'close'),
    submit: async (fields) => {
      if (!fields.get('sure')) return 'Tick the box to confirm.'
      try {
        for (const [id, url] of Object.entries(backup.photos)) await putPhoto(id, await dataURLToBlob(url))
      } catch {
        return 'The photos could not be stored. Nothing was replaced.'
      }
      const next = backup.data
      next.settings.onboarded = true
      try {
        saveCare(next, localStorage, keys.real)
      } catch {
        return 'There is not enough storage to restore this backup. Nothing was replaced.'
      }
      if (mode === 'demo') { mode = 'real'; localStorage.removeItem(keys.mode) }
      data = next
      loadError = ''
      closeDialog()
      location.hash = 'today'
      render()
      notify('Backup restored')
    },
  })
}

// ---------- search palette ----------

const commands = [
  ['Go to Today', 'today', '#today'], ['Go to Calendar', 'calendar', '#calendar'], ['Go to Wellness', 'wellness', '#wellness'], ['Go to Pets', 'paw', '#pets'],
  ['Go to Memories', 'memories', '#memories'], ['Go to Insights', 'insights', '#insights'], ['Go to Expenses', 'expenses', '#expenses'],
  ['Go to Inbox', 'bell', '#inbox'], ['Go to Settings', 'settings', '#settings'],
  ['Add reminder', 'plus', null, 'reminder-add'], ['Log weight', 'weight', null, 'quick-weight'], ['Add care note', 'note', null, 'quick-note'],
  ['Add vet visit', 'vet', null, 'quick-vet'], ['Add expense', 'expenses', null, 'expense-add'], ['Save a memory', 'memories', null, 'memory-add'],
  ['Export backup', 'download', null, 'backup-export'],
]

function openPalette() {
  if (!data) return
  palette.innerHTML = `<div class="palette-box">
    <label class="palette-input">${icon('search')}<span class="sr-only">Search PawPal</span>
      <input id="palette-input" type="search" role="combobox" aria-expanded="true" autocomplete="off" placeholder="Search pets, reminders, journal, or type a command" aria-controls="palette-results" aria-autocomplete="list"></label>
    <ul id="palette-results" role="listbox" aria-label="Results"></ul>
    <p class="palette-hint muted small"><kbd>↑</kbd><kbd>↓</kbd> to move, <kbd>Enter</kbd> to open, <kbd>Esc</kbd> to close</p></div>`
  palette.showModal()
  fillPalette('')
  $('#palette-input').focus()
}

function fillPalette(query) {
  const q = query.trim().toLowerCase()
  const cmds = commands.filter(([label]) => !q || label.toLowerCase().includes(q)).slice(0, q ? 6 : 9)
  const found = activePet() || data.pets.length ? search(data, query) : []
  const items = [
    ...cmds.map(([label, iconName, href, action]) => ({ group: 'Commands', icon: iconName, title: label, href, action })),
    ...found,
  ]
  const list = $('#palette-results')
  let group = ''
  list.innerHTML = items.length ? items.map((item, i) => {
    const head = item.group !== group ? `<li class="palette-group" role="presentation">${escape(group = item.group)}</li>` : ''
    return `${head}<li role="option" id="opt-${i}" aria-selected="${i === 0}" data-index="${i}" ${item.href ? `data-href="${escape(item.href)}"` : ''} ${item.action ? `data-run="${item.action}"` : ''} ${item.id ? `data-id="${escape(item.id)}"` : ''}>
      ${icon(item.icon)}<span><strong>${escape(item.title)}</strong>${item.detail ? `<small>${escape(item.detail)}</small>` : ''}</span></li>`
  }).join('') : `<li class="palette-empty" role="presentation">Nothing matches “${escape(query)}”.</li>`
  $('#palette-input').setAttribute('aria-activedescendant', items.length ? 'opt-0' : '')
}

function movePalette(step) {
  const options = [...palette.querySelectorAll('[role=option]')]
  if (!options.length) return
  const index = Math.max(0, options.findIndex((option) => option.getAttribute('aria-selected') === 'true'))
  const next = options[(index + step + options.length) % options.length]
  for (const option of options) option.setAttribute('aria-selected', String(option === next))
  next.scrollIntoView({ block: 'nearest' })
  $('#palette-input').setAttribute('aria-activedescendant', next.id)
}

function runPalette(option) {
  if (!option) return
  palette.close()
  if (option.dataset.href) location.hash = option.dataset.href.slice(1)
  else if (option.dataset.run) runAction(option.dataset.run, { id: option.dataset.id })
}

function openMore() {
  openDialog({
    title: 'More', submitLabel: '',
    body: `<nav class="more-links" aria-label="More pages">${[['memories', 'Memories', 'memories'], ['insights', 'Insights', 'insights'], ['expenses', 'Expenses', 'expenses'], ['inbox', 'Inbox', 'bell'], ['settings', 'Settings', 'settings']]
      .map(([id, label, iconName]) => `<a href="#${id}" data-action="close-link">${icon(iconName)}<span>${label}</span></a>`).join('')}</nav>`,
  })
}

// ---------- actions ----------

function toggleTask(id, day) {
  const outcome = data.outcomes[id]?.[day]
  const reminder = data.reminders.find((item) => item.id === id)
  if (!reminder) return
  const done = !outcome?.done
  if (commit((draft) => setOutcome(draft, id, day, { done, skipped: undefined }), {
    message: done ? `${reminder.title} done` : `${reminder.title} marked not done`, undo: true, justDone: done ? `${id}|${day}` : null,
  })) closeDialog()
}

function snooze(id, day, minutes) {
  const reminder = data.reminders.find((item) => item.id === id)
  if (!reminder || !(minutes > 0)) return
  const until = snoozeUntil(data.outcomes[id]?.[day], day, reminder.time, minutes)
  const label = minutes >= 60 && minutes % 60 === 0 ? `${minutes / 60} hour${minutes === 60 ? '' : 's'}` : `${minutes} minutes`
  if (commit((draft) => setOutcome(draft, id, day, { snoozedUntil: until.toISOString(), moved: undefined, done: undefined }), {
    message: `${reminder.title} snoozed ${label}, to ${formatTime(clockTime(until))}${dateKey(until) !== today ? ` ${formatDate(dateKey(until), 'short')}` : ''}`, undo: true,
  })) closeDialog()
}

function quickRecord(kind) {
  const pet = activePet()
  const category = kind === 'meal' ? 'meal' : 'walk'
  const label = kind === 'meal' ? 'Feeding' : 'Walk'
  const pending = careForDay(data, pet.id, today).find((row) => row.reminder.category === category && !row.done && !row.skipped)
  commit((draft) => {
    draft.entries.push({ id: newId(), petId: pet.id, kind: kind === 'meal' ? 'meal' : 'exercise', date: today, time: clockTime(new Date()), notes: kind === 'meal' ? '' : 'Walk' })
    if (pending) setOutcome(draft, pending.reminder.id, pending.originalDay, { done: true })
  }, {
    message: pending ? `${label} recorded and “${pending.reminder.title}” marked done` : `${label} recorded in the journal`, undo: true,
    justDone: pending ? `${pending.reminder.id}|${pending.originalDay}` : null,
  })
}

function deletePetPermanently(id) {
  const pet = data.pets.find((item) => item.id === id)
  if (!pet) return
  const photos = [pet.photoId, ...data.memories.filter((memory) => memory.petId === id).map((memory) => memory.photoId)].filter(Boolean)
  confirmDialog({
    title: `Delete ${escape(pet.name)} permanently?`,
    text: `This deletes ${escape(pet.name)}’s profile, reminders, task history, journal, memories, photos and expenses. It cannot be undone. To keep the records, archive ${escape(pet.name)} instead.`,
    label: 'Delete permanently', confirmText: `I understand ${escape(pet.name)}’s records will be gone`,
    run: () => {
      if (commit((draft) => removePet(draft, id), { message: `${pet.name} deleted` })) {
        for (const photo of photos) deletePhoto(photo).catch(() => {})
        closeDialog()
        location.hash = 'pets'
      }
    },
  })
}

function runAction(action, d, el) {
  const pet = activePet()
  switch (action) {
    case 'close': return closeDialog()
    case 'close-link': return closeDialog()
    case 'go': return void (location.hash = d.href.slice(1))
    case 'undo': if (toast._snapshot) restore(toast._snapshot); toast.hidden = true; return
    case 'print': return window.print()
    case 'search-open': return openPalette()
    case 'more-open': return openMore()
    case 'pet-add': return editPet()
    case 'pet-edit': return editPet(data.pets.find((item) => item.id === d.id))
    case 'pet-activate': return transition(() => commit((draft) => { draft.activePetId = d.id }, { message: `Showing ${data.pets.find((item) => item.id === d.id)?.name}` }))
    case 'pet-archive': {
      const target = data.pets.find((item) => item.id === d.id)
      return confirmDialog({
        title: `Archive ${escape(target.name)}?`, label: 'Archive',
        text: `${escape(target.name)} will be hidden from Today, Calendar and the inbox. All records stay, and you can restore ${escape(target.name)} from Pets at any time.`,
        run: () => {
          if (commit((draft) => {
            draft.pets = draft.pets.map((item) => item.id === d.id ? { ...item, archived: true } : item)
            if (draft.activePetId === d.id) draft.activePetId = draft.pets.find((item) => !item.archived)?.id ?? null
          }, { message: `${target.name} archived` })) closeDialog()
        },
      })
    }
    case 'pet-restore': return commit((draft) => {
      draft.pets = draft.pets.map((item) => item.id === d.id ? { ...item, archived: false } : item)
      if (!draft.pets.some((item) => item.id === draft.activePetId && !item.archived)) draft.activePetId = d.id
    }, { message: 'Pet restored' })
    case 'pet-delete': return deletePetPermanently(d.id)
    case 'reminder-add': return pet ? editReminder() : editPet()
    case 'reminder-edit': {
      const reminder = data.reminders.find((item) => item.id === d.id)
      return reminder && editReminder(reminder, d.day)
    }
    case 'reminder-duplicate': {
      const reminder = data.reminders.find((item) => item.id === d.id)
      if (!reminder) return
      const copy = { ...reminder, id: newId(), title: `${reminder.title} (copy)`, date: reminder.date < today ? today : reminder.date }
      delete copy.linkedEntryId
      if (commit((draft) => { draft.reminders.push(copy) }, { message: 'Reminder duplicated' })) editReminder(data.reminders.find((item) => item.id === copy.id))
      return
    }
    case 'reminder-delete': {
      const reminder = data.reminders.find((item) => item.id === d.id)
      return confirmDialog({
        title: 'Delete this reminder?', text: reminder.repeat === 'once' ? 'This removes the reminder.' : 'This removes every date of this reminder and its task history. To stop it from today on, edit it and set an end date instead.',
        run: () => { if (commit((draft) => removeReminder(draft, d.id), { message: 'Reminder deleted', undo: true })) closeDialog() },
      })
    }
    case 'task-open': return openTask(d.id, d.day)
    case 'task-toggle': return toggleTask(d.id, d.day)
    case 'snooze': case 'snooze-quick': return snooze(d.id, d.day, Number(d.minutes))
    case 'snooze-custom': return snooze(d.id, d.day, Math.round(Number($('#snooze-minutes')?.value)))
    case 'task-move': {
      const value = $('#move-to')?.value
      const when = value ? new Date(value) : null
      if (!when || Number.isNaN(when.getTime())) return formError('Choose a date and time.')
      const reminder = data.reminders.find((item) => item.id === d.id)
      if (commit((draft) => setOutcome(draft, d.id, d.day, { snoozedUntil: when.toISOString(), moved: true, done: undefined, skipped: undefined }),
        { message: `${reminder.title} moved to ${formatDate(dateKey(when), 'short')} at ${formatTime(clockTime(when))}`, undo: true })) closeDialog()
      return
    }
    case 'task-skip': {
      const skipped = !data.outcomes[d.id]?.[d.day]?.skipped
      if (commit((draft) => setOutcome(draft, d.id, d.day, { skipped, done: undefined }), { message: skipped ? 'Skipped this time' : 'No longer skipped', undo: true })) closeDialog()
      return
    }
    case 'toggle-done': return commit((draft) => { draft.settings.collapseDone = !draft.settings.collapseDone })
    case 'quick-weight': return editEntry(null, 'weight')
    case 'quick-note': return editEntry(null, 'note')
    case 'quick-vet': return editEntry(null, 'vet')
    case 'quick-record': return quickRecord(d.kind)
    case 'entry-add': return editEntry(null, d.kind ?? 'weight')
    case 'entry-edit': return editEntry(data.entries.find((item) => item.id === d.id))
    case 'entry-delete': return confirmDialog({
      title: 'Delete this journal entry?', text: 'Any reminder or expense created from it is removed too.',
      run: () => { if (commit((draft) => removeEntry(draft, d.id), { message: 'Entry deleted', undo: true })) closeDialog() },
    })
    case 'expense-add': return editExpense()
    case 'expense-edit': return editExpense(data.expenses.find((item) => item.id === d.id))
    case 'expense-delete': return confirmDialog({
      title: 'Delete this expense?', text: 'It is removed from the monthly totals.',
      run: () => {
        if (commit((draft) => {
          const expense = draft.expenses.find((item) => item.id === d.id)
          draft.expenses = draft.expenses.filter((item) => item.id !== d.id)
          if (expense?.entryId) draft.entries = draft.entries.map((entry) => entry.id === expense.entryId ? { ...entry, cost: undefined } : entry)
        }, { message: 'Expense deleted', undo: true })) closeDialog()
      },
    })
    case 'expense-month': ui.expenseMonth = addMonths(ui.expenseMonth, Number(d.offset)); return render()
    case 'memory-add': return editMemory()
    case 'memory-edit': return editMemory(data.memories.find((item) => item.id === d.id))
    case 'memory-delete': {
      const memory = data.memories.find((item) => item.id === d.id)
      return confirmDialog({
        title: 'Delete this memory?', text: memory.photoId ? 'The memory and its photo are deleted.' : 'The memory is deleted.',
        run: () => {
          if (commit((draft) => { draft.memories = draft.memories.filter((item) => item.id !== d.id) }, { message: 'Memory deleted' })) {
            deletePhoto(memory.photoId).catch(() => {})
            closeDialog()
          }
        },
      })
    }
    case 'calendar-day': ui.calendar.day = d.day; return transition(render)
    case 'calendar-today': ui.calendar.day = today; return transition(render)
    case 'calendar-view': ui.calendar.view = d.view; return transition(render)
    case 'calendar-step': {
      const step = Number(d.offset)
      const c = ui.calendar
      c.day = c.view === 'month' ? addMonths(c.day, step) : addDays(c.day, c.view === 'week' ? 7 * step : step)
      return transition(render)
    }
    case 'unit': return commit((draft) => { draft.settings.unit = d.unit })
    case 'weight-range': ui.wellness.range = d.range; return render()
    case 'inbox-open': return commit((draft) => { draft.inbox.read[d.id] = true })
    case 'inbox-read-all': return commit((draft) => {
      for (const item of notifications(draft, today)) draft.inbox.read[item.id] = true
    }, { message: 'All marked as read' })
    case 'backup-export': return exportBackup()
    case 'backup-import': return $('#backup-file')?.click()
    case 'storage-persist': return navigator.storage?.persist?.().then((granted) => {
      notify(granted ? 'The browser will keep PawPal’s data' : 'The browser did not allow this. Keep regular backups.')
      refreshStorageInfo()
    })
    case 'demo-enter':
      mode = 'demo'
      localStorage.setItem(keys.mode, 'demo')
      load()
      location.hash = 'today'
      return transition(render)
    case 'demo-exit':
      mode = 'real'
      localStorage.removeItem(keys.mode)
      load()
      ui.onboarding = { step: 0, draft: {}, ready: false }
      location.hash = data?.settings.onboarded ? 'today' : 'welcome'
      return transition(render)
    case 'data-reset': return confirmDialog({
      title: 'Delete all data?', label: 'Delete everything',
      text: mode === 'demo' ? 'The sample data is reset to its starting state.' : 'Every pet, reminder, journal entry, memory, expense and photo on this device is deleted.',
      confirmText: 'I have a backup or do not need this data',
      run: async () => {
        const ids = [...photoIds(data)]
        localStorage.removeItem(storeKey())
        if (mode === 'real') localStorage.removeItem(keys.legacy)
        for (const photo of ids) await deletePhoto(photo).catch(() => {})
        load()
        ui.onboarding = { step: 0, draft: {}, ready: false }
        closeDialog()
        location.hash = mode === 'demo' ? 'today' : 'welcome'
        render()
        notify('All data deleted')
      },
    })
    case 'recovery-export': return download(`pawpal-unreadable-${today}.json`, localStorage.getItem(storeKey()) ?? localStorage.getItem(keys.legacy) ?? '')
    case 'recovery-reset': {
      const copy = setAsideUnreadable(localStorage, storeKey())
      if (!copy && mode === 'real') setAsideUnreadable(localStorage, keys.legacy)
      load()
      render()
      return notify('Started fresh. The unreadable data was kept under a separate key.')
    }
    case 'onboard-next': ui.onboarding.step = 1; return transition(render)
    case 'onboard-back': ui.onboarding.step = Math.max(0, ui.onboarding.step - 1); return transition(render)
    case 'onboard-skip': {
      const name = main.querySelector('[name=name]')?.value.trim() ?? ui.onboarding.draft.name ?? ''
      commit((draft) => { draft.settings.onboarded = true; draft.settings.name = name })
      location.hash = 'pets'
      return
    }
    case 'onboard-finish': ui.onboarding = { step: 0, draft: {}, ready: false }; location.hash = 'today'; return
    default:
  }
}

async function submitOnboarding(form) {
  const step = Number(form.dataset.onboard)
  const fields = new FormData(form)
  const draft = ui.onboarding.draft
  if (step === 1) draft.name = fields.get('name').trim()
  if (step === 2) {
    draft.petName = fields.get('petName').trim()
    if (!draft.petName) return formError('Enter your pet’s name.')
    draft.species = fields.get('species') || 'Other'
    draft.breed = fields.get('breed').trim()
    draft.birthday = fields.get('birthday')
    if (draft.birthday > today) return formError('The birthday cannot be in the future.')
    const field = form.querySelector('[data-photo-field]')
    const state = crops.get(field)
    if (state) draft.photoBlob = await cropToBlob(state.image, state)
  }
  if (step === 3) {
    draft.routine = Object.fromEntries(routineChoices.map((choice) => [choice.key, { on: fields.getAll('pick').includes(choice.key), time: fields.get(`time-${choice.key}`) || choice.time }]))
    let photoId
    if (draft.photoBlob) {
      photoId = newId()
      try { await putPhoto(photoId, draft.photoBlob) } catch { photoId = undefined }
    }
    const petId = newId()
    const reminders = routineChoices.filter((choice) => draft.routine[choice.key].on).map((choice) => ({
      id: newId(), petId, title: choice.title, date: today, time: draft.routine[choice.key].time, repeat: choice.repeat,
      days: choice.repeat === 'weekly' ? [new Date().getDay()] : [], every: 1, until: '', category: choice.category, notes: '',
    }))
    draft.count = reminders.length
    ui.onboarding.ready = true // set before commit: commit renders, and the router leaves #welcome once onboarded
    const saved = commit((next) => {
      next.settings.name = draft.name ?? ''
      next.settings.onboarded = true
      next.pets.push({ id: petId, name: draft.petName, species: draft.species, breed: draft.breed || undefined, birthday: draft.birthday || undefined, photoId })
      next.activePetId = petId
      next.reminders.push(...reminders)
    })
    if (!saved) { ui.onboarding.ready = false; return }
  } else ui.onboarding.step = step + 1
  transition(render)
}

// ---------- events ----------

document.addEventListener('click', (event) => {
  const target = event.target.closest('[data-action]')
  if (!target || (!data && !['backup-import', 'recovery-export', 'recovery-reset'].includes(target.dataset.action))) return
  if (target.tagName === 'A' && !['inbox-open', 'close-link'].includes(target.dataset.action)) event.preventDefault()
  runAction(target.dataset.action, { ...target.dataset }, target)
})

palette.addEventListener('click', (event) => {
  if (event.target === palette) return palette.close()
  runPalette(event.target.closest('[role=option]'))
})
palette.addEventListener('input', (event) => { if (event.target.id === 'palette-input') fillPalette(event.target.value) })
palette.addEventListener('keydown', (event) => {
  if (event.key === 'ArrowDown' || event.key === 'ArrowUp') { event.preventDefault(); movePalette(event.key === 'ArrowDown' ? 1 : -1) }
  if (event.key === 'Enter') { event.preventDefault(); runPalette(palette.querySelector('[aria-selected=true]')) }
})

document.addEventListener('keydown', (event) => {
  if ((event.ctrlKey || event.metaKey) && event.key.toLowerCase() === 'k' && data) {
    event.preventDefault()
    if (palette.open) palette.close()
    else if (!dialog.open) openPalette()
  }
})

const settingPaths = { theme: 'theme', motion: 'motion', dateFormat: 'dateFormat', clock: 'clock', unit: 'unit', currency: 'currency', weekStart: 'weekStart', name: 'name' }

document.addEventListener('change', (event) => {
  const input = event.target
  if (input.id === 'active-pet') {
    const id = input.value
    if (!commit((draft) => { draft.activePetId = id })) input.value = activePet()?.id
    $('#active-pet')?.focus({ preventScroll: true })
    return
  }
  if (input.id === 'backup-file' && input.files?.[0]) { importBackup(input.files[0]); input.value = ''; return }
  if (input.matches('[data-photo-input]')) return void choosePhoto(input)
  const setting = input.dataset.setting
  if (!setting) return
  if (setting === 'calendar-pet') { ui.calendar.pet = input.value; return render() }
  if (setting === 'calendar-category') { ui.calendar.category = input.value; return render() }
  if (setting === 'calendar-date') { if (isDateKey(input.value)) { ui.calendar.day = input.value; render() } return }
  if (setting === 'journal-kind') { ui.wellness.kind = input.value; $('#journal-list').innerHTML = journalList(data, activePet(), ui.wellness); return }
  const update = (draft) => {
    if (setting.startsWith('notify.')) draft.settings.notify[setting.slice(7)] = input.checked
    else draft.settings[settingPaths[setting]] = setting === 'weekStart' ? Number(input.value) : setting === 'name' ? input.value.trim() : input.value
  }
  const apply = () => commit(update, { message: 'Saved' })
  if (setting === 'theme') transition(apply)
  else apply()
})

document.addEventListener('input', (event) => {
  const input = event.target
  if (input.id === 'journal-search') {
    ui.wellness.q = input.value
    $('#journal-list').innerHTML = journalList(data, activePet(), ui.wellness)
  }
  if (input.matches('[data-crop]')) adjustCrop(input)
  if (dialog.contains(input) && onInput) onInput(dialog.querySelector('form'), event)
})

dialog.addEventListener('change', (event) => { if (onInput) onInput(dialog.querySelector('form'), event) })

dialog.addEventListener('submit', async (event) => {
  event.preventDefault()
  if (!onSubmit) return
  const form = event.target
  const submitButton = form.querySelector('[type=submit]')
  for (const field of form.querySelectorAll('[required]')) {
    if (!field.disabled && !field.closest('[hidden]') && !field.value.trim()) {
      formError(`${field.closest('label')?.firstChild?.textContent.trim() || 'This field'} is required.`)
      return field.focus()
    }
  }
  submitButton?.setAttribute('disabled', '')
  try {
    const problem = await onSubmit(new FormData(form), form)
    formError(problem || (!storageError.hidden ? storageError.textContent : ''))
  } finally {
    submitButton?.removeAttribute('disabled')
  }
})

dialog.addEventListener('close', () => {
  onSubmit = null
  onInput = null
  const again = opener?.isConnected ? opener : openerKey && main.querySelector(openerKey)
  if (again) again.focus({ preventScroll: true })
  else focusHeading()
})

main.addEventListener('submit', (event) => {
  if (event.target.matches('[data-onboard]')) { event.preventDefault(); submitOnboarding(event.target) }
})

// Chart tooltips for pointer, touch and keyboard.
function showTip(point) {
  const box = point.getBoundingClientRect()
  tip.textContent = point.dataset.label
  tip.hidden = false
  tip.style.left = `${Math.min(Math.max(box.left + box.width / 2, 80), window.innerWidth - 80)}px`
  tip.style.top = `${box.top + window.scrollY - 10}px`
  main.querySelectorAll('.point.active').forEach((item) => item.classList.remove('active'))
  point.classList.add('active')
}
main.addEventListener('pointermove', (event) => {
  const svg = event.target.closest('.weight-chart svg')
  if (!svg) return
  const points = [...svg.querySelectorAll('.point')]
  const nearest = points.reduce((best, point) => {
    const distance = Math.abs(point.getBoundingClientRect().left + 5 - event.clientX)
    return distance < best.distance ? { point, distance } : best
  }, { point: null, distance: Infinity })
  if (nearest.point) showTip(nearest.point)
})
main.addEventListener('pointerleave', () => { tip.hidden = true }, true)
main.addEventListener('focusin', (event) => { if (event.target.matches('.point')) showTip(event.target) })
main.addEventListener('focusout', (event) => { if (event.target.matches('.point')) tip.hidden = true })

window.addEventListener('hashchange', () => {
  closeDialog()
  if (palette.open) palette.close()
  transition(() => { if (render()) focusHeading() })
})

// Another tab saved: reload so this tab's next save does not overwrite that change.
window.addEventListener('storage', (event) => {
  if (event.key === keys.mode) mode = readMode()
  else if (event.key !== storeKey() && event.key !== null) return
  load()
  if (!dialog.open) render()
  else applyAppearance()
})

let resizeFrame
window.addEventListener('resize', () => {
  cancelAnimationFrame(resizeFrame)
  resizeFrame = requestAnimationFrame(() => drawPawPaths(main))
})

media.dark.addEventListener('change', render)
media.reduce.addEventListener('change', render)
document.addEventListener('visibilitychange', () => {
  root.dataset.hidden = String(document.hidden)
  if (!document.hidden) tick()
})

// Midnight rollover, and overdue labels that change as time passes.
function tick() {
  const now = dateKey()
  const page = route().page
  const idle = !dialog.open && !palette.open && (document.activeElement === document.body || !main.contains(document.activeElement))
  if (now !== today) {
    if (ui.calendar.day === today) ui.calendar.day = now
    today = now
    if (!dialog.open) render()
  } else if (idle && ['today', 'calendar', 'inbox'].includes(page)) render()
}
setInterval(tick, 60_000)

load()
render()
if ('serviceWorker' in navigator && window.isSecureContext) navigator.serviceWorker.register('./sw.js').catch(() => {})
