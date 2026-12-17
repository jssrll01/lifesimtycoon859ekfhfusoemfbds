import { useEffect, useRef } from 'react'

const EVENTS = ['pointerdown', 'pointermove', 'keydown', 'touchstart', 'wheel']

export function useIdle(ms, onIdle, enabled) {
  const cb = useRef(onIdle)
  cb.current = onIdle

  useEffect(() => {
    if (!enabled) return undefined
    let timer = null
    const reset = () => {
      clearTimeout(timer)
      timer = setTimeout(() => cb.current(), ms)
    }
    EVENTS.forEach((t) => window.addEventListener(t, reset, { passive: true }))
    reset()
    return () => {
      clearTimeout(timer)
      EVENTS.forEach((t) => window.removeEventListener(t, reset))
    }
  }, [ms, enabled])
}
