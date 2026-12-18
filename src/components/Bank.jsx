import { useEffect, useState } from 'react'
import { loadBank, bankDeposit, bankWithdraw, bankBorrow, bankRepay, bankExchange } from '../lib/bank.js'
import { money } from '../utils/coins.js'
import '../styles/market.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', year: 'numeric', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })

export default function Bank({ onBack }) {
  const [data, setData] = useState(null)
  const [amount, setAmount] = useState('')
  const [error, setError] = useState('')
  const [note, setNote] = useState('')
  const [busy, setBusy] = useState(false)

  const load = () => {
    setError('')
    loadBank().then(setData).catch((e) => setError(e.message))
  }
  useEffect(load, [])

  async function run(fn, label, useAmount) {
    if (busy) return
    const n = Number(amount)
    if (useAmount && (!Number.isInteger(n) || n < 1)) {
      setError('Enter a whole number of cents, 1 or more.')
      return
    }
    setBusy(true)
    setNote('')
    setError('')
    try {
      setData(await (useAmount ? fn(n) : fn()))
      setNote(label)
      if (useAmount) setAmount('')
    } catch (e) {
      setError(e.message)
    }
    setBusy(false)
  }

  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Bank</h2>
      </div>
      <p className="sch-msg" role="status">{error || note}</p>
      {error && !data && <button type="button" className="sch-btn" onClick={load}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading bank...</p>}
      {data && (
        <>
          {data.held && <p className="sch-msg" role="alert">Missed payment. The bank is holding your account until you repay your loan.</p>}
          <strong className="mk-bal">Wallet {money(data.balance_cents)}</strong>
          <p className="sch-next">Savings <b>{money(data.savings)}</b> (0.015% per day)</p>
          <p className="sch-next">
            Loan owed <b>{money(data.loan_owed)}</b> (0.02% per day)
            {data.loan_due ? ' | Due ' + when(data.loan_due) : ''}
          </p>
          <p className="sch-next">Loan limit <b>{money(data.loan_limit)}</b> | Bank trust <b>{data.trust}/{data.trust_goal}</b></p>
          <p className="sch-next">Credit score <b>{data.credit}</b></p>
          <label className="sch-next" htmlFor="bk-amt">Amount in cents (100 cents = 1 coin)</label>
          <input id="bk-amt" className="bk-in" type="number" inputMode="numeric" min="1" step="1" value={amount} onChange={(e) => setAmount(e.target.value)} />
          <div className="bk-row">
            <button type="button" className="sch-btn" disabled={busy} onClick={() => run(bankDeposit, 'Deposited.', true)}>Deposit</button>
            <button type="button" className="sch-btn" disabled={busy} onClick={() => run(bankWithdraw, 'Withdrawn.', true)}>Withdraw</button>
            <button type="button" className="sch-btn" disabled={busy} onClick={() => run(bankBorrow, 'Loan taken.', true)}>Borrow</button>
            <button type="button" className="sch-btn" disabled={busy} onClick={() => run(bankRepay, 'Payment made.', true)}>Repay</button>
          </div>
          <button type="button" className="sch-btn" disabled={busy} onClick={() => run(bankExchange, 'Credit exchanged into savings.', false)}>Exchange credit to savings</button>
        </>
      )}
    </div>
  )
}
