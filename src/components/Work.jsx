import { useState } from 'react'
import { useWork } from '../hooks/useWork.js'
import { money } from '../utils/coins.js'
import '../styles/work.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })

export default function Work({ onBack }) {
  const { data, error, waiting, tap, take, quit, refresh } = useWork()
  const [pops, setPops] = useState(0)
  const [sure, setSure] = useState(false)

  const head = (
    <div className="sch-head">
      <button type="button" className="sch-btn" onClick={onBack}>Back</button>
      <h2>Work</h2>
    </div>
  )

  if (!data) {
    return (
      <div className="sch">
        {head}
        <p className="sch-msg" role="status">{error || 'Loading work...'}</p>
        {error && <button type="button" className="sch-btn" onClick={refresh}>Try again</button>}
      </div>
    )
  }

  if (!data.job) {
    return (
      <div className="sch">
        {head}
        <p className="sch-msg" role="status">{error}</p>
        {data.offers.length === 0 && <p className="sch-next">No job yet. Apply in Jobs and wait for a result.</p>}
        {data.offers.length > 0 && <p className="sch-next">You were hired! Pick a job to start.</p>}
        <ul className="job-list">
          {data.offers.map((o) => (
            <li className="job" key={o.id}>
              <div className="job-top"><strong>{o.name}</strong><span>Hired</span></div>
              <button type="button" className="sch-btn" onClick={() => take(o.id)}>Take this job</button>
            </li>
          ))}
        </ul>
      </div>
    )
  }

  const j = data.job
  const done = Math.min(j.task_clicks, data.clicks_done + waiting)
  const finished = data.paid || done >= j.task_clicks
  const pct = Math.floor((done * 100) / j.task_clicks)

  return (
    <div className="sch">
      {head}
      <div className="sch-stats">
        <span>Job <b>{j.name}</b></span>
        <span>Salary <b>{money(j.salary_cents)}</b></span>
        <span>Task <b>{done}/{j.task_clicks}</b></span>
      </div>
      <div className="sch-bar" role="progressbar" aria-label="Task progress" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
        <div style={{ width: pct + '%' }} />
      </div>
      <p className="sch-next">
        {data.paid ? 'Salary paid. Next cycle starts ' + when(data.cycle_ends_at) : finished ? 'Sending...' : 'Finish the task to get paid.'}
      </p>
      <button type="button" className="sch-study" disabled={finished} onClick={() => tap() && setPops((n) => n + 1)}>
        {finished ? 'Task done' : 'Work'}
        {pops > 0 && !finished && <span key={pops} className="sch-pop" aria-hidden="true">+1 click</span>}
      </button>
      <p className="sch-msg" role="status">{error}</p>
      <button type="button" className="sch-btn" onClick={() => { if (sure) { setSure(false); quit() } else setSure(true) }}>
        {sure ? 'Tap again to quit this job' : 'Quit job'}
      </button>
    </div>
  )
}
