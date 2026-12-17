import { useCallback, useEffect, useState } from 'react'
import { loadHealth } from '../lib/health.js'
import { HEALTH_REFRESH_MS } from '../config/health.js'

export function useHealth() {
  const [data, setData] = useState(null)
  const [error, setError] = useState('')

  const refresh = useCallback(async () => {
    try {
      setData(await loadHealth())
      setError('')
    } catch (e) {
      setError(e.message)
    }
  }, [])

  useEffect(() => {
    refresh()
    const t = setInterval(refresh, HEALTH_REFRESH_MS)
    return () => clearInterval(t)
  }, [refresh])

  return { data, error, refresh }
}
