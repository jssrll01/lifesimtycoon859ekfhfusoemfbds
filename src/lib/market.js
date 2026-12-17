import { rpc } from './api.js'

const MESSAGES = {
  insufficient_funds: 'Not enough money.',
  dead: 'You are dead. Wait to be revived.',
  already_full: 'You are not hungry.',
  not_owned: 'You do not have this item.',
  not_food: 'You cannot eat this.',
  too_many: 'You cannot carry that many.',
  bad_qty: 'Pick 1 to 99.'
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
