import { companion, icon, pawPathLine } from '../art.mjs'
import { escape } from '../ui.mjs'
import { photoField } from './forms.mjs'

// Routine suggestions. `for` lists the species a suggestion starts checked for.
export const routineChoices = [
  { key: 'breakfast', title: 'Breakfast', category: 'meal', time: '07:30', repeat: 'daily', for: 'Dog Cat Rabbit Bird Other' },
  { key: 'dinner', title: 'Dinner', category: 'meal', time: '18:00', repeat: 'daily', for: 'Dog Cat Rabbit Bird Other' },
  { key: 'water', title: 'Fresh water', category: 'water', time: '08:00', repeat: 'daily', for: 'Cat Rabbit Bird Other' },
  { key: 'walk', title: 'Morning walk', category: 'walk', time: '08:15', repeat: 'daily', for: 'Dog' },
  { key: 'evening-walk', title: 'Evening walk', category: 'walk', time: '19:00', repeat: 'daily', for: 'Dog' },
  { key: 'play', title: 'Playtime', category: 'play', time: '17:30', repeat: 'daily', for: 'Cat Rabbit Bird' },
  { key: 'brush', title: 'Brushing', category: 'grooming', time: '19:30', repeat: 'weekly', for: '' },
  { key: 'litter', title: 'Clean the litter box', category: 'other', time: '20:00', repeat: 'daily', for: 'Cat' },
]

const steps = ['Welcome', 'You', 'Your pet', 'Routine', 'Ready']

export function onboardingView(step, draft) {
  const progress = step > 0 ? `<div class="onboard-progress">${pawPathLine(5, step + 1, { width: 260, height: 26, label: `Step ${step + 1} of 5: ${steps[step]}` })}</div>` : ''
  const skip = step > 0 && step < 4 ? '<button class="link-button" type="button" data-action="onboard-skip">Skip setup</button>' : ''
  const pet = { name: draft.petName || 'your pet', species: draft.species || 'Dog' }
  let body
  switch (step) {
    case 0:
      body = `<div class="onboard-welcome">
        <figure class="welcome-arch"><img src="./assets/welcome.webp" alt="A golden retriever and a tabby cat resting together" width="960" height="717" fetchpriority="high"></figure>
        <div class="onboard-copy">
          <p class="brand-line"><img src="./assets/pawpal-192.png" alt="" width="36" height="36"> PawPal</p>
          <h1>Every little moment of care matters.</h1>
          <p class="lede">Plan meals, walks and medicine, keep a health journal, and remember the good days. Everything stays on this device.</p>
          <div class="button-row">
            <button class="button primary large" type="button" data-action="onboard-next">Get started</button>
            <button class="button outline large" type="button" data-action="demo-enter">Explore with Milo</button>
          </div>
          <p class="muted small">Milo is a sample dog. Exploring him never mixes with your own pets.</p>
        </div></div>`
      break
    case 1:
      body = `<form class="onboard-form" data-onboard="1"><h1>What should we call you?</h1>
        <p class="lede">PawPal uses it to greet you. You can leave it empty.</p>
        <label class="field">Your name<input name="name" maxlength="40" value="${escape(draft.name)}" autocomplete="given-name" autofocus></label>
        <div class="button-row"><button class="button primary large" type="submit">Continue</button></div></form>`
      break
    case 2:
      body = `<form class="onboard-form" data-onboard="2"><h1>Meet your pet</h1>
        <p class="lede">Just the essentials. You can add more later.</p>
        <label class="field">Pet’s name<input name="petName" maxlength="36" required value="${escape(draft.petName)}" autocomplete="off" autofocus></label>
        <fieldset class="species-pick"><legend>Species</legend>${['Dog', 'Cat', 'Rabbit', 'Bird', 'Other'].map((name) => `<label class="species-option">
          <input type="radio" name="species" value="${name}" ${draft.species === name ? 'checked' : ''}>${companion({ species: name }, 'idle')}<span>${name}</span></label>`).join('')}</fieldset>
        <div class="form-row">
          <label class="field"><span>Breed <span class="optional">optional</span></span><input name="breed" maxlength="48" value="${escape(draft.breed)}"></label>
          <label class="field"><span>Birthday <span class="optional">optional</span></span><input name="birthday" type="date" value="${escape(draft.birthday)}"></label>
        </div>
        ${photoField('Add a photo', false)}
        <p class="form-error" role="alert" hidden></p>
        <div class="button-row">${backButton()}<button class="button primary large" type="submit">Continue</button></div></form>`
      break
    case 3:
      body = `<form class="onboard-form" data-onboard="3"><h1>Build ${escape(pet.name)}’s routine</h1>
        <p class="lede">Pick what you do every day and set the times. Everything can change later.</p>
        <ul class="routine-picks">${routineChoices.map((choice) => {
          const checked = draft.routine?.[choice.key]?.on ?? choice.for.includes(pet.species)
          const time = draft.routine?.[choice.key]?.time ?? choice.time
          return `<li><label class="routine-pick"><input type="checkbox" name="pick" value="${choice.key}" ${checked ? 'checked' : ''}>
            <span>${escape(choice.title)}<small>${choice.repeat === 'weekly' ? 'Once a week' : 'Every day'}</small></span></label>
            <label class="routine-time"><span class="sr-only">Time for ${escape(choice.title)}</span><input type="time" name="time-${choice.key}" value="${time}"></label></li>`
        }).join('')}</ul>
        <div class="button-row">${backButton()}<button class="button primary large" type="submit">Continue</button></div></form>`
      break
    default:
      body = `<div class="onboard-ready">${companion(pet, 'happy', `${pet.name}, happy`)}
        <h1>${draft.name ? `Welcome, ${escape(draft.name)}.` : 'Welcome.'} ${escape(pet.name)}’s day is ready.</h1>
        <p class="lede">${draft.count ? `${draft.count} reminder${draft.count === 1 ? '' : 's'} added to the calendar.` : 'Add reminders from Today whenever you are ready.'} Tick them off as you go and the leash line fills in.</p>
        <div class="button-row"><button class="button primary large" type="button" data-action="onboard-finish">Open today</button></div></div>`
  }
  return `<div class="onboarding" data-step="${step}">${progress}${body}${skip}</div>`
}

const backButton = () => `<button class="button outline large" type="button" data-action="onboard-back">${icon('left')}<span>Back</span></button>`
