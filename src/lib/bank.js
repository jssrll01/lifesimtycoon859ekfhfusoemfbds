import { rpc } from './api.js'

const MESSAGES = {
  insufficient_funds: 'Not enough money in your wallet.',
  dead: 'You are dead. Wait to be revived.',
  bad_amount: 'Enter a whole number of cents, 1 or more.',
  bank_held: 'The bank is holding your account. Repay your loan first.',
  no_savings: 'You do not have that much in savings.',
  loan_active: 'Repay your current loan first.',
  over_limit: 'That is above your loan limit.',
  no_loan: 'You have no loan to repay.',
  no_credit: 'You need at least 1 credit score to exchange.',
  not_authenticated: 'Please sign in again.'
}

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) {
    const m = String(error.message || '')
    const key = Object.keys(MESSAGES).find((k) => m.includes(k))
    throw new Error(key ? MESSAGES[key] : 'Something went wrong. Try again.')
  }
  return data
}

export const loadBank = () => call('bank_state')
export const bankDeposit = (cents) => call('bank_deposit', { p_cents: cents })
export const bankWithdraw = (cents) => call('bank_withdraw', { p_cents: cents })
export const bankBorrow = (cents) => call('bank_borrow', { p_cents: cents })
export const bankRepay = (cents) => call('bank_repay', { p_cents: cents })
export const bankExchange = () => call('bank_exchange')
