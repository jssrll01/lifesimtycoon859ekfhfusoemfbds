import { useState } from 'react'
import JobCard from './JobCard.jsx'
import { useLoad } from '../hooks/useLoad.js'
import { loadCityJobs } from '../lib/jobs.js'

const day = (v) => new Date(new Date(v).getTime() - 1000).toLocaleDateString('en-PH', { timeZone: 'Asia/Manila', month: 'short', day: 'numeric' })

export default function CityJobs({ cityId, full, busy, onApply }) {
  const { data, error, reload } = useLoad(loadCityJobs, cityId)
  const [ask, setAsk] = useState(0)
  const [note, setNote] = useState('')

  async function pick(id) {
    setNote('')
    if (ask !== id) { setAsk(id); return }
    setAsk(0)
    if (await onApply(id, cityId)) {
      setNote('Applied. The result comes in 1 hour.')
      reload()
    }
  }

  if (!data) {
    return (
      <>
        <p className="sch-msg" role="status">{error}</p>
        {error ? <button type="button" className="sch-btn" onClick={reload}>Try again</button> : <p className="sch-next" role="status">Loading jobs...</p>}
      </>
    )
  }

  return (
    <>
      <p className="sch-next">Openings until {day(data.ends_at)}</p>
      <p className="job-ok" role="status">{note}</p>
      {full && <p className="sch-next">You have 3 active applications. Wait for a result.</p>}
      {data.jobs.length === 0 && <p className="sch-next">No openings here this month.</p>}
      <ul className="job-list">
        {data.jobs.map((j) => (
          <JobCard key={j.id} job={j} asking={ask === j.id} disabled={busy || full} onApply={pick} />
        ))}
      </ul>
    </>
  )
}
