import { useState } from 'react'
import CityJobs from './CityJobs.jsx'
import { Countries, Regions, Cities } from './MapPicker.jsx'
import { useJobs } from '../hooks/useJobs.js'
import '../styles/jobs.css'
import '../styles/jobs-skin.css'

const when = (v) => new Date(v).toLocaleString('en-PH', { timeZone: 'Asia/Manila', month: 'short', day: 'numeric', hour: 'numeric', minute: '2-digit' })
const LABEL = { pending: 'Pending', hired: 'Hired', rejected: 'Rejected', expired: 'Expired' }
const START = { country: null, region: null, city: null }

export default function Jobs({ onBack }) {
  const { apps, error, busy, apply, reload } = useJobs()
  const [tab, setTab] = useState('find')
  const [place, setPlace] = useState(START)
  const { country, region, city } = place
  const full = Boolean(apps) && apps.active >= apps.max_active
  const trail = [country, region, city].filter(Boolean).map((p) => p.name).join(' / ')

  function up() {
    if (city) setPlace({ ...place, city: null })
    else if (region) setPlace({ ...place, region: null })
    else setPlace(START)
  }

  let view
  if (city) view = <CityJobs key={city.id} cityId={city.id} full={full} busy={busy} onApply={apply} />
  else if (region) view = <Cities key={region.id} regionId={region.id} onPick={(c) => setPlace({ ...place, city: c })} />
  else if (country) view = <Regions key={country.id} countryId={country.id} onPick={(r) => setPlace({ ...place, region: r })} />
  else view = <Countries onPick={(c) => setPlace({ ...START, country: c })} />

  return (
    <div className="sch scj">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>Jobs</h2>
        <span className="sch-next">{apps ? 'Active applications ' + apps.active + '/' + apps.max_active : ''}</span>
      </div>
      <div className="job-tabs">
        <button type="button" className={tab === 'find' ? 'sch-btn on' : 'sch-btn'} onClick={() => setTab('find')}>Find jobs</button>
        <button type="button" className={tab === 'apps' ? 'sch-btn on' : 'sch-btn'} onClick={() => setTab('apps')}>My applications</button>
      </div>
      <p className="sch-msg" role="status">{error}</p>

      {tab === 'find' && (
        <>
          {country && (
            <div className="map-trail">
              <button type="button" className="sch-btn" onClick={up}>Up one level</button>
              <span className="sch-next">{trail}</span>
            </div>
          )}
          {view}
        </>
      )}

      {tab === 'apps' && !apps && !error && <p className="sch-next" role="status">Loading applications...</p>}
      {tab === 'apps' && error && <button type="button" className="sch-btn" onClick={reload}>Try again</button>}
      {tab === 'apps' && apps && apps.items.length === 0 && <p className="sch-next">No applications yet. Open Find jobs.</p>}
      {tab === 'apps' && apps && apps.items.length > 0 && (
        <ul className="job-list">
          {apps.items.map((a) => (
            <li className="job" key={a.id}>
              <div className="job-top"><strong>{a.name}</strong><span>{LABEL[a.status]}</span></div>
              <small>{a.city ? a.city + ' | ' : ''}{a.status === 'pending' ? 'Result at ' + when(a.resolve_at) : 'Applied ' + when(a.applied_at)}</small>
            </li>
          ))}
        </ul>
      )}
    </div>
  )
}
