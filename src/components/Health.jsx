import { useEffect, useState } from 'react'
import { useHealth } from '../hooks/useHealth.js'
import '../styles/health.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })

function left(ms) {
  const s = Math.max(0, Math.floor(ms / 1000))
  const d = Math.floor(s / 86400)
  const h = Math.floor((s % 86400) / 3600)
  const m = Math.floor((s % 3600) / 60)
  return d + 'd ' + h + 'h ' + m + 'm ' + (s % 60) + 's'
}

function Stat({ label, value, tone }) {
  return (
    <>
      <strong className="hp-num">{label} {value}/1000</strong>
      <div className={'sch-bar ' + tone} role="progressbar" aria-label={label} aria-valuenow={value} aria-valuemin={0} aria-valuemax={1000}>
        <div style={{ width: value / 10 + '%' }} />
      </div>
    </>
  )
}

export default function Health({ onBack }) {
  const { data, error, refresh } = useHealth()
  const [now, setNow] = useState(Date.now())
  const dead = Boolean(data && data.dead)
  const reviveAt = dead ? new Date(data.revive_at).getTime() : 0

  useEffect(() => {
    if (!dead) return undefined
    const t = setInterval(() => setNow(Date.now()), 1000)
    return () => clearInterval(t)
  }, [dead])

  useEffect(() => {
    if (dead && now >= reviveAt) refresh()
  }, [dead, now, reviveAt, refresh])

  const head = (
    <div className="sch-head">
      <button type="button" className="sch-btn" onClick={onBack}>Back</button>
      <h2>Health</h2>
    </div>
  )

  if (!data) {
    return (
      <div className="sch">
        {head}
        <p className="sch-msg" role="status">{error || 'Loading health...'}</p>
        {error && <button type="button" className="sch-btn" onClick={refresh}>Try again</button>}
      </div>
    )
  }

  const pct = Math.floor((data.health * 100) / data.max_health)

  return (
    <div className="sch">
      {head}
      <p className="sch-msg" role="status">{error}</p>
      <strong className="hp-num">{data.health}/{data.max_health}</strong>
      <div className="sch-bar hp-bar" role="progressbar" aria-label="Health" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
        <div style={{ width: pct + '%' }} />
      </div>
      {!dead && <p className="sch-next">You are alive.</p>}
      {!dead && data.hunger !== undefined && (
        <>
          <Stat label="Hunger" value={data.hunger} tone="hg-bar" />
          <Stat label="Strength" value={data.strength} tone="st-bar" />
        </>
      )}
      {dead && (
        <div className="hp-dead" role="status">
          <strong>You are dead.</strong>
          <span>Time left: {left(reviveAt - now)}</span>
          <small>You return on {when(data.revive_at)} (Manila time).</small>
        </div>
      )}
    </div>
  )
}
