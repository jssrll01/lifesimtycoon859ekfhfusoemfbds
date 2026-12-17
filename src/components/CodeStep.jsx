import { useState } from 'react'
import Field from './Field.jsx'
import Captcha, { captchaOk } from './Captcha.jsx'
import { IconMail, IconCheck, IconBack } from './Icons.jsx'
import { sendEmailCode, sendRecovery, resendSignup, verifyEmailCode, verifyRecoveryCode, confirmSignup } from '../lib/auth.js'
import { isCode } from '../utils/validate.js'

export default function CodeStep({ email, mode, alreadySent, onVerified, onCancel }) {
  const [sent, setSent] = useState(Boolean(alreadySent))
  const [token, setToken] = useState('')
  const [reset, setReset] = useState(0)
  const [code, setCode] = useState('')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  async function send(e) {
    e.preventDefault()
    if (busy) return
    if (!captchaOk(token)) { setMsg('Complete the captcha first.'); return }
    setBusy(true)
    setMsg('')
    try {
      if (mode === 'recovery') await sendRecovery(email, token)
      else if (mode === 'signup') await resendSignup(email, token)
      else await sendEmailCode(email, token)
      setCode('')
      setSent(true)
    } catch (err) {
      setMsg(err.message)
      setReset((n) => n + 1)
    }
    setBusy(false)
  }

  async function verify(e) {
    e.preventDefault()
    if (busy) return
    if (!isCode(code)) { setMsg('Enter the code from your email.'); return }
    setBusy(true)
    setMsg('')
    try {
      if (mode === 'recovery') await verifyRecoveryCode(email, code.trim())
      else if (mode === 'signup') await confirmSignup(email, code.trim())
      else await verifyEmailCode(email, code.trim())
      await onVerified()
    } catch (err) {
      setMsg(err.message)
    }
    setBusy(false)
  }

  if (!sent) {
    return (
      <form onSubmit={send} autoComplete="off">
        <p className="sub">We will email a verification code to {email}.</p>
        <Captcha onToken={setToken} resetKey={reset} />
        {msg && <p className="msg">{msg}</p>}
        <div className="row">
          <button className="btn ghost" type="button" onClick={onCancel}><IconBack />Back</button>
          <button className="btn" type="submit" disabled={busy}><IconMail />Send code</button>
        </div>
      </form>
    )
  }

  return (
    <form onSubmit={verify} autoComplete="off">
      <p className="sub">Enter the code we emailed to {email}.</p>
      <Field label="Verification code" value={code} onChange={(v) => setCode(v.replace(/\D/g, '').slice(0, 10))} inputMode="numeric" autoComplete="one-time-code" autoFocus />
      {msg && <p className="msg">{msg}</p>}
      <div className="row">
        <button className="btn ghost" type="button" onClick={() => { setSent(false); setMsg('') }}><IconMail />Resend</button>
        <button className="btn" type="submit" disabled={busy}><IconCheck />Verify</button>
      </div>
    </form>
  )
}
