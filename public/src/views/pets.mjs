import { careForDay } from '../care.mjs'
import { icon, petPortrait } from '../art.mjs'
import { ageText, describeSchedule, formatDate, formatWeight, relativeDay } from '../format.mjs'
import { nextMilestones, weightSeries } from '../insights.mjs'
import { button, empty, escape, sectionHead } from '../ui.mjs'

export function petsView(data, today) {
  const active = data.pets.filter((pet) => !pet.archived)
  const archived = data.pets.filter((pet) => pet.archived)
  const card = (pet) => {
    const facts = [pet.breed || pet.species, ageText(pet.birthday, today)].filter(Boolean).map(escape).join(', ')
    const rows = careForDay(data, pet.id, today).filter((row) => !row.skipped)
    const done = rows.filter((row) => row.done).length
    return `<li class="pet-card${pet.id === data.activePetId ? ' is-active' : ''}">
      <a href="#pet/${escape(pet.id)}" class="pet-card-link">
        ${petPortrait(pet, 'pet-card-portrait')}
        <span class="pet-card-text"><strong>${escape(pet.name)}</strong><span class="muted">${facts}</span>
        <span class="small">${rows.length ? `${done} of ${rows.length} task${rows.length === 1 ? "" : "s"} done today` : 'Nothing planned today'}</span>
        ${pet.sample ? '<span class="sample-note">Sample pet</span>' : ''}</span>
      </a>
      ${pet.id === data.activePetId ? '<span class="active-note">Active</span>' : button('Make active', 'pet-activate', { data: { id: pet.id }, variant: 'outline small', aria: `Make ${pet.name} the active pet` })}
    </li>`
  }
  return `<header class="page-head"><h1>Your pets</h1>
      <p class="lede">Each pet keeps its own routine, journal, memories and expenses.</p>
      <div class="head-actions">${button('Add pet', 'pet-add', { variant: 'primary', iconName: 'plus' })}</div></header>
    ${active.length ? `<ul class="pet-cards">${active.map(card).join('')}</ul>`
      : `<div class="welcome-empty"><img src="./assets/welcome.webp" alt="A golden retriever and a tabby cat resting together" width="960" height="717">
        ${empty({ title: 'Add your first pet', body: 'Give each pet a care routine and a health journal.', action: 'pet-add', label: 'Add pet' })}</div>`}
    ${archived.length ? `<section class="archived" aria-labelledby="archived-title">${sectionHead('Archived', '', 'archived-title')}
      <p class="muted">Archived pets keep all their records but are hidden from Today, Calendar and reminders.</p>
      <ul class="record-list">${archived.map((pet) => `<li>${petPortrait(pet, 'avatar')}<div class="record-text"><strong>${escape(pet.name)}</strong><span class="muted">${escape(pet.breed || pet.species)}</span></div>
        <div class="button-row">${button('Restore', 'pet-restore', { data: { id: pet.id }, iconName: 'restore', variant: 'outline small' })}
        ${button('Open', 'go', { data: { href: `#pet/${pet.id}` }, variant: 'outline small', aria: `Open ${pet.name}` })}</div></li>`).join('')}</ul></section>` : ''}
    <p class="device-note">${icon('info')}PawPal saves everything on this device. Export a backup in Settings to keep a copy.</p>`
}

const sexes = { female: 'Female', male: 'Male', unknown: 'Unknown' }

export function petProfileView(data, pet, today) {
  const series = weightSeries(data, pet.id)
  const latest = series.at(-1)
  const reminders = data.reminders.filter((item) => item.petId === pet.id && (!item.until || item.until >= today))
  const entries = data.entries.filter((entry) => entry.petId === pet.id)
  const memories = data.memories.filter((memory) => memory.petId === pet.id)
  const milestones = nextMilestones(pet, today)
  const facts = [
    ['Species', pet.species], ['Breed', pet.breed], ['Sex', sexes[pet.sex]], ['Colour', pet.color],
    ['Birthday', pet.birthday && `${formatDate(pet.birthday)}${ageText(pet.birthday, today) ? ` (${ageText(pet.birthday, today)})` : ''}`],
    ['Adopted', pet.adoption && formatDate(pet.adoption)], ['Latest weight', latest && `${formatWeight(latest.kg)}, ${relativeDay(latest.date, today)}`],
  ].filter(([, value]) => value)
  const health = [['Allergies', pet.allergies], ['Medical notes', pet.medical], ['Microchip', pet.microchip], ['Usual clinic', pet.clinic], ['Emergency contact', pet.emergency]].filter(([, value]) => value)
  const list = (items) => `<dl class="facts-list">${items.map(([label, value]) => `<div><dt>${label}</dt><dd>${escape(value)}</dd></div>`).join('')}</dl>`
  return `<a class="back-link" href="#pets">${icon('left')}All pets</a>
    <section class="profile-hero tone-butter" aria-labelledby="profile-name">
      ${petPortrait(pet, 'profile-portrait', 'happy')}
      <div class="profile-copy">
        <h1 id="profile-name">${escape(pet.name)}</h1>
        <p class="lede">${escape([pet.breed || pet.species, ageText(pet.birthday, today)].filter(Boolean).join(', '))}${pet.archived ? '. Archived.' : ''}</p>
        ${pet.traits ? `<p class="profile-quote">${escape(pet.traits)}</p>` : ''}
        <div class="button-row">
          ${button('Edit profile', 'pet-edit', { data: { id: pet.id }, iconName: 'edit', variant: 'primary' })}
          ${pet.archived ? button('Restore', 'pet-restore', { data: { id: pet.id }, iconName: 'restore' })
            : pet.id === data.activePetId ? '' : button('Make active', 'pet-activate', { data: { id: pet.id } })}
        </div>
      </div>
    </section>
    <div class="profile-grid">
      <section class="panel"><h2>About</h2>${facts.length ? list(facts) : '<p class="muted">Add a birthday, colour and more in the profile.</p>'}
        ${pet.favorites ? `<h3>Favourite things</h3><p>${escape(pet.favorites)}</p>` : ''}</section>
      <section class="panel"><h2>Health information</h2>${health.length ? list(health) : '<p class="muted">No allergies, medical notes or microchip number saved.</p>'}</section>
      <section class="panel"><h2>Care at a glance</h2>
        <ul class="glance">
          <li><strong>${reminders.length}</strong> active reminder${reminders.length === 1 ? '' : 's'}</li>
          <li><strong>${entries.length}</strong> journal entr${entries.length === 1 ? 'y' : 'ies'}</li>
          <li><strong>${memories.length}</strong> memor${memories.length === 1 ? 'y' : 'ies'}</li>
        </ul>
        ${milestones.length ? `<p class="small">${icon(milestones[0].icon)} ${escape(milestones[0].title)} is ${relativeDay(milestones[0].date, today)}.</p>` : ''}
      </section>
      <section class="panel routine-panel"><h2>Routine</h2>
        ${reminders.length ? `<ul class="routine-list">${reminders.map((item) => `<li><strong>${escape(item.title)}</strong><span class="muted">${escape(describeSchedule(item))}</span></li>`).join('')}</ul>` : '<p class="muted">No reminders yet.</p>'}
      </section>
      <section class="panel danger-zone"><h2>Archive or delete</h2>
        <p class="muted">Archiving hides ${escape(pet.name)} from daily care and keeps every record. Deleting removes ${escape(pet.name)} and all reminders, journal entries, memories, photos and expenses for good.</p>
        <div class="button-row">${pet.archived ? '' : button('Archive', 'pet-archive', { data: { id: pet.id }, iconName: 'archive' })}
        ${button('Delete permanently', 'pet-delete', { data: { id: pet.id }, iconName: 'trash', variant: 'danger' })}</div>
      </section>
    </div>`
}
