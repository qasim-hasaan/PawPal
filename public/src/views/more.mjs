import { addDays, categories, monthStart } from '../care.mjs'
import { barRows } from '../charts.mjs'
import { formatDate, formatMoney } from '../format.mjs'
import { careStats, consistency, expenseSummary, pastMilestones, weeklyRates } from '../insights.mjs'
import { expenseCategories } from '../storage.mjs'
import { button, empty, escape, iconButton, options, sectionHead, tile } from '../ui.mjs'

export function memoriesView(data, pet, today) {
  const items = [
    ...data.memories.filter((memory) => memory.petId === pet.id),
    ...pastMilestones(pet, today),
  ].sort((a, b) => b.date.localeCompare(a.date))
  const years = new Map()
  for (const item of items) {
    const year = item.date.slice(0, 4)
    if (!years.has(year)) years.set(year, [])
    years.get(year).push(item)
  }
  return `<header class="page-head"><h1>Memories</h1>
      <p class="lede">Special moments with ${escape(pet.name)}, with birthdays and anniversaries from the profile.</p>
      <div class="head-actions">${button('Save a memory', 'memory-add', { variant: 'primary', iconName: 'plus' })}</div></header>
    ${items.length ? [...years].map(([year, list]) => `<section class="memory-year" aria-labelledby="year-${year}"><h2 id="year-${year}">${year}</h2>
      <ol class="memory-list" data-pawpath>${list.map((item) => item.milestone
        ? `<li class="memory milestone"><span class="node" aria-hidden="true"></span>${tile(item.icon, 'butter')}<div><strong>${escape(item.title)}</strong><span class="muted">${formatDate(item.date, 'long')}</span></div></li>`
        : `<li class="memory"><span class="node" aria-hidden="true"></span>
          <figure class="memory-card">${item.photoId ? `<span class="memory-photo"><img data-photo="${escape(item.photoId)}" alt="${escape(item.title)}"></span>` : ''}
          <figcaption><strong>${escape(item.title)}</strong><span class="muted">${formatDate(item.date, 'long')}</span>${item.notes ? `<p>${escape(item.notes)}</p>` : ''}</figcaption>
          ${iconButton('edit', 'memory-edit', `Edit ${item.title}`, { id: item.id }, 'quiet')}</figure></li>`).join('')}</ol></section>`).join('')
      : empty({ pet, mood: 'happy', title: 'No memories yet', body: `Save a first swim, a new trick or a favourite photo of ${escape(pet.name)}.`, action: 'memory-add', label: 'Save a memory' })}`
}

export function insightsView(data, pet, today) {
  const first = data.settings.weekStart
  const weeks = weeklyRates(data, pet.id, today, 8, first)
  const thisWeek = weeks.at(-1)
  const month = careStats(data, pet.id, monthStart(today), today, today)
  const streak = consistency(data, pet.id, today)
  const upcoming = careStats(data, pet.id, addDays(today, 1), addDays(today, 7), addDays(today, 7))
  const categoryBars = Object.entries(month.byCategory).sort((a, b) => b[1] - a[1])
    .map(([key, value]) => ({ label: categories[key].label, value, text: `${value}` }))
  return `<header class="page-head"><h1>Insights</h1>
      <p class="lede">How ${escape(pet.name)}’s care has gone, counted from the tasks you marked done. Nothing here is estimated.</p></header>
    <div class="insights-grid">
      <section class="panel tone-mint"><h2>This week</h2>
        <p class="statement">${thisWeek.due ? `<strong>${thisWeek.done} of ${thisWeek.due}</strong> task${thisWeek.due === 1 ? "" : "s"} done so far (${Math.round(thisWeek.rate * 100)}%).` : 'No tasks were due yet this week.'}</p>
        <p class="muted">${streak ? `${streak} day${streak === 1 ? '' : 's'} in a row with every task done.` : 'Finish every task in a day to start a run of complete days.'}</p></section>
      <section class="panel"><h2>Completion by week</h2>
        <div class="columns" role="img" aria-label="Completion rate for the last 8 weeks: ${weeks.map((week) => `${formatDate(week.start, 'short')} ${week.rate === null ? 'no tasks' : `${Math.round(week.rate * 100)}%`}`).join(', ')}">
          ${weeks.map((week) => `<div class="column"><span class="column-bar" style="--h:${week.rate === null ? 0 : Math.max(week.rate, 0.02) * 100}%"></span><span class="column-label">${formatDate(week.start, 'short')}</span></div>`).join('')}
        </div></section>
      <section class="panel"><h2>${formatDate(today, 'month')}</h2>
        <ul class="glance"><li><strong>${month.done}</strong> ${month.done === 1 ? 'task' : 'tasks'} done</li><li><strong>${month.activeDays}</strong> active ${month.activeDays === 1 ? 'day' : 'days'}</li><li><strong>${month.perfectDays}</strong> ${month.perfectDays === 1 ? 'day' : 'days'} with everything done</li></ul>
        ${categoryBars.length ? `<h3>Done by category</h3>${barRows(categoryBars)}` : '<p class="muted">No tasks done this month yet.</p>'}</section>
      <section class="panel"><h2>Next 7 days</h2>
        <p class="statement"><strong>${upcoming.due}</strong> task${upcoming.due === 1 ? '' : 's'} planned.</p>
        ${button('Open calendar', 'go', { data: { href: '#calendar' }, iconName: 'calendar' })}</section>
    </div>`
}

export function expensesView(data, pet, month) {
  const summary = expenseSummary(data, pet.id, month)
  const all = expenseSummary(data, null, month)
  const bars = Object.entries(summary.byCategory).filter(([, value]) => value > 0)
    .map(([key, value]) => ({ label: expenseCategories[key], value, text: formatMoney(value) }))
  return `<header class="page-head"><h1>Expenses</h1>
      <p class="lede">What you have spent on ${escape(pet.name)}. Amounts in ${escape(data.settings.currency)}; change the currency in Settings.</p>
      <div class="head-actions">${button('Add expense', 'expense-add', { variant: 'primary', iconName: 'plus' })}</div></header>
    <section class="panel expense-panel tone-butter">
      <div class="calendar-nav">${iconButton('left', 'expense-month', 'Previous month', { offset: -1 })}<h2>${formatDate(monthStart(month), 'month')}</h2>${iconButton('right', 'expense-month', 'Next month', { offset: 1 })}</div>
      <p class="figure">${formatMoney(summary.total)}</p>
      <p class="muted">${summary.list.length} expense${summary.list.length === 1 ? '' : 's'} for ${escape(pet.name)}${data.pets.length > 1 ? `. All pets: ${formatMoney(all.total)}.` : '.'}</p>
      ${bars.length ? barRows(bars, { tone: 'butter' }) : ''}
    </section>
    <section aria-labelledby="expense-list">${sectionHead('History', '', 'expense-list')}
      ${summary.list.length ? `<ul class="record-list">${summary.list.map((item) => `<li>${tile('expenses', 'butter')}
        <div class="record-text"><strong>${escape(item.notes || expenseCategories[item.category])}</strong><span class="muted">${expenseCategories[item.category]}, ${formatDate(item.date)}${item.entryId ? ', from a vet visit' : ''}</span></div>
        <span class="amount">${formatMoney(item.amount)}</span>
        ${button('Edit', 'expense-edit', { data: { id: item.id }, variant: 'outline small', aria: `Edit ${item.notes || expenseCategories[item.category]}` })}</li>`).join('')}</ul>`
        : '<p class="muted">No expenses recorded this month.</p>'}
    </section>`
}

const groups = { overdue: 'Overdue', today: 'Today', upcoming: 'Upcoming', milestones: 'Milestones' }

export function inboxView(data, items, today) {
  const unread = items.filter((item) => !item.read).length
  const pets = Object.fromEntries(data.pets.map((pet) => [pet.id, pet]))
  return `<header class="page-head"><h1>Inbox</h1>
      <p class="lede">${unread ? `${unread} unread.` : 'You are all caught up.'} PawPal shows these while the app is open. It does not send alerts when it is closed.</p>
      <div class="head-actions">${unread ? button('Mark all as read', 'inbox-read-all', { iconName: 'check' }) : ''}${button('Choose what appears', 'go', { data: { href: '#settings' }, iconName: 'settings' })}</div></header>
    ${items.length ? Object.entries(groups).map(([key, label]) => {
      const list = items.filter((item) => item.group === key)
      return list.length ? `<section class="inbox-group" aria-labelledby="inbox-${key}"><h2 id="inbox-${key}">${label}</h2><ul class="inbox-list">${list.map((item) => `<li class="${item.read ? 'read' : 'unread'}">
        <a href="${item.href}" data-action="inbox-open" data-id="${escape(item.id)}">${tile(item.icon, item.tone)}
          <span class="record-text"><strong>${escape(item.title)}</strong><span class="muted">${escape(item.body)}</span></span>
          ${item.read ? '' : '<span class="unread-dot"><span class="sr-only">Unread</span></span>'}</a></li>`).join('')}</ul></section>` : ''
    }).join('') : empty({ pet: pets[data.activePetId] ?? null, mood: 'sleep', title: 'Nothing new', body: 'Overdue tasks, appointments, vaccinations and birthdays appear here.' })}`
}

const currencies = { USD: 'US dollar', EUR: 'Euro', GBP: 'British pound', PKR: 'Pakistani rupee', INR: 'Indian rupee', AED: 'UAE dirham', CAD: 'Canadian dollar', AUD: 'Australian dollar', JPY: 'Japanese yen', SAR: 'Saudi riyal' }

export function settingsView(data, { storage, mode, version }) {
  const s = data.settings
  const radios = (name, items, value) => `<div class="radio-row">${Object.entries(items).map(([key, label]) =>
    `<label class="radio"><input type="radio" name="${name}" value="${key}" data-setting="${name}" ${String(value) === key ? 'checked' : ''}><span>${label}</span></label>`).join('')}</div>`
  const check = (key, label) => `<label class="switch"><input type="checkbox" data-setting="notify.${key}" ${s.notify[key] ? 'checked' : ''}><span>${label}</span></label>`
  const mb = (bytes) => bytes === null ? 'unknown' : bytes >= 1_073_741_824 ? `${(bytes / 1_073_741_824).toFixed(1)} GB` : `${(bytes / 1_048_576).toFixed(1)} MB`
  return `<header class="page-head"><h1>Settings</h1><p class="lede">Changes save as you make them.</p></header>
    <div class="settings">
      <section class="panel"><h2>You</h2>
        <label class="field">What should PawPal call you?<input type="text" data-setting="name" maxlength="40" value="${escape(s.name)}" autocomplete="given-name"></label></section>
      <section class="panel"><h2>Appearance</h2>
        <fieldset><legend>Theme</legend>${radios('theme', { system: 'Match device', light: 'Light', dark: 'Dark' }, s.theme)}</fieldset>
        <fieldset><legend>Motion</legend>${radios('motion', { system: 'Match device', reduced: 'Reduced', full: 'Full' }, s.motion)}
          <p class="muted small">Reduced turns off the companion’s movement, page transitions and celebrations.</p></fieldset></section>
      <section class="panel"><h2>Formats</h2>
        <div class="field-grid">
          <label class="field">Date format<select data-setting="dateFormat">${options({ mdy: 'Dec 22, 2026', dmy: '22 Dec 2026', iso: '2026-12-22' }, s.dateFormat)}</select></label>
          <label class="field">Time<select data-setting="clock">${options({ 12: '12-hour (8:30 PM)', 24: '24-hour (20:30)' }, s.clock)}</select></label>
          <label class="field">Weight unit<select data-setting="unit">${options({ kg: 'Kilograms (kg)', lb: 'Pounds (lb)' }, s.unit)}</select></label>
          <label class="field">Currency<select data-setting="currency">${options(currencies, s.currency)}</select></label>
          <label class="field">First day of the week<select data-setting="weekStart">${options({ 1: 'Monday', 0: 'Sunday', 6: 'Saturday' }, s.weekStart)}</select></label>
        </div></section>
      <section class="panel"><h2>Inbox</h2><p class="muted small">PawPal lists these inside the app only. It cannot alert you when it is closed.</p>
        ${check('overdue', 'Overdue tasks')}${check('upcoming', 'Today’s tasks and upcoming appointments')}${check('vaccines', 'Vaccinations due')}${check('milestones', 'Birthdays and adoption anniversaries')}</section>
      <section class="panel"><h2>Your data</h2>
        <p>Everything you enter stays in this browser on this device. PawPal has no account and sends nothing to a server. Clearing this site’s data in the browser deletes it, so keep a backup.</p>
        <ul class="glance">${[[data.pets.length, "pet", "pets"], [data.reminders.length, "reminder", "reminders"], [data.entries.length, "journal entry", "journal entries"], [data.memories.length, "memory", "memories"], [data.expenses.length, "expense", "expenses"]].map(([n, one, many]) => `<li><strong>${n}</strong> ${n === 1 ? one : many}</li>`).join("")}</ul>
        <p class="small">Storage used by this site: ${mb(storage.usage)} of ${mb(storage.quota)} available. ${storage.persisted ? 'The browser will keep this data when space runs low.' : 'The browser may clear this data when the device runs low on space.'}</p>
        <div class="button-row">
          ${button('Export backup', 'backup-export', { variant: 'primary', iconName: 'download' })}
          ${button('Restore from backup', 'backup-import', { iconName: 'upload' })}
          ${storage.persisted ? '' : button('Ask the browser to keep data', 'storage-persist', { iconName: 'database' })}
        </div>
        <input type="file" id="backup-file" accept="application/json,.json" hidden></section>
      <section class="panel"><h2>Sample pet</h2>
        <p class="muted">${mode === 'demo' ? 'You are exploring the sample data. It is kept apart from your own pets.' : 'Explore PawPal with Milo, a sample dog. His records stay separate from yours.'}</p>
        ${mode === 'demo' ? button('Leave the sample', 'demo-exit', { iconName: 'left' }) : button('Explore with Milo', 'demo-enter', { iconName: 'paw' })}</section>
      <section class="panel"><h2>About PawPal</h2>
        <p class="muted small">Version ${version}. Works offline after the first visit. Fonts: Fraunces and DM Sans (SIL Open Font License). Icons and illustrations are original to PawPal.</p></section>
      <section class="panel danger-zone"><h2>Delete everything</h2>
        <p class="muted">Removes every pet, record and photo ${mode === 'demo' ? 'in the sample' : 'from this device'}. Export a backup first if you might want it back.</p>
        ${button('Delete all data', 'data-reset', { variant: 'danger', iconName: 'trash' })}</section>
    </div>`
}
