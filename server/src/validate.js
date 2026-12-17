import { ApiError } from './errors.js'

const bad = () => new ApiError(400, 'bad_input')

export function int(value, min, max) {
  if (typeof value !== 'number' && !/^\d+$/.test(String(value))) throw bad()
  const n = Number(value)
  if (!Number.isInteger(n) || n < min || n > max) throw bad()
  return n
}

export function slug(value) {
  if (typeof value !== 'string' || !/^[a-z]{1,30}$/.test(value)) throw bad()
  return value
}
