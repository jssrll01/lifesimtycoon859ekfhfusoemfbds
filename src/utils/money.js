import { CENTS_PER_COIN, COINS_PER_CASH, CASH_PER_BUNDLE } from '../config/constants.js'

const COIN = CENTS_PER_COIN
const CASH = COIN * COINS_PER_CASH
const BUNDLE = CASH * CASH_PER_BUNDLE

const label = (n, one, many) => n + ' ' + (n === 1 ? one : many)

export function formatMoney(total) {
  let c = Math.max(0, Math.floor(Number(total) || 0))
  if (c === 0) return '0 cents'
  const parts = []
  const b = Math.floor(c / BUNDLE); c -= b * BUNDLE
  const h = Math.floor(c / CASH); c -= h * CASH
  const k = Math.floor(c / COIN); c -= k * COIN
  if (b) parts.push(label(b, 'bundle', 'bundles'))
  if (h) parts.push(h + ' cash')
  if (k) parts.push(label(k, 'coin', 'coins'))
  if (c) parts.push(label(c, 'cent', 'cents'))
  return parts.join(' ')
}

export function parseMoney(text) {
  const re = /(\d+)\s*(bundles?|cash|coins?|cents?)/gi
  let total = 0
  let found = false
  let m = re.exec(String(text))
  while (m) {
    found = true
    const n = parseInt(m[1], 10)
    const u = m[2].toLowerCase()
    if (u.startsWith('bundle')) total += n * BUNDLE
    else if (u === 'cash') total += n * CASH
    else if (u.startsWith('coin')) total += n * COIN
    else total += n
    m = re.exec(String(text))
  }
  return found ? total : null
}

export function canAfford(balanceCents, costCents) {
  return Number.isInteger(balanceCents) && Number.isInteger(costCents) && costCents >= 0 && balanceCents >= costCents
}
