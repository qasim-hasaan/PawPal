import { addDays } from '../care.mjs'
import { icon } from '../art.mjs'
import { weightChart } from '../charts.mjs'
import { describeSchedule, formatDate, formatMoney, formatWeight, formatWeightChange, relativeDay } from '../format.mjs'
import { inRange, ranges, upcomingDates, weightSeries, weightSummary, wellnessNotes } from '../insights.mjs'
import { button, empty, escape, options, sectionHead, tile } from '../ui.mjs'

export const entryTypes = {
  weight: { label: 'Weight', tone: 'lilac' }, meal: { label: 'Feeding', tone: 'peach' }, water: { label: 'Water', tone: 'mint' },
  exercise: { label: 'Exercise', tone: 'mint' }, mood: { label: 'Mood', tone: 'butter' }, appetite: { label: 'Appetite', tone: 'peach' },
  grooming: { label: 'Grooming', tone: 'butter' }, note: { label: 'Care note', tone: 'paper' }, vet: { label: 'Vet visit', tone: 'lilac' },
  vaccine: { label: 'Vaccination', tone: 'lilac' }, medication: { label: 'Medication', tone: 'lilac' },
}
export const moods = { great: 'Great', good: 'Good', okay: 'Okay', low: 'Low', unwell: 'Unwell' }
export const appetites = { more: 'Eating more than usual', normal: 'Normal', less: 'Eating less than usual', none: 'Not eating' }

export function entryTitle(entry) {
  switch (entry.kind) {
    case 'weight': return `Weight: ${formatWeight(entry.weight)}`
    case 'exercise': return `Exercise${entry.minutes ? `: ${entry.minutes} min` : ''}`
    case 'mood': return `Mood: ${moods[entry.level] ?? 'Noted'}`
    case 'appetite': return `Appetite: ${appetites[entry.level] ?? 'Noted'}`
    case 'vet': return `Vet visit${entry.reason ? `: ${entry.reason}` : ''}`
    case 'vaccine': return `Vaccination${entry.vaccine ? `: ${entry.vaccine}` : ''}`
    case 'medication': return `Medication${entry.medication ? `: ${entry.medication}` : ''}`
    default: return `${entryTypes[entry.kind].label}${entry.detail ? `: ${entry.detail}` : ''}`
  }
}

function details(entry) {
  const parts = []
  if (entry.clinic) parts.push(entry.clinic)
  if (entry.vet) parts.push(entry.vet)
  if (entry.dose) parts.push(`Dose noted: ${entry.dose}`)
  if (entry.nextDue) parts.push(`Next due ${formatDate(entry.nextDue)}`)
  if (entry.followUp) parts.push(`Follow-up ${formatDate(entry.followUp)}`)
  if (entry.cost) parts.push(formatMoney(entry.cost))
  return parts.map(escape).join('. ')
}

export function journalList(data, pet, filter) {
  const q = filter.q.trim().toLowerCase()
  const entries = data.entries.map((entry, index) => ({ entry, index }))
    .filter(({ entry }) => entry.petId === pet.id && (filter.kind === 'all' || entry.kind === filter.kind))
    .filter(({ entry }) => !q || [entryTitle(entry), entry.notes, entry.clinic, entry.vet].some((value) => value?.toLowerCase().includes(q)))
    .sort((a, b) => b.entry.date.localeCompare(a.entry.date) || b.index - a.index)
    .map(({ entry }) => entry)
  if (!entries.length) {
    return q || filter.kind !== 'all' ? '<p class="muted journal-empty">No entries match. Try another word or type.</p>'
      : empty({ pet, title: 'The journal is empty', body: 'Record weights, meals, moods and vet visits as they happen.', action: 'entry-add', label: 'Log first entry' })
  }
  const months = new Map()
  for (const entry of entries) {
    const key = entry.date.slice(0, 7)
    if (!months.has(key)) months.set(key, [])
    months.get(key).push(entry)
  }
  return [...months].map(([month, list]) => `<section class="journal-month"><h3>${formatDate(`${month}-01`, 'month')}</h3>
    <ul class="record-list">${list.map((entry) => `<li>
      ${tile(entry.kind, entryTypes[entry.kind].tone)}
      <div class="record-text"><strong>${escape(entryTitle(entry))}</strong>
        <span class="muted">${formatDate(entry.date)}${entry.time ? `, ${entry.time}` : ''}</span>
        ${details(entry) ? `<span class="record-details">${details(entry)}</span>` : ''}
        ${entry.notes ? `<p class="record-notes">${escape(entry.notes)}</p>` : ''}</div>
      ${button('Edit', 'entry-edit', { data: { id: entry.id }, aria: `Edit ${entryTitle(entry)}, ${formatDate(entry.date)}`, variant: 'outline small' })}
    </li>`).join('')}</ul></section>`).join('')
}

export function wellnessView(data, pet, filter, today) {
  const series = weightSeries(data, pet.id)
  const { latest, change } = weightSummary(series)
  const shown = inRange(series, filter.range, today)
  const unit = data.settings.unit
  const notes = wellnessNotes(data, pet, today)
  const vaccines = data.entries.filter((entry) => entry.petId === pet.id && entry.kind === 'vaccine').sort((a, b) => (a.nextDue || '9').localeCompare(b.nextDue || '9'))
  const visits = data.entries.filter((entry) => entry.petId === pet.id && entry.kind === 'vet').sort((a, b) => b.date.localeCompare(a.date)).slice(0, 3)
  const follow = upcomingDates(data, pet.id, today, 60).filter((item) => item.kind === 'appointment')
  const kinds = { all: 'All entries', ...Object.fromEntries(Object.entries(entryTypes).map(([key, value]) => [key, value.label])) }
  return `<header class="page-head">
      <h1>Wellness</h1>
      <p class="lede">${escape(pet.name)}’s health journal: what you have recorded, in one place.</p>
      <div class="head-actions">${button('Log entry', 'entry-add', { variant: 'primary', iconName: 'plus' })}${button('Print summary', 'go', { iconName: 'print', data: { href: '#summary' } })}</div>
    </header>
    <div class="wellness-layout">
      <section class="weight-panel tone-lilac" aria-labelledby="weight-title">
        <div class="weight-head">
          <div><h2 id="weight-title">Weight</h2>
            ${latest ? `<p class="figure">${formatWeight(latest.kg)}</p><p class="muted">Recorded ${formatDate(latest.date)} (${relativeDay(latest.date, today)})${change !== null ? `. ${formatWeightChange(change)} since the previous entry.` : '.'}</p>`
              : '<p class="muted">No weight recorded yet.</p>'}</div>
          <div class="weight-tools">
            <div class="segmented" role="group" aria-label="Weight unit">${['kg', 'lb'].map((u) => `<button type="button" data-action="unit" data-unit="${u}" aria-pressed="${unit === u}">${u}</button>`).join('')}</div>
            ${button('Log weight', 'quick-weight', { iconName: 'plus', variant: 'outline small' })}
          </div>
        </div>
        ${series.length ? `<div class="segmented range" role="group" aria-label="Time range">${Object.entries(ranges).map(([key, label]) =>
          `<button type="button" data-action="weight-range" data-range="${key}" aria-pressed="${String(filter.range) === key}">${label}</button>`).join('')}</div>
          ${shown.length ? weightChart(shown, { unit, title: `${pet.name}’s weight, ${ranges[filter.range]}` }) : `<p class="muted chart-empty">No weights recorded in the last ${ranges[filter.range]}. Choose a longer range.</p>`}
          ${shown.length === 1 ? '<p class="muted">One measurement in this range. Add more to see a trend.</p>' : ''}` : ''}
      </section>
      <section class="notes-panel" aria-labelledby="notes-title">
        <h2 id="notes-title">From your records</h2>
        <p class="muted small">Counted from the entries and tasks you saved. Not medical advice.</p>
        <ul class="note-list">${notes.map((note) => `<li>${icon('sparkle')}<span>${escape(note)}</span></li>`).join('')}</ul>
      </section>
      <section class="health-panel" aria-labelledby="vacc-title">
        <h2 id="vacc-title">Vaccinations</h2>
        ${vaccines.length ? `<ul class="date-list">${vaccines.slice(0, 4).map((entry) => `<li>${tile('vaccine', 'lilac')}<div><strong>${escape(entry.vaccine || 'Vaccination')}</strong>
          <span class="muted">Given ${formatDate(entry.date)}${entry.nextDue ? `. Next due ${formatDate(entry.nextDue)} (${relativeDay(entry.nextDue, today)})` : ''}</span></div></li>`).join('')}</ul>`
          : '<p class="muted">No vaccinations recorded.</p>'}
        ${button('Add vaccination', 'entry-add', { data: { kind: 'vaccine' }, iconName: 'plus', variant: 'outline small' })}
      </section>
      <section class="health-panel" aria-labelledby="vet-title">
        <h2 id="vet-title">Vet visits</h2>
        ${visits.length ? `<ul class="date-list">${visits.map((entry) => `<li>${tile('vet', 'lilac')}<div><strong>${escape(entry.reason || 'Vet visit')}</strong>
          <span class="muted">${formatDate(entry.date)}${entry.clinic ? `, ${escape(entry.clinic)}` : ''}</span></div></li>`).join('')}</ul>` : '<p class="muted">No vet visits recorded.</p>'}
        ${follow.length ? `<p class="small">Next appointment: ${escape(follow[0].title)}, ${formatDate(follow[0].date)}.</p>` : ''}
        ${button('Add vet visit', 'quick-vet', { iconName: 'plus', variant: 'outline small' })}
      </section>
      <section class="journal" aria-labelledby="journal-title">
        ${sectionHead('Journal', '', 'journal-title')}
        <div class="journal-tools">
          <label class="search-field">${icon('search')}<span class="sr-only">Search the journal</span><input type="search" id="journal-search" value="${escape(filter.q)}" placeholder="Search notes, clinics, vaccines"></label>
          <label><span class="sr-only">Entry type</span><select data-setting="journal-kind">${options(kinds, filter.kind)}</select></label>
        </div>
        <div id="journal-list">${journalList(data, pet, filter)}</div>
      </section>
    </div>`
}

// Printable one-page summary for the vet or a pet sitter.
export function summaryView(data, pet, today) {
  const series = weightSeries(data, pet.id).slice(-8).reverse()
  const pick = (kind) => data.entries.filter((entry) => entry.petId === pet.id && entry.kind === kind).sort((a, b) => b.date.localeCompare(a.date))
  const reminders = data.reminders.filter((item) => item.petId === pet.id && (!item.until || item.until >= today) && item.repeat !== 'once')
  const row = (label, value) => value ? `<tr><th scope="row">${label}</th><td>${escape(value)}</td></tr>` : ''
  return `<article class="summary-sheet">
    <header class="page-head"><h1>${escape(pet.name)}: wellness summary</h1>
      <p class="lede">Prepared ${formatDate(today)} from records kept in PawPal. Owner-entered information only.</p>
      <div class="head-actions no-print">${button('Print', 'print', { variant: 'primary', iconName: 'print' })}${button('Back to wellness', 'go', { data: { href: '#wellness' } })}</div></header>
    <section><h2>Profile</h2><table class="facts">${row('Species', pet.species)}${row('Breed', pet.breed)}${row('Sex', pet.sex)}${row('Birthday', pet.birthday && formatDate(pet.birthday))}
      ${row('Microchip', pet.microchip)}${row('Allergies', pet.allergies)}${row('Medical notes', pet.medical)}${row('Usual clinic', pet.clinic)}${row('Emergency contact', pet.emergency)}</table></section>
    <section><h2>Recent weights</h2>${series.length ? `<table class="facts">${series.map((point) => row(formatDate(point.date), formatWeight(point.kg))).join('')}</table>` : '<p>No weights recorded.</p>'}</section>
    <section><h2>Vaccinations</h2>${pick('vaccine').length ? `<table class="facts">${pick('vaccine').map((entry) => row(formatDate(entry.date), `${entry.vaccine || 'Vaccination'}${entry.nextDue ? `, next due ${formatDate(entry.nextDue)}` : ''}`)).join('')}</table>` : '<p>None recorded.</p>'}</section>
    <section><h2>Vet visits</h2>${pick('vet').length ? `<table class="facts">${pick('vet').slice(0, 6).map((entry) => row(formatDate(entry.date), [entry.reason, entry.clinic, entry.notes].filter(Boolean).join('. '))).join('')}</table>` : '<p>None recorded.</p>'}</section>
    <section><h2>Medication records</h2>${pick('medication').length ? `<table class="facts">${pick('medication').slice(0, 6).map((entry) => row(formatDate(entry.date), [entry.medication, entry.dose && `dose noted by owner: ${entry.dose}`].filter(Boolean).join(', '))).join('')}</table>` : '<p>None recorded.</p>'}</section>
    <section><h2>Routine</h2>${reminders.length ? `<ul>${reminders.map((item) => `<li>${escape(item.title)}: ${escape(describeSchedule(item))}</li>`).join('')}</ul>` : '<p>No repeating care.</p>'}</section>
    <p class="muted small">Last 30 days: ${data.entries.filter((entry) => entry.petId === pet.id && entry.date >= addDays(today, -30)).length} journal entries.</p>
  </article>`
}
