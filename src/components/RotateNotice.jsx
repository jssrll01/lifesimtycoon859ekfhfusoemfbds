export default function RotateNotice() {
  return (
    <div className="rotate" role="alert">
      <svg width="48" height="48" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.6" aria-hidden="true">
        <rect x="7" y="2" width="10" height="20" rx="2" />
        <path d="M3 8a9 9 0 0 1 3-3M21 16a9 9 0 0 1-3 3" />
      </svg>
      <p>Rotate your device to landscape</p>
    </div>
  )
}
