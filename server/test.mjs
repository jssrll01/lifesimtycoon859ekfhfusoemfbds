import { createApp } from './src/app.js'

const server = createApp().listen(0)
const base = 'http://127.0.0.1:' + server.address().port
const a = (await fetch(base + '/health')).status
const b = (await fetch(base + '/api/work')).status
server.close()
console.log('health ' + a + ', no token ' + b)
process.exit(a === 200 && b === 401 ? 0 : 1)
