import { useState } from 'react'
import Field from './Field.jsx'
import Captcha, { captchaOk } from './Captcha.jsx'
import CodeStep from './CodeStep.jsx'
import { IconUserPlus, IconBack, IconCheck } from './Icons.jsx'
import { registerAccount, usernameAvailable, setPin } from '../lib/auth.js'
import { isEmail, isPin, isPassword, isUsername, isName } from '../utils/validate.js'

const EMPTY = { first: '', last: '', username: '', email: '', password: '', confirm: '', pin: '', pin2: '' }

export default function Register({ go, release }) {
  const [f, setF] = useState(EMPTY)
  const [terms, setTerms] = useState(false)
  const [showTerms, setShowTerms] = useState(false)
  const [errs, setErrs] = useState({})
  const [token, setToken] = useState('')
  const [reset, setReset] = useState(0)
  const [step, setStep] = useState('form')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  const set = (k) => (v) => setF((p) => ({ ...p, [k]: v }))
  const digits = (k) => (v) => setF((p) => ({ ...p, [k]: v.replace(/\D/g, '').slice(0, 6) }))
  const uname = (v) => setF((p) => ({ ...p, username: v.toLowerCase().replace(/[^a-z0-9_]/g, '').slice(0, 20) }))

  async function submit(e) {
    e.preventDefault()
    if (busy) return
    const er = {}
    if (!isName(f.first.trim())) er.first = 'Letters only, up to 30.'
    if (!isName(f.last.trim())) er.last = 'Letters only, up to 30.'
    if (!isUsername(f.username)) er.username = '3-20 chars: a-z, 0-9, underscore.'
    if (!isEmail(f.email)) er.email = 'Enter a valid email.'
    if (!isPassword(f.password)) er.password = '8+ chars with a letter and a number.'
    if (f.confirm !== f.password) er.confirm = 'Passwords do not match.'
    if (!isPin(f.pin)) er.pin = 'Exactly 6 digits.'
    if (f.pin2 !== f.pin) er.pin2 = 'PINs do not match.'
    if (!terms) er.terms = 'You must accept the Terms & Conditions.'
    if (!captchaOk(token)) er.captcha = 'Complete the captcha.'
    setErrs(er)
    setMsg('')
    if (Object.keys(er).length) return
    setBusy(true)
    const free = await usernameAvailable(f.username)
    if (free === false) {
      setErrs({ username: 'That username is taken.' })
      setBusy(false)
      return
    }
    try {
      await registerAccount({
        email: f.email.trim(),
        password: f.password,
        firstName: f.first.trim(),
        lastName: f.last.trim(),
        username: f.username,
        captchaToken: token
      })
      setStep('code')
    } catch (err) {
      setMsg(err.message)
      setReset((n) => n + 1)
    }
    setBusy(false)
  }

  async function savePin() {
    if (busy) return
    setBusy(true)
    setMsg('')
    try {
      await setPin(f.pin)
      release()
    } catch (err) {
      setMsg(err.message)
    }
    setBusy(false)
  }

  if (step === 'code') {
    return <CodeStep email={f.email.trim()} mode="signup" alreadySent onVerified={() => setStep('finish')} onCancel={() => setStep('form')} />
  }

  if (step === 'finish') {
    return (
      <div>
        <p className="sub">Email verified. One last step: save your PIN.</p>
        {msg && <p className="msg">{msg}</p>}
        <div className="row">
          <button className="btn" type="button" onClick={savePin} disabled={busy}><IconCheck />Save PIN and start</button>
        </div>
      </div>
    )
  }

  return (
    <form onSubmit={submit} autoComplete="off">
      <div className="grid">
        <Field label="First name" value={f.first} onChange={set('first')} error={errs.first} maxLength={30} autoComplete="off" />
        <Field label="Last name" value={f.last} onChange={set('last')} error={errs.last} maxLength={30} autoComplete="off" />
        <Field label="Username" value={f.username} onChange={uname} error={errs.username} autoComplete="off" autoCapitalize="none" />
        <Field label="Email address" type="email" value={f.email} onChange={set('email')} error={errs.email} autoComplete="off" inputMode="email" />
        <Field label="Password" secret value={f.password} onChange={set('password')} error={errs.password} autoComplete="new-password" />
        <Field label="Confirm password" secret value={f.confirm} onChange={set('confirm')} error={errs.confirm} autoComplete="new-password" />
        <Field label="User PIN (6 digits)" secret value={f.pin} onChange={digits('pin')} error={errs.pin} inputMode="numeric" autoComplete="off" />
        <Field label="Confirm PIN" secret value={f.pin2} onChange={digits('pin2')} error={errs.pin2} inputMode="numeric" autoComplete="off" />
      </div>
      <p className="fhint">Your first and last name cannot be changed later.</p>
      <label className="terms">
        <input type="checkbox" checked={terms} onChange={(e) => setTerms(e.target.checked)} />
        <span>I agree to the <button type="button" className="link inline" onClick={() => setShowTerms(!showTerms)}>Terms &amp; Conditions</button></span>
      </label>
      {errs.terms && <span className="ferr">{errs.terms}</span>}
      {showTerms && (
        <ul className="termsbox">
          <li>You are responsible for your account, password and PIN.</li>
          <li>No cheating, auto-clickers or exploiting bugs.</li>
          <li>Accounts can be suspended for abuse.</li>
          <li>In-game money and items have no real-world value.</li>
          <li>We store your name, username and email to run the game.</li>
        </ul>
      )}
      <Captcha onToken={setToken} resetKey={reset} />
      {errs.captcha && <span className="ferr">{errs.captcha}</span>}
      {msg && <p className="msg">{msg}</p>}
      <div className="row">
        <button className="btn ghost" type="button" onClick={() => go('signin')}><IconBack />Back</button>
        <button className="btn" type="submit" disabled={busy}><IconUserPlus />Register</button>
      </div>
    </form>
  )
}
