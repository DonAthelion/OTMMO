// OT-MMO: modo diagnóstico de casas (Reglas 15 y 16 de vault OT-MMO/mapas/reglas-casas.md).
// Valida con src/lib/casas/reglasCasas.ts (el mismo módulo que usan los scripts) y vuelve a validar sola tras cada
// cambio del mapa o de houses.xml mientras el modo está activo (con una pausa para no validar a cada clic).
import { useCallback, useEffect, useMemo, useState } from 'react'
import type { AppearanceData } from '../lib/appearances'
import type { ItemRegistry } from '../lib/items'
import type { BrushRegistry } from '../lib/brushes/BrushRegistry'
import type { OtbmMap } from '../lib/otbm'
import type { HouseData } from '../lib/sidecars'
import type { MapRenderer } from '../lib/MapRenderer'
import { B } from '../lib/base'
import { crearOraculo, validarCasas, type MetadatosCasas, type ResultadoValidacion } from '../lib/casas/reglasCasas'

interface Opciones {
  enabled: boolean
  mapData: OtbmMap | null
  houses: HouseData[]
  appearances: AppearanceData | null
  itemRegistry: ItemRegistry | null
  brushRegistry: BrushRegistry | null
  renderer: MapRenderer | null
  mapFilename: string
  /** Sube con cada cambio de casilla (mutator.onTileChanged). */
  tileVersion: number
}

export interface EstadoDiagnostico {
  resultado: ResultadoValidacion | null
  validando: boolean
  ultima: { cuando: Date; ms: number } | null
  auto: boolean
  setAuto: (v: boolean) => void
  validar: () => void
  meta: MetadatosCasas | null
  pendiente: boolean
}

export function useHouseDiagnostics(o: Opciones): EstadoDiagnostico {
  const [resultado, setResultado] = useState<ResultadoValidacion | null>(null)
  const [validando, setValidando] = useState(false)
  const [ultima, setUltima] = useState<{ cuando: Date; ms: number } | null>(null)
  const [auto, setAuto] = useState(true)
  const [meta, setMeta] = useState<MetadatosCasas | null>(null)
  // qué versión del mapa y de houses.xml se validó (para saber si hay cambios sin validar)
  const [validado, setValidado] = useState<{ version: number; houses: HouseData[] } | null>(null)

  const oraculo = useMemo(() => {
    if (!o.appearances || !o.itemRegistry) return null
    const items = new Map<number, { tipo?: string; cambioPiso?: string }>()
    for (const [id, it] of o.itemRegistry) items.set(id, { tipo: it.itemType, cambioPiso: it.floorChange })
    const objetos = o.appearances.objects
    return crearOraculo({
      flags: id => objetos.get(id)?.flags as { bank?: unknown; unpass?: boolean; unmove?: boolean } | undefined,
      items,
      paredes: o.brushRegistry ?? undefined,
      suelos: o.brushRegistry ?? undefined,
    })
  }, [o.appearances, o.itemRegistry, o.brushRegistry])

  // Metadatos ampliados (Regla 12): <mapa>-casas.json junto al mapa, si existe (solo lectura desde el editor).
  useEffect(() => {
    if (!o.enabled) return
    const nombre = o.mapFilename.replace(/\.otbm$/i, '') + '-casas.json'
    let vivo = true
    fetch(`${B}api/map/sidecars/${encodeURIComponent(nombre)}`)
      .then(r => (r.ok ? r.json() : null))
      .then(j => { if (vivo) setMeta(j && j.casas ? j as MetadatosCasas : null) })
      .catch(() => { if (vivo) setMeta(null) })
    return () => { vivo = false }
  }, [o.enabled, o.mapFilename])

  // Todo el trabajo va en callbacks (rAF + timeout): primero se pinta «validando…» y luego se bloquea el hilo.
  const validar = useCallback(() => {
    const mapa = o.mapData
    if (!mapa || !oraculo) return
    const version = o.tileVersion, houses = o.houses
    requestAnimationFrame(() => {
      setValidando(true)
      setTimeout(() => {
        const t0 = performance.now()
        const r = validarCasas({ tiles: mapa.tiles, casas: houses, pueblos: mapa.towns, objetos: oraculo, meta })
        const ms = Math.round(performance.now() - t0)
        setResultado(r)
        setUltima({ cuando: new Date(), ms })
        setValidado({ version, houses })
        setValidando(false)
        o.renderer?.setHouseDiagnostics(r.problemas)
      }, 30)
    })
  }, [o.mapData, o.houses, o.renderer, o.tileVersion, oraculo, meta])

  // Encender / apagar la capa; al encender (o al llegar los metadatos) se valida
  useEffect(() => {
    o.renderer?.setShowHouseDiagnostics(o.enabled)
    if (!o.enabled) { o.renderer?.setSelectedHouseProblem(null); return }
    const t = setTimeout(validar, 0)
    return () => clearTimeout(t)
  }, [o.enabled, o.renderer, meta]) // eslint-disable-line react-hooks/exhaustive-deps

  const pendiente = !!validado && (validado.version !== o.tileVersion || validado.houses !== o.houses)

  // Regla 16: tras una modificación (casillas o houses.xml), validar de nuevo (con pausa de 1,2 s)
  useEffect(() => {
    if (!o.enabled || !auto || !pendiente) return
    const t = setTimeout(validar, 1200)
    return () => clearTimeout(t)
  }, [o.tileVersion, o.houses, o.enabled, auto, pendiente]) // eslint-disable-line react-hooks/exhaustive-deps

  return { resultado, validando, ultima, auto, setAuto, validar, meta, pendiente }
}
