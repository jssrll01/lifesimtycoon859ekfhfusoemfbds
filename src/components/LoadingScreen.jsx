import { useEffect, useRef, useState } from 'react'
import loadingVideo from '../assets/loading_screen.mp4'
import '../styles/loading-skin.css'

const MODS = import.meta.glob(['../assets/*.{png,jpg}', '!../assets/app-icon.png'], { eager: true })
const IMAGES = Object.values(MODS).map((m) => m.default).filter(Boolean)
const MIN_MS = 2500

export default function LoadingScreen({ ready, onDone }) {
  const [loaded, setLoaded] = useState(0)
  const [shown, setShown] = useState(0)
  const [out, setOut] = useState(false)
  const [slow, setSlow] = useState(false)
  const start = useRef(Date.now())
  const done = useRef(onDone)
  const video = useRef(null)
  done.current = onDone

  useEffect(() => {
    let alive = true
    let n = 0
    if (IMAGES.length === 0) { setLoaded(1); return undefined }
    IMAGES.forEach((src) => {
      const im = new Image()
      const fin = () => { n += 1; if (alive) setLoaded(n / IMAGES.length) }
      im.onload = fin
      im.onerror = fin
      im.src = src
    })
    return () => { alive = false }
  }, [])

  useEffect(() => {
    const v = video.current
    if (v) { v.muted = true; const p = v.play(); if (p && p.catch) p.catch(() => {}) }
    const id = setTimeout(() => setSlow(true), 12000)
    return () => clearTimeout(id)
  }, [])

  const target = Math.round(loaded * 60 + (ready ? 40 : 0))

  useEffect(() => {
    const id = setInterval(() => {
      setShown((s) => (s < target ? Math.min(target, s + Math.max(1, Math.ceil((target - s) / 8))) : s))
    }, 40)
    return () => clearInterval(id)
  }, [target])

  useEffect(() => {
    if (shown < 100) return undefined
    const wait = Math.max(0, MIN_MS - (Date.now() - start.current)) + 300
    const a = setTimeout(() => setOut(true), wait)
    const b = setTimeout(() => done.current(), wait + 600)
    return () => { clearTimeout(a); clearTimeout(b) }
  }, [shown])

  return (
    <div className={'ld' + (out ? ' out' : '')} role="status" aria-live="polite">
      <video ref={video} className="ld-video" src={loadingVideo} autoPlay muted loop playsInline preload="auto" />
      <div className="ld-shade" />
      <div className="ld-box">
        <div className="ld-row"><span>{slow && shown < 100 ? 'Checking your connection...' : 'Loading...'}</span><b>{shown}%</b></div>
        <div className="ld-bar"><div className="ld-fill" style={{ width: shown + '%' }} /></div>
      </div>
    </div>
  )
}
