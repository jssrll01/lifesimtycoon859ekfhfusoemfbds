import { useState } from 'react'
import Field from './Field.jsx'
import Captcha, { captchaOk } from './Captcha.jsx'
import CodeStep from './CodeStep.jsx'
import { IconMail, IconBack, IconCheck } from './Icons.jsx'
import { sendRecovery, finishPasswordReset, endSession } from '../lib/auth.js'
import { isEmail, isPin, isPassword } from '../utils/validate.js'

export default function Forgot({ go, done }) {
  const [email, setEmail] = useState('')
  const [pin, setPin] = useState('')
  const [token, setToken] = useState('')
  const [reset, setReset] = useState(0)
  const [step, setStep] = useState('start')
  const [pw, setPw] = useState('')
  const [pw2, setPw2] = useState('')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  const digits = (v) => setPin(v.replace(/\D/g, '').slice(0, 6))

  async function start(e) {
    e.preventDefault()
    if (busy) return
    setMsg('')
    if (!isEmail(email) || !isPin(pin)) { setMsg('Enter your email and 6-digit PIN.'); return }
    if (!captchaOk(token)) { setMsg('Type the captcha code first.'); return }
    setBusy(true)
    try {
      await sendRecovery(email.trim(), token)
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
    if (!isPin(pin)) { setMsg('Enter your 6-digit PIN.'); return }
    if (!isPassword(pw)) { setMsg('Password needs 8+ characters with a letter and a number.'); return }
    if (pw !== pw2) { setMsg('Passwords do not match.'); return }
    setBusy(true)
    try {
      await finishPasswordReset(pin, pw)
      done('Password updated. Sign in with your new password.')
    } catch (err) {
      setMsg(err.message)
    }
    setBusy(false)
  }

  async function cancel() {
    try { await endSession() } catch { setStep('start') }
    go('signin')
  }

  if (step === 'code') {
    return <CodeStep email={email.trim()} mode="recovery" alreadySent onVerified={() => setStep('new')} onCancel={() => setStep('start')} />
  }

  if (step === 'new') {
    return (
      <form onSubmit={finish} autoComplete="off">
        <p className="sub">Code verified. Confirm your PIN and choose a new password.</p>
        <div className="grid">
          <Field label="User PIN" secret value={pin} onChange={digits} inputMode="numeric" autoComplete="off" className="span2" />
          <Field label="New password" secret value={pw} onChange={setPw} autoComplete="new-password" />
          <Field label="Confirm new password" secret value={pw2} onChange={setPw2} autoComplete="new-password" />
        </div>
        {msg && <p className="msg">{msg}</p>}
        <div className="row">
          <button className="btn ghost" type="button" onClick={cancel}><IconBack />Cancel</button>
          <button className="btn" type="submit" disabled={busy}><IconCheck />Update password</button>
        </div>
      </form>
    )
  }

  return (
    <form onSubmit={start} autoComplete="off">
      <div className="grid">
        <Field label="Email address" type="email" value={email} onChange={setEmail} autoComplete="email" inputMode="email" />
        <Field label="User PIN" secret value={pin} onChange={digits} inputMode="numeric" autoComplete="off" />
      </div>
      <Captcha onToken={setToken} resetKey={reset} />
      {msg && <p className="msg">{msg}</p>}
      <div className="row">
        <button className="btn ghost" type="button" onClick={() => go('signin')}><IconBack />Back</button>
        <button className="btn" type="submit" disabled={busy}><IconMail />Send code</button>
      </div>
    </form>
  )
}
