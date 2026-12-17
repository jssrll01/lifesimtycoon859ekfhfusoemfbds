import fs from 'node:fs'

const file = new URL('../.env', import.meta.url)
if (fs.existsSync(file)) {
  for (const line of fs.readFileSync(file, 'utf8').split('\n')) {
    const i = line.indexOf('=')
    const key = line.slice(0, i).trim()
    if (i > 0 && !process.env[key]) process.env[key] = line.slice(i + 1).trim()
  }
}

function need(name) {
  const v = process.env[name]
  if (!v) throw new Error('Missing env var: ' + name)
  return v
}

export const config = {
  supabaseUrl: need('SUPABASE_URL'),
  supabaseKey: need('SUPABASE_PUBLISHABLE_KEY'),
  origins: need('ALLOWED_ORIGINS').split(',').map((o) => o.trim()).filter(Boolean),
  port: Number(process.env.PORT) || 3000
}
