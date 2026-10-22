// OT-MMO: panel del modo diagnóstico de casas. Lista los problemas de validarCasas() (Regla 15), los resalta en el
// mapa (HouseDiagnosticOverlay) y lleva a cada uno al hacer clic (clics sucesivos recorren sus casillas).
import { useMemo, useState, type CSSProperties } from 'react'
import clsx from 'clsx'
import { XIcon, ArrowClockwiseIcon } from '@phosphor-icons/react'
import type { EstadoDiagnostico } from '../hooks/useHouseDiagnostics'
import { nombreCategoria, type Problema, type Severidad } from '../lib/casas/reglasCasas'

interface Props {
  estado: EstadoDiagnostico
  onIr: (x: number, y: number, z: number) => void
  onSeleccion: (p: Problema | null) => void
  onClose: () => void
  className?: string
  style?: CSSProperties
}

const COLOR: Record<Severidad, string> = { error: '#e5484d', aviso: '#f5a524', info: '#3e9bff' }
const NOMBRE: Record<Severidad, string> = { error: 'Errores', aviso: 'Avisos', info: 'Info' }

export function HouseDiagnosticsPanel({ estado, onIr, onSeleccion, onClose, className, style }: Props) {
  const { resultado, validando, ultima, auto, setAuto, validar, meta, pendiente } = estado
  const [ver, setVer] = useState<Record<Severidad, boolean>>({ error: true, aviso: true, info: false })
  const [filtro, setFiltro] = useState('')
  const [sel, setSel] = useState<{ i: number; paso: number } | null>(null)

  const lista = useMemo(() => {
    if (!resultado) return []
    const f = filtro.trim().toLowerCase()
    const orden = { error: 0, aviso: 1, info: 2 }
    return resultado.problemas
      .map((p, i) => ({ p, i }))
      .filter(({ p }) => ver[p.severidad])
      .filter(({ p }) => !f || p.mensaje.toLowerCase().includes(f) || p.codigo.includes(f) || String(p.casa ?? '') === f)
      .sort((a, b) => orden[a.p.severidad] - orden[b.p.severidad] || (a.p.casa ?? 0) - (b.p.casa ?? 0))
  }, [resultado, ver, filtro])

  const elegir = (p: Problema, i: number) => {
    const paso = sel?.i === i ? (sel.paso + 1) % Math.max(1, p.posiciones.length) : 0
    setSel({ i, paso })
    onSeleccion(p)
    const q = p.posiciones[paso]
    if (q) onIr(q.x, q.y, q.z)
  }

  const r = resultado?.resumen
  return (
    <div className={clsx('panel absolute top-4 right-[68px] bottom-4 z-10 flex w-[360px] flex-col pointer-events-auto select-none', className)} style={style}>
      <div className="flex items-center justify-between px-6 py-4">
        <span className="label text-lg tracking-wide">DIAGNÓSTICO DE CASAS</span>
        <div className="flex items-center gap-1">
          <button className="btn btn-icon border-none bg-transparent" onClick={validar} disabled={validando} title="Validar de nuevo">
            <ArrowClockwiseIcon size={14} weight="bold" />
          </button>
          <button className="btn btn-icon border-none bg-transparent" onClick={onClose} title="Cerrar (Shift+D)">
            <XIcon size={14} weight="bold" />
          </button>
        </div>
      </div>
      <div className="mx-6 h-px bg-border-subtle" />

      <div className="shrink-0 px-5 pt-3 pb-2 font-ui text-sm text-fg">
        {validando && !resultado ? <span className="text-fg-faint">Validando…</span> : r && (
          <div className="flex flex-col gap-2">
            <div className="flex flex-wrap items-center gap-2">
              {(['error', 'aviso', 'info'] as Severidad[]).map(s => (
                <button key={s}
                  className={clsx('rounded-sm border px-2 py-[2px] font-mono text-xs', ver[s] ? 'border-border-subtle text-fg' : 'border-transparent text-fg-faint')}
                  onClick={() => setVer(v => ({ ...v, [s]: !v[s] }))}
                  title={`Mostrar u ocultar: ${NOMBRE[s].toLowerCase()}`}>
                  <span className="mr-1 inline-block h-2 w-2 rounded-sm" style={{ backgroundColor: COLOR[s] }} />
                  {NOMBRE[s]} {s === 'error' ? r.errores : s === 'aviso' ? r.avisos : r.info}
                </button>
              ))}
            </div>
            <div className="font-mono text-xs text-fg-faint">
              {r.casas} casas · {r.casasConErrores} con errores · metadatos ampliados: {meta ? 'sí' : 'no'}
            </div>
            <div className="flex items-center gap-2 font-mono text-xs text-fg-faint">
              <label className="flex cursor-pointer items-center gap-1" title="Regla 16: validar otra vez tras cada modificación">
                <input type="checkbox" checked={auto} onChange={e => setAuto(e.target.checked)} /> revalidar al editar
              </label>
              <span className="flex-1" />
              {validando ? 'validando…' : pendiente ? <span style={{ color: COLOR.aviso }}>hay cambios sin validar</span> : ultima && `${ultima.cuando.toLocaleTimeString()} · ${ultima.ms} ms`}
            </div>
            <input
              className="rounded-sm bg-bg-raised px-3 py-[5px] font-ui text-sm text-fg outline-none placeholder:text-fg-faint border border-border-subtle focus:border-accent"
              placeholder="Filtrar (texto, código o nº de casa)…"
              value={filtro}
              onChange={e => setFiltro(e.target.value)}
            />
          </div>
        )}
      </div>
      <div className="mx-5 h-px bg-border-subtle" />

      <div className="flex-1 min-h-0 overflow-y-auto px-3 pb-3">
        {resultado && lista.length === 0 && <div className="find-empty-state"><span>Sin problemas con estos filtros</span></div>}
        <div className="flex flex-col gap-px pt-1">
          {lista.map(({ p, i }) => {
            const info = p.casa != null ? resultado?.casas.get(p.casa) : undefined
            return (
              <div key={i}
                className={clsx('flex cursor-pointer flex-col gap-1 rounded-sm px-3 py-[7px] transition-colors duration-100 hover:bg-panel-hover', sel?.i === i && 'bg-accent-subtle outline outline-1 -outline-offset-1 outline-accent')}
                onClick={() => elegir(p, i)}
                title={p.posiciones.length > 1 ? 'Clic otra vez: siguiente casilla' : undefined}>
                <div className="flex items-center gap-2">
                  <span className="inline-block h-2 w-2 shrink-0 rounded-sm" style={{ backgroundColor: COLOR[p.severidad] }} />
                  <span className="font-mono text-xs text-fg">{p.codigo}</span>
                  <span className="font-mono text-xs text-fg-faint">{p.regla}</span>
                  <span className="flex-1" />
                  {p.casa != null && <span className="font-mono text-xs text-fg-faint">#{p.casa}</span>}
                </div>
                <div className="font-ui text-xs leading-snug text-fg-muted">{p.mensaje}</div>
                <div className="font-mono text-[11px] text-fg-faint">
                  {p.posiciones.length > 0 && <>{sel?.i === i ? `${sel.paso + 1}/` : ''}{p.posiciones.length} casilla(s)</>}
                  {info && <> · {nombreCategoria(info.categoria)}, {info.area} tiles</>}
                </div>
              </div>
            )
          })}
        </div>
      </div>
      <div className="shrink-0 px-5 py-2 font-mono text-[11px] text-fg-faint">Reglas: vault OT-MMO/mapas/reglas-casas.md</div>
    </div>
  )
}
