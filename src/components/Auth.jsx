import { useEffect, useState } from 'react'
import '../styles/auth.css'
import SignIn from './SignIn.jsx'
import Register from './Register.jsx'
import Forgot from './Forgot.jsx'
import ResetPin from './ResetPin.jsx'
import { setHold } from '../lib/session.js'

const TITLES = { signin: 'Sign in', register: 'Create account', forgot: 'Forgot password', resetpin: 'Reset PIN' }

export default function Auth() {
  const [view, setView] = useState('signin')
  const [notice, setNotice] = useState('')

  useEffect(() => {
    setHold(true)
    return () => setHold(false)
  }, [])

  const release = () => setHold(false)
  const go = (v) => { setNotice(''); setView(v) }
  const done = (m) => { setNotice(m); setView('signin') }

  return (
    <div className="auth">
      <div className="auth-card">
        <h2>{TITLES[view]}</h2>
        {view === 'signin' && <SignIn go={go} notice={notice} release={release} />}
        {view === 'register' && <Register go={go} release={release} />}
        {view === 'forgot' && <Forgot go={go} done={done} />}
        {view === 'resetpin' && <ResetPin go={go} done={done} />}
      </div>
    </div>
  )
}
