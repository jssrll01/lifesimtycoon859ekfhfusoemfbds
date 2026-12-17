import { START } from '../config/constants.js'
import { formatMoney } from '../utils/money.js'
import { expToReach, levelProgress } from '../utils/level.js'
import { formatAge } from '../utils/age.js'
import { IconLogout } from './Icons.jsx'

export default function Home({ onSignOut }) {
  const next = expToReach(START.level + 1)
  const pct = Math.round(levelProgress(START.level, START.exp) * 100)
  return (
    <div className="home">
      <header className="hud">
        <div className="stat"><span className="label">Balance</span><span className="value">{formatMoney(START.balanceCents)}</span></div>
        <div className="stat"><span className="label">Level</span><span className="value">{START.level}</span></div>
        <div className="stat"><span className="label">EXP</span><span className="value">{START.exp} / {next}</span></div>
        <div className="stat"><span className="label">Age</span><span className="value">{formatAge(START.ageDays)}</span></div>
        <button className="btn small ghost" type="button" style={{ marginLeft: 'auto' }} onClick={onSignOut}><IconLogout />Sign out</button>
      </header>
      <main className="stage">
        <div className="bar"><div className="fill" style={{ width: pct + '%' }} /></div>
        <p className="hint">You are signed in. School and jobs arrive in the next phases.</p>
      </main>
    </div>
  )
}
