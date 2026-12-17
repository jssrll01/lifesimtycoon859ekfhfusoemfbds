const DAY_MS = 24 * 60 * 60 * 1000

export function ageInDays(createdAt, now) {
  const start = new Date(createdAt).getTime()
  const end = (now ? new Date(now) : new Date()).getTime()
  if (Number.isNaN(start) || Number.isNaN(end)) return 0
  return Math.max(0, Math.floor((end - start) / DAY_MS))
}

export function formatAge(days) {
  const d = Math.max(0, Math.floor(days))
  const y = Math.floor(d / 365)
  const m = Math.floor((d % 365) / 30)
  const r = (d % 365) % 30
  return y + 'y ' + m + 'm ' + r + 'd'
}
