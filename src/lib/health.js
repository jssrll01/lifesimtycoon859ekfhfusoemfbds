import { rpc } from './api.js'

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) throw new Error('Could not load your health. Try again.')
  return data
}

export const loadHealth = () => call('vitals_state').catch(() => call('health_state'))
