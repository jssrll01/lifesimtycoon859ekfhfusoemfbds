import { rpc } from './api.js'

const MESSAGES = {
  insufficient_funds: 'Not enough money.',
  dead: 'You are dead. Wait to be revived.',
  already_full: 'You are not hungry.',
  not_owned: 'You do not have this item.',
  not_food: 'You cannot eat this.',
  too_many: 'You cannot carry that many.',
  bad_qty: 'Pick 1 to 99.',
  no_savings: 'Not enough in your savings.',
  bank_held: 'The bank is holding your account. Repay your loan first.',
  over_limit: 'That is above your loan limit.',
  already_active: 'That is already active.',
  not_usable: 'You cannot use this.'
}

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) throw new Error(MESSAGES[error.message] || 'Something went wrong. Try again.')
  return data
}

export const loadMarket = () => call('market_state')
export const buyFood = (itemId, qty) => call('market_buy', { p_item: itemId, p_qty: qty })
export const loadInventory = () => call('inventory_state')
export const eatFood = (itemId) => call('inventory_eat', { p_item: itemId })
export const loadPharmacy = () => call('pharmacy_state')
export const takeItem = (itemId) => call('inventory_use', { p_item: itemId })
export const payBuy = (itemId, qty, source) => call('pay_buy', { p_item: itemId, p_qty: qty, p_source: source })
