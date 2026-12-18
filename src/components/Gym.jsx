import { useCallback, useEffect, useRef, useState } from 'react'
import { rpc } from '../lib/api.js'
import '../styles/work.css'

const MESSAGES = {
  starving: 'You are starving. Eat something first.',
  low_oxygen: 'Your oxygen is too low. Wait for it to recover.',
  no_energy: 'You have no energy. Rest to recover it.',
  done_today: 'Already done today.',
  dead: 'You are dead and cannot train right now.'
}

export default function Gym({ onBack }) {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [sel, setSel] = useState(null)
  const [, setTick] = useState(0)
  const q = useRef({ id: null, n: 0, sending: 0, last: 0 })

  const call = useCallback(async (name, args) => {
    const res = await rpc(name, args).catch((e) => ({ error: e }))
    if (res.error) {
      const m = String(res.error.message)
      q.current.n = 0
      setError(MESSAGES[Object.keys(MESSAGES).find((k) => m.includes(k))] || 'Something went wrong. Try again.')
    } else {
      setData(res.data)
      setError('')
    }
  }, [])

  const flush = useCallback(async () => {
    const s = q.current
    if (s.sending || !s.n) return
    s.sending = Math.min(s.n, 20)
    s.n -= s.sending
    await call('gym_click', { p_ex: s.id, p_clicks: s.sending })
    s.sending = 0
    setTick((t) => t + 1)
  }, [call])

  useEffect(() => {
    call('gym_state')
    const timer = setInterval(flush, 1000)
    return () => { clearInterval(timer); flush() }
  }, [call, flush])

  const tap = (id) => {
    const s = q.current
    const now = performance.now()
    if (now - s.last < 100) return
    if (s.id !== id) { s.id = id; s.n = 0 }
    s.last = now
    s.n += 1
    setTick((t) => t + 1)
  }

  const x = data && data.exercises.find((e) => e.id === sel)
  const done = x ? Math.min(x.clicks, x.done + (q.current.id === x.id ? q.current.n + q.current.sending : 0)) : 0

  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={() => { flush(); setError(''); x ? setSel(null) : onBack() }}>Back</button>
        <h2>Gym</h2>
      </div>
      <p className="sch-msg" role="status">{error || (!data && 'Loading gym...')}</p>
      {data && <p className="sch-next">Strength {data.strength}/1000 | Hunger {data.hunger}/1000</p>}
      {x && (
        <>
          <p className="sch-next">{x.name}: {done}/{x.clicks} (+{x.clicks / 10} strength, -{x.clicks / 5} hunger)</p>
          <button type="button" className="sch-study" disabled={done >= x.clicks} onClick={() => tap(x.id)}>
            {done >= x.clicks ? 'Done today' : 'Train'}
          </button>
        </>
      )}
      {data && !x && (
        <ul className="job-list">
          {data.exercises.map((e) => (
            <li className="job" key={e.id}>
              <div className="job-top"><strong>{e.name}</strong><span>{e.done}/{e.clicks}</span></div>
              <button type="button" className="sch-btn" onClick={() => setSel(e.id)}>Open</button>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
