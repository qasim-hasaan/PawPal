// Original SVG artwork: icons, the pet companion and the PawPath leash line.

const paths = {
  today: '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  calendar: '<rect x="3.5" y="5" width="17" height="15.5" rx="3"/><path d="M8 3v4M16 3v4M3.5 10h17"/><path d="M8 14h.01M12 14h.01M16 14h.01M8 17h.01M12 17h.01"/>',
  wellness: '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/><path d="M7.5 12.5h2.2l1.3-2.2 2 4 1.2-1.8h2.3"/>',
  paw: '<ellipse cx="6.6" cy="10.4" rx="1.7" ry="2.1"/><ellipse cx="10" cy="6.6" rx="1.7" ry="2.2"/><ellipse cx="14" cy="6.6" rx="1.7" ry="2.2"/><ellipse cx="17.4" cy="10.4" rx="1.7" ry="2.1"/><path d="M8.3 17.4c0-2.7 1.7-5 3.7-5s3.7 2.3 3.7 5c0 1.7-1.6 2.6-3.7 2.6s-3.7-.9-3.7-2.6z"/>',
  memories: '<rect x="3.5" y="4.5" width="17" height="15" rx="3"/><path d="M3.5 16l4.6-4.4a1.5 1.5 0 0 1 2 0l3.4 3.2 2.1-1.9a1.5 1.5 0 0 1 2 0l2.9 2.7"/><circle cx="15.5" cy="9" r="1.6"/>',
  insights: '<path d="M4 20h16"/><path d="M6.5 16.5v-4M11 16.5v-9M15.5 16.5v-6M20 16.5V5"/>',
  expenses: '<path d="M4 7.5A2.5 2.5 0 0 1 6.5 5H18v3"/><rect x="4" y="7.5" width="16.5" height="12" rx="2.5"/><path d="M16 13.5h1.5"/>',
  bell: '<path d="M6 16.5v-5.2a6 6 0 0 1 12 0v5.2l1.5 1.8h-15z"/><path d="M10 20.5a2.2 2.2 0 0 0 4 0"/>',
  settings: '<path d="M4 7h9M17 7h3M4 17h3M11 17h9"/><circle cx="15" cy="7" r="2"/><circle cx="9" cy="17" r="2"/>',
  search: '<circle cx="11" cy="11" r="6"/><path d="M15.5 15.5l4.5 4.5"/>',
  plus: '<path d="M12 5v14M5 12h14"/>',
  check: '<path d="M5.5 12.5l4 4 9-9.5"/>',
  snooze: '<circle cx="12" cy="13" r="7"/><path d="M12 9.5V13l2.3 1.6M4.5 5.5l2-2M19.5 5.5l-2-2"/>',
  edit: '<path d="M4 20h4.2L19 9.2a2.1 2.1 0 0 0 0-3l-1.2-1.2a2.1 2.1 0 0 0-3 0L4 15.8z"/><path d="M13.5 6.5l4 4"/>',
  trash: '<path d="M4.5 7h15M10 11v6M14 11v6M6.5 7l.8 12a1.5 1.5 0 0 0 1.5 1.4h6.4a1.5 1.5 0 0 0 1.5-1.4l.8-12M9 7V4.5h6V7"/>',
  left: '<path d="M14.5 5.5L8 12l6.5 6.5"/>',
  right: '<path d="M9.5 5.5L16 12l-6.5 6.5"/>',
  down: '<path d="M5.5 9.5L12 16l6.5-6.5"/>',
  close: '<path d="M6.5 6.5l11 11M17.5 6.5l-11 11"/>',
  more: '<rect x="4" y="4" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="4" width="6.5" height="6.5" rx="2"/><rect x="4" y="13.5" width="6.5" height="6.5" rx="2"/><rect x="13.5" y="13.5" width="6.5" height="6.5" rx="2"/>',
  meal: '<path d="M3.5 12.5h17c0 4-3.8 6.5-8.5 6.5s-8.5-2.5-8.5-6.5z"/><path d="M9 9.5h.01M12 8.5h.01M15 9.5h.01M7 21h10"/>',
  water: '<path d="M12 3.5s6 6.4 6 10.8a6 6 0 0 1-12 0C6 9.9 12 3.5 12 3.5z"/><path d="M9.5 15a2.6 2.6 0 0 0 2.5 2.4"/>',
  walk: '<path d="M4 20.5c3.6-.8 5-3.6 6-7.2 1-3.4 2.6-6.4 6.6-7"/><circle cx="18.5" cy="5.5" r="2"/><path d="M3 19l2.5 3"/>',
  exercise: '<circle cx="12" cy="12" r="8"/><path d="M6.4 6.3c2.8 3 2.8 8.4 0 11.4M17.6 6.3c-2.8 3-2.8 8.4 0 11.4"/>',
  grooming: '<path d="M4 9.5h16v3H4z"/><path d="M6 12.5V18M9 12.5V18M12 12.5V18M15 12.5V18M18 12.5V18M8 9.5V6.5a1.5 1.5 0 0 1 1.5-1.5h5A1.5 1.5 0 0 1 16 6.5v3"/>',
  medication: '<path d="M4.8 19.2a4.4 4.4 0 0 1 0-6.2l8.2-8.2a4.4 4.4 0 0 1 6.2 6.2L11 19.2a4.4 4.4 0 0 1-6.2 0z"/><path d="M8.9 8.9l6.2 6.2"/>',
  vaccine: '<path d="M17 3.5l3.5 3.5M18.7 5.3l-3.4 3.4M14 6l4 4M15.5 7.5l-8.6 8.6-2.4.6.6-2.4 8.6-8.6M8.5 11.5l1.5 1.5M11 9l1.5 1.5M4.3 19.7l2-2"/>',
  vet: '<path d="M9.5 4h5v5.5H20v5h-5.5V20h-5v-5.5H4v-5h5.5z"/>',
  training: '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="4.2"/><circle cx="12" cy="12" r=".6"/>',
  play: '<path d="M7.2 9.6a2.4 2.4 0 1 1 2.4-2.4l5.2 5.2a2.4 2.4 0 1 1 1.8 4.2 2.4 2.4 0 1 1-4.2 1.8L7.2 13.2a2.4 2.4 0 1 1 0-3.6z" transform="rotate(-8 12 12)"/>',
  health: '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/>',
  heart: '<path d="M12 20.5s-7.5-4.4-7.5-10.2A4.3 4.3 0 0 1 12 7.6a4.3 4.3 0 0 1 7.5 2.7c0 5.8-7.5 10.2-7.5 10.2z"/>',
  other: '<circle cx="6.5" cy="12" r="1.3"/><circle cx="12" cy="12" r="1.3"/><circle cx="17.5" cy="12" r="1.3"/>',
  weight: '<rect x="4" y="4" width="16" height="16" rx="4.5"/><path d="M8.3 10a4.6 4.6 0 0 1 7.4 0M12 10.5l1.6-2"/>',
  note: '<path d="M6 3.5h8.5l4 4V20a.5.5 0 0 1-.5.5H6a.5.5 0 0 1-.5-.5V4a.5.5 0 0 1 .5-.5z"/><path d="M14 3.5V8h4.5M9 12.5h6M9 16h4"/>',
  mood: '<circle cx="12" cy="12" r="8.5"/><path d="M8.5 14.2c1.8 1.9 5.2 1.9 7 0M9 9.7h.01M15 9.7h.01"/>',
  appetite: '<path d="M3.5 13h17c0 3.8-3.8 6.5-8.5 6.5S3.5 16.8 3.5 13z"/><path d="M9.5 4c-1 1.2 1 2.3 0 3.6M14.5 4c-1 1.2 1 2.3 0 3.6"/>',
  camera: '<path d="M4 8.5h3l1.8-2.7h6.4L17 8.5h3v10.5H4z"/><circle cx="12" cy="13.5" r="3.3"/>',
  download: '<path d="M12 4v11M7.5 10.5L12 15l4.5-4.5M5 20h14"/>',
  upload: '<path d="M12 15V4M7.5 8.5L12 4l4.5 4.5M5 20h14"/>',
  archive: '<rect x="3.5" y="4.5" width="17" height="4" rx="1"/><path d="M5 8.5v10a1.5 1.5 0 0 0 1.5 1.5h11a1.5 1.5 0 0 0 1.5-1.5v-10M10 12.5h4"/>',
  restore: '<path d="M4.5 12a7.5 7.5 0 1 0 2.2-5.3M4.5 4.5v4h4"/>',
  skip: '<path d="M6 5.5l9 6.5-9 6.5zM18 5.5v13"/>',
  move: '<rect x="3.5" y="5" width="12" height="13" rx="2.5"/><path d="M3.5 9.5h12M7 3v3.5M12 3v3.5M14 14.5h7M18 11.5l3 3-3 3"/>',
  copy: '<rect x="8.5" y="8.5" width="11.5" height="11.5" rx="2.5"/><path d="M15.5 8.5V6A2 2 0 0 0 13.5 4H6a2 2 0 0 0-2 2v7.5a2 2 0 0 0 2 2h2.5"/>',
  sun: '<circle cx="12" cy="12" r="4"/><path d="M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4"/>',
  moon: '<path d="M19.5 14.6A8 8 0 0 1 9.4 4.5a8 8 0 1 0 10.1 10.1z"/>',
  print: '<path d="M7 9V3.5h10V9M7 17H4.5v-7.5a.5.5 0 0 1 .5-.5h14a.5.5 0 0 1 .5.5V17H17"/><path d="M7 14h10v6.5H7z"/>',
  star: '<path d="M12 3.8l2.4 5.1 5.6.6-4.2 3.8 1.2 5.5L12 16l-5 2.8 1.2-5.5L4 9.5l5.6-.6z"/>',
  gift: '<rect x="4.5" y="10.5" width="15" height="10" rx="1.5"/><path d="M3.5 7.5h17v3h-17zM12 7.5v13M12 7.5S10 3.5 7.8 4.6C6 5.6 8.2 7.5 12 7.5zM12 7.5s2-4 4.2-2.9c1.8 1-.4 2.9-4.2 2.9z"/>',
  clock: '<circle cx="12" cy="12" r="8.5"/><path d="M12 7.5V12l3 2"/>',
  info: '<circle cx="12" cy="12" r="8.5"/><path d="M12 11v5.5M12 7.8h.01"/>',
  warning: '<path d="M12 4l9 16H3z"/><path d="M12 10v4.5M12 17.3h.01"/>',
  filter: '<path d="M4 5.5h16l-6.2 7.2v5.8l-3.6 1.8v-7.6z"/>',
  user: '<circle cx="12" cy="8.5" r="4"/><path d="M4.5 20.5c1.2-3.8 4-5.8 7.5-5.8s6.3 2 7.5 5.8"/>',
  drop: '<path d="M12 3.5s6 6.4 6 10.8a6 6 0 0 1-12 0C6 9.9 12 3.5 12 3.5z"/>',
  sparkle: '<path d="M12 3.5c.6 4.4 2.5 6.4 7 7-4.5.6-6.4 2.6-7 7-.6-4.4-2.5-6.4-7-7 4.5-.6 6.4-2.6 7-7z"/>',
  menu: '<path d="M4 7h16M4 12h16M4 17h10"/>',
  database: '<ellipse cx="12" cy="6" rx="7.5" ry="2.8"/><path d="M4.5 6v12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8V6M4.5 12c0 1.5 3.4 2.8 7.5 2.8s7.5-1.3 7.5-2.8"/>',
}

export function icon(name, className = '') {
  const body = paths[name] ?? paths.other
  return `<svg class="icon ${className}" viewBox="0 0 24 24" aria-hidden="true" focusable="false">${body}</svg>`
}

// Fur colours for the companion, picked from the pet's colour words.
const furs = [
  [/black|ebony|charcoal/i, '#3b3633', '#57504b'], [/white|cream|ivory/i, '#f4ece0', '#e2d6c4'],
  [/gr[ae]y|silver|blue/i, '#a9a8a3', '#8f8e89'], [/brown|chocolate|liver/i, '#8a5a3c', '#a9714d'],
  [/orange|ginger|red/i, '#e39a5b', '#f0b47d'], [/gold|yellow|tan|fawn|honey/i, '#e7b46f', '#f3cd92'],
]
function fur(pet) {
  const match = furs.find(([pattern]) => pattern.test(pet?.color ?? ''))
  if (match) return [match[1], match[2]]
  return { Cat: ['#c99a6e', '#e2bb93'], Rabbit: ['#c8b8a6', '#e3d6c8'], Bird: ['#8fc7b0', '#c2e3d3'] }[pet?.species] ?? ['#e2ad6f', '#f2c993']
}

const eyes = (mood, left, right, y) => mood === 'sleep'
  ? `<path class="eye-closed" d="M${left - 3.5} ${y}q3.5 3 7 0M${right - 3.5} ${y}q3.5 3 7 0"/>`
  : `<g class="eyes"><ellipse cx="${left}" cy="${y}" rx="2.6" ry="3.2"/><ellipse cx="${right}" cy="${y}" rx="2.6" ry="3.2"/><circle class="glint" cx="${left + 0.9}" cy="${y - 1.2}" r=".9"/><circle class="glint" cx="${right + 0.9}" cy="${y - 1.2}" r=".9"/></g>`

const zzz = '<g class="zzz"><text x="88" y="30">z</text><text x="97" y="20">z</text></g>'

// The companion. mood: idle | happy | sleep | curious
export function companion(pet, mood = 'idle', label = '') {
  const [main, light] = fur(pet)
  const species = ['Dog', 'Cat', 'Rabbit', 'Bird'].includes(pet?.species) ? pet.species : 'Other'
  const a11y = label ? `role="img" aria-label="${label}"` : 'aria-hidden="true"'
  const open = `<svg class="pal pal-${species.toLowerCase()} mood-${mood}" viewBox="0 0 120 120" ${a11y} style="--fur:${main};--fur-light:${light}">`
  const shadow = '<ellipse class="pal-shadow" cx="60" cy="108" rx="34" ry="5"/>'
  const body = {
    Dog: `${shadow}<path class="tail" d="M86 84c10-2 16-10 17-20" />
      <path class="fur" d="M34 104c-4-22 6-38 26-38s30 16 26 38z"/>
      <path class="fur-light" d="M48 104c-1-12 4-20 12-20s13 8 12 20z"/>
      <g class="head"><path class="ear" d="M37 36c-9 2-13 16-9 28 4 3 9 0 11-5z"/><path class="ear" d="M83 36c9 2 13 16 9 28-4 3-9 0-11-5z"/>
      <ellipse class="fur" cx="60" cy="48" rx="24" ry="22"/>
      <ellipse class="fur-light" cx="60" cy="58" rx="13" ry="10"/>
      ${eyes(mood, 51, 69, 46)}
      <ellipse class="nose" cx="60" cy="54.5" rx="4" ry="3"/><path class="mouth" d="M60 57.5v3m-4 1.5c2 2 6 2 8 0"/>
      <path class="collar" d="M42 67c11 6 25 6 36 0"/><circle class="tag" cx="60" cy="72" r="2.6"/></g>`,
    Cat: `${shadow}<path class="tail" d="M84 100c14 0 20-12 14-26-3-7 0-12 4-14"/>
      <path class="fur" d="M36 104c-3-22 6-36 24-36s27 14 24 36z"/>
      <path class="fur-light" d="M49 104c0-11 4-18 11-18s11 7 11 18z"/>
      <g class="head"><path class="fur ear" d="M38 40l-2-20 16 10zM82 40l2-20-16 10z"/><path class="inner-ear" d="M40 34l-1-9 7 5zM80 34l1-9-7 5z"/>
      <ellipse class="fur" cx="60" cy="48" rx="24" ry="20"/>
      ${eyes(mood, 51, 69, 46)}
      <path class="nose" d="M57.5 53h5l-2.5 3z"/><path class="mouth" d="M60 56v2m-3.5 1c1.5 1.4 5.5 1.4 7 0"/>
      <path class="whisker" d="M44 54l-10-2M44 57l-10 1M76 54l10-2M76 57l10 1"/></g>`,
    Rabbit: `${shadow}<circle class="tail fur-light" cx="86" cy="96" r="6"/>
      <path class="fur" d="M36 104c-3-22 6-36 24-36s27 14 24 36z"/>
      <g class="head"><path class="fur ear" d="M48 34c-6-14-6-26 0-28 6 0 8 14 6 28zM72 34c6-14 6-26 0-28-6 0-8 14-6 28z"/><path class="inner-ear" d="M50 30c-3-9-3-17 0-19 3 1 4 10 3 19zM70 30c3-9 3-17 0-19-3 1-4 10-3 19z"/>
      <ellipse class="fur" cx="60" cy="50" rx="22" ry="19"/>
      ${eyes(mood, 51, 69, 48)}
      <ellipse class="nose" cx="60" cy="55" rx="2.6" ry="2"/><path class="mouth" d="M60 57v2m-3 .5c1.3 1.3 4.7 1.3 6 0"/></g>`,
    Bird: `${shadow}<path class="tail fur" d="M80 88l18 8-16 4z"/>
      <ellipse class="fur" cx="60" cy="80" rx="26" ry="24"/>
      <path class="fur-light wing" d="M44 76c6-6 18-4 22 6-6 8-18 8-22-6z"/>
      <path class="feet" d="M52 103v5M68 103v5"/>
      <g class="head"><circle class="fur" cx="60" cy="46" r="20"/><path class="crest fur" d="M58 27c-2-6 2-10 6-8-2 3-1 5-2 8z"/>
      ${eyes(mood, 52, 68, 44)}
      <path class="beak" d="M55 51h10l-5 7z"/></g>`,
    Other: `${shadow}<path class="fur" d="M30 100c0-28 12-46 30-46s30 18 30 46z"/>
      <g class="head"><circle class="fur ear" cx="42" cy="58" r="7"/><circle class="fur ear" cx="78" cy="58" r="7"/>
      ${eyes(mood, 51, 69, 74)}
      <ellipse class="nose" cx="60" cy="81" rx="3" ry="2.2"/><path class="mouth" d="M56 85c2 2 6 2 8 0"/></g>`,
  }[species]
  return `${open}${body}${mood === 'sleep' ? zzz : ''}</svg>`
}

// Pet picture: the stored photo over the illustration, which stays visible until the photo loads.
export function petPortrait(pet, className = '', mood = 'idle') {
  if (pet?.sample && !pet.photoId) return `<span class="portrait ${className}"><img class="loaded" src="./assets/milo.webp" alt="" width="480" height="480" decoding="async"></span>`
  return `<span class="portrait ${className}">${companion(pet, mood)}${pet?.photoId ? `<img data-photo="${pet.photoId}" alt="" decoding="async">` : ''}</span>`
}

// A short wavy leash between n evenly spaced nodes, used for onboarding and the week strip.
export function pawPathLine(count, reached, { width = 300, height = 28, label = '' } = {}) {
  const step = count > 1 ? (width - 24) / (count - 1) : 0
  const points = Array.from({ length: count }, (_, i) => [12 + i * step, height / 2 + (i % 2 ? -4 : 4)])
  const segment = ([x1, y1], [x2, y2]) => `M${x1} ${y1}C${x1 + step * 0.45} ${y1} ${x2 - step * 0.45} ${y2} ${x2} ${y2}`
  const segments = points.slice(1).map((point, i) => `<path class="${i < reached - 1 ? 'walked' : 'ahead'}" d="${segment(points[i], point)}"/>`).join('')
  const nodes = points.map(([x, y], i) => `<circle class="${i < reached ? 'reached' : ''}" cx="${x}" cy="${y}" r="5"/>`).join('')
  return `<svg class="pawpath-line" viewBox="0 0 ${width} ${height}" ${label ? `role="img" aria-label="${label}"` : 'aria-hidden="true"'}>${segments}${nodes}</svg>`
}

// Draws the leash through every `.node` inside each `[data-pawpath]` list. Called after rendering.
export function drawPawPaths(root, animateFrom) {
  for (const list of root.querySelectorAll('[data-pawpath]')) {
    list.querySelector(':scope > svg.pawpath')?.remove()
    const nodes = [...list.querySelectorAll('.node')]
    if (nodes.length < 2) continue
    const box = list.getBoundingClientRect()
    const centers = nodes.map((node) => {
      const r = node.getBoundingClientRect()
      return [r.left - box.left + r.width / 2, r.top - box.top + r.height / 2]
    })
    const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg')
    svg.setAttribute('class', 'pawpath')
    svg.setAttribute('aria-hidden', 'true')
    svg.setAttribute('width', box.width)
    svg.setAttribute('height', box.height)
    let html = ''
    centers.slice(1).forEach(([x2, y2], i) => {
      const [x1, y1] = centers[i]
      const sway = i % 2 ? -7 : 7
      const gap = y2 - y1
      const d = `M${x1} ${y1 + 9}C${x1 + sway} ${y1 + gap * 0.4} ${x2 - sway} ${y2 - gap * 0.4} ${x2} ${y2 - 9}`
      const walked = nodes[i].closest('[data-status]')?.dataset.status
      const done = walked === 'done' || walked === 'skipped'
      const fresh = done && nodes[i].closest('[data-row]')?.dataset.row === animateFrom
      html += `<path class="ahead" d="${d}"/>${done ? `<path class="walked${fresh ? ' fresh' : ''}" pathLength="1" d="${d}"/>` : ''}`
    })
    svg.innerHTML = html
    list.prepend(svg)
  }
}
