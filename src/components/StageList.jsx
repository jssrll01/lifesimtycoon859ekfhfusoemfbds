export default function StageList({ stages, exp, allowed, active, busy, onPick }) {
  return (
    <div className="sch-stages">
      {stages.map((s) => (
        <button
          key={s.id}
          type="button"
          className={s.id === active ? 'sch-stage on' : 'sch-stage'}
          aria-pressed={s.id === active}
          disabled={busy || !allowed.includes(s.id)}
          onClick={() => onPick(s.id)}
        >
          <strong>{s.name}</strong>
          <small>{exp < s.required_exp ? 'Needs ' + s.required_exp + ' EXP' : s.clicks_per_group + ' clicks = ' + s.exp_per_group + ' EXP'}</small>
        </button>
      ))}
    </div>
  )
}
