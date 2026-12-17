import express from 'express'
import cors from 'cors'
import rateLimit from 'express-rate-limit'
import { config } from './config.js'
import { getUser } from './supabase.js'
import { ApiError } from './errors.js'
import { routes } from './routes.js'

const limiter = (limit, extra = {}) => rateLimit({
  windowMs: 60000,
  limit,
  standardHeaders: true,
  legacyHeaders: false,
  message: { error: 'rate_limited' },
  ...extra
})

async function auth(req, res, next) {
  try {
    const match = /^Bearer (\S+)$/.exec(req.get('authorization') || '')
    if (!match) throw new ApiError(401, 'not_authenticated')
    const user = await getUser(match[1])
    req.token = match[1]
    req.userId = user.id
    next()
  } catch (e) {
    next(e)
  }
}

export function createApp() {
  const app = express()
  app.disable('x-powered-by')
  app.set('trust proxy', 1)
  app.use(cors({ origin: config.origins }))
  app.get('/health', (req, res) => res.json({ ok: true }))
  app.use('/api', limiter(600), express.json({ limit: '2kb' }), auth, limiter(240, { keyGenerator: (req) => req.userId }), routes)
  app.use((req, res) => res.status(404).json({ error: 'not_found' }))
  app.use((err, req, res, next) => {
    const status = err.status || 500
    if (status >= 500) console.error(err.code || err.type || err.name)
    const code = err instanceof ApiError ? err.code : status < 500 ? 'bad_input' : 'server_error'
    res.status(status).json({ error: code })
  })
  return app
}
