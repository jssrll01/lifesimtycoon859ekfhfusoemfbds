import { useState } from 'react'
import Field from './Field.jsx'
import Captcha, { captchaOk } from './Captcha.jsx'
import CodeStep from './CodeStep.jsx'
import { IconKey, IconBack, IconCheck } from './Icons.jsx'
import { passwordOnly, setPin, endSession, sendEmailCode } from '../lib/auth.js'
import { isEmail, isPin } from '../utils/validate.js'

export default function ResetPin({ go, done }) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [confirm, setConfirm] = useState('')
  const [token, setToken] = useState('')
  const [reset, setReset] = useState(0)
  const [step, setStep] = useState('creds')
  const [pin, setNewPin] = useState('')
  const [pin2, setPin2] = useState('')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  async function creds(e) {
    e.preventDefault()
    if (busy) return
    setMsg('')
    if (!isEmail(email) || !password) { setMsg('Enter your email and password.'); return }
    if (password !== confirm) { setMsg('Passwords do not match.'); return }
    if (!captchaOk(token)) { setMsg('Complete the captcha first.'); return }
    setBusy(true)
    try {
      await passwordOnly(email.trim(), password, token); await sendEmailCode(email.trim(), token)
      setPassword('')
      setConfirm('')
      setStep('code')
    } catch (err) {
      setMsg(err.message)
      setReset((n) => n + 1)
    }
    setBusy(false)
  }

  async function finish(e) {
    e.preventDefault()
    if (busy) return
    setMsg('')
    if (!isPin(pin)) { setMsg('PIN must be exactly 6 digits.'); return }
    if (pin !== pin2) { setMsg('PINs do not match.'); return }
    setBusy(true)
    try {
      await setPin(pin)
      await endSession()
      done('PIN updated. Sign in with your new PIN.')
    } catch (err) {
      setMsg(err.message)
    }
    setBusy(false)
  }

  async function cancel() {
    try { await endSession() } catch { setStep('creds') }
    go('signin')
  }

  if (step === 'code') {
    return <CodeStep email={email.trim()} mode="email" alreadySent onVerified={() => setStep('new')} onCancel={() => setStep('creds')} />
  }

  if (step === 'new') {
    return (
      <form onSubmit={finish} autoComplete="off">
        <p className="sub">Code verified. Choose a new 6-digit PIN.</p>
        <div className="grid">
          <Field label="New PIN" secret value={pin} onChange={(v) => setNewPin(v.replace(/\D/g, '').slice(0, 6))} inputMode="numeric" autoComplete="off" />
          <Field label="Confirm new PIN" secret value={pin2} onChange={(v) => setPin2(v.replace(/\D/g, '').slice(0, 6))} inputMode="numeric" autoComplete="off" />
        </div>
        {msg && <p className="msg">{msg}</p>}
        <div className="row">
          <button className="btn ghost" type="button" onClick={cancel}><IconBack />Cancel</button>
          <button className="btn" type="submit" disabled={busy}><IconCheck />Save PIN</button>
        </div>
      </form>
    )
  }

  return (
    <form onSubmit={creds} autoComplete="off">
      <div className="grid">
        <Field label="Email address" type="email" value={email} onChange={setEmail} autoComplete="email" inputMode="email" className="span2" />
        <Field label="Password" secret value={password} onChange={setPassword} autoComplete="current-password" />
        <Field label="Confirm password" secret value={confirm} onChange={setConfirm} autoComplete="current-password" />
      </div>
      <Captcha onToken={setToken} resetKey={reset} />
      {msg && <p className="msg">{msg}</p>}
      <div className="row">
        <button className="btn ghost" type="button" onClick={() => go('signin')}><IconBack />Back</button>
        <button className="btn" type="submit" disabled={busy}><IconKey />Continue</button>
      </div>
    </form>
  )
}
