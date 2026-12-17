import { money } from '../utils/coins.js'

function task(j) {
  const h = j.task_minutes / 60
  return j.task_clicks + ' clicks per ' + (Number.isInteger(h) ? h + (h === 1 ? ' hour' : ' hours') : j.task_minutes + ' min')
}

const HELD = { pending: 'Applied, waiting', hired: 'Hired' }

export default function JobCard({ job, asking, disabled, onApply }) {
  const held = HELD[job.applied]
  const label = held || (!job.meets ? 'Requirements not met' : asking ? 'Confirm (fee ' + money(job.fee_cents) + ')' : 'Apply')
  return (
    <li className="job">
      <div className="job-top">
        <strong>{job.name}</strong>
        <span>Salary {money(job.salary_cents)}</span>
      </div>
      <small>Fee {money(job.fee_cents)} | Chance {job.chance_pct}% | {task(job)}</small>
      <small>Needs: {job.req_skill_exp} Skill EXP, level {job.req_level}, age {job.req_age_days} days</small>
      <button type="button" className="sch-btn" disabled={disabled || !job.meets || Boolean(held)} onClick={() => onApply(job.id)}>{label}</button>
    </li>
  )
}
