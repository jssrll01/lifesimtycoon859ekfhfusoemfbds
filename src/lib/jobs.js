import { rpc } from './api.js'

const MESSAGES = {
  not_authenticated: 'Please sign in again.',
  dead: 'You are dead and cannot apply right now.',
  need_skill: 'Your Skill EXP is too low for this job.',
  need_level: 'Your level is too low for this job.',
  need_age: 'You are not old enough for this job yet.',
  already_applied: 'You already applied to this job here this month.',
  too_many: 'You can only have 3 active applications.',
  insufficient_funds: 'You cannot afford the application fee.',
  bad_job: 'That job does not exist.',
  bad_city: 'That city does not exist.',
  not_open: 'That job is not open in this city this month.',
  month_ending: 'Too late this month. Try again next month.'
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

export const loadJobs = (after = 0) => call('jobs_page', { p_after: after })
export const loadApplications = (before = null) => call('my_applications', { p_before: before })
export const loadCityJobs = (cityId) => call('city_jobs', { p_city: cityId })
export const applyJob = (jobId, cityId) => call('apply_job', { p_job: jobId, p_city: cityId })
