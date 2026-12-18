import { useEconomy } from '../hooks/useEconomy.js'
import { useSession } from '../lib/session.js'
import { formatMoney } from '../utils/money.js'
import { ageInDays, formatAge } from '../utils/age.js'
import bg from '../assets/home-bg.jpg'
import jobsImg from '../assets/btn-jobs.png'
import workImg from '../assets/btn-work.png'
import schoolImg from '../assets/btn-school.png'
import healthImg from '../assets/btn-health.png'
import walletImg from '../assets/btn-wallet.png'
import sideImg from '../assets/home-side-btn.png'
import '../styles/home.css'
import '../styles/home-skin.css'

const ICONS = {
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
  ['jobs', 'Jobs', jobsImg],
  ['work', 'Work', workImg],
  ['school', 'Go to School', schoolImg],
  ['health', 'Health', healthImg],
  ['wallet', 'Wallet', walletImg]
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
      <nav className="hs-side" aria-label="More menu">
        {[['market', 'Market'], ['pharmacy', 'Pharmacy'], ['bank', 'Bank'], ['inventory', 'Inventory'], ['gym', 'Gym']].map(([id, label]) => (
          <button key={id} type="button" className="hs-sbtn" onClick={() => onNav(id)}>
            <img src={sideImg} alt="" draggable="false" />
            <span>{label}</span>
          </button>
        ))}
      </nav>
      <nav className="hs-nav" aria-label="Main menu">
        {NAV.map(([id, label, img]) => (
          <button key={id} type="button" className={id === 'school' ? 'hs-btn main' : 'hs-btn'} aria-label={label} onClick={() => onNav(id)}>
            <img src={img} alt="" draggable="false" />
          </button>
        ))}
      </nav>
    </div>
  )
}
