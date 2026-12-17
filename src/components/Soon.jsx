export default function Soon({ title, onBack }) {
  return (
    <div className="sch">
      <div className="sch-head">
        <button type="button" className="sch-btn" onClick={onBack}>Back</button>
        <h2>{title}</h2>
      </div>
      <p className="sch-next">Coming soon.</p>
    </div>
  )
}
