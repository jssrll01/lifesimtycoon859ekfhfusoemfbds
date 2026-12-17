import { useEffect, useRef, useState } from 'react'

const CHARS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'
const LEN = 5
const W = 170
const H = 56

export const captchaConfigured = true
export const captchaOk = (token) => Boolean(token)

function makeCode() {
  for (let t = 0; t < 20; t++) {
    const a = new Uint32Array(LEN)
    window.crypto.getRandomValues(a)
    const out = Array.from(a, (n) => CHARS[n % CHARS.length]).join('')
    if (/[A-Z]/.test(out) && /[2-9]/.test(out)) return out
  }
  return 'K7M2X'
}

function draw(canvas, code) {
  if (!canvas) return
  const ctx = canvas.getContext('2d')
  if (!ctx) return
  const rnd = (a, b) => a + Math.random() * (b - a)
  const col = (a) => 'rgba(' + Math.floor(rnd(80, 220)) + ',' + Math.floor(rnd(80, 220)) + ',' + Math.floor(rnd(100, 255)) + ',' + a + ')'
  ctx.clearRect(0, 0, W, H)
  ctx.fillStyle = '#0b1220'
  ctx.fillRect(0, 0, W, H)
  for (let i = 0; i < 6; i++) {
    ctx.strokeStyle = col(0.55)
    ctx.lineWidth = rnd(1, 2)
    ctx.beginPath()
    ctx.moveTo(rnd(0, W), rnd(0, H))
    ctx.bezierCurveTo(rnd(0, W), rnd(0, H), rnd(0, W), rnd(0, H), rnd(0, W), rnd(0, H))
    ctx.stroke()
  }
  for (let i = 0; i < 60; i++) {
    ctx.fillStyle = col(0.6)
    ctx.fillRect(rnd(0, W), rnd(0, H), 2, 2)
  }
  ctx.textBaseline = 'middle'
  ctx.textAlign = 'center'
  ctx.font = 'bold 30px monospace'
  const step = W / (code.length + 1)
  for (let i = 0; i < code.length; i++) {
    ctx.save()
    ctx.translate(step * (i + 1), H / 2 + rnd(-5, 5))
    ctx.rotate(rnd(-0.35, 0.35))
    ctx.fillStyle = 'hsl(' + Math.floor(rnd(0, 360)) + ',80%,75%)'
    ctx.fillText(code[i], 0, 0)
    ctx.restore()
  }
}

export default function Captcha({ onToken, resetKey = 0 }) {
  const canvas = useRef(null)
  const cb = useRef(onToken)
  cb.current = onToken
  const [code, setCode] = useState(makeCode)
  const [val, setVal] = useState('')

  useEffect(() => {
    setCode(makeCode())
    setVal('')
    cb.current('')
  }, [resetKey])

  useEffect(() => {
    draw(canvas.current, code)
  }, [code])

  const change = (v) => {
    const u = v.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, LEN)
    setVal(u)
    cb.current(u === code ? 'ok' : '')
  }

  const refresh = () => {
    setCode(makeCode())
    setVal('')
    cb.current('')
  }

  return (
    <div className="captcha">
      <div className="cap-top">
        <span className="cap-frame"><canvas ref={canvas} width={W} height={H} className="cap-img" aria-label="Captcha code" /></span>
        <button type="button" className="cap-new" aria-label="New code" onClick={refresh} />
      </div>
      <input
        className="cap-input"
        value={val}
        onChange={(e) => change(e.target.value)}
        placeholder="TYPE THE CODE"
        maxLength={LEN}
        autoCapitalize="characters"
        autoComplete="off"
        autoCorrect="off"
        spellCheck={false}
      />
      {val.length === LEN && val !== code && <span className="ferr">Code does not match.</span>}
      {val.length === LEN && val === code && <span className="cap-ok">Verified</span>}
    </div>
  )
}
