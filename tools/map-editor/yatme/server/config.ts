import path from 'node:path'

export interface ServerConfig {
  port: number
  host: string
  mapDir: string
  mapFile?: string
}

const root = process.cwd()

export const assetsDir = path.resolve(root, process.env['ASSETS_DIR']!)
export const dataDir = path.resolve(root, './data')
export const distDir = path.resolve(root, './dist')
// OT-MMO: items.xml del servidor propio (server/canary/data/items/items.xml) en vez del que trae YATME.
// OT-MMO: monsters.xml del editor con los monstruos propios (scripts/generar_criaturas.py).
export const creaturesXml = process.env['CREATURES_XML'] ? path.resolve(root, process.env['CREATURES_XML']) : undefined
export const itemsXml = process.env['ITEMS_XML'] ? path.resolve(root, process.env['ITEMS_XML']) : undefined

export function loadConfig(): ServerConfig {
  return {
    port: parseInt(process.env['PORT'] ?? '8080', 10),
    // OT-MMO: por defecto SOLO localhost (los assets de Tibia son propietarios; nunca exponer).
    host: process.env['HOST'] ?? '127.0.0.1',
    mapDir: path.resolve(root, process.env['MAP_DIR']!),
    mapFile: process.env['MAP_FILE'] || undefined,
  }
}
