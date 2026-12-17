import { createApp } from './app.js'
import { config } from './config.js'

createApp().listen(config.port, () => console.log('LST server on port ' + config.port))
