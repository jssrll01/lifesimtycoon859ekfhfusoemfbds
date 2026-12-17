import { useEffect, useState } from 'react'
import { supabase } from './supabase.js'

let held = false
const subs = new Set()

export function setHold(v) {
  held = v
  subs.forEach((f) => f())
}

export function useSession() {
  const [session, setSession] = useState(null)
  const [ready, setReady] = useState(false)
  const [isHeld, setIsHeld] = useState(held)

  useEffect(() => {
    let live = true
    const sync = () => setIsHeld(held)
    subs.add(sync)
    let sub = null
    if (!supabase) {
      setReady(true)
    } else {
      supabase.auth.getSession().then(({ data }) => {
        if (live) {
          setSession(data.session)
          setReady(true)
        }
      })
      const res = supabase.auth.onAuthStateChange((_event, next) => {
        if (live) setSession(next)
      })
      sub = res.data.subscription
    }
    return () => {
      live = false
      subs.delete(sync)
      if (sub) sub.unsubscribe()
    }
  }, [])

  return { session, ready, held: isHeld }
}
