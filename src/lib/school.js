import { rpc } from './api.js'

const MESSAGES = {
  no_clicks_left: 'No study clicks left today. Come back tomorrow.',
  exp_cap: 'Daily EXP limit reached for this stage.',
  stage_locked: 'That stage is locked.',
  dead: 'You are dead and cannot study right now.',
  starving: 'You are starving. Eat something first.',
  low_oxygen: 'Your oxygen is too low. Wait for it to recover.',
  no_energy: 'You have no energy. Rest to recover it.',
  not_authenticated: 'Please sign in again.'
}

function fail(e) {
  const m = String((e && e.message) || '')
  const key = Object.keys(MESSAGES).find((k) => m.includes(k))
  const err = new Error(key ? MESSAGES[key] : 'Something went wrong. Try again.')
  err.code = key || 'unknown'
  return err
}

export async function loadSchool() {
  const { data, error } = await rpc('school_state')
  if (error) throw fail(error)
  return data
}

export async function studyClicks(stage, clicks) {
  const { data, error } = await rpc('school_study', { p_stage: stage, p_clicks: clicks })
  if (error) throw fail(error)
  return data
}
