import { rpc } from './api.js'

const MESSAGES = {
  not_authenticated: 'Please sign in again.',
  dead: 'You are dead and cannot work right now.',
  no_job: 'You do not have a job.',
  cycle_done: 'Task done. Come back when the next cycle starts.',
  bad_offer: 'That job offer is not available.',
  max_jobs: 'You can hold up to 5 jobs.',
  starving: 'You are starving. Eat something first.',
  low_oxygen: 'Your oxygen is too low. Wait for it to recover.',
  no_energy: 'You have no energy. Rest to recover it.'
}

function fail(e) {
  const m = String((e && e.message) || '')
  const key = Object.keys(MESSAGES).find((k) => m.includes(k))
  const err = new Error(key ? MESSAGES[key] : 'Something went wrong. Try again.')
  err.code = key || 'unknown'
  return err
}

async function call(name, args) {
  const { data, error } = await rpc(name, args)
  if (error) throw fail(error)
  return data
}

export const loadWork = () => call('work_state')
export const takeJob = (appId) => call('take_job', { p_app: appId })
export const quitJob = (empId) => call('quit_job', { p_emp: empId })
export const workClicks = (empId, clicks) => call('work_click', { p_emp: empId, p_clicks: clicks })
