// Display formatting that follows the user's settings (date order, clock, units, currency).
import { daysInMonth, diffDays, localDate, weekday } from './care.mjs'

export const prefs = { dateFormat: 'mdy', clock: '12', unit: 'kg', currency: 'USD', weekStart: 1 }
export function setPrefs(settings = {}) {
  for (const key of Object.keys(prefs)) if (settings[key] !== undefined) prefs[key] = settings[key]
}

const weekdayNames = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday']
const monthNames = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December']
export const weekdayName = (index, short = false) => short ? weekdayNames[index].slice(0, 3) : weekdayNames[index]

export function formatTime(time) {
  if (prefs.clock === '24') return time
  const [hour, minute] = time.split(':').map(Number)
  return `${hour % 12 || 12}:${String(minute).padStart(2, '0')} ${hour < 12 ? 'AM' : 'PM'}`
}

// style: long "Tuesday, December 22" | medium "Dec 22, 2026" | short "Dec 22" | month "December 2026" | weekday "Tue"
export function formatDate(key, style = 'medium') {
  const [year, month, day] = key.split('-').map(Number)
  const longMonth = monthNames[month - 1]
  const shortMonth = longMonth.slice(0, 3)
  const dayName = weekdayNames[weekday(key)]
  const iso = prefs.dateFormat === 'iso'
  const dmy = prefs.dateFormat === 'dmy'
  switch (style) {
    case 'long': return iso ? `${dayName}, ${key}` : dmy ? `${dayName} ${day} ${longMonth}` : `${dayName}, ${longMonth} ${day}`
    case 'short': return iso ? key.slice(5) : dmy ? `${day} ${shortMonth}` : `${shortMonth} ${day}`
    case 'month': return `${longMonth} ${year}`
    case 'weekday': return dayName.slice(0, 3)
    case 'narrow': return dayName.slice(0, 1)
    default: return iso ? key : dmy ? `${day} ${shortMonth} ${year}` : `${shortMonth} ${day}, ${year}`
  }
}

export function relativeDay(key, today) {
  const days = diffDays(today, key)
  if (days === 0) return 'today'
  if (days === 1) return 'tomorrow'
  if (days === -1) return 'yesterday'
  return days > 0 ? `in ${days} days` : `${-days} days ago`
}

export function relativeMinutes(minutes) {
  const value = Math.abs(Math.round(minutes))
  const text = value < 60 ? `${value} min` : `${Math.floor(value / 60)} h${value % 60 ? ` ${value % 60} min` : ''}`
  return minutes >= 0 ? `in ${text}` : `${text} ago`
}

const KG_PER_LB = 0.45359237
const trim = (value, digits = 1) => String(Number(value.toFixed(digits)))
export const toUnit = (kg, unit = prefs.unit) => unit === 'lb' ? kg / KG_PER_LB : kg
export const fromUnit = (value, unit = prefs.unit) => unit === 'lb' ? value * KG_PER_LB : value
export const formatWeight = (kg, unit = prefs.unit) => `${trim(toUnit(kg, unit))} ${unit}`
export const formatWeightChange = (kg, unit = prefs.unit) => `${kg > 0 ? '+' : kg < 0 ? '−' : ''}${trim(Math.abs(toUnit(kg, unit)))} ${unit}`

export function formatMoney(amount, currency = prefs.currency) {
  try {
    return new Intl.NumberFormat('en-US', { style: 'currency', currency }).format(amount)
  } catch {
    return `${amount.toFixed(2)} ${currency}`
  }
}

const ordinal = (n) => `${n}${['th', 'st', 'nd', 'rd'][(n % 100 - 20) % 10] || ['th', 'st', 'nd', 'rd'][n % 100] || 'th'}`

export function listText(items) {
  if (items.length < 2) return items.join('')
  return `${items.slice(0, -1).join(', ')} and ${items.at(-1)}`
}

// "Every Monday, Wednesday and Friday at 8:30 AM, until Jan 5, 2027."
export function describeSchedule(reminder) {
  const at = ` at ${formatTime(reminder.time)}`
  let text
  switch (reminder.repeat) {
    case 'daily': text = `Every day${at}`; break
    case 'interval': {
      const every = Math.max(1, Number(reminder.every) || 1)
      text = every === 1 ? `Every day${at}` : `Every ${every} days${at}, starting ${formatDate(reminder.date, 'short')}`
      break
    }
    case 'weekly': {
      const days = [...(reminder.days?.length ? reminder.days : [weekday(reminder.date)])].sort((a, b) => a - b)
      const key = days.join('')
      if (key === '0123456') text = `Every day${at}`
      else if (key === '12345') text = `Every weekday${at}`
      else if (key === '06') text = `Every Saturday and Sunday${at}`
      else text = `Every ${listText(days.map((d) => weekdayNames[d]))}${at}`
      break
    }
    case 'monthly': {
      const day = Number(reminder.date.slice(8))
      text = `Every month on the ${ordinal(day)}${day > 28 ? ' (or the last day of shorter months)' : ''}${at}`
      break
    }
    default: return `Once, on ${formatDate(reminder.date, 'long')}${at}.`
  }
  return `${text}${reminder.until ? `, until ${formatDate(reminder.until)}` : ''}.`
}

// "3 years", "7 months", "5 weeks"
export function ageText(birthday, today) {
  if (!birthday || birthday > today) return ''
  const [by, bm, bd] = birthday.split('-').map(Number)
  const [ty, tm, td] = today.split('-').map(Number)
  let months = (ty - by) * 12 + (tm - bm) - (td < bd ? 1 : 0)
  if (months >= 24) return `${Math.floor(months / 12)} years`
  if (months >= 12) return months === 12 ? '1 year' : `1 year, ${months - 12} month${months === 13 ? '' : 's'}`
  if (months >= 1) return `${months} month${months === 1 ? '' : 's'}`
  const weeks = Math.floor(diffDays(birthday, today) / 7)
  return weeks >= 1 ? `${weeks} week${weeks === 1 ? '' : 's'}` : 'newborn'
}

export const monthDays = (key) => daysInMonth(Number(key.slice(0, 4)), Number(key.slice(5, 7)))
export const timeOfDay = (date = new Date()) => {
  const hour = date.getHours()
  return hour < 5 ? 'night' : hour < 12 ? 'morning' : hour < 17 ? 'afternoon' : hour < 22 ? 'evening' : 'night'
}
export const minutesUntil = (key, time, now = new Date()) => (localDate(key, time) - now) / 60_000
