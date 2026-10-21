import express from 'express'
import path from 'node:path'
import fs from 'node:fs'
import { loadConfig, assetsDir, dataDir, distDir, itemsXml, creaturesXml } from './config.ts'
import { createMapRouter } from './routes/map.ts'

const config = loadConfig()
const app = express()
app.disable('x-powered-by')
// OT-MMO: todo cuelga de EDITOR_BASE («/ot-admin/editor» detrás del panel; vacío en local). Debe coincidir con la
// base de Vite con la que se compiló el frontend (EDITOR_BASE en el build).
const BASE = (process.env['EDITOR_BASE'] || '').replace(/\/+$/, '')
const raiz = express.Router()
if (BASE) {
  app.use((req, res, next) => (req.path === BASE ? res.redirect(301, BASE + '/') : next()))
  app.use(BASE, raiz)
  app.use((_req, res) => res.status(404).send('No encontrado'))
} else {
  app.use(raiz)
}

// OT-MMO: registro de guardados con el usuario que manda el panel (forward_auth de Caddy copia estas cabeceras).
raiz.use((req, _res, next) => {
  if (req.method === 'POST') {
    const quien = req.get('x-otmmo-usuario') || 'sin-usuario'
    const rol = req.get('x-otmmo-rol') || '?'
    console.log(`[guardado] ${new Date().toISOString()} ${quien} (${rol}) ${req.originalUrl}`)
  }
  next()
})

// API routes
raiz.use('/api', createMapRouter(config))

// Serve client assets (appearances.dat, sprites, etc.)
raiz.use(express.static(assetsDir))
raiz.use('/sprites-png', express.static(assetsDir))

// Serve data files (materials, items.xml, etc.)
// OT-MMO: si ITEMS_XML está definido, se sirve ese items.xml (el del servidor) antes que el de data/.
if (itemsXml) {
  const archivoItems = itemsXml
  raiz.get('/data/items.xml', (_req, res) => res.sendFile(archivoItems))
}
if (creaturesXml) {
  const archivoCriaturas = creaturesXml
  raiz.get('/data/creatures/monsters.xml', (_req, res) => res.sendFile(archivoCriaturas))
}
raiz.use('/data', express.static(dataDir))

// Serve built frontend
raiz.use(express.static(distDir))

// SPA fallback
raiz.get('*path', (_req, res) => {
  const indexPath = path.join(distDir, 'index.html')
  if (fs.existsSync(indexPath)) {
    res.sendFile(indexPath)
  } else {
    res.status(404).send('Frontend not built. Run npm run build first.')
  }
})

app.listen(config.port, config.host, () => {
  console.log(`Server listening on http://${config.host}:${config.port}${BASE}/`)
  console.log(`  Map dir: ${config.mapDir}`)
})
