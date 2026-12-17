import { useCallback, useEffect, useRef, useState } from 'react'
import { loadWork, takeJob, quitJob, workClicks } from '../lib/work.js'
import { WORK_FLUSH_MS, WORK_MAX_BATCH, WORK_MAX_CPS, WORK_REFRESH_MS } from '../config/work.js'

export function useWork(empId) {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')
  const [waiting, setWaiting] = useState(0)
  const q = useRef({ n: 0, sending: 0, last: 0 })
  const busy = useRef(false)
  const cur = useRef(empId)
  cur.current = empId

  const refresh = useCallback(async () => {
    const s = q.current
    if (s.n || s.sending || busy.current) return
    try {
      const d = await loadWork()
      if (!s.n && !s.sending) { setData(d); setError('') }
    } catch (e) {
      setError(e.message)
    }
  }, [])

  const flush = useCallback(async (id) => {
    const s = q.current
    const emp = id || cur.current
    if (s.sending || !s.n || !emp) return
    s.sending = Math.min(s.n, WORK_MAX_BATCH)
    s.n -= s.sending
    try {
      setData(await workClicks(emp, s.sending))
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
    const a = setInterval(() => flush(), WORK_FLUSH_MS)
    const b = setInterval(refresh, WORK_REFRESH_MS)
    return () => { clearInterval(a); clearInterval(b); flush() }
  }, [flush, refresh])

  useEffect(() => () => {
    if (empId) flush(empId).then(() => { q.current.n = 0; setWaiting(0) })
  }, [empId, flush])

  const tap = useCallback(() => {
    const s = q.current
    if (!cur.current) return false
    const now = performance.now()
    if (now - s.last < 1000 / WORK_MAX_CPS) return false
    s.last = now
    s.n += 1
    setWaiting(s.n + s.sending)
    return true
  }, [])

  const act = useCallback(async (fn, arg) => {
    if (busy.current) return
    busy.current = true
    q.current.n = 0
    setWaiting(0)
    setError('')
    try {
      setData(await fn(arg))
    } catch (e) {
      setError(e.message)
    }
    busy.current = false
  }, [])

  const take = useCallback((id) => act(takeJob, id), [act])
  const quit = useCallback((id) => act(quitJob, id), [act])

  return { data, error, waiting, tap, take, quit, refresh }
}
