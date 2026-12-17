import { useState } from 'react'
import StageList from './StageList.jsx'
import { useSchool } from '../hooks/useSchool.js'
import '../styles/school-skin.css'

export default function School({ onBack }) {
  const { data, error, waiting, tap, refresh } = useSchool()
  const [picked, setPicked] = useState('')
  const [pops, setPops] = useState(0)

  const head = (
    <div className="sch-head">
      <button type="button" className="sch-btn" onClick={onBack}>Back</button>
      <h2>School</h2>
    </div>
  )

  if (!data) {
    return (
      <div className="sch scp">
        {head}
        <p className="sch-msg" role="status">{error || 'Loading school...'}</p>
        {error && <button type="button" className="sch-btn" onClick={refresh}>Try again</button>}
      </div>
    )
  }

  const allowed = [data.current_stage, data.highest_stage]
  const id = allowed.includes(picked) ? picked : data.highest_stage
  const stage = data.stages.find((s) => s.id === id)
  const top = data.stages.find((s) => s.id === data.highest_stage)
  const next = data.next_unlock
  const pct = next ? Math.min(100, Math.floor(((data.skill_exp - top.required_exp) * 100) / (next.required_exp - top.required_exp))) : 100
  const left = Math.max(0, data.clicks_left - waiting)

  return (
    <div className="sch scp">
      {head}
      <div className="scp-panel">
      <div className="sch-stats">
        <span>Clicks left <b>{left}/{data.daily_clicks}</b></span>
        <span>Skill EXP <b>{data.skill_exp}</b></span>
        <span>Today <b>{data.exp_today}/{stage.max_exp_per_day}</b></span>
        <span>Next EXP <b>{data.partial_clicks}/{stage.clicks_per_group}</b></span>
      </div>
      <div className="sch-bar" role="progressbar" aria-label="Progress to next stage" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
        <div style={{ width: pct + '%' }} />
      </div>
      </div>
      <p className="sch-next">{next ? 'Next unlock: ' + next.name + ' at ' + next.required_exp + ' EXP' : 'All stages unlocked'}</p>
      <button type="button" className="sch-study" disabled={left === 0} onClick={() => tap(id) && setPops((n) => n + 1)}>
        {left === 0 ? 'Come back tomorrow' : 'Study'}
        {pops > 0 && left > 0 && <span key={pops} className="sch-pop" aria-hidden="true">+1 click</span>}
      </button>
      <p className="sch-msg" role="status">{error}</p>
      <StageList stages={data.stages} exp={data.skill_exp} allowed={allowed} active={id} busy={waiting > 0} onPick={setPicked} />
    </div>
  )
}
