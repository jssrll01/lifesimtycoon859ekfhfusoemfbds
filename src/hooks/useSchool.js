import { useCallback, useEffect, useRef, useState } from 'react'
import { loadSchool, studyClicks } from '../lib/school.js'
import { SCHOOL_FLUSH_MS, SCHOOL_MAX_BATCH, SCHOOL_MAX_CPS, SCHOOL_REFRESH_MS } from '../config/school.js'

export function useSchool() {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [waiting, setWaiting] = useState(0)
  const q = useRef({ stage: '', n: 0, sending: 0, last: 0 })

  const refresh = useCallback(async () => {
    const s = q.current
    if (s.n || s.sending) return
    try {
      const d = await loadSchool()
      if (!s.n && !s.sending) { setData(d); setError('') }
    } catch (e) {
      setError(e.message)
    }
  }, [])

  const flush = useCallback(async () => {
    const s = q.current
    if (s.sending || !s.n) return
    s.sending = Math.min(s.n, SCHOOL_MAX_BATCH)
    s.n -= s.sending
    try {
      setData(await studyClicks(s.stage, s.sending))
      setError('')
    } catch (e) {
      s.n = 0
      setError(e.message)
    }
    s.sending = 0
    setWaiting(s.n)
  }, [])

  useEffect(() => {
    refresh()
    const a = setInterval(flush, SCHOOL_FLUSH_MS)
    const b = setInterval(refresh, SCHOOL_REFRESH_MS)
    return () => { clearInterval(a); clearInterval(b); flush() }
  }, [flush, refresh])

  const tap = useCallback((stage) => {
    const s = q.current
    const now = performance.now()
    if (now - s.last < 1000 / SCHOOL_MAX_CPS) return false
    s.last = now
    s.stage = stage
    s.n += 1
    setWaiting(s.n + s.sending)
    return true
  }, [])

  return { data, error, waiting, tap, refresh }
}
