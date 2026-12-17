import { EDGE_GUARD_PX } from '../config/kiosk.js'

const CTRL_KEYS = ['u', 's', 'p', 'r', '+', '-', '=', '_', '0', 'add', 'subtract']
const CTRL_CODES = ['NumpadAdd', 'NumpadSubtract', 'Numpad0', 'Digit0', 'Minus', 'Equal']
const DEV_CODES = ['KeyI', 'KeyJ', 'KeyC']
const NP = { passive: false, capture: true }

let undo = []
let active = false

function inField(node) {
  const el = node && node.nodeType === 3 ? node.parentElement : node
  return Boolean(el && el.closest && el.closest('input, textarea, select, [contenteditable="true"]'))
}

export function isKioskOn() {
  return active
}

export function enableKiosk() {
  if (active) return
  active = true
  undo = []

  const on = (target, type, fn, opts) => {
    target.addEventListener(type, fn, opts)
    undo.push(() => target.removeEventListener(type, fn, opts))
  }
  const block = (e) => {
    e.preventDefault()
    e.stopPropagation()
  }

  on(window, 'keydown', (e) => {
    const k = String(e.key || '').toLowerCase()
    const mod = e.ctrlKey || e.metaKey
    if (/^f\d{1,2}$/.test(k)) return block(e)
    if (mod && e.shiftKey && DEV_CODES.includes(e.code)) return block(e)
    if (e.metaKey && e.altKey && DEV_CODES.includes(e.code)) return block(e)
    if (mod && (CTRL_KEYS.includes(k) || CTRL_CODES.includes(e.code))) return block(e)
    if (e.altKey && (k === 'arrowleft' || k === 'arrowright')) return block(e)
    if (k === 'backspace' && !inField(e.target)) return block(e)
    return undefined
  }, NP)

  on(window, 'wheel', (e) => { if (e.ctrlKey || e.metaKey) block(e) }, NP)
  ;['gesturestart', 'gesturechange', 'gestureend'].forEach((t) => on(document, t, block, NP))

  on(document, 'contextmenu', block, NP)
  on(document, 'copy', block, NP)
  on(document, 'cut', block, NP)
  on(document, 'paste', (e) => { if (!inField(e.target)) block(e) }, NP)
  on(document, 'dragstart', block, NP)
  on(document, 'dragover', block, NP)
  on(document, 'drop', block, NP)
  on(document, 'selectstart', (e) => { if (!inField(e.target)) block(e) }, NP)

  on(document, 'touchstart', (e) => {
    const t = e.changedTouches && e.changedTouches[0]
    if (!t) return
    if (t.clientX < EDGE_GUARD_PX || t.clientX > window.innerWidth - EDGE_GUARD_PX) block(e)
  }, NP)
  on(document, 'touchmove', (e) => { if (e.touches.length > 1) block(e) }, NP)

  on(window, 'beforeunload', (e) => {
    e.preventDefault()
    e.returnValue = ''
    return ''
  }, { capture: true })

  history.pushState({ lst: 1 }, '', window.location.href)
  on(window, 'popstate', () => {
    history.pushState({ lst: 1 }, '', window.location.href)
  })
}

export function disableKiosk() {
  undo.forEach((fn) => fn())
  undo = []
  active = false
}
