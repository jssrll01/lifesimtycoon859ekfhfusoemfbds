import { useState } from 'react'
import { useIdle } from '../lib/idle.js'
import { IDLE_MS } from '../config/kiosk.js'
import Home from './Home.jsx'
import School from './School.jsx'
import Wallet from './Wallet.jsx'
import Jobs from './Jobs.jsx'
import Work from './Work.jsx'
import Health from './Health.jsx'
import '../styles/school.css'
import '../styles/motion.css'
import '../styles/a11y.css'

export default function GameShell(props) {
  const [view, setView] = useState('home')
  const back = () => setView('home')
  useIdle(IDLE_MS, back, view !== 'home')
  return (
    <>
      <Home {...props} />
      {view === 'home' && (
        <>
          <button type="button" className="sch-btn job-open" onClick={() => setView('jobs')}>Jobs</button>
          <button type="button" className="sch-btn work-open" onClick={() => setView('work')}>Work</button>
          <button type="button" className="sch-btn sch-open" onClick={() => setView('school')}>Go to School</button>
          <button type="button" className="sch-btn health-open" onClick={() => setView('health')}>Health</button>
          <button type="button" className="sch-btn wal-open" onClick={() => setView('wallet')}>Wallet</button>
        </>
      )}
      {view === 'school' && <School onBack={back} />}
      {view === 'wallet' && <Wallet onBack={back} />}
      {view === 'jobs' && <Jobs onBack={back} />}
      {view === 'work' && <Work onBack={back} />}
      {view === 'health' && <Health onBack={back} />}
    </>
  )
}
