import { useState } from 'react'
import { useWork } from '../hooks/useWork.js'
import { money } from '../utils/coins.js'
import '../styles/work.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })

export default function Work({ onBack }) {
  const [sel, setSel] = useState(null)
  const { data, error, waiting, tap, take, quit, refresh } = useWork(sel)
  const [pops, setPops] = useState(0)
  const [sure, setSure] = useState(false)

  const head = (back) => (
    <div className="sch-head">
      <button type="button" className="sch-btn" onClick={back}>Back</button>
      <h2>Work</h2>
    </div>
  )

  if (!data) {
    return (
      <div className="sch">
        {head(onBack)}
        <p className="sch-msg" role="status">{error || 'Loading work...'}</p>
        {error && <button type="button" className="sch-btn" onClick={refresh}>Try again</button>}
      </div>
    )
  }

  const j = sel ? data.jobs.find((x) => x.id === sel) : null

  if (!j) {
    const full = data.jobs.length >= data.max_jobs
    return (
      <div className="sch">
        {head(onBack)}
        <p className="sch-msg" role="status">{error}</p>
        <p className="sch-next">Jobs {data.jobs.length}/{data.max_jobs}</p>
        {data.jobs.length === 0 && data.offers.length === 0 && (
          <p className="sch-next">No job yet. Apply in Jobs and wait for a result.</p>
        )}
        <ul className="job-list">
          {data.jobs.map((x) => (
            <li className="job" key={x.id}>
              <div className="job-top"><strong>{x.name}</strong><span>{money(x.salary_cents)}</span></div>
              <p className="sch-next">
                {x.paid ? 'Paid. Next cycle ' + when(x.cycle_ends_at) : 'Task ' + x.clicks_done + '/' + x.task_clicks}
                {' | Hunger -' + x.hunger_cost}
              </p>
              <button type="button" className="sch-btn" onClick={() => { setSure(false); setSel(x.id) }}>Open</button>
            </li>
          ))}
        </ul>
        {data.offers.length > 0 && <p className="sch-next">You were hired! Pick a job to start.</p>}
        <ul className="job-list">
          {data.offers.map((o) => (
            <li className="job" key={o.id}>
              <div className="job-top"><strong>{o.name}</strong><span>Hired</span></div>
              <button type="button" className="sch-btn" disabled={full} onClick={() => take(o.id)}>
                {full ? 'Job slots full' : 'Take this job'}
              </button>
            </li>
          ))}
        </ul>
      </div>
    )
  }

  const done = Math.min(j.task_clicks, j.clicks_done + waiting)
  const finished = j.paid || done >= j.task_clicks
  const pct = Math.floor((done * 100) / j.task_clicks)

  return (
    <div className="sch">
      {head(() => setSel(null))}
      <div className="sch-stats">
        <span>Job <b>{j.name}</b></span>
        <span>Salary <b>{money(j.salary_cents)}</b></span>
        <span>Task <b>{done}/{j.task_clicks}</b></span>
        <span>Hunger cost <b>-{j.hunger_cost}</b></span>
      </div>
      <div className="sch-bar" role="progressbar" aria-label="Task progress" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
        <div style={{ width: pct + '%' }} />
      </div>
      <p className="sch-next">
        {j.paid ? 'Salary paid. Next cycle starts ' + when(j.cycle_ends_at) : finished ? 'Sending...' : 'Finish the task to get paid.'}
      </p>
      <button type="button" className="sch-study" disabled={finished} onClick={() => tap() && setPops((n) => n + 1)}>
        {finished ? 'Task done' : 'Work'}
        {pops > 0 && !finished && <span key={pops} className="sch-pop" aria-hidden="true">+1 click</span>}
      </button>
      <p className="sch-msg" role="status">{error}</p>
      <button type="button" className="sch-btn" onClick={() => {
        if (sure) { setSure(false); setSel(null); quit(j.id) } else setSure(true)
      }}>
        {sure ? 'Tap again to quit this job' : 'Quit job'}
      </button>
    </div>
  )
}
