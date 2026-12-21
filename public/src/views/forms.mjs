import { categories, repeats, weekday } from '../care.mjs'
import { icon } from '../art.mjs'
import { describeSchedule, toUnit, weekdayName } from '../format.mjs'
import { expenseCategories } from '../storage.mjs'
import { escape, options } from '../ui.mjs'
import { appetites, entryTypes, moods } from './wellness.mjs'

const species = { Dog: 'Dog', Cat: 'Cat', Rabbit: 'Rabbit', Bird: 'Bird', Other: 'Other' }
const sexes = { '': 'Not set', female: 'Female', male: 'Male', unknown: 'Unknown' }
const val = (value) => escape(value ?? '')

// Square photo picker with zoom and position sliders. Used by pets and memories.
export function photoField(label, hasPhoto) {
  return `<div class="photo-field" data-photo-field>
    <div class="photo-preview"><canvas width="240" height="240" hidden></canvas><span class="photo-current">${hasPhoto ? 'Current photo kept' : 'No photo'}</span></div>
    <div class="photo-controls">
      <label class="button outline small file-button">${icon('camera')}<span>${hasPhoto ? 'Replace photo' : label}</span><input type="file" accept="image/*" data-photo-input></label>
      ${hasPhoto ? `<label class="check-inline"><input type="checkbox" name="removePhoto"> Remove photo</label>` : ''}
      <div class="crop-controls" hidden>
        <label>Zoom<input type="range" min="1" max="3" step="0.01" value="1" data-crop="zoom"></label>
        <label>Left to right<input type="range" min="0" max="1" step="0.01" value="0.5" data-crop="x"></label>
        <label>Top to bottom<input type="range" min="0" max="1" step="0.01" value="0.5" data-crop="y"></label>
      </div>
      <p class="photo-error form-error" role="alert" hidden></p>
    </div>
  </div>`
}

export function petForm(pet = {}) {
  const more = ['birthday', 'sex', 'color', 'adoption', 'traits', 'favorites', 'allergies', 'medical', 'microchip', 'emergency', 'clinic'].some((key) => pet[key])
  return `<div class="form-grid">
    <label class="field">Name<input name="name" maxlength="36" required value="${val(pet.name)}" autocomplete="off"></label>
    <div class="form-row">
      <label class="field">Species<select name="species">${options(species, pet.species ?? 'Dog')}</select></label>
      <label class="field"><span>Breed <span class="optional">optional</span></span><input name="breed" maxlength="48" value="${val(pet.breed)}"></label>
    </div>
    ${photoField('Add photo', Boolean(pet.photoId))}
    <details class="more-fields" ${more ? 'open' : ''}><summary>More details <span class="optional">all optional</span></summary>
      <div class="form-row">
        <label class="field">Birthday<input type="date" name="birthday" value="${val(pet.birthday)}"></label>
        <label class="field">Sex<select name="sex">${options(sexes, pet.sex ?? '')}</select></label>
      </div>
      <div class="form-row">
        <label class="field">Colour<input name="color" maxlength="40" value="${val(pet.color)}" placeholder="Golden, black and white"></label>
        <label class="field">Adoption date<input type="date" name="adoption" value="${val(pet.adoption)}"></label>
      </div>
      <label class="field">Personality<input name="traits" maxlength="120" value="${val(pet.traits)}" placeholder="Gentle, curious, scared of thunder"></label>
      <label class="field">Favourite things<input name="favorites" maxlength="120" value="${val(pet.favorites)}"></label>
      <label class="field">Allergies<input name="allergies" maxlength="120" value="${val(pet.allergies)}"></label>
      <label class="field">Medical notes<textarea name="medical" rows="2" maxlength="600">${val(pet.medical)}</textarea></label>
      <div class="form-row">
        <label class="field">Microchip number<input name="microchip" maxlength="40" value="${val(pet.microchip)}" inputmode="numeric"></label>
        <label class="field">Usual vet clinic<input name="clinic" maxlength="80" value="${val(pet.clinic)}"></label>
      </div>
      <label class="field">Emergency contact<input name="emergency" maxlength="120" value="${val(pet.emergency)}" placeholder="Name and phone number"></label>
    </details>
  </div>`
}

// scope: null (new), 'series' or an occurrence day for repeating reminders.
export function reminderForm(reminder, { day, pets, petId, occurrence }) {
  const r = reminder ?? { date: day, time: '08:00', repeat: 'once', category: 'other', days: [], every: 2, until: '', notes: '', title: '' }
  const days = r.days?.length ? r.days : [weekday(r.date)]
  const scope = reminder && reminder.repeat !== 'once' && occurrence
  return `<div class="form-grid">
    ${scope ? `<fieldset class="scope"><legend>Apply changes to</legend>
      <label class="radio"><input type="radio" name="scope" value="one" data-date="${occurrence}"><span>This occurrence only</span></label>
      <label class="radio"><input type="radio" name="scope" value="future" data-date="${occurrence}" checked><span>This and future occurrences</span></label>
      <label class="radio"><input type="radio" name="scope" value="all" data-date="${r.date}"><span>The entire series</span></label></fieldset>` : ''}
    <label class="field">Reminder name<input name="title" maxlength="64" required value="${val(r.title)}" placeholder="Morning walk"></label>
    ${!reminder && pets.length > 1 ? `<label class="field">Pet<select name="petId">${options(Object.fromEntries(pets.map((pet) => [pet.id, pet.name])), petId)}</select></label>` : ''}
    <div class="form-row">
      <label class="field"><span data-date-label>${scope ? 'Date' : 'Starts'}</span><input name="date" type="date" required value="${scope ? occurrence : r.date}"></label>
      <label class="field">Time<input name="time" type="time" required value="${r.time}"></label>
    </div>
    <label class="field">Category<select name="category">${options(Object.fromEntries(Object.entries(categories).map(([key, value]) => [key, value.label])), r.category)}</select></label>
    <label class="field" data-repeat-field>Repeat<select name="repeat">${options(repeats, r.repeat)}</select></label>
    <fieldset class="weekdays" data-show-repeat="weekly"><legend>On these days</legend>
      ${[1, 2, 3, 4, 5, 6, 0].map((d) => `<label class="day-toggle"><input type="checkbox" name="days" value="${d}" ${days.includes(d) ? 'checked' : ''}><span aria-hidden="true">${weekdayName(d, true).slice(0, 2)}</span><span class="sr-only">${weekdayName(d)}</span></label>`).join('')}
    </fieldset>
    <label class="field" data-show-repeat="interval">Every how many days<input name="every" type="number" min="2" max="365" value="${Math.max(2, r.every || 2)}"></label>
    <label class="field" data-show-repeat="daily weekly interval monthly"><span>Ends <span class="optional">optional</span></span><input name="until" type="date" value="${val(r.until)}"></label>
    <label class="field"><span>Notes <span class="optional">optional</span></span><textarea name="notes" rows="2" maxlength="600">${val(r.notes)}</textarea></label>
    <p class="schedule-preview" aria-live="polite">${icon('calendar')}<span>${escape(describeSchedule({ ...r, days }))}</span></p>
    <input type="hidden" name="confirmDuplicate" value="">
  </div>`
}

export function entryForm(entry, { kind = 'weight', today, unit }) {
  const e = entry ?? { kind, date: today }
  const kinds = Object.fromEntries(Object.entries(entryTypes).map(([key, value]) => [key, value.label]))
  const show = (list) => `data-show-kind="${list}"`
  return `<div class="form-grid">
    <div class="form-row">
      <label class="field">Type<select name="kind">${options(kinds, e.kind)}</select></label>
      <label class="field">Date<input name="date" type="date" max="${today}" required value="${val(e.date)}"></label>
    </div>
    <label class="field" ${show('weight')}>Weight (${unit})<input name="weight" type="number" min="0.01" max="2000" step="0.01" inputmode="decimal" value="${e.weight ? Number(toUnit(e.weight, unit).toFixed(2)) : ''}"></label>
    <label class="field" ${show('meal water grooming')}><span>What and how much <span class="optional">optional</span></span><input name="detail" maxlength="80" value="${val(e.detail)}" placeholder="1 cup of kibble"></label>
    <label class="field" ${show('exercise')}><span>Minutes <span class="optional">optional</span></span><input name="minutes" type="number" min="1" max="1440" value="${val(e.minutes)}"></label>
    <label class="field" ${show('mood')}>Mood<select name="moodLevel">${options(moods, e.kind === 'mood' ? e.level : 'good')}</select></label>
    <label class="field" ${show('appetite')}>Appetite<select name="appetiteLevel">${options(appetites, e.kind === 'appetite' ? e.level : 'normal')}</select></label>
    <label class="field" ${show('vet')}>Reason for visit<input name="reason" maxlength="80" value="${val(e.reason)}"></label>
    <label class="field" ${show('vaccine')}>Vaccine<input name="vaccine" maxlength="80" value="${val(e.vaccine)}" placeholder="Rabies"></label>
    <label class="field" ${show('medication')}>Medication<input name="medication" maxlength="80" value="${val(e.medication)}"></label>
    <label class="field" ${show('medication')}><span>Dose, as prescribed <span class="optional">optional</span></span><input name="dose" maxlength="80" value="${val(e.dose)}"></label>
    <div class="form-row" ${show('vet vaccine')}>
      <label class="field"><span>Clinic <span class="optional">optional</span></span><input name="clinic" maxlength="80" value="${val(e.clinic)}"></label>
      <label class="field" ${show('vet')}><span>Veterinarian <span class="optional">optional</span></span><input name="vet" maxlength="80" value="${val(e.vet)}"></label>
    </div>
    <div class="form-row" ${show('vet')}>
      <label class="field"><span>Follow-up date <span class="optional">optional</span></span><input name="followUp" type="date" value="${val(e.followUp)}"></label>
      <label class="field"><span>Cost <span class="optional">optional</span></span><input name="cost" type="number" min="0" step="0.01" inputmode="decimal" value="${val(e.cost)}"></label>
    </div>
    <label class="field" ${show('vaccine')}><span>Next due <span class="optional">optional</span></span><input name="nextDue" type="date" value="${val(e.nextDue)}"></label>
    <label class="check-inline" ${show('vet vaccine')}><input type="checkbox" name="linkReminder" ${entry && !e.followUpReminderId ? '' : 'checked'}> Add the follow-up or due date to the calendar</label>
    <label class="field"><span>Notes <span class="optional" data-notes-optional>optional</span></span><textarea name="notes" rows="3" maxlength="1000">${val(e.notes)}</textarea></label>
  </div>`
}

export function expenseForm(expense, { today, currency }) {
  const x = expense ?? { date: today, category: 'food', amount: '', notes: '' }
  return `<div class="form-grid">
    <div class="form-row">
      <label class="field">Amount (${escape(currency)})<input name="amount" type="number" min="0" step="0.01" required inputmode="decimal" value="${val(x.amount)}"></label>
      <label class="field">Date<input name="date" type="date" required value="${val(x.date)}"></label>
    </div>
    <label class="field">Category<select name="category">${options(expenseCategories, x.category)}</select></label>
    <label class="field"><span>What was it for <span class="optional">optional</span></span><input name="notes" maxlength="80" value="${val(x.notes)}"></label>
    ${x.entryId ? '<p class="muted small">Linked to a vet visit. Changing the cost here also changes it on the visit.</p>' : ''}
  </div>`
}

export function memoryForm(memory, { today }) {
  const m = memory ?? { date: today, title: '', notes: '' }
  return `<div class="form-grid">
    <label class="field">Title<input name="title" maxlength="80" required value="${val(m.title)}" placeholder="First swim at the lake"></label>
    <label class="field">Date<input name="date" type="date" max="${today}" required value="${val(m.date)}"></label>
    ${photoField('Add photo', Boolean(m.photoId))}
    <label class="field"><span>The story <span class="optional">optional</span></span><textarea name="notes" rows="3" maxlength="1000">${val(m.notes)}</textarea></label>
  </div>`
}
