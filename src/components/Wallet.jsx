import { useEconomy } from '../hooks/useEconomy.js'
import { money } from '../utils/coins.js'
import '../styles/wallet.css'


const day = (v) => new Date(v).toLocaleDateString('en-PH', { timeZone: 'Asia/Manila' })

export default function Wallet({ onBack }) {
  const { data, rows, more, error, reload, loadRows } = useEconomy()
  const max = data && data.level >= data.max_level
  const pct = !data ? 0 : max ? 100 : Math.min(100, Math.floor((data.exp * 100) / data.exp_needed))

  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Wallet</h2>
      </div>
      <p className="sch-msg" role="status">{error}</p>
      {error && <button type="button" className="sch-btn" onClick={reload}>Try again</button>}
      {!data && !error && <p className="sch-next" role="status">Loading wallet...</p>}
      {data && (
        <>
          <strong className="wal-money">{money(data.balance_cents)}</strong>
          <p className="sch-next">Level {data.level}{max ? ' (max)' : ' | EXP ' + data.exp + '/' + data.exp_needed}</p>
          <div className="sch-bar" role="progressbar" aria-label="Progress to next level" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
            <div style={{ width: pct + '%' }} />
          </div>
        </>
      )}
      {rows && rows.length === 0 && <p className="sch-next">No transactions yet.</p>}
      {rows && rows.length > 0 && (
        <ul className="wal-list">
          {rows.map((r) => (
            <li key={r.id}>
              <span>{day(r.created_at)} | {r.reason}</span>
              <span>{money(r.amount_cents)} | +{r.exp_gained} EXP</span>
            </li>
          ))}
        </ul>
      )}
      {more && <button type="button" className="sch-btn" onClick={() => loadRows(rows[rows.length - 1].id)}>Load more</button>}
    </div>
  )
}
