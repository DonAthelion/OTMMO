// OT-MMO: capa del modo diagnóstico de casas (Regla 15). Pinta cada casilla con problema del piso visible:
// rojo = error, ámbar = aviso, azul = info; el problema seleccionado en el panel, con borde blanco grueso.
// No depende de los chunks (hay problemas en casillas que no existen: escaleras a ninguna parte, tejados que faltan).
import { Container, Graphics } from 'pixi.js'
import { TILE_SIZE } from '../constants'
import { FloorOffsetTracker } from '../overlayUtils'
import type { Problema, Severidad } from './reglasCasas'

const COLOR: Record<Severidad, number> = { error: 0xe5484d, aviso: 0xf5a524, info: 0x3e9bff }
const RANGO: Record<Severidad, number> = { error: 3, aviso: 2, info: 1 }

export class HouseDiagnosticOverlay {
  readonly container = new Container()
  private g = new Graphics()
  private problemas: Problema[] = []
  private seleccionado: Problema | null = null
  private floor = -1
  private dirty = true
  private offset = new FloorOffsetTracker()

  constructor() {
    this.container.addChild(this.g)
    this.container.visible = false
  }

  get visible() { return this.container.visible }
  setVisible(v: boolean) { this.container.visible = v; this.dirty = true }
  setProblemas(p: Problema[]) { this.problemas = p; this.dirty = true }
  setSeleccionado(p: Problema | null) { this.seleccionado = p; this.dirty = true }
  markDirty() { this.dirty = true }

  update(floor: number, floorOffset: number) {
    this.offset.updateContainerOffset(this.container, floorOffset)
    if (!this.container.visible) return
    if (!this.dirty && floor === this.floor) return
    this.dirty = false
    this.floor = floor
    const g = this.g
    g.clear()
    // la peor severidad por casilla del piso
    const peor = new Map<string, { x: number; y: number; s: Severidad }>()
    for (const p of this.problemas) for (const q of p.posiciones) {
      if (q.z !== floor) continue
      const k = `${q.x},${q.y}`
      const prev = peor.get(k)
      if (!prev || RANGO[p.severidad] > RANGO[prev.s]) peor.set(k, { x: q.x, y: q.y, s: p.severidad })
    }
    for (const { x, y, s } of peor.values()) {
      g.rect(x * TILE_SIZE, y * TILE_SIZE, TILE_SIZE, TILE_SIZE).fill({ color: COLOR[s], alpha: 0.38 })
      g.rect(x * TILE_SIZE + 1, y * TILE_SIZE + 1, TILE_SIZE - 2, TILE_SIZE - 2).stroke({ color: COLOR[s], width: 2, alpha: 0.95 })
    }
    if (this.seleccionado) for (const q of this.seleccionado.posiciones) {
      if (q.z !== floor) continue
      g.rect(x0(q.x) - 2, x0(q.y) - 2, TILE_SIZE + 4, TILE_SIZE + 4).stroke({ color: 0xffffff, width: 3, alpha: 1 })
    }
  }

  destroy() { this.container.destroy({ children: true }) }
}

const x0 = (v: number) => v * TILE_SIZE
