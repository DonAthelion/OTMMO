import express from 'express'
import path from 'node:path'
import fs from 'node:fs'
import { loadConfig, assetsDir, dataDir, distDir, itemsXml, creaturesXml } from './config.ts'
import { createMapRouter } from './routes/map.ts'

const config = loadConfig()
const app = express()

// API routes
app.use('/api', createMapRouter(config))

// Serve client assets (appearances.dat, sprites, etc.)
app.use(express.static(assetsDir))
app.use('/sprites-png', express.static(assetsDir))

// Serve data files (materials, items.xml, etc.)
// OT-MMO: si ITEMS_XML está definido, se sirve ese items.xml (el del servidor) antes que el de data/.
if (itemsXml) {
  const archivoItems = itemsXml
  app.get('/data/items.xml', (_req, res) => res.sendFile(archivoItems))
}
if (creaturesXml) {
  const archivoCriaturas = creaturesXml
  app.get('/data/creatures/monsters.xml', (_req, res) => res.sendFile(archivoCriaturas))
}
app.use('/data', express.static(dataDir))

// Serve built frontend
app.use(express.static(distDir))

// SPA fallback
app.get('*path', (_req, res) => {
  const indexPath = path.join(distDir, 'index.html')
  if (fs.existsSync(indexPath)) {
    res.sendFile(indexPath)
  } else {
    res.status(404).send('Frontend not built. Run npm run build first.')
  }
})

app.listen(config.port, config.host, () => {
  console.log(`Server listening on http://${config.host}:${config.port}`)
  console.log(`  Map dir: ${config.mapDir}`)
})
