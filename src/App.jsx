import { useCallback, useEffect, useState } from 'react'
import { Capacitor } from '@capacitor/core'
import Gate from './components/Gate.jsx'
import Home from './components/GameShell.jsx'
import Auth from './components/Auth.jsx'
import AdminExit from './components/AdminExit.jsx'
import RotateNotice from './components/RotateNotice.jsx'
import LoadingScreen from './components/LoadingScreen.jsx'
import { enableKiosk, disableKiosk } from './lib/kiosk.js'
import { enterFullscreen, leaveFullscreen, lockLandscape, keepAwake, releaseAwake, fullscreenSupported } from './lib/device.js'
import { useIdle } from './lib/idle.js'
import { useSession } from './lib/session.js'
import { logout } from './lib/auth.js'
import { IDLE_MS } from './config/kiosk.js'

const NATIVE = Capacitor.isNativePlatform()

export default function App() {
  const [started, setStarted] = useState(NATIVE)
  const [unlocked, setUnlocked] = useState(false)
  const [adminOpen, setAdminOpen] = useState(false)
  const [screen, setScreen] = useState('home')
  const [resets, setResets] = useState(0)
  const [loading, setLoading] = useState(true)
  const { session, ready, held } = useSession()

  const start = useCallback(async () => {
    enableKiosk()
    await enterFullscreen()
    await lockLandscape()
    await keepAwake()
    setStarted(true)
  }, [])

  useEffect(() => {
    if (NATIVE) start()
  }, [start])

  const unlock = useCallback(async () => {
    disableKiosk()
    await releaseAwake()
    await leaveFullscreen()
    setUnlocked(true)
  }, [])

  useIdle(IDLE_MS, () => { if (!session) setResets((n) => n + 1) }, started && !adminOpen && !unlocked)

  useEffect(() => {
    if (!started || unlocked || !fullscreenSupported()) return undefined
    const onFs = () => {
      if (!document.fullscreenElement) setStarted(false)
    }
    document.addEventListener('fullscreenchange', onFs)
    return () => document.removeEventListener('fullscreenchange', onFs)
  }, [started, unlocked])

  const playing = started || unlocked
  let body = null
  if (playing) {
    if (!ready) body = <div className="gate"><p className="hint">Loading</p></div>
    else if (session && !held) body = <Home onSignOut={() => logout()} />
    else body = <Auth key={resets} />
  }

  return (
    <div className="app" data-screen={screen}>
      {!started && !unlocked && !NATIVE && <Gate onStart={start} />}
      {body}
      {started && !unlocked && <AdminExit onUnlock={unlock} onOpenChange={setAdminOpen} />}
      {unlocked && (
        <div className="banner">
          <span>Kiosk unlocked.</span>
          <button className="btn small" type="button" onClick={() => window.location.reload()}>Lock again</button>
        </div>
      )}
      <RotateNotice />
      {loading && <LoadingScreen ready={ready} onDone={() => setLoading(false)} />}
    </div>
  )
}
