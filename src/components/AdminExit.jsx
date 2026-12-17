import { useRef, useState } from 'react'
import { ADMIN_TAPS, ADMIN_TAP_WINDOW_MS, ADMIN_MAX_TRIES, ADMIN_LOCK_MS } from '../config/kiosk.js'
import { adminConfigured, checkAdminPassword } from '../lib/admin.js'

export default function AdminExit({ onUnlock, onOpenChange }) {
  const taps = useRef([])
  const fails = useRef({ n: 0, until: 0 })
  const [open, setOpen] = useState(false)
  const [pw, setPw] = useState('')
  const [msg, setMsg] = useState('')
  const [busy, setBusy] = useState(false)

  function setBoth(v) {
    setOpen(v)
    if (onOpenChange) onOpenChange(v)
  }

  function tap() {
    if (!adminConfigured) return
    const now = Date.now()
    taps.current = taps.current.filter((t) => now - t < ADMIN_TAP_WINDOW_MS).concat(now)
    if (taps.current.length >= ADMIN_TAPS) {
      taps.current = []
      setPw('')
      setMsg('')
      setBoth(true)
    }
  }

  async function submit(e) {
    e.preventDefault()
    if (busy) return
    const now = Date.now()
    if (now < fails.current.until) {
      setMsg('Locked. Try again in ' + Math.ceil((fails.current.until - now) / 1000) + 's.')
      return
    }
    setBusy(true)
    const ok = await checkAdminPassword(pw)
    setBusy(false)
    if (ok) {
      fails.current = { n: 0, until: 0 }
      setBoth(false)
      onUnlock()
      return
    }
    fails.current.n += 1
    if (fails.current.n >= ADMIN_MAX_TRIES) {
      fails.current = { n: 0, until: now + ADMIN_LOCK_MS }
      setMsg('Too many tries. Locked for 60 seconds.')
    } else {
      setMsg('Wrong password.')
    }
    setPw('')
  }

  return (
    <>
      <div className="hotspot" onPointerDown={tap} />
      {open && (
        <div className="modal">
          <form className="card" onSubmit={submit} autoComplete="off">
            <h2>Admin exit</h2>
            <input
              type="password"
              value={pw}
              onChange={(e) => setPw(e.target.value)}
              placeholder="Password"
              autoComplete="off"
              autoFocus
            />
            {msg && <p className="err">{msg}</p>}
            <div className="row">
              <button className="btn ghost" type="button" onClick={() => setBoth(false)}>Cancel</button>
              <button className="btn" type="submit" disabled={busy}>
                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2" aria-hidden="true"><rect x="5" y="11" width="14" height="10" rx="2" /><path d="M8 11V8a4 4 0 0 1 8 0v3" /></svg>
                Unlock
              </button>
            </div>
          </form>
        </div>
      )}
    </>
  )
}
