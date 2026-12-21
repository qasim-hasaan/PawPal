// Lightweight SVG and HTML charts. Each one carries a text alternative.
import { diffDays } from './care.mjs'
import { escape } from './ui.mjs'
import { formatDate, formatWeight, toUnit } from './format.mjs'

// Line chart of recorded weights only. No interpolation between missing days, no zero fill.
export function weightChart(points, { unit, title = 'Weight history' } = {}) {
  if (!points.length) return ''
  const width = 640
  const height = 220
  const pad = { top: 18, right: 18, bottom: 30, left: 44 }
  const values = points.map((point) => toUnit(point.kg, unit))
  let min = Math.min(...values)
  let max = Math.max(...values)
  const spread = Math.max(max - min, unit === 'lb' ? 2 : 1)
  min -= spread * 0.25
  max += spread * 0.25
  const first = points[0].date
  const span = Math.max(diffDays(first, points.at(-1).date), 1)
  const sameDay = {}
  const coords = points.map((point, i) => {
    const offset = sameDay[point.date] = (sameDay[point.date] ?? -1) + 1
    const x = points.length === 1 ? pad.left + (width - pad.left - pad.right) / 2
      : pad.left + (diffDays(first, point.date) / span) * (width - pad.left - pad.right) + offset * 6
    const y = pad.top + (1 - (values[i] - min) / (max - min)) * (height - pad.top - pad.bottom)
    return [Math.min(x, width - pad.right), y]
  })
  const line = coords.map(([x, y], i) => `${i ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`).join('')
  const area = `${line}L${coords.at(-1)[0].toFixed(1)} ${height - pad.bottom}L${coords[0][0].toFixed(1)} ${height - pad.bottom}Z`
  const ticks = [0, 0.5, 1].map((t) => {
    const value = min + (max - min) * (1 - t)
    const y = pad.top + t * (height - pad.top - pad.bottom)
    return `<line class="grid" x1="${pad.left}" x2="${width - pad.right}" y1="${y}" y2="${y}"/><text class="axis" x="${pad.left - 8}" y="${y + 4}" text-anchor="end">${Number(value.toFixed(1))}</text>`
  }).join('')
  const labels = [points[0], points.at(-1)].filter((p, i, list) => i === 0 || p.date !== list[0].date)
    .map((point, i) => `<text class="axis" x="${i ? width - pad.right : pad.left}" y="${height - 8}" text-anchor="${i ? 'end' : 'start'}">${formatDate(point.date, 'short')}</text>`).join('')
  const dots = points.map((point, i) => {
    const label = `${formatDate(point.date)}: ${formatWeight(point.kg, unit)}`
    return `<circle class="point" tabindex="0" role="img" aria-label="${escape(label)}" data-label="${escape(label)}" cx="${coords[i][0].toFixed(1)}" cy="${coords[i][1].toFixed(1)}" r="5"/>`
  }).join('')
  const rows = points.map((point) => `<tr><td>${formatDate(point.date)}</td><td>${formatWeight(point.kg, unit)}</td></tr>`).join('')
  return `<figure class="chart weight-chart">
    <svg viewBox="0 0 ${width} ${height}" role="group" aria-label="${escape(title)}, ${points.length} measurement${points.length === 1 ? '' : 's'}">
      ${ticks}${labels}
      ${points.length > 1 ? `<path class="area" d="${area}"/><path class="line" pathLength="1" d="${line}"/>` : ''}
      ${dots}
    </svg>
    <table class="sr-only"><caption>${escape(title)}</caption><thead><tr><th>Date</th><th>Weight</th></tr></thead><tbody>${rows}</tbody></table>
  </figure>`
}

// Tiny trend line for summaries. Decorative: callers put the numbers in text.
export function sparkline(points, { width = 120, height = 34 } = {}) {
  if (points.length < 2) return ''
  const values = points.map((point) => point.kg)
  const min = Math.min(...values)
  const range = Math.max(Math.max(...values) - min, 0.5)
  const span = Math.max(diffDays(points[0].date, points.at(-1).date), 1)
  const d = points.map((point, i) => {
    const x = 3 + (diffDays(points[0].date, point.date) / span) * (width - 6)
    const y = 3 + (1 - (point.kg - min) / range) * (height - 6)
    return `${i ? 'L' : 'M'}${x.toFixed(1)} ${y.toFixed(1)}`
  }).join('')
  return `<svg class="sparkline" viewBox="0 0 ${width} ${height}" aria-hidden="true"><path pathLength="1" d="${d}"/></svg>`
}

// Horizontal bars. items: [{ label, value, text }]
export function barRows(items, { tone = 'mint' } = {}) {
  const max = Math.max(...items.map((item) => item.value), 0)
  if (!max) return ''
  return `<ul class="bars">${items.map((item) => `<li><span class="bar-label">${escape(item.label)}</span>
    <span class="bar-track"><span class="bar ${tone}" style="--w:${(item.value / max * 100).toFixed(1)}%"></span></span>
    <span class="bar-value">${escape(item.text ?? String(item.value))}</span></li>`).join('')}</ul>`
}

// Progress ring used by the Today hero. value from 0 to 1.
export function ring(value, label) {
  const r = 26
  const c = 2 * Math.PI * r
  return `<svg class="ring" viewBox="0 0 64 64" role="img" aria-label="${escape(label)}">
    <circle class="ring-track" cx="32" cy="32" r="${r}"/>
    <circle class="ring-value" cx="32" cy="32" r="${r}" stroke-dasharray="${c.toFixed(2)}" style="--offset:${(c * (1 - value)).toFixed(2)}"/>
  </svg>`
}
