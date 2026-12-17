import { rpc } from './api.js'

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) throw new Error('Could not load your wallet. Try again.')
  return data
}

export const loadEconomy = () => call('economy_state')
export const loadLedger = (before = null) => call('ledger_page', { p_before: before })
