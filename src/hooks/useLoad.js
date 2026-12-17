import { useCallback, useEffect, useRef, useState } from 'react'

export function useLoad(fn, arg) {
  const [state, setState] = useState({ data: null, error: '' })
  const seq = useRef(0)

  const reload = useCallback(async () => {
    const id = ++seq.current
    try {
      const data = await fn(arg)
      if (id === seq.current) setState({ data, error: '' })
    } catch (e) {
      if (id === seq.current) setState((s) => ({ data: s.data, error: e.message }))
    }
  }, [fn, arg])

  useEffect(() => {
    setState({ data: null, error: '' })
    reload()
    return () => { seq.current += 1 }
  }, [reload])

  return { ...state, reload }
}
