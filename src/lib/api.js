import { supabase } from './supabase.js'
import { API_URL, API_TIMEOUT_MS } from '../config/api.js'

const get = (path) => ({ method: 'GET', path })
const post = (path, body = {}) => ({ method: 'POST', path, body })

const ROUTES = {
  school_state: () => get('/school'),
  school_study: (a) => post('/school/study', { stage: a.p_stage, clicks: a.p_clicks }),
  economy_state: () => get('/economy'),
  ledger_page: (a) => get('/ledger' + (a.p_before ? '?before=' + a.p_before : '')),
  health_state: () => get('/health-state'),
  map_list_countries: () => get('/map/countries'),
  map_list_regions: (a) => get('/map/countries/' + a.p_country + '/regions'),
  map_list_cities: (a) => get('/map/regions/' + a.p_region + '/cities?after=' + (a.p_after || 0)),
  city_jobs: (a) => get('/cities/' + a.p_city + '/jobs'),
  my_applications: (a) => get('/applications' + (a.p_before ? '?before=' + a.p_before : '')),
  apply_job: (a) => post('/applications', { jobId: a.p_job, cityId: a.p_city }),
  work_state: () => get('/work'),
  take_job: (a) => post('/work/take', { applicationId: a.p_app }),
  gym_state: () => post('/gym/state'),
  gym_click: (a) => post('/gym/click', { exerciseId: a.p_ex, clicks: a.p_clicks }),
  pharmacy_state: () => post('/pharmacy/state'),
  inventory_use: (a) => post('/inventory/use', { itemId: a.p_item }),
  bank_state: () => post('/bank/state'),
  bank_deposit: (a) => post('/bank/deposit', { cents: a.p_cents }),
  bank_withdraw: (a) => post('/bank/withdraw', { cents: a.p_cents }),
  bank_borrow: (a) => post('/bank/borrow', { cents: a.p_cents }),
  bank_repay: (a) => post('/bank/repay', { cents: a.p_cents }),
  bank_exchange: () => post('/bank/exchange'),
  pay_buy: (a) => post('/market/pay', { itemId: a.p_item, qty: a.p_qty, source: a.p_source }),
  quit_job: (a) => post('/work/quit', { employmentId: a.p_emp }),
  work_click: (a) => post('/work/click', { employmentId: a.p_emp, clicks: a.p_clicks })
}

const failed = (message) => ({ data: null, error: { message } })

export async function rpc(name, args = {}) {
  if (!supabase) throw new Error('Supabase is not configured.')
  if (!API_URL || !ROUTES[name]) return supabase.rpc(name, args)

  const { data: auth } = await supabase.auth.getSession()
  if (!auth.session) return failed('not_authenticated')

  const { method, path, body } = ROUTES[name](args)
  const abort = new AbortController()
  const timer = setTimeout(() => abort.abort(), API_TIMEOUT_MS)
  try {
    const res = await fetch(API_URL + '/api' + path, {
      method,
      headers: { Authorization: 'Bearer ' + auth.session.access_token, 'Content-Type': 'application/json' },
      body: body ? JSON.stringify(body) : undefined,
      signal: abort.signal
    })
    const json = await res.json()
    return res.ok ? { data: json, error: null } : failed(json.error)
  } catch {
    return failed('unavailable')
  } finally {
    clearTimeout(timer)
  }
}
