import { config } from './config.js'
import { ApiError, fromDb } from './errors.js'

const headers = (token) => ({
  apikey: config.supabaseKey,
  Authorization: 'Bearer ' + token,
  'Content-Type': 'application/json'
})

async function send(path, options) {
  try {
    return await fetch(config.supabaseUrl + path, { ...options, signal: AbortSignal.timeout(10000) })
  } catch {
    throw new ApiError(503, 'unavailable')
  }
}

export async function getUser(token) {
  const res = await send('/auth/v1/user', { headers: headers(token) })
  if (res.status >= 500) throw new ApiError(503, 'unavailable')
  if (!res.ok) throw new ApiError(401, 'not_authenticated')
  return res.json()
}

export async function rpc(token, name, args = {}) {
  const res = await send('/rest/v1/rpc/' + name, { method: 'POST', headers: headers(token), body: JSON.stringify(args) })
  const data = await res.json().catch(() => null)
  if (!res.ok) throw fromDb(data && data.message)
  return data
}
