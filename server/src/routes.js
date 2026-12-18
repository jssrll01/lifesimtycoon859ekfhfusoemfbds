import { Router } from 'express'
import { rpc } from './supabase.js'
import { int, slug } from './validate.js'

const MAX_ID = 2147483647
const id = (v) => int(v, 1, MAX_ID)
const clicks = (v) => int(v, 1, 20)
const after = (v) => (v === undefined ? 0 : int(v, 0, MAX_ID))
const before = (v) => (v === undefined ? null : int(v, 1, Number.MAX_SAFE_INTEGER))

export const routes = Router()

function route(method, path, name, args = () => ({})) {
  routes[method](path, async (req, res, next) => {
    try {
      res.json(await rpc(req.token, name, args(req, req.body || {})))
    } catch (e) {
      next(e)
    }
  })
}

route('get', '/school', 'school_state')
route('post', '/school/study', 'school_study', (req, b) => ({ p_stage: slug(b.stage), p_clicks: clicks(b.clicks) }))
route('get', '/economy', 'economy_state')
route('get', '/ledger', 'ledger_page', (req) => ({ p_before: before(req.query.before) }))
route('get', '/health-state', 'health_state')
route('get', '/map/countries', 'map_list_countries')
route('get', '/map/countries/:id/regions', 'map_list_regions', (req) => ({ p_country: id(req.params.id) }))
route('get', '/map/regions/:id/cities', 'map_list_cities', (req) => ({ p_region: id(req.params.id), p_after: after(req.query.after) }))
route('get', '/cities/:id/jobs', 'city_jobs', (req) => ({ p_city: id(req.params.id) }))
route('get', '/applications', 'my_applications', (req) => ({ p_before: before(req.query.before) }))
route('post', '/applications', 'apply_job', (req, b) => ({ p_job: id(b.jobId), p_city: id(b.cityId) }))
route('get', '/work', 'work_state')
route('post', '/work/take', 'take_job', (req, b) => ({ p_app: int(b.applicationId, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/gym/state', 'gym_state')
route('post', '/gym/click', 'gym_click', (req, b) => ({ p_ex: int(b.exerciseId, 1, 100000), p_clicks: clicks(b.clicks) }))
route('post', '/pharmacy/state', 'pharmacy_state')
route('post', '/inventory/use', 'inventory_use', (req, b) => ({ p_item: int(b.itemId, 1, 100000) }))
route('post', '/bank/state', 'bank_state')
route('post', '/bank/deposit', 'bank_deposit', (req, b) => ({ p_cents: int(b.cents, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/bank/withdraw', 'bank_withdraw', (req, b) => ({ p_cents: int(b.cents, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/bank/borrow', 'bank_borrow', (req, b) => ({ p_cents: int(b.cents, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/bank/repay', 'bank_repay', (req, b) => ({ p_cents: int(b.cents, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/bank/exchange', 'bank_exchange')
route('post', '/market/pay', 'pay_buy', (req, b) => ({ p_item: int(b.itemId, 1, 100000), p_qty: int(b.qty, 1, 99), p_source: ['wallet', 'savings', 'loan'].includes(b.source) ? b.source : 'wallet' }))
route('post', '/work/quit', 'quit_job', (req, b) => ({ p_emp: int(b.employmentId, 1, Number.MAX_SAFE_INTEGER) }))
route('post', '/work/click', 'work_click', (req, b) => ({ p_emp: int(b.employmentId, 1, Number.MAX_SAFE_INTEGER), p_clicks: clicks(b.clicks) }))
