export const isEmail = (v) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(String(v).trim()) && String(v).length <= 254
export const isPin = (v) => /^\d{6}$/.test(String(v))
export const isCode = (v) => /^\d{6,10}$/.test(String(v).trim())
export const isPassword = (v) => /^(?=.*[A-Za-z])(?=.*\d).{8,72}$/.test(String(v))
export const isUsername = (v) => /^[a-z0-9_]{3,20}$/.test(String(v))
export const isName = (v) => /^\p{L}[\p{L} .'-]{0,29}$/u.test(String(v))
