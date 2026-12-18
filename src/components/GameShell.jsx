import { useState } from 'react'
import { useIdle } from '../lib/idle.js'
import { IDLE_MS } from '../config/kiosk.js'
import HomeScreen from './HomeScreen.jsx'
import School from './School.jsx'
import Wallet from './Wallet.jsx'
import Jobs from './Jobs.jsx'
import Work from './Work.jsx'
import Health from './Health.jsx'
import Soon from './Soon.jsx'
import Gym from './Gym.jsx'
import Pharmacy from './Pharmacy.jsx'
import Bank from './Bank.jsx'
import Market from './Market.jsx'
import Inventory from './Inventory.jsx'
import '../styles/school.css'
import '../styles/motion.css'
import '../styles/a11y.css'

export default function GameShell(props) {
  const [view, setView] = useState('home')
  const back = () => setView('home')
  useIdle(IDLE_MS, back, view !== 'home')
  return (
    <>
      {view === 'home' && <HomeScreen onNav={setView} onSignOut={props.onSignOut} />}
      {view === 'school' && <School onBack={back} />}
      {view === 'wallet' && <Wallet onBack={back} />}
      {view === 'jobs' && <Jobs onBack={back} />}
      {view === 'work' && <Work onBack={back} />}
      {view === 'health' && <Health onBack={back} />}
      {view === 'market' && <Market onBack={back} />}
      {view === 'pharmacy' && <Pharmacy onBack={back} />}
      {view === 'bank' && <Bank onBack={back} />}
      {view === 'inventory' && <Inventory onBack={back} />}
      {view === 'gym' && <Gym onBack={back} />}
    </>
  )
}
