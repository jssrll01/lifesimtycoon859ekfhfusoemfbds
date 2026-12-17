export default function Gate({ onStart }) {
  return (
    <div className="gate">
      <div className="card">
        <h1>LifeSim Tycoon</h1>
        <p>Tap Start to begin. The game runs fullscreen in landscape.</p>
        <button className="btn" type="button" onClick={onStart}>
          <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true"><path d="M8 5v14l11-7z" /></svg>
          Start
        </button>
      </div>
    </div>
  )
}
