const SALT = 'lst:admin:'
const HASH = import.meta.env.VITE_ADMIN_EXIT_HASH || ''

export const adminConfigured = Boolean(HASH)

async function sha256Hex(text) {
  if (!window.crypto || !window.crypto.subtle) return ''
  const buf = await window.crypto.subtle.digest('SHA-256', new TextEncoder().encode(text))
  return Array.from(new Uint8Array(buf)).map((b) => b.toString(16).padStart(2, '0')).join('')
}

export async function checkAdminPassword(pw) {
  if (!HASH || !pw) return false
  try {
    const h = await sha256Hex(SALT + pw)
    return h !== '' && h === HASH
  } catch {
    return false
  }
}
