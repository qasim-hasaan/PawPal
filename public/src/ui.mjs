// Small HTML building blocks shared by every view.
import { categories, rowStatus } from './care.mjs'
import { companion, icon, petPortrait } from './art.mjs'
import { formatDate, formatTime } from './format.mjs'

export const escape = (value = '') => String(value ?? '').replace(/[&<>"']/g, (char) =>
  ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[char])

export const options = (items, selected) => Object.entries(items).map(([key, label]) =>
  `<option value="${escape(key)}"${String(key) === String(selected) ? ' selected' : ''}>${escape(label)}</option>`).join('')

export const dataAttrs = (data = {}) => Object.entries(data)
  .filter(([, value]) => value !== undefined && value !== null)
  .map(([key, value]) => `data-${key}="${escape(value)}"`).join(' ')

export function button(label, action, { variant = 'outline', iconName, data, aria, className = '', type = 'button' } = {}) {
  return `<button class="button ${variant} ${className}" type="${type}" ${action ? `data-action="${action}"` : ''} ${dataAttrs(data)} ${aria ? `aria-label="${escape(aria)}"` : ''}>${iconName ? icon(iconName) : ''}<span>${label}</span></button>`
}

export function iconButton(name, action, label, data = {}, className = '') {
  return `<button class="icon-button ${className}" type="button" data-action="${action}" ${dataAttrs(data)} aria-label="${escape(label)}" title="${escape(label)}">${icon(name)}</button>`
}

export function tile(name, tone = 'mint') {
  return `<span class="tile tone-${tone}" aria-hidden="true">${icon(name)}</span>`
}

export function sectionHead(title, actions = '', id = '') {
  return `<div class="section-head"><h2 ${id ? `id="${id}"` : ''}>${title}</h2>${actions ? `<div class="section-actions">${actions}</div>` : ''}</div>`
}

export function empty({ pet, mood = 'curious', title, body, action, label, iconName = 'plus' }) {
  return `<div class="empty-state">${pet !== undefined ? `<div class="empty-art">${companion(pet, mood)}</div>` : ''}
    <div><h3>${title}</h3><p>${body}</p>${action ? button(label, action, { iconName }) : ''}</div></div>`
}

export function avatar(pet, className = '') {
  return petPortrait(pet, `avatar ${className}`)
}

const statusText = {
  done: ['check', 'Done'], skipped: ['skip', 'Skipped'], overdue: ['clock', 'Overdue'], upcoming: ['', ''],
}

// One occurrence on a timeline. `day` is the day being shown.
export function taskRow(row, day, { today, now, pets, showPet = false, compact = false } = {}) {
  const { reminder, originalDay, time } = row
  const category = categories[reminder.category] ?? categories.other
  const status = rowStatus(row, day, now)
  const title = escape(reminder.title)
  const data = { id: reminder.id, day: originalDay }
  const key = `${reminder.id}|${originalDay}`
  const [statusIcon, statusLabel] = statusText[status]
  let note = ''
  if (row.snoozed && status !== 'done') note = `Snoozed to ${formatTime(time)}`
  else if (row.moved) note = `Moved from ${formatDate(originalDay, 'short')}`
  else if (originalDay !== day) note = `From ${formatDate(originalDay, 'short')}`
  const pet = showPet ? pets?.find((item) => item.id === reminder.petId) : null
  const canToggle = day <= today
  const canSnooze = day === today && (status === 'upcoming' || status === 'overdue')
  return `<li class="task${compact ? ' compact' : ''}" data-status="${status}" data-row="${escape(key)}">
    <span class="task-time"><time datetime="${day}T${time}">${formatTime(time)}</time></span>
    <span class="node" aria-hidden="true">${status === 'done' ? icon('check') : status === 'skipped' ? icon('skip') : ''}</span>
    <div class="task-body">
      ${tile(category.icon, category.tone)}
      <button class="task-main" type="button" data-action="task-open" ${dataAttrs(data)}>
        <strong>${title}</strong>
        <span class="task-meta"><span>${category.label}</span>${pet ? `<span class="task-pet">${escape(pet.name)}</span>` : ''}${statusLabel ? `<span class="status status-${status}">${icon(statusIcon)}${statusLabel}</span>` : ''}${note ? `<span class="status">${note}</span>` : ''}</span>
        ${reminder.notes && !compact ? `<span class="task-note">${escape(reminder.notes)}</span>` : ''}
      </button>
      <div class="task-actions">
        ${canSnooze ? iconButton('snooze', 'snooze-quick', `Snooze ${reminder.title} 10 minutes`, { ...data, minutes: 10 }, 'quiet') : ''}
        ${canToggle && status !== 'skipped' ? `<button class="check" type="button" data-action="task-toggle" ${dataAttrs(data)} aria-pressed="${status === 'done'}" aria-label="${status === 'done' ? `Mark ${title} not done` : `Mark ${title} done`}">${icon('check')}</button>` : ''}
      </div>
    </div>
  </li>`
}

export const pronoun = (pet) => pet?.sex === 'male' ? 'his' : pet?.sex === 'female' ? 'her' : 'their'
