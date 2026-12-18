import { useEffect, useState } from 'react'
import { loadPharmacy, payBuy } from '../lib/market.js'
import PayPick from './PayPick.jsx'
import { money } from '../utils/coins.js'
import '../styles/work.css'
import '../styles/market.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })
const dur = (m) => (m < 60 ? m + ' min' : m / 60 + ' h')

export default function Pharmacy({ onBack }) {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)
  const [pay, setPay] = useState('wallet')

  const load = () => {
    setError('')
    loadPharmacy().then(setData).catch((e) => setError(e.message))
  }
  useEffect(load, [])

  async function buy(it) {
    if (busy) return
    setBusy(true)
    setNote('')
    setError('')
    try {
      await payBuy(it.id, 1, pay)
      setData(await loadPharmacy())
      setNote('Bought ' + it.name + '. Use it from Inventory.')
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }

  const list = (kind) => data.items.filter((i) => i.kind === kind).map((i) => (
    <li className="job" key={i.id}>
      <div className="job-top"><strong>{i.name}</strong><span>{money(i.price_cents)}</span></div>
      <p className="sch-next">{i.class} | {dur(i.minutes)}</p>
      <p className="sch-next">{i.summary}</p>
      <button type="button" className="sch-btn" disabled={busy} onClick={() => buy(i)}>Buy</button>
    </li>
  ))

  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Pharmacy</h2>
      </div>
      <p className="sch-msg" role="status">{error || note}</p>
      {error && !data && <button type="button" className="sch-btn" onClick={load}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading pharmacy...</p>}
      {data && (
        <>
          <strong className="mk-bal">Balance {money(data.balance_cents)}</strong>
          <PayPick value={pay} onChange={setPay} />
          <p className="sch-next">Using 2 or more drugs at once lowers health, oxygen and organs by 1% per hour.</p>
          {data.active.length > 0 && (
            <>
              <p className="sch-next">Active now</p>
              <ul className="job-list">
                {data.active.map((a) => (
                  <li className="job" key={a.name}><div className="job-top"><strong>{a.name}</strong><span>until {when(a.ends_at)}</span></div></li>
                ))}
              </ul>
            </>
          )}
          <p className="sch-next">Drugs</p>
          <ul className="job-list">{list('drug')}</ul>
          <p className="sch-next">Oxygen supplies</p>
          <ul className="job-list">{list('tank')}</ul>
        </>
      )}
    </div>
  )
}
