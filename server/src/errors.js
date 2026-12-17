const KNOWN = new Set([
  'not_authenticated', 'dead', 'no_clicks_left', 'exp_cap', 'stage_locked', 'bad_stage', 'bad_clicks',
  'no_profile', 'insufficient_funds', 'need_skill', 'need_level', 'need_age', 'already_applied',
  'too_many', 'bad_job', 'bad_city', 'not_open', 'month_ending', 'no_job', 'cycle_done',
  'bad_offer', 'already_employed'
])

export class ApiError extends Error {
  constructor(status, code) {
    super(code)
    this.status = status
    this.code = code
  }
}

export function fromDb(message) {
  return KNOWN.has(message) ? new ApiError(400, message) : new ApiError(500, 'server_error')
}
