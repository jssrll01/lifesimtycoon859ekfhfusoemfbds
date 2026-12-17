import { useState } from 'react'
import Field from './Field.jsx'
import Captcha, { captchaOk } from './Captcha.jsx'
import CodeStep from './CodeStep.jsx'
import { IconMail, IconKey } from './Icons.jsx'
import { passwordAndPin, sendEmailCode } from '../lib/auth.js'
import { isEmail, isPin } from '../utils/validate.js'

export default function SignIn({ go, notice, release }) {
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [pin, setPin] = useState('')
  const [token, setToken] = useState('')
  const [reset, setReset] = useState(0)
  const [step, setStep] = useState('creds')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  async function submit(e) {
    e.preventDefault()
    if (busy) return
    setMsg('')
    if (!isEmail(email) || !password || !isPin(pin)) { setMsg('Enter your email, password and 6-digit PIN.'); return }
    if (!captchaOk(token)) { setMsg('Complete the captcha first.'); return }
    setBusy(true)
    try {
      await passwordAndPin(email.trim(), password, pin, token); await sendEmailCode(email.trim(), token)
      setPassword('')
      setPin('')
      setStep('code')
    } catch (err) {
      setMsg(err.message)
      setReset((n) => n + 1)
    }
    setBusy(false)
  }

  if (step === 'code') {
    return <CodeStep email={email.trim()} mode="email" alreadySent onVerified={release} onCancel={() => setStep('creds')} />
  }

  return (
    <form onSubmit={submit} autoComplete="off">
      {notice && <p className="notice">{notice}</p>}
      <div className="grid">
        <Field label={<><IconMail /> Email address</>} placeholder="Enter email address..." type="email" value={email} onChange={setEmail} autoComplete="email" inputMode="email" className="span2" />
        <Field label={<><IconKey /> Password</>} secret value={password} onChange={setPassword} autoComplete="current-password" />
        <Field label="🛡 User PIN" secret value={pin} onChange={(v) => setPin(v.replace(/\D/g, '').slice(0, 6))} inputMode="numeric" autoComplete="off" />
      </div>
      <Captcha onToken={setToken} resetKey={reset} />
      {msg && <p className="msg">{msg}</p>}
      <div className="row">
        <button className="btn" type="submit" disabled={busy}>Sign in</button>
      </div>
      <div className="links">
        <button type="button" className="link" onClick={() => go('register')}>Create account</button>
        <button type="button" className="link" onClick={() => go('forgot')}>Forgot password</button>
        <button type="button" className="link" onClick={() => go('resetpin')}>Reset PIN</button>
      </div>
    </form>
  )
}
