import { formatMoney } from './money.js'

export const money = (cents) => (cents < 0 ? '-' : '') + formatMoney(Math.abs(cents))
