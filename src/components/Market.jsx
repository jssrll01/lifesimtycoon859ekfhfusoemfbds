import { useEffect, useState } from 'react'
import { loadMarket, payBuy } from '../lib/market.js'
import PayPick from './PayPick.jsx'
import { money } from '../utils/coins.js'
import '../styles/market.css'
import '../styles/school-skin.css'
import '../styles/market-skin.css'

const QTYS = [1, 5, 10, 25]

export default function Market({ onBack }) {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [note, setNote] = useState('')
  const [qty, setQty] = useState(1)
  const [find, setFind] = useState('')
  const [busy, setBusy] = useState(false)
  const [pay, setPay] = useState('wallet')

  const load = () => {
    setError('')
    loadMarket().then(setData).catch((e) => setError(e.message))
  }
  useEffect(load, [])

  async function buy(item) {
    if (busy) return
    setBusy(true)
    setNote('')
    setError('')
    try {
      const res = await payBuy(item.id, qty, pay)
      setData((d) => ({ ...d, balance_cents: res.balance_cents }))
      setNote('Bought ' + qty + ' x ' + item.name + '.')
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }

  const q = find.trim().toLowerCase()
  const items = data ? data.items.filter((i) => !q || i.name.toLowerCase().includes(q)) : []

  return (
    <div className="sch scp mkp">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Market</h2>
      </div>
      <p className="sch-msg" role="status">{error || note}</p>
      {error && !data && <button type="button" className="sch-btn" onClick={load}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading market...</p>}
      {data && (
        <div className="mkp-panel">
          <strong className="mk-bal"><span>Balance:</span><i className="mk-coin" aria-hidden="true" /><b>{money(data.balance_cents)}</b></strong>
          <div className="mk-bar">
            <span>Buy quantity:</span>
            {QTYS.map((n) => (
              <button key={n} type="button" className={n === qty ? 'on' : ''} onClick={() => setQty(n)}>x{n}</button>
            ))}
            <input type="search" placeholder="Search food..." value={find} onChange={(e) => setFind(e.target.value)} aria-label="Search food" />
          </div>
          <PayPick value={pay} onChange={setPay} />
          <ul className="mk-list">
            {items.map((i) => (
              <li key={i.id}>
                <span className="mk-name">{i.name}<small>+{i.hunger} hunger</small></span>
                <span className="mk-price"><i className="mk-coin" aria-hidden="true" />{money(i.price_cents)}</span>
                <button type="button" disabled={busy} onClick={() => buy(i)}>Buy</button>
              </li>
            ))}
            {items.length === 0 && <li className="mk-none">No food found.</li>}
          </ul>
        </div>
      )}
    </div>
  )
}
