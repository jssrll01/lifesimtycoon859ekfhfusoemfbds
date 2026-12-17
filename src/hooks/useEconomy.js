import { useCallback, useEffect, useRef, useState } from 'react'
import { loadEconomy, loadLedger } from '../lib/economy.js'
import { ECONOMY_REFRESH_MS, LEDGER_PAGE_SIZE } from '../config/economy.js'

export function useEconomy() {
  const [data, setData] = useState(null)
  const [rows, setRows] = useState(null)
  const [more, setMore] = useState(false)
  const [error, setError] = useState('')
  const busy = useRef(false)

  const refresh = useCallback(async () => {
    try {
      const d = await loadEconomy()
      if (!d) throw new Error('No profile found.')
      setData(d)
      setError('')
    } catch (e) {
      setError(e.message)
    }
  }, [])

  const loadRows = useCallback(async (before = null) => {
    if (busy.current) return
    busy.current = true
    try {
      const page = await loadLedger(before)
      setRows((old) => (before ? [...(old || []), ...page] : page))
      setMore(page.length === LEDGER_PAGE_SIZE)
    } catch (e) {
      setError(e.message)
    }
    busy.current = false
  }, [])

  const reload = useCallback(() => { refresh(); loadRows() }, [refresh, loadRows])

  useEffect(() => {
    reload()
    const t = setInterval(refresh, ECONOMY_REFRESH_MS)
    return () => clearInterval(t)
  }, [reload, refresh])

  return { data, rows, more, error, reload, loadRows }
}
