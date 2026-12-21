import { addDays, addMonths, careForDay, categories, monthStart, rowStatus, weekStart } from '../care.mjs'
import { icon } from '../art.mjs'
import { formatDate, formatTime, monthDays, relativeDay } from '../format.mjs'
import { upcomingDates } from '../insights.mjs'
import { button, empty, escape, iconButton, options, sectionHead, taskRow, tile } from '../ui.mjs'

const viewNames = { day: 'Day', week: 'Week', month: 'Month' }

function rowsFor(data, filter, day) {
  const rows = careForDay(data, filter.pet === 'all' ? null : filter.petId, day)
  return filter.category === 'all' ? rows : rows.filter((row) => row.reminder.category === filter.category)
}

function dayCell(data, filter, day, { selected, today, now, month }) {
  const rows = rowsFor(data, filter, day)
  const due = rows.filter((row) => !row.skipped)
  const done = due.filter((row) => row.done).length
  const overdue = rows.some((row) => rowStatus(row, day, now) === 'overdue')
  const state = !due.length ? 'none' : done === due.length ? 'full' : overdue ? 'overdue' : 'open'
  const outside = month && day.slice(0, 7) !== month
  const describe = !due.length ? 'nothing planned' : `${done} of ${due.length} done${overdue ? ', some overdue' : ''}`
  return `<button type="button" class="day-cell${outside ? ' outside' : ''}" data-action="calendar-day" data-day="${day}" data-state="${state}"
    aria-pressed="${day === selected}" ${day === today ? 'aria-current="date"' : ''} aria-label="${formatDate(day, 'long')}, ${describe}">
    <span class="day-name">${formatDate(day, 'weekday')}</span><strong>${Number(day.slice(8))}</strong>
    <span class="day-count">${due.length ? `<span>${due.length}</span>` : ''}${overdue ? icon('clock', 'overdue-mark') : state === 'full' ? icon('check', 'full-mark') : ''}</span>
  </button>`
}

function grid(data, filter, selected, today, now) {
  const first = data.settings.weekStart
  if (filter.view === 'week') {
    const start = weekStart(selected, first)
    return `<div class="week-cells">${Array.from({ length: 7 }, (_, i) => dayCell(data, filter, addDays(start, i), { selected, today, now })).join('')}</div>`
  }
  const month = selected.slice(0, 7)
  const start = weekStart(monthStart(selected), first)
  const weeks = Math.ceil((((new Date(`${monthStart(selected)}T12:00`).getDay() - first + 7) % 7) + monthDays(selected)) / 7)
  const heads = Array.from({ length: 7 }, (_, i) => `<span aria-hidden="true">${formatDate(addDays(start, i), 'narrow')}</span>`).join('')
  const cells = Array.from({ length: weeks * 7 }, (_, i) => dayCell(data, filter, addDays(start, i), { selected, today, now, month })).join('')
  return `<div class="month-grid"><div class="month-heads">${heads}</div><div class="month-cells">${cells}</div></div>`
}

function rangeTitle(filter, selected) {
  if (filter.view === 'month') return formatDate(selected, 'month')
  if (filter.view === 'day') return formatDate(selected, 'long')
  const start = weekStart(selected, filter.weekStart)
  return `${formatDate(start, 'short')} to ${formatDate(addDays(start, 6), 'short')}`
}

function summary(data, filter, selected, today) {
  let from = selected
  let to = selected
  if (filter.view === 'week') { from = weekStart(selected, filter.weekStart); to = addDays(from, 6) }
  if (filter.view === 'month') { from = monthStart(selected); to = addDays(addMonths(from, 1), -1) }
  let due = 0
  let done = 0
  let planned = 0
  for (let day = from; day <= to; day = addDays(day, 1)) {
    const rows = rowsFor(data, filter, day).filter((row) => !row.skipped)
    if (day <= today) { due += rows.length; done += rows.filter((row) => row.done).length } else planned += rows.length
  }
  const parts = []
  if (due) parts.push(`${done} of ${due} task${due === 1 ? "" : "s"} done`)
  if (planned) parts.push(`${planned} still planned`)
  return parts.length ? `${parts.join(', ')} ${filter.view === 'day' ? 'on this day' : `this ${filter.view}`}.` : `Nothing planned this ${filter.view}.`
}

export function calendarView(data, pet, filter, selected, today, now) {
  const step = filter.view === 'month' ? 'month' : filter.view === 'week' ? 'week' : 'day'
  const rows = rowsFor(data, filter, selected)
  const allPets = filter.pet === 'all'
  const pets = data.pets.filter((item) => !item.archived)
  const petChoices = { active: `${pet.name} (active pet)`, ...(pets.length > 1 ? { all: 'All pets' } : {}) }
  const categoryChoices = { all: 'All categories', ...Object.fromEntries(Object.entries(categories).map(([key, value]) => [key, value.label])) }
  const appointments = upcomingDates(data, allPets ? null : pet.id, today, 60).filter((item) => item.kind !== 'milestone').slice(0, 5)
  return `<header class="page-head">
      <h1>Calendar</h1>
      <p class="lede">${allPets ? 'Care for all your pets' : `${escape(pet.name)}’s care plan`}. ${summary(data, filter, selected, today)}</p>
    </header>
    <div class="calendar-layout">
      <section class="calendar-panel tone-peach" aria-label="Choose a date">
        <div class="calendar-toolbar">
          <div class="calendar-nav">
            ${iconButton('left', 'calendar-step', `Previous ${step}`, { offset: -1 })}
            <h2 aria-live="polite">${rangeTitle(filter, selected)}</h2>
            ${iconButton('right', 'calendar-step', `Next ${step}`, { offset: 1 })}
          </div>
          <div class="calendar-tools">
            ${selected !== today ? button('Today', 'calendar-today', { variant: 'outline small' }) : ''}
            <div class="segmented" role="group" aria-label="Calendar view">${Object.entries(viewNames).map(([key, label]) =>
              `<button type="button" data-action="calendar-view" data-view="${key}" aria-pressed="${filter.view === key}">${label}</button>`).join('')}</div>
          </div>
        </div>
        ${filter.view === 'day' ? '' : grid(data, filter, selected, today, now)}
        <div class="calendar-filters">
          <label>Pet<select data-setting="calendar-pet">${options(petChoices, allPets ? 'all' : 'active')}</select></label>
          <label>Category<select data-setting="calendar-category">${options(categoryChoices, filter.category)}</select></label>
          <label>Go to date<input type="date" data-setting="calendar-date" value="${selected}"></label>
        </div>
      </section>
      <section class="agenda" aria-labelledby="agenda-title">
        ${sectionHead(`<span id="agenda-title">${selected === today ? 'Today' : formatDate(selected, 'long')}</span>`, button('Add', 'reminder-add', { iconName: 'plus', aria: 'Add reminder on this day' }))}
        ${rows.length ? `<ol class="timeline" data-pawpath aria-label="Care on ${formatDate(selected, 'long')}">${rows.map((row) => taskRow(row, selected, { today, now, pets: data.pets, showPet: allPets })).join('')}</ol>`
          : empty({ pet, mood: 'idle', title: filter.category === 'all' ? 'A free day' : 'Nothing in this category', body: selected < today ? 'Nothing was planned on this day.' : 'Nothing is planned yet. Add a reminder for this day.', action: selected < today ? '' : 'reminder-add', label: 'Add reminder' })}
        <div class="appointments">
          <h3>Upcoming appointments</h3>
          ${appointments.length ? `<ul class="date-list">${appointments.map((item) => `<li>${tile(item.icon, 'lilac')}<div><strong>${escape(item.title)}</strong>
            <span class="muted">${formatDate(item.date, 'short')}${item.time ? `, ${formatTime(item.time)}` : ''} (${relativeDay(item.date, today)})</span></div>
            <button class="text-link" type="button" data-action="calendar-day" data-day="${item.date}">Show day</button></li>`).join('')}</ul>`
            : '<p class="muted">No vet visits or vaccinations in the next two months.</p>'}
        </div>
      </section>
    </div>`
}
