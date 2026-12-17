import { useEconomy } from '../hooks/useEconomy.js'
import { useSession } from '../lib/session.js'
import { formatMoney } from '../utils/money.js'
import { ageInDays, formatAge } from '../utils/age.js'
import bg from '../assets/home-bg.jpg'
import '../styles/home.css'

const ICONS = {
  jobs: <><rect x="3" y="7" width="18" height="13" rx="2" /><path d="M9 7V5a2 2 0 0 1 2-2h2a2 2 0 0 1 2 2v2M3 13h18" /></>,
  work: <><circle cx="12" cy="12" r="3" /><path d="M12 2v3M12 19v3M2 12h3M19 12h3M5 5l2 2M17 17l2 2M5 19l2-2M17 7l2-2" /></>,
  school: <path d="M3 10l9-6 9 6M5 10v9h14v-9M9 19v-5h6v5" />,
  health: <path d="M12 21s-8-5-8-11a4.5 4.5 0 0 1 8-2.5A4.5 4.5 0 0 1 20 10c0 6-8 11-8 11z" />,
  wallet: <><rect x="3" y="6" width="18" height="14" rx="2" /><path d="M3 10h18M16 15h2" /></>,
  out: <path d="M9 4H5a2 2 0 0 0-2 2v12a2 2 0 0 0 2 2h4M16 8l4 4-4 4M20 12H9" />
}

function Icon({ name, size = 22 }) {
  return (
    <svg width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true">
      {ICONS[name]}
    </svg>
  )
}

const NAV = [
  ['jobs', 'Jobs'],
  ['work', 'Work'],
  ['school', 'Go to School'],
  ['health', 'Health'],
  ['wallet', 'Wallet']
]

export default function HomeScreen({ onNav, onSignOut }) {
  const { data, error } = useEconomy()
  const { session } = useSession()
  const user = session && session.user
  const name = (user && user.user_metadata && user.user_metadata.username) || 'Player'
  const max = Boolean(data) && data.level >= data.max_level
  const pct = !data ? 0 : max ? 100 : Math.min(100, Math.floor((data.exp * 100) / data.exp_needed))

  return (
    <div className="hs">
      <img className="hs-bg" src={bg} alt="" draggable="false" />
      <header className="hs-top">
        <div className="hs-who">
          <strong>{name}</strong>
          <span>LVL {data ? data.level : '-'}</span>
        </div>
        <div className="hs-exp">
          <small>EXP: {data ? (max ? 'MAX' : data.exp + ' / ' + data.exp_needed) : '...'}</small>
          <div className="hs-bar" role="progressbar" aria-label="Level progress" aria-valuenow={pct} aria-valuemin={0} aria-valuemax={100}>
            <div style={{ width: pct + '%' }} />
          </div>
        </div>
        <div className="hs-stat">
          <small>BALANCE</small>
          <strong>{data ? formatMoney(data.balance_cents) : '...'}</strong>
        </div>
        <div className="hs-stat">
          <small>AGE</small>
          <strong>{user ? formatAge(ageInDays(user.created_at)) : '...'}</strong>
        </div>
        <button type="button" className="hs-out" onClick={onSignOut}>
          <Icon name="out" size={18} />
          Sign out
        </button>
      </header>
      {error && !data && <p className="hs-err" role="status">{error}</p>}
      <nav className="hs-nav" aria-label="Main menu">
        {NAV.map(([id, label]) => (
          <button key={id} type="button" className={id === 'school' ? 'hs-btn main' : 'hs-btn'} onClick={() => onNav(id)}>
            <Icon name={id} size={id === 'school' ? 28 : 22} />
            <span>{label}</span>
          </button>
        ))}
      </nav>
    </div>
  )
}
