import { addDays, careForDay, categories, rowStatus, weekStart } from '../care.mjs'
import { companion, icon, pawPathLine, petPortrait } from '../art.mjs'
import { ring, sparkline } from '../charts.mjs'
import { ageText, formatDate, formatTime, formatWeight, formatWeightChange, minutesUntil, relativeDay, relativeMinutes, timeOfDay } from '../format.mjs'
import { inRange, upcomingDates, weightSeries, weightSummary } from '../insights.mjs'
import { avatar, button, dataAttrs, empty, escape, iconButton, sectionHead, taskRow, tile } from '../ui.mjs'

const greetings = { morning: 'Good morning', afternoon: 'Good afternoon', evening: 'Good evening', night: 'Hello' }

function subline(pet, rows, pending, now) {
  if (!rows.length) return `Nothing is planned for ${escape(pet.name)} today.`
  if (!pending.length) return 'All caught up. Enjoy some time together.'
  if (pending.length === 1) return `Just one more thing for ${escape(pet.name)} today.`
  const next = pending[0]
  if (next.reminder.category === 'walk') return `${escape(pet.name)} is ready for a walk.`
  if (next.reminder.category === 'meal') return `${escape(pet.name)} is looking forward to ${escape(next.reminder.title.toLowerCase())}.`
  return `${pending.length} things left for ${escape(pet.name)} today.`
}

function upNext(pet, next, today, now, data) {
  if (!next) {
    const tomorrow = addDays(today, 1)
    const first = careForDay(data, pet.id, tomorrow)[0]
    return `<section class="up-next all-done" aria-labelledby="next-title">
      <div class="all-done-art">${companion(pet, 'sleep', `${pet.name} resting`)}</div>
      <div><h2 id="next-title">All done for today</h2>
        <p>${escape(pet.name)} has everything ${escape(pet.sex === 'female' ? 'she' : pet.sex === 'male' ? 'he' : 'they')} needed today.${first ? ` Tomorrow starts with ${escape(first.reminder.title)} at ${formatTime(first.time)}.` : ''}</p>
        <div class="button-row">${button('Save a memory', 'memory-add', { iconName: 'memories' })}${button('Plan tomorrow', 'go', { iconName: 'calendar', data: { href: `#calendar/${tomorrow}` } })}</div>
      </div></section>`
  }
  const status = rowStatus(next, today, now)
  const minutes = minutesUntil(today, next.time, now)
  const category = categories[next.reminder.category]
  const when = status === 'overdue' ? `Was due ${relativeMinutes(minutes)}` : Math.abs(minutes) < 1 ? 'Due now' : `Due ${relativeMinutes(minutes)}`
  const ids = { id: next.reminder.id, day: next.originalDay }
  return `<section class="up-next" data-status="${status}" aria-labelledby="next-title">
    <h2 id="next-title" class="up-next-label">Up next</h2>
    <div class="up-next-main">${tile(category.icon, category.tone)}
      <div><p class="up-next-title">${escape(next.reminder.title)}</p>
      <p class="up-next-when"><time>${formatTime(next.time)}</time><span class="${status === 'overdue' ? 'status status-overdue' : ''}">${when}</span></p></div>
    </div>
    ${next.reminder.notes ? `<p class="up-next-note">${escape(next.reminder.notes)}</p>` : ''}
    <div class="button-row">
      <button class="button primary" type="button" data-action="task-toggle" ${dataAttrs(ids)}>${icon('check')}<span>Mark done</span></button>
      ${button('Snooze 10 min', 'snooze-quick', { iconName: 'snooze', data: { ...ids, minutes: 10 } })}
    </div>
  </section>`
}

function parts(rows) {
  const groups = [['Morning', (t) => t < '12:00'], ['Afternoon', (t) => t >= '12:00' && t < '17:00'], ['Evening', (t) => t >= '17:00']]
  return groups.map(([name, test]) => [name, rows.filter((row) => test(row.time))]).filter(([, list]) => list.length)
}

function timeline(data, pet, rows, today, now) {
  if (!rows.length) return empty({ pet, title: 'Nothing planned yet', body: `Add meals, walks or medicine and ${escape(pet.name)}’s day appears here.`, action: 'reminder-add', label: 'Add reminder' })
  const collapse = data.settings.collapseDone
  const done = rows.filter((row) => row.done || row.skipped)
  const shown = collapse ? rows.filter((row) => !row.done && !row.skipped) : rows
  const list = parts(shown).map(([name, list]) =>
    `<li class="part" aria-hidden="true">${name}</li>${list.map((row) => taskRow(row, today, { today, now })).join('')}`).join('')
  return `<ol class="timeline" data-pawpath aria-label="${escape(pet.name)}’s care today">${list}</ol>
    ${done.length ? `<button class="link-button" type="button" data-action="toggle-done" aria-expanded="${!collapse}">${icon(collapse ? 'down' : 'check')}${collapse ? `Show ${done.length} completed` : `Hide ${done.length} completed`}</button>` : ''}`
}

const quick = [
  ['reminder-add', 'calendar', 'Add reminder'], ['quick-weight', 'weight', 'Log weight'], ['quick-note', 'note', 'Add care note'],
  ['quick-record', 'meal', 'Record feeding', { kind: 'meal' }], ['quick-record', 'walk', 'Record walk', { kind: 'walk' }], ['quick-vet', 'vet', 'Add vet visit'],
]

function week(data, pet, today) {
  const first = weekStart(today, data.settings.weekStart)
  const days = Array.from({ length: 7 }, (_, i) => addDays(first, i))
  const states = days.map((day) => {
    const rows = careForDay(data, pet.id, day).filter((row) => !row.skipped)
    const done = rows.filter((row) => row.done).length
    return { day, total: rows.length, done, state: !rows.length ? 'none' : done === rows.length ? 'full' : done ? 'part' : day < today ? 'missed' : 'open' }
  })
  const past = states.filter((item) => item.day <= today)
  const completed = past.reduce((sum, item) => sum + item.done, 0)
  const due = past.reduce((sum, item) => sum + item.total, 0)
  return `<section class="panel week-panel" aria-labelledby="week-title">
    ${sectionHead('This week', `<a class="text-link" href="#calendar">Calendar</a>`, 'week-title')}
    <p class="muted">${due ? `${completed} of ${due} task${due === 1 ? "" : "s"} done so far.` : 'No care planned so far this week.'}</p>
    <div class="week-strip">
      ${pawPathLine(7, days.indexOf(today) + 1, { width: 320, height: 26 })}
      <ol>${states.map((item) => `<li class="${item.day === today ? 'today' : ''}" data-state="${item.state}">
        <a href="#calendar/${item.day}" aria-label="${formatDate(item.day, 'long')}: ${item.total ? `${item.done} of ${item.total} done` : 'nothing planned'}">
          <span>${formatDate(item.day, 'narrow')}</span><strong>${Number(item.day.slice(8))}</strong><i class="dot"></i></a></li>`).join('')}</ol>
    </div>
  </section>`
}

function wellness(data, pet, today) {
  const series = weightSeries(data, pet.id)
  const { latest, change } = weightSummary(series)
  const lastEntry = data.entries.filter((entry) => entry.petId === pet.id && entry.kind !== 'weight').sort((a, b) => b.date.localeCompare(a.date))[0]
  const labels = { meal: 'Feeding', water: 'Water', exercise: 'Exercise', mood: 'Mood', appetite: 'Appetite', grooming: 'Grooming', note: 'Care note', vet: 'Vet visit', vaccine: 'Vaccination', medication: 'Medication' }
  return `<section class="panel wellness-panel tone-lilac" aria-labelledby="wellness-title">
    ${sectionHead('Wellness', '<a class="text-link" href="#wellness">Journal</a>', 'wellness-title')}
    ${latest ? `<div class="weight-glance"><div><p class="figure">${formatWeight(latest.kg)}</p>
      <p class="muted">${change === null ? `Recorded ${relativeDay(latest.date, today)}` : `${formatWeightChange(change)} since the previous entry`}</p></div>
      ${sparkline(inRange(series, 90, today))}</div>`
    : `<p class="muted">No weight recorded yet.</p>${button('Log weight', 'quick-weight', { iconName: 'weight' })}`}
    ${lastEntry ? `<p class="last-entry">${icon(lastEntry.kind)}<span>${labels[lastEntry.kind]} ${relativeDay(lastEntry.date, today)}${lastEntry.notes ? `: ${escape(lastEntry.notes)}` : ''}</span></p>` : ''}
  </section>`
}

function dates(data, pet, today) {
  const items = upcomingDates(data, pet.id, today, 45).slice(0, 4)
  return `<section class="panel dates-panel" aria-labelledby="dates-title">
    ${sectionHead('Coming up', '', 'dates-title')}
    ${items.length ? `<ul class="date-list">${items.map((item) => `<li>${tile(item.icon, item.kind === 'milestone' ? 'butter' : 'lilac')}
      <div><strong>${escape(item.title)}</strong><span class="muted">${formatDate(item.date, 'short')}${item.time ? `, ${formatTime(item.time)}` : ''} (${relativeDay(item.date, today)})</span></div></li>`).join('')}</ul>`
    : '<p class="muted">No vet visits, vaccinations or birthdays in the next six weeks.</p>'}
  </section>`
}

export function todayView(data, pet, today, now) {
  const rows = careForDay(data, pet.id, today)
  const pending = rows.filter((row) => !row.done && !row.skipped)
  const due = rows.filter((row) => !row.skipped)
  const doneCount = due.filter((row) => row.done).length
  const name = data.settings.name
  const others = data.pets.filter((item) => !item.archived && item.id !== pet.id)
  const facts = [pet.breed || pet.species, ageText(pet.birthday, today)].filter(Boolean).map(escape)
  const next = pending.find((row) => rowStatus(row, today, now) === 'overdue') ?? pending[0]
  return `<header class="page-head today-head">
      <h1>${greetings[timeOfDay(now)]}${name ? `, ${escape(name)}` : ''}.</h1>
      <p class="lede">${subline(pet, rows, pending, now)}</p>
    </header>
    <div class="today-grid">
      <section class="hero" aria-label="${escape(pet.name)}">
        <div class="hero-copy">
          <p class="hero-date">${formatDate(today, 'long')}</p>
          <h2 class="hero-name">${escape(pet.name)}</h2>
          ${facts.length ? `<p class="hero-facts">${facts.join(', ')}</p>` : ''}
          <div class="hero-progress">${ring(due.length ? doneCount / due.length : 0, `${doneCount} of ${due.length} task${due.length === 1 ? "" : "s"} done`)}
            ${due.length ? `<p><strong>${doneCount} of ${due.length}</strong> <span>${due.length === 1 ? "task" : "tasks"} done today</span></p>` : "<p><span>Nothing planned today</span></p>"}</div>
          ${others.length ? `<div class="pet-switch" role="group" aria-label="Switch pet">${others.slice(0, 4).map((other) =>
            `<button type="button" class="pet-switch-button" data-action="pet-activate" data-id="${escape(other.id)}" aria-label="Switch to ${escape(other.name)}">${avatar(other)}</button>`).join('')}
            ${iconButton('plus', 'pet-add', 'Add a pet', {}, 'pet-switch-add')}</div>` : ''}
        </div>
        <div class="hero-art">${petPortrait(pet, 'hero-portrait', pending.length ? 'idle' : 'happy')}
          <svg class="hero-leash" viewBox="0 0 400 300" aria-hidden="true"><path d="M-10 250C80 260 120 170 190 180s110 90 230 20"/></svg></div>
      </section>
      ${upNext(pet, next, today, now, data)}
      <section class="timeline-panel" aria-labelledby="timeline-title">
        ${sectionHead('Care timeline', button('Add', 'reminder-add', { iconName: 'plus', aria: 'Add reminder' }), 'timeline-title')}
        ${timeline(data, pet, rows, today, now)}
      </section>
      <section class="quick" aria-labelledby="quick-title">
        <h2 id="quick-title" class="sr-only">Quick actions</h2>
        <ul class="quick-grid">${quick.map(([action, iconName, label, data = {}]) => `<li><button type="button" class="quick-action" data-action="${action}" ${dataAttrs(data)}>${icon(iconName)}<span>${label}</span></button></li>`).join('')}</ul>
      </section>
      ${week(data, pet, today)}
      ${wellness(data, pet, today)}
      ${dates(data, pet, today)}
    </div>`
}
