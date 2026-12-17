import { Capacitor } from '@capacitor/core'

let lock = null
let wantAwake = false
let wired = false

export function fullscreenSupported() {
  return !Capacitor.isNativePlatform() && Boolean(document.documentElement.requestFullscreen)
}

export async function enterFullscreen() {
  try {
    if (!document.fullscreenElement && fullscreenSupported()) {
      await document.documentElement.requestFullscreen({ navigationUI: 'hide' })
    }
  } catch {
    return
  }
}

export async function leaveFullscreen() {
  try {
    if (document.fullscreenElement) await document.exitFullscreen()
    if (window.screen.orientation && window.screen.orientation.unlock) window.screen.orientation.unlock()
  } catch {
    return
  }
}

export async function lockLandscape() {
  try {
    if (window.screen.orientation && window.screen.orientation.lock) {
      await window.screen.orientation.lock('landscape')
    }
  } catch {
    return
  }
}

async function requestWake() {
  try {
    if ('wakeLock' in navigator && document.visibilityState === 'visible') {
      lock = await navigator.wakeLock.request('screen')
      lock.addEventListener('release', () => { lock = null })
    }
  } catch {
    lock = null
  }
}

export async function keepAwake() {
  wantAwake = true
  if (!wired) {
    wired = true
    document.addEventListener('visibilitychange', () => {
      if (wantAwake && !lock) requestWake()
    })
  }
  await requestWake()
}

export async function releaseAwake() {
  wantAwake = false
  try {
    if (lock) await lock.release()
  } catch {
    lock = null
  }
  lock = null
}
