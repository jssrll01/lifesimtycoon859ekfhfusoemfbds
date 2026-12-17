import { useCallback, useEffect, useRef, useState } from 'react'
import { useLoad } from './useLoad.js'
import { loadApplications, applyJob } from '../lib/jobs.js'
import { JOBS_REFRESH_MS } from '../config/jobs.js'

export function useJobs() {
  const { data: apps, error: loadError, reload } = useLoad(loadApplications)
  const [applyError, setApplyError] = useState('')
  const [busy, setBusy] = useState(false)
  const lock = useRef(false)

  useEffect(() => {
    const t = setInterval(reload, JOBS_REFRESH_MS)
    return () => clearInterval(t)
  }, [reload])

  const apply = useCallback(async (jobId, cityId) => {
    if (lock.current) return false
    lock.current = true
    setBusy(true)
    setApplyError('')
    let ok = false
    try {
      await applyJob(jobId, cityId)
      ok = true
      await reload()
    } catch (e) {
      setApplyError(e.message)
    }
    lock.current = false
    setBusy(false)
    return ok
  }, [reload])

  return { apps, error: applyError || loadError, busy, apply, reload }
}
