import { addDays, careForDay, dateKey, formatTime, removePet, removeReminder, setOutcome, snoozeUntil } from './care.mjs'
import { loadCare, saveCare } from './storage.mjs'
import {
  calendarView, entryForm, escape, navigation, pages, petForm, petPicker, petsView,
  reminderForm, repeats, todayView, wellnessView,
} from './views.mjs'

const main = document.querySelector('main')
const nav = document.querySelector('#navigation')
const picker = document.querySelector('#pet-control')
const dialog = document.querySelector('#editor')
const status = document.querySelector('#status')
const storageError = document.querySelector('#storage-error')
let today = dateKey()
let calendarDay = today
let page = ''
let opener
let onSubmit
let statusTimer
let data

try {
  data = loadCare()
} catch {
  storageError.hidden = false
  storageError.textContent = 'PawPal could not read its saved data in this browser. Your data has not been changed.'
}

const activePet = () => data.pets.find((pet) => pet.id === data.activePetId) ?? data.pets[0]
const newId = () => crypto.randomUUID?.() ?? Array.from(crypto.getRandomValues(new Uint32Array(4))).join('-')
const currentPage = () => pages.find(({ id }) => id === location.hash.slice(1))?.id ?? 'today'
const focusPage = () => main.querySelector('h1')?.focus({ preventScroll: true })

function render() {
  page = currentPage()
  nav.innerHTML = navigation(data && !activePet() ? 'pets' : page)
  if (!data) return
  picker.innerHTML = petPicker(data)
  const pet = activePet()
  if (page === 'pets' || !pet) main.innerHTML = petsView(data)
  else if (page === 'calendar') main.innerHTML = calendarView(data, pet, calendarDay, today)
  else if (page === 'wellness') main.innerHTML = wellnessView(data, pet)
  else main.innerHTML = todayView(data, pet, today)
  main.querySelector('h1').tabIndex = -1
}

function notify(message) {
  clearTimeout(statusTimer)
  status.textContent = message
  status.hidden = false
  statusTimer = setTimeout(() => { status.hidden = true }, 4000)
}

function commit(change, message) {
  const draft = structuredClone(data)
  change(draft)
  try {
    saveCare(draft)
  } catch {
    storageError.hidden = false
    storageError.textContent = 'PawPal could not save this change. Check that this browser allows local storage and has free space.'
    return false
  }
  data = draft
  storageError.hidden = true
  render()
  if (message) notify(message)
  return true
}

function editor(title, body, submitLabel, submit, extras = '') {
  if (!dialog.open) opener = document.activeElement
  dialog.innerHTML = `<div class="dialog-heading"><h2 id="editor-title">${title}</h2>
    <button class="icon-button" type="button" data-action="close" aria-label="Close">×</button></div>
    <form><div class="form-content">${body}</div><p class="form-error" role="alert" hidden></p>
      <div class="dialog-actions">${extras}
      ${submitLabel ? `<button class="button primary" type="submit">${submitLabel}</button>` : ''}
      </div></form>`
  onSubmit = submit
  if (!dialog.open) dialog.showModal()
  else dialog.querySelector('button').focus()
}

function confirmRemoval(title, text, change) {
  editor(title, `<p>${text}</p>`, 'Delete', () => {
    if (commit(change, 'Deleted')) dialog.close()
  }, '<button class="button outline" type="button" data-action="close">Cancel</button>')
}

function editPet(pet) {
  editor(pet ? 'Edit pet' : 'Add a pet', petForm(pet), pet ? 'Save changes' : 'Add pet', (fields) => {
    const name = fields.get('name').trim()
    if (!name) return 'Enter your pet’s name.'
    const next = { ...pet, id: pet?.id ?? newId(), name, species: fields.get('species'), breed: fields.get('breed').trim() }
    if (commit((draft) => {
      draft.pets = pet ? draft.pets.map((item) => item.id === pet.id ? next : item) : [...draft.pets, next]
      draft.activePetId = next.id
    }, pet ? 'Pet profile saved' : 'Pet added')) {
      dialog.close()
      if (!pet) location.hash = 'today'
    }
  }, pet ? `<button class="button danger" type="button" data-action="pet-delete" data-id="${escape(pet.id)}">Delete pet</button>` : '')
}

function editReminder(reminder) {
  const selected = page === 'calendar' ? calendarDay : today
  editor(reminder ? 'Edit reminder' : 'New reminder', reminderForm(reminder, selected), 'Save reminder', (fields) => {
    const title = fields.get('title').trim()
    if (!title) return 'Enter a reminder name.'
    const next = {
      id: reminder?.id ?? newId(), petId: reminder?.petId ?? activePet().id, title,
      date: fields.get('date'), time: fields.get('time'), category: fields.get('category'),
      repeat: fields.get('repeat'), notes: fields.get('notes').trim(),
    }
    if (commit((draft) => {
      draft.reminders = reminder ? draft.reminders.map((item) => item.id === reminder.id ? next : item) : [...draft.reminders, next]
    }, 'Reminder saved')) dialog.close()
  }, reminder ? `<button class="button danger" type="button" data-action="reminder-delete" data-id="${escape(reminder.id)}">Delete reminder</button>` : '')
}

function editEntry(entry) {
  editor(entry ? 'Edit journal entry' : 'Log a wellness entry', entryForm(entry), 'Save entry', (fields) => {
    const kind = fields.get('kind')
    const notes = fields.get('notes').trim()
    if (kind !== 'weight' && !notes) return 'Add a note for this entry.'
    const next = { id: entry?.id ?? newId(), petId: entry?.petId ?? activePet().id, kind, date: fields.get('date'), notes }
    if (kind === 'weight') next.weight = Number(fields.get('weight'))
    if (commit((draft) => {
      draft.entries = entry ? draft.entries.map((item) => item.id === entry.id ? next : item) : [...draft.entries, next]
    }, 'Journal entry saved')) dialog.close()
  }, entry ? `<button class="button danger" type="button" data-action="entry-delete" data-id="${escape(entry.id)}">Delete entry</button>` : '')
}

function openTask(reminder, originalDay) {
  const viewingDay = page === 'calendar' ? calendarDay : today
  const item = careForDay(data, reminder.petId, viewingDay).find((row) =>
    row.reminder.id === reminder.id && row.originalDay === originalDay)
  if (!item) return
  const attrs = `data-id="${escape(reminder.id)}" data-day="${originalDay}"`
  editor(escape(reminder.title), `<p class="task-detail-time">${formatTime(item.time)} · ${repeats[reminder.repeat]}</p>
    ${reminder.notes ? `<p class="record-notes">${escape(reminder.notes)}</p>` : ''}
    ${!item.done && viewingDay === today ? `<fieldset class="snooze"><legend>Snooze</legend>
      <div><button class="button outline" type="button" data-action="snooze" data-minutes="10" ${attrs}>10 minutes</button>
      <button class="button outline" type="button" data-action="snooze" data-minutes="30" ${attrs}>30 minutes</button></div>
    </fieldset>` : ''}`, '', null,
    `<button class="button outline" type="button" data-action="reminder-edit" ${attrs}>Edit reminder</button>`)
}

function restoreFocus(action, id, day) {
  const controls = main.querySelectorAll('[data-action]')
  const match = [...controls].find((control) =>
    control.dataset.action === action && control.dataset.id === id && control.dataset.day === day)
  if (match) match.focus({ preventScroll: true })
  else focusPage()
}

document.addEventListener('click', (event) => {
  const button = event.target.closest('button[data-action]')
  if (!button || !data) return
  const { action, id, day, offset, minutes } = button.dataset
  const reminder = data.reminders.find((item) => item.id === id)
  const pet = data.pets.find((item) => item.id === id)
  const entry = data.entries.find((item) => item.id === id)
  switch (action) {
    case 'close': dialog.close(); break
    case 'pet-add': editPet(); break
    case 'pet-edit': editPet(pet); break
    case 'pet-delete':
      confirmRemoval(`Delete ${escape(pet.name)}?`, 'This also deletes this pet’s reminders and wellness journal.', (draft) => removePet(draft, id))
      break
    case 'reminder-add': editReminder(); break
    case 'reminder-edit': editReminder(reminder); break
    case 'reminder-delete':
      confirmRemoval('Delete reminder?', 'This removes all dates for this reminder.', (draft) => removeReminder(draft, id))
      break
    case 'entry-add': editEntry(); break
    case 'entry-edit': editEntry(entry); break
    case 'entry-delete':
      confirmRemoval('Delete journal entry?', 'This removes the entry from this pet’s journal.', (draft) => {
        draft.entries = draft.entries.filter((item) => item.id !== id)
      })
      break
    case 'task-open': openTask(reminder, day); break
    case 'task-toggle': {
      const outcome = data.outcomes[id]?.[day]
      if (commit((draft) => setOutcome(draft, id, day, { done: !outcome?.done }),
        outcome?.done ? 'Marked as incomplete' : 'Marked as complete')) restoreFocus(action, id, day)
      break
    }
    case 'snooze': {
      const until = snoozeUntil(data.outcomes[id]?.[day], day, reminder.time, Number(minutes))
      if (commit((draft) => setOutcome(draft, id, day, { snoozedUntil: until.toISOString(), done: false }), `Snoozed for ${minutes} minutes`)) dialog.close()
      break
    }
    case 'calendar-day':
    case 'calendar-week':
      calendarDay = day ?? addDays(calendarDay, Number(offset))
      render()
      restoreFocus('calendar-day', undefined, calendarDay)
      break
  }
})

document.addEventListener('change', (event) => {
  const input = event.target
  if (input.id === 'active-pet') {
    if (!commit((draft) => { draft.activePetId = input.value })) input.value = activePet().id
    document.querySelector('#active-pet')?.focus({ preventScroll: true })
  }
  if (input.id === 'calendar-date' && input.value) {
    calendarDay = input.value
    render()
    document.querySelector('#calendar-date').focus({ preventScroll: true })
  }
  if (input.name === 'kind' && dialog.contains(input)) {
    const weight = dialog.querySelector('[data-weight]')
    const field = weight.querySelector('input')
    const show = input.value === 'weight'
    weight.hidden = !show
    field.disabled = !show
    field.required = show
    dialog.querySelector('textarea').required = !show
    const optional = dialog.querySelector('textarea').previousElementSibling
    if (optional) optional.hidden = !show
  }
})

dialog.addEventListener('submit', (event) => {
  event.preventDefault()
  if (!onSubmit) return
  const error = onSubmit(new FormData(event.target)) ?? (!storageError.hidden ? storageError.textContent : '')
  const errorBox = dialog.querySelector('.form-error')
  errorBox.textContent = error ?? ''
  errorBox.hidden = !error
})

document.querySelector('.skip').addEventListener('click', (event) => {
  event.preventDefault()
  main.focus()
})

dialog.addEventListener('close', () => {
  if (opener?.isConnected) opener.focus({ preventScroll: true })
  else focusPage()
})

// Another tab saved: reload so this tab's next save does not overwrite that change.
window.addEventListener('storage', (event) => {
  if (event.storageArea !== localStorage) return
  try {
    data = loadCare()
  } catch {
    return
  }
  render()
})

window.addEventListener('hashchange', () => {
  render()
  window.scrollTo(0, 0)
  focusPage()
})

setInterval(() => {
  const now = dateKey()
  if (now === today) return
  if (calendarDay === today) calendarDay = now
  today = now
  render()
}, 30_000)

render()
if ('serviceWorker' in navigator && window.isSecureContext) {
  navigator.serviceWorker.register('./sw.js').catch(() => {})
}
