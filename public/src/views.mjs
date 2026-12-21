import { addDays, careForDay, categories, dateKey, formatDay, formatTime, weekStart } from './care.mjs'

export const escape = (value = '') => String(value).replace(/[&<>"']/g, (char) =>
  ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char])

export const pages = [
  { id: 'today', name: 'Today', mark: '⌂' },
  { id: 'calendar', name: 'Calendar', mark: '▦' },
  { id: 'wellness', name: 'Wellness', mark: '♡' },
  { id: 'pets', name: 'Pets', mark: '♧' },
]

export const repeats = { once: 'Does not repeat', daily: 'Every day', weekly: 'Every week' }
const entryTypes = { weight: 'Weight', note: 'Care note', vet: 'Vet visit', vaccine: 'Vaccination' }
const species = { Dog: 'Dog', Cat: 'Cat', Bird: 'Bird', Rabbit: 'Rabbit', Other: 'Other' }
const mark = (glyph, extra = '') => `<span class="mark ${extra}" aria-hidden="true">${glyph}</span>`

function avatar(pet, extra = '') {
  return pet?.sample
    ? `<img class="avatar ${extra}" src="./assets/milo.webp" alt="">`
    : `<span class="avatar ${extra}" aria-hidden="true">${escape(pet?.name.slice(0, 1).toUpperCase() ?? 'P')}</span>`
}

export function navigation(page) {
  return pages.map((item) => `<a href="#${item.id}" ${page === item.id ? 'aria-current="page"' : ''}>${mark(item.mark)}<span>${item.name}</span></a>`).join('')
}

const options = (items, selected) => Object.entries(items).map(([key, label]) =>
  `<option value="${escape(key)}"${key === selected ? ' selected' : ''}>${escape(label)}</option>`).join('')

export function petPicker(data) {
  const pet = data.pets.find((item) => item.id === data.activePetId)
  if (!pet) return `<button class="button outline" type="button" data-action="pet-add">Add a pet</button>`
  return `<label class="pet-picker">${avatar(pet)}<span class="sr-only">Active pet</span>
    <select id="active-pet">${options(Object.fromEntries(data.pets.map((item) => [item.id, item.name])), pet.id)}</select></label>`
}

const empty = (title, body, action, label) => `<div class="empty"><h3>${title}</h3><p>${body}</p>
  <button class="button outline" type="button" data-action="${action}">${label}</button></div>`

function taskList(rows, day) {
  if (!rows.length) return empty('Nothing planned', 'Add a reminder for meals, walks or appointments.', 'reminder-add', 'Add reminder')
  return `<ul class="tasks">${rows.map(({ reminder, originalDay, time, done, snoozed }) => {
    const category = categories[reminder.category]
    const title = escape(reminder.title)
    const attrs = `data-id="${escape(reminder.id)}" data-day="${originalDay}"`
    return `<li class="task ${done ? 'done' : ''}">
      <span class="task-time">${formatTime(time)}</span>
      <span class="task-node" aria-hidden="true"></span>
      <div class="task-card">
        ${mark(category.mark, `category ${category.color}`)}
        <button class="task-info" type="button" data-action="task-open" ${attrs}>
          <strong>${title}</strong><span>${category.label}${snoozed && !done ? ' · Snoozed' : ''}</span>
        </button>
        ${day <= dateKey() ? `<button type="button" class="check" data-action="task-toggle" ${attrs}
          aria-label="Mark ${title} complete" aria-pressed="${done}">${done ? '<span aria-hidden="true">✓</span>' : ''}</button>` : ''}
      </div>
    </li>`
  }).join('')}</ul>`
}

function sectionHeading(title, action, label) {
  return `<div class="section-heading"><h2>${title}</h2><button class="button outline" type="button" data-action="${action}"><span aria-hidden="true">+</span> ${label}</button></div>`
}

export function todayView(data, pet, today) {
  const tasks = careForDay(data, pet.id, today)
  const finished = tasks.filter((item) => item.done).length
  const next = tasks.find((item) => !item.done)
  const name = escape(pet.name)
  const week = Array.from({ length: 7 }, (_, index) => addDays(weekStart(today), index))
  return `<header class="page-head"><p>${formatDay(today)}</p><h1>Today with ${name}</h1></header>
    <section class="hero" aria-label="Today's care progress"><div class="hero-copy">
      <p class="meta">${pet.sample ? 'Sample pet' : escape(pet.breed || pet.species)}</p>
      <h2>${tasks.length && finished === tasks.length ? 'All tasks complete' : 'Daily care plan'}</h2>
      <div class="progress-label"><strong>${finished} of ${tasks.length}</strong><span>tasks complete</span></div>
      <progress max="${tasks.length || 1}" value="${finished}" aria-label="Tasks complete"></progress>
    </div>${pet.sample ? '<img class="hero-image" src="./assets/milo.webp" alt="Milo, a golden retriever" fetchpriority="high">' : avatar(pet, 'hero-avatar')}</section>
    <div class="dashboard">
      <section class="timeline">${sectionHeading('Care timeline', 'reminder-add', 'Add reminder')}${taskList(tasks, today)}</section>
      <aside class="dashboard-aside">
        <section class="side-card"><h2>This week</h2><div class="preview-week">${week.map((day) =>
          `<span class="${day === today ? 'current' : ''}">${formatDay(day, { weekday: 'narrow' })}<strong>${Number(day.slice(-2))}</strong></span>`).join('')}</div><a href="#calendar">Open calendar <span aria-hidden="true">↗</span></a></section>
        ${next ? `<section class="side-card next-up"><h2>Up next</h2><p class="next-name">${escape(next.reminder.title)}</p><p>${formatTime(next.time)}${next.snoozed ? ' · Snoozed' : ''}</p></section>` : ''}
      </aside>
    </div>`
}

export function calendarView(data, pet, selected, today) {
  const start = weekStart(selected)
  const days = Array.from({ length: 7 }, (_, index) => addDays(start, index))
  return `<header class="page-head"><p>${escape(pet.name)}’s schedule</p><h1>Calendar</h1></header>
    <section class="calendar-panel" aria-label="Care calendar">
      <div class="calendar-head">
        <button class="icon-button" type="button" data-action="calendar-week" data-offset="-7" aria-label="Previous week">‹</button>
        <h2>${formatDay(start, { month: 'long', day: 'numeric' })} – ${formatDay(days[6], { month: 'long', day: 'numeric' })}</h2>
        <button class="icon-button" type="button" data-action="calendar-week" data-offset="7" aria-label="Next week">›</button>
      </div>
      <div class="calendar-days">${days.map((day) => `<button type="button" data-action="calendar-day" data-day="${day}"
        aria-pressed="${day === selected}" ${day === today ? 'aria-current="date"' : ''}>
        <span>${formatDay(day, { weekday: 'short' })}</span><strong>${Number(day.slice(-2))}</strong>
        <span class="sr-only">${formatDay(day, { month: 'long', year: 'numeric' })}</span>
        <span class="day-dot ${careForDay(data, pet.id, day).length ? 'scheduled' : ''}" aria-hidden="true"></span>
      </button>`).join('')}</div>
      <label class="date-picker">Jump to date <input type="date" id="calendar-date" value="${selected}"></label>
    </section>
    <section class="timeline">${sectionHeading(formatDay(selected, { weekday: 'long', day: 'numeric', month: 'short' }), 'reminder-add', 'Add reminder')}
    ${taskList(careForDay(data, pet.id, selected), selected)}</section>`
}

export function wellnessView(data, pet) {
  // Reversed first so that, on the same date, the entry added last counts as newest.
  const entries = data.entries.filter((entry) => entry.petId === pet.id).reverse().sort((a, b) => b.date.localeCompare(a.date))
  const [latest, previous] = entries.filter((entry) => entry.kind === 'weight')
  const difference = previous ? Number((latest.weight - previous.weight).toFixed(2)) : 0
  return `<header class="page-head"><p>${escape(pet.name)}’s health journal</p><h1>Wellness</h1></header>
    <section class="wellness-summary"><div><p class="meta">Latest weight</p>
      <h2>${latest ? `${latest.weight} <span>kg</span>` : 'No weight logged'}</h2>
      <p>${latest ? formatDay(latest.date, { month: 'short', day: 'numeric', year: 'numeric' }) : 'Add a weight entry when you’re ready.'}</p></div>
      ${previous ? `<span class="pill lilac">${difference > 0 ? '+' : ''}${difference} kg since previous entry</span>` : ''}
    </section>
    <section>${sectionHeading('Journal', 'entry-add', 'Log entry')}
    ${entries.length ? `<ul class="record-list">${entries.map((entry) => `<li>
      ${mark(entry.kind === 'weight' ? '↗' : '+', 'category lilac')}
      <div><strong>${entryTypes[entry.kind]}${entry.kind === 'weight' ? ` · ${entry.weight} kg` : ''}</strong>
        <p>${formatDay(entry.date, { month: 'long', day: 'numeric', year: 'numeric' })}</p>
        ${entry.notes ? `<p class="record-notes">${escape(entry.notes)}</p>` : ''}</div>
      <button class="button outline" type="button" data-action="entry-edit" data-id="${escape(entry.id)}" aria-label="Edit ${entryTypes[entry.kind].toLowerCase()} entry">Edit</button></li>`).join('')}</ul>`
      : empty('Your journal is empty', 'Keep a record of weights, vet visits and care notes.', 'entry-add', 'Log first entry')}</section>`
}

export function petsView(data) {
  return `<header class="page-head"><h1>My pets</h1></header>
    ${data.pets.length ? `<section>${sectionHeading('Profiles', 'pet-add', 'Add pet')}
      <ul class="record-list pets-list">${data.pets.map((pet) => `<li>${avatar(pet)}<div><strong>${escape(pet.name)}</strong>
        <p>${escape(pet.breed || pet.species)}${pet.sample ? ' · Sample pet' : ''}</p></div>
        <button class="button outline" type="button" data-action="pet-edit" data-id="${escape(pet.id)}" aria-label="Edit ${escape(pet.name)}">Edit</button>
      </li>`).join('')}</ul></section>` : `<img class="welcome-photo" src="./assets/welcome.webp" alt="A golden retriever and a tabby cat">
      ${empty('Add your first pet', 'Give each pet a care schedule and a wellness journal.', 'pet-add', 'Add pet')}`}
    <p class="device-note">PawPal saves your pets, reminders and journal on this device.</p>`
}

export function petForm(pet) {
  return `<label>Name<input name="name" maxlength="36" required value="${escape(pet?.name)}" autocomplete="off"></label>
    <label>Species<select name="species">${options(species, pet?.species ?? 'Dog')}</select></label>
    <label>Breed <span class="optional">(optional)</span><input name="breed" maxlength="48" value="${escape(pet?.breed)}"></label>`
}

export function reminderForm(reminder, selected) {
  return `<label>Reminder name<input name="title" maxlength="64" required value="${escape(reminder?.title)}"></label>
    <div class="form-row"><label>Date<input name="date" type="date" required value="${reminder?.date ?? selected}"></label>
    <label>Time<input name="time" type="time" required value="${reminder?.time ?? '08:00'}"></label></div>
    <label>Category<select name="category">${options(Object.fromEntries(Object.entries(categories).map(([key, value]) => [key, value.label])), reminder?.category ?? 'other')}</select></label>
    <label>Repeat<select name="repeat">${options(repeats, reminder?.repeat ?? 'once')}</select></label>
    <label>Notes <span class="optional">(optional)</span><textarea name="notes" rows="3" maxlength="600">${escape(reminder?.notes)}</textarea></label>`
}

export function entryForm(entry) {
  const showWeight = !entry || entry.kind === 'weight'
  return `<label>Entry type<select name="kind">${options(entryTypes, entry?.kind ?? 'weight')}</select></label>
    <div class="form-row"><label>Date<input name="date" type="date" max="${dateKey()}" required value="${entry?.date ?? dateKey()}"></label>
    <label data-weight ${showWeight ? '' : 'hidden'}>Weight (kg)<input name="weight" type="number" min="0.01" max="999" step="0.01" value="${entry?.weight ?? ''}" ${showWeight ? 'required' : 'disabled'}></label></div>
    <label>Notes <span class="optional" ${showWeight ? '' : 'hidden'}>(optional)</span><textarea name="notes" rows="3" maxlength="600" ${showWeight ? '' : 'required'}>${escape(entry?.notes)}</textarea></label>`
}
