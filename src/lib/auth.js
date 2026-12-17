import { supabase } from './supabase.js'

function db() {
  if (!supabase) throw new Error('Supabase is not configured.')
  return supabase
}

function fail(e, fallback) {
  const m = String((e && e.message) || '').toLowerCase()
  if (m.includes('pin_locked')) return new Error('PIN locked for 15 minutes after too many wrong tries.')
  if (m.includes('rate') || m.includes('too many') || m.includes('seconds')) return new Error('Too many attempts. Wait a minute and try again.')
  return new Error(fallback)
}

const WRONG = 'Incorrect email, password or PIN.'
const cap = () => ({})

export async function usernameAvailable(username) {
  try {
    const { data, error } = await db().rpc('username_available', { p_username: username })
    if (error) return null
    return data === true
  } catch {
    return null
  }
}

export async function registerAccount(f) {
  const { error } = await db().auth.signUp({
    email: f.email,
    password: f.password,
    options: { ...cap(f.captchaToken), data: { first_name: f.firstName, last_name: f.lastName, username: f.username } }
  })
  if (error) throw fail(error, 'Could not register. Check your details and try again.')
}

export async function resendSignup(email, token) {
  const { error } = await db().auth.resend({ type: 'signup', email, options: cap(token) })
  if (error) throw fail(error, 'Could not send the code.')
}

export async function confirmSignup(email, code) {
  const { error } = await db().auth.verifyOtp({ email, token: code, type: 'signup' })
  if (error) throw fail(error, 'Invalid or expired code.')
}

export async function setPin(pin) {
  const { error } = await db().rpc('set_pin', { p_pin: pin })
  if (error) throw fail(error, 'Could not save your PIN.')
}

export async function checkPin(pin) {
  const { data, error } = await db().rpc('verify_pin', { p_pin: pin })
  if (error) throw fail(error, 'Could not check your PIN.')
  return data === true
}

export async function passwordAndPin(email, password, pin, token) {
  const s = db()
  const { error } = await s.auth.signInWithPassword({ email, password, options: cap(token) })
  if (error) throw fail(error, WRONG)
  let ok = false
  try {
    ok = await checkPin(pin)
  } catch (e) {
    await s.auth.signOut({ scope: 'local' })
    throw e
  }
  await s.auth.signOut({ scope: 'local' })
  if (!ok) throw new Error(WRONG)
}

export async function passwordOnly(email, password, token) {
  const s = db()
  const { error } = await s.auth.signInWithPassword({ email, password, options: cap(token) })
  if (error) throw fail(error, 'Incorrect email or password.')
  await s.auth.signOut({ scope: 'local' })
}

export async function sendEmailCode(email, token) {
  const { error } = await db().auth.signInWithOtp({ email, options: { shouldCreateUser: false, ...cap(token) } })
  if (error) throw fail(error, 'Could not send the code.')
}

export async function verifyEmailCode(email, code) {
  const { error } = await db().auth.verifyOtp({ email, token: code, type: 'email' })
  if (error) throw fail(error, 'Invalid or expired code.')
}

export async function sendRecovery(email, token) {
  const { error } = await db().auth.resetPasswordForEmail(email, cap(token))
  if (error) {
    const m = String(error.message || '').toLowerCase()
    if (m.includes('rate') || m.includes('seconds') || m.includes('captcha')) throw fail(error, 'Could not send the code.')
  }
}

export async function verifyRecoveryCode(email, code) {
  const { error } = await db().auth.verifyOtp({ email, token: code, type: 'recovery' })
  if (error) throw fail(error, 'Invalid or expired code.')
}

export async function finishPasswordReset(pin, newPassword) {
  const s = db()
  const ok = await checkPin(pin)
  if (!ok) throw new Error('Incorrect PIN.')
  const { error } = await s.auth.updateUser({ password: newPassword })
  if (error) throw fail(error, 'Could not update the password. Try a different one.')
  await s.auth.signOut({ scope: 'global' })
}

export async function endSession() {
  await db().auth.signOut({ scope: 'local' })
}

export async function logout() {
  await db().auth.signOut()
}
