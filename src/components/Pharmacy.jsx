import { useEffect, useState } from 'react'
import { loadPharmacy, payBuy } from '../lib/market.js'
import PayPick from './PayPick.jsx'
import { money } from '../utils/coins.js'
import '../styles/work.css'
import '../styles/market.css'
import '../styles/school-skin.css'
import '../styles/pharmacy-skin.css'
import bottleImg from '../assets/pharmacy-bottle.png'
import tankImg from '../assets/pharmacy-tank.png'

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
    <li className="phm-item" key={i.id}>
      <span className="phm-icon"><img src={kind === 'tank' ? tankImg : bottleImg} alt="" draggable="false" /></span>
      <div className="phm-info">
        <strong>{i.name}</strong>
        <small>{i.class} &bull; {dur(i.minutes)}</small>
        <span>{i.summary}</span>
      </div>
      <div className="phm-buy">
        <em className="phm-price">{money(i.price_cents)}</em>
        <button type="button" className="phm-btn" disabled={busy} onClick={() => buy(i)}>Buy</button>
      </div>
    </li>
  ))

  return (
    <div className="sch scp phm">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Pharmacy</h2>
      </div>
      <p className="sch-msg" role="status">{error || note}</p>
      {error && !data && <button type="button" className="sch-btn" onClick={load}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading pharmacy...</p>}
      {data && (
        <>
          <div className="phm-balance"><span>Balance:</span><span className="phm-coin">{money(data.balance_cents)}</span></div>
          <div className="phm-panel">
          <PayPick value={pay} onChange={setPay} />
          <p className="sch-next phm-note">Using 2 or more drugs at once lowers health, oxygen and organs by 1% per hour.</p>
          {data.active.length > 0 && (
            <>
              <p className="sch-next phm-label">Active now</p>
              <ul className="phm-list">
                {data.active.map((a) => (
                  <li className="phm-item phm-act" key={a.name}><strong>{a.name}</strong><span>until {when(a.ends_at)}</span></li>
                ))}
              </ul>
            </>
          )}
          <p className="sch-next phm-label">Drugs</p>
          <ul className="phm-list">{list('drug')}</ul>
          <p className="sch-next phm-label">Oxygen supplies</p>
          <ul className="phm-list">{list('tank')}</ul>
          </div>
        </>
      )}
    </div>
  )
}
