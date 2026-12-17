export default function StageList({ stages, exp, allowed, active, busy, onPick }) {
  return (
    <div className="sch-stages">
      {stages.map((s) => (
        <button
          key={s.id}
          type="button"
          className={'sch-stage' + (s.id === active ? ' on' : '') + (exp < s.required_exp ? ' locked' : '')}
          aria-pressed={s.id === active}
          disabled={busy || !allowed.includes(s.id)}
          onClick={() => onPick(s.id)}
        >
          <i className="scp-ico" aria-hidden="true" />
          <strong>{s.name}</strong>
          <small>{exp < s.required_exp ? 'Needs ' + s.required_exp + ' EXP' : s.clicks_per_group + ' clicks = ' + s.exp_per_group + ' EXP'}</small>
        </button>
      ))}
    </div>
  )
}
