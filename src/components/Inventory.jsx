import { useEffect, useState } from 'react'
import { loadInventory, eatFood, takeItem } from '../lib/market.js'
import '../styles/market.css'

export default function Inventory({ onBack }) {
  const [data, setData] = useState(null)
  const [pick, setPick] = useState(null)
  const [error, setError] = useState('')
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)

  const load = () => {
    setError('')
    loadInventory().then(setData).catch((e) => setError(e.message))
  }
  useEffect(load, [])

  async function eat(item) {
    if (busy) return
    setBusy(true)
    setNote('')
    setError('')
    try {
      const res = await eatFood(item.id)
      setData(res)
      setNote('Ate ' + item.name + '. Hunger ' + res.hunger + '/1000.')
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }

  async function useIt(item) {
    if (busy) return
    setBusy(true)
    setNote('')
    setError('')
    try {
      setData(await takeItem(item.id))
      setNote('Used ' + item.name + '.')
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }

  const items = data ? data.items : []
  const sel = items.find((i) => i.id === pick) || null

  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Inventory</h2>
      </div>
      <p className="sch-msg" role="status">{error || note}</p>
      {error && !data && <button type="button" className="sch-btn" onClick={load}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading inventory...</p>}
      {data && (
        <>
          <strong className="mk-bal">Hunger {data.hunger}/1000</strong>
          {items.length === 0 && <p className="sch-next">Your inventory is empty. Buy food at the Market.</p>}
          <div className="inv-grid">
            {items.map((i) => (
              <button key={i.id} type="button" className={'inv-item' + (i.id === pick ? ' on' : '')} onClick={() => setPick(i.id)}>
                {i.name} <b>x{i.qty}</b>
              </button>
            ))}
          </div>
          {sel && (
            <div className="inv-detail">
              <strong>{sel.name} x{sel.qty}</strong>
              {sel.kind === 'food' && <span>+{sel.hunger} hunger</span>}
              {sel.summary && <span>{sel.summary}</span>}
              {sel.kind === 'food' && <button type="button" disabled={busy} onClick={() => eat(sel)}>Eat</button>}
              {sel.kind !== 'food' && <button type="button" disabled={busy} onClick={() => useIt(sel)}>Use</button>}
            </div>
          )}
        </>
      )}
    </div>
  )
}
