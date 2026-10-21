"use client";
// Equipo: filtros de la lista, editor de una pieza (con vista previa por calidad) y editor de calidades.
// Las fechas llevan suppressHydrationWarning: el texto de toLocaleString puede variar entre el ICU de Node y el del navegador.
import { useEffect, useMemo, useRef, useState } from "react";
import {
  BONUS,
  CLASES,
  NIVEL_MAX,
  NOTAS_MAX,
  ORDENES,
  PIEZA,
  RANURAS,
  STATS,
  TIPOS,
  NOMBRE_TIPO,
  NOMBRE_RANURA,
  cambiosPieza,
  clasesPropuestas,
  conSigno,
  consultaDe,
  efecto,
  entero,
  factor,
  largo,
  leerFiltro,
  listaClases,
  mayuscula,
  porcentaje,
  principal,
  validarCalidades,
  validarPieza,
  LIMITE_BONUS,
  type Cambio,
  type ColBonus,
  type FilaCalidad,
  type FilaEquipo,
  type Filtro,
} from "@/lib/equipo-reglas";
import { Vacio, fechaMs } from "@/components/ui";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

async function enviar(url: string, cuerpo: unknown) {
  const r = await fetch(BASE + url, { method: "PUT", headers: { "content-type": "application/json" }, body: JSON.stringify(cuerpo) });
  const j = await r.json().catch(() => ({}));
  return {
    ok: r.ok,
    status: r.status,
    j: j as {
      mensaje?: string;
      error?: string;
      errores?: Record<string, string>;
      fila?: FilaEquipo;
      calidades?: FilaCalidad[];
      antes?: Record<string, unknown>;
      despues?: Record<string, unknown>;
      por?: string;
    },
  };
}

function useAvisoAlSalir(activo: boolean) {
  useEffect(() => {
    if (!activo) return;
    const f = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", f);
    return () => window.removeEventListener("beforeunload", f);
  }, [activo]);
}

function Estado({ msg }: { msg: { ok: boolean; t: string } | null }) {
  return (
    <p role="status" aria-live="polite" className={`text-sm ${msg?.ok ? "text-success" : "text-danger"}`}>
      {msg?.t}
    </p>
  );
}

// ---------------------------------------------------------------------------------------------------------------
// Filtros (GET). Los desplegables y casillas filtran al cambiar; la búsqueda, con Intro o «Buscar».
// Cambiar de filtro o de página es una navegación normal del navegador, no una del enrutador de Next: con Next 15.5 la
// navegación suave a /equipo con otra consulta se quedaba colgada a veces (la respuesta RSC llega entera, pero la
// transición no se confirma nunca y bloquea las navegaciones siguientes). La página tarda ~150 ms en el servidor.

export function FiltrosEquipo({ f }: { f: Filtro }) {
  const [yendo, setYendo] = useState(false);
  const form = useRef<HTMLFormElement>(null);

  function ir(el: HTMLFormElement) {
    const d = new FormData(el);
    const s = (k: string) => String(d.get(k) || "");
    const nuevo = leerFiltro({
      q: s("q"),
      ranura: s("ranura"),
      tipo: s("tipo"),
      clase: s("clase"),
      orden: s("orden"),
      bonus: d.get("bonus") ? "1" : "",
      todos: d.get("existe") ? "" : "1",
    });
    const qs = consultaDe({ ...nuevo, p: 1 });
    setYendo(true);
    window.location.assign(`${BASE}/equipo${qs ? `?${qs}` : ""}`);
  }

  // Al volver con «Atrás» el navegador puede restaurar la página congelada con los campos como se dejaron al salir:
  // se ponen otra vez como dice la URL de esta página.
  useEffect(() => {
    const poner = () => {
      const el = form.current;
      if (!el) return;
      const campo = (n: string) => el.elements.namedItem(n) as HTMLInputElement | HTMLSelectElement | null;
      const valores: [string, string][] = [["q", f.q], ["ranura", f.ranura], ["tipo", f.tipo], ["clase", f.clase ? String(f.clase) : ""], ["orden", f.orden]];
      for (const [n, v] of valores) {
        const x = campo(n);
        if (x) x.value = v;
      }
      const e = campo("existe") as HTMLInputElement | null;
      const b = campo("bonus") as HTMLInputElement | null;
      if (e) e.checked = f.existe;
      if (b) b.checked = f.bonus;
      setYendo(false);
    };
    const alMostrar = (ev: PageTransitionEvent) => ev.persisted && poner();
    window.addEventListener("pageshow", alMostrar);
    return () => window.removeEventListener("pageshow", alMostrar);
  }, [f]);

  return (
    <form
      ref={form}
      method="get"
      action={`${BASE}/equipo`}
      role="search"
      className="flex flex-col gap-3"
      onSubmit={(e) => {
        e.preventDefault();
        ir(e.currentTarget);
      }}
      onChange={(e) => {
        const t = e.target as unknown as HTMLInputElement;
        if (t.name !== "q") ir(e.currentTarget);
      }}
    >
      {/* Sin JavaScript: f=1 dice que el formulario se envió, para saber que «existe» va desmarcado. */}
      <input type="hidden" name="f" value="1" />
      <fieldset disabled={yendo} className="grid min-w-0 grid-cols-2 gap-2 lg:grid-cols-[minmax(0,1.6fr)_repeat(4,minmax(0,1fr))]">
        <legend className="sr-only">Filtros</legend>
        <div className="col-span-2 flex gap-2 lg:col-span-1">
          <label htmlFor="q" className="sr-only">Buscar por nombre o id</label>
          <input id="q" name="q" type="search" enterKeyHint="search" defaultValue={f.q} placeholder="Nombre o id del objeto" className="campo" autoComplete="off" maxLength={60} />
          <button className="boton shrink-0">Buscar</button>
        </div>
        <Selector nombre="ranura" etiqueta="Ranura" valor={f.ranura} opciones={[["", "Todas las ranuras"], ...RANURAS.map((r) => [r.id, r.nombre] as [string, string])]} />
        <Selector nombre="tipo" etiqueta="Tipo" valor={f.tipo} opciones={[["", "Todos los tipos"], ...TIPOS.map((t) => [t.id, t.nombre] as [string, string]), ["sin", "Sin tipo"]]} />
        <Selector nombre="clase" etiqueta="Puede usarlo" valor={f.clase ? String(f.clase) : ""} opciones={[["", "Cualquier clase"], ...CLASES.map((c) => [String(c.id), `Puede usarlo: ${c.nombre}`] as [string, string])]} />
        <Selector nombre="orden" etiqueta="Orden" valor={f.orden} opciones={ORDENES.map((o) => [o.id, o.nombre] as [string, string])} />
      </fieldset>
      <div className="flex flex-wrap items-center gap-x-6 gap-y-2 text-sm">
        <label className="casilla">
          <input type="checkbox" name="existe" value="1" defaultChecked={f.existe} disabled={yendo} />
          Solo lo que existe en el juego
        </label>
        <label className="casilla">
          <input type="checkbox" name="bonus" value="1" defaultChecked={f.bonus} disabled={yendo} />
          Solo con bonus
        </label>
        <span aria-live="polite" className="text-xs text-fg-faint">{yendo ? "Cargando…" : ""}</span>
      </div>
    </form>
  );
}

function Selector({ nombre, etiqueta, valor, opciones }: { nombre: string; etiqueta: string; valor: string; opciones: [string, string][] }) {
  return (
    <div>
      <label htmlFor={nombre} className="sr-only">{etiqueta}</label>
      <select id={nombre} name={nombre} defaultValue={valor} className="campo">
        {opciones.map(([v, t]) => (
          <option key={v} value={v}>{t}</option>
        ))}
      </select>
    </div>
  );
}

// ---------------------------------------------------------------------------------------------------------------
// Editor de una pieza

type Campos = { tipo: string; clases: number[]; nivel: string; notas: string } & Record<ColBonus, string>;

function aCampos(f: FilaEquipo): Campos {
  const c = { tipo: f.tipo, clases: [...f.clases], nivel: String(f.nivel), notas: f.notas } as Campos;
  for (const b of BONUS) c[b.col] = String(f[b.col]);
  return c;
}

/** Valores del formulario tal como se compararán (número si es válido, el texto si no). */
function vistaDe(c: Campos) {
  const v: Record<string, unknown> = { tipo: c.tipo, clases: c.clases, nivel: entero(c.nivel) ?? c.nivel, notas: c.notas.trim() };
  for (const b of BONUS) v[b.col] = entero(c[b.col]) ?? c[b.col];
  return v;
}

/** Una fila del historial de la pieza (otmmo_panel_log ya interpretado). */
export type EntradaHistorial = { id: number | string; creado: number; quien: string; cambios: Cambio[]; texto: string };

export function EditorPieza({
  fila,
  calidades,
  puedeEditar,
  historial: historialInicial,
}: {
  fila: FilaEquipo;
  calidades: FilaCalidad[];
  puedeEditar: boolean;
  historial: EntradaHistorial[];
}) {
  const [guardado, setGuardado] = useState(fila);
  // Lo que cambia al guardar (historial, última edición) se pinta aquí con la respuesta de la API, sin router.refresh():
  // con Next 15.5 el refresco de la página se quedaba colgado a veces y bloqueaba las navegaciones siguientes.
  const [historial, setHistorial] = useState(historialInicial);
  const [campos, setCampos] = useState<Campos>(() => aCampos(fila));
  const [errores, setErrores] = useState<Record<string, string>>({});
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [propuesta, setPropuesta] = useState<string | null>(null);

  const cambios = useMemo(() => cambiosPieza(guardado as unknown as Record<string, unknown>, vistaDe(campos)), [guardado, campos]);
  const sucio = cambios.length > 0;
  useAvisoAlSalir(sucio && puedeEditar);

  const poner = (k: keyof Campos, v: string | number[]) => {
    setCampos((c) => ({ ...c, [k]: v }));
    setErrores(({ [k]: _quitado, general: _g, ...resto }) => resto);
    setMsg(null);
  };

  function cambiarTipo(t: string) {
    const prop = clasesPropuestas(t);
    setCampos((c) => ({ ...c, tipo: t, clases: prop ?? c.clases }));
    setErrores(({ tipo: _t, clases: _c, ...resto }) => resto);
    setMsg(null);
    setPropuesta(prop ? `Para ${NOMBRE_TIPO[t].toLowerCase()} se propone: ${prop.length ? listaClases(prop) : "todas las clases"}. Puedes cambiarlo.` : null);
  }

  function alternarClase(id: number) {
    poner("clases", campos.clases.includes(id) ? campos.clases.filter((x) => x !== id) : [...campos.clases, id].sort((a, b) => a - b));
    setPropuesta(null);
  }

  // Números para la vista previa: lo que no es válido se queda con el valor guardado.
  const numeros = useMemo(() => {
    const n = {} as Record<ColBonus, number>;
    for (const b of BONUS) {
      const x = entero(campos[b.col]);
      n[b.col] = x !== null && Math.abs(x) <= LIMITE_BONUS ? x : guardado[b.col];
    }
    return n;
  }, [campos, guardado]);
  const nivel = entero(campos.nivel);
  const restringe =
    (campos.clases.length > 0 && (guardado.clases.length === 0 || guardado.clases.some((c) => !campos.clases.includes(c)))) ||
    (nivel !== null && nivel > guardado.nivel);

  async function guardar(e: React.FormEvent) {
    e.preventDefault();
    setMsg(null);
    const { valores, errores: err } = validarPieza(campos);
    if (!valores) {
      setErrores(err);
      setMsg({ ok: false, t: "Revisa los campos marcados." });
      return;
    }
    setOcupado(true);
    try {
      const r = await enviar(`/api/equipo/${guardado.item_id}`, { ...valores, version: guardado.version });
      if (!r.ok) {
        if (r.j.errores) setErrores(r.j.errores);
        setMsg({ ok: false, t: r.j.error || `Error ${r.status}` });
        return;
      }
      if (r.j.fila) {
        setGuardado(r.j.fila);
        setCampos(aCampos(r.j.fila));
      }
      if (r.j.antes && r.j.despues) {
        const entrada: EntradaHistorial = { id: `nuevo-${Date.now()}`, creado: Date.now(), quien: r.j.por || "", cambios: cambiosPieza(r.j.antes, r.j.despues), texto: "" };
        setHistorial((h) => [entrada, ...h]);
      }
      setErrores({});
      setPropuesta(null);
      setMsg({ ok: true, t: r.j.mensaje || "Guardado." });
    } catch {
      setMsg({ ok: false, t: "No se pudo contactar con el panel. Revisa la conexión y vuelve a intentarlo." });
    } finally {
      setOcupado(false);
    }
  }

  function deshacer() {
    setCampos(aCampos(guardado));
    setErrores({});
    setPropuesta(null);
    setMsg(null);
  }

  return (
    <div className="grid gap-x-10 gap-y-10 xl:grid-cols-[minmax(0,1fr)_360px]">
      <form className="tarjeta space-y-7 p-5 sm:p-6" noValidate onSubmit={guardar} aria-label="Editar pieza">
        {!puedeEditar && (
          <p className="rounded-xl border border-border-strong bg-surface-2 px-4 py-3 text-sm text-fg">
            Solo lectura. Para editar hace falta el rol Administrador.
          </p>
        )}
        <fieldset disabled={!puedeEditar || ocupado} className="min-w-0 space-y-8">
          <section aria-labelledby="t-uso" className="space-y-4">
            <h2 id="t-uso" className="seccion-titulo">Quién puede usarlo</h2>
            <div className="grid grid-cols-[minmax(0,1fr)_minmax(0,8rem)] gap-4 sm:grid-cols-[minmax(0,12rem)_minmax(0,8rem)]">
              <div>
                <label htmlFor="tipo" className="ceja mb-2 block">Tipo</label>
                <select id="tipo" className={`campo ${errores.tipo ? "campo-error" : ""}`} value={campos.tipo} onChange={(e) => cambiarTipo(e.target.value)}>
                  <option value="">Sin tipo</option>
                  {TIPOS.map((t) => (
                    <option key={t.id} value={t.id}>{t.nombre}</option>
                  ))}
                </select>
                {errores.tipo && <p className="mt-1.5 text-xs text-danger">{errores.tipo}</p>}
              </div>
              <Numero id="nivel" etiqueta="Nivel mínimo" valor={campos.nivel} error={errores.nivel} min={0} max={NIVEL_MAX} onChange={(v) => poner("nivel", v)} />
            </div>
            <div role="group" aria-labelledby="t-clases" aria-describedby="ayuda-clases">
              <div id="t-clases" className="ceja mb-2">Clases</div>
              <div className="flex flex-wrap gap-2">
                {CLASES.map((c) => (
                  <label key={c.id} className="opcion">
                    <input type="checkbox" checked={campos.clases.includes(c.id)} onChange={() => alternarClase(c.id)} />
                    <svg aria-hidden viewBox="0 0 16 16" className="marca"><path d="M3.5 8.5l3 3 6-7" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" strokeLinejoin="round" /></svg>
                    {c.nombre}
                  </label>
                ))}
              </div>
              <p id="ayuda-clases" className={`mt-1.5 text-xs ${errores.clases ? "text-danger" : "text-fg-faint"}`}>
                {errores.clases || propuesta || "Si no marcas ninguna, la pueden usar todas las clases."}
              </p>
            </div>
            <p className="text-sm text-fg">
              Pueden usarlo: <span className="text-fg-strong">{campos.clases.length ? listaClases(campos.clases) : "todas las clases"}</span>
              {nivel ? <>, desde el nivel <span className="tabular-nums text-fg-strong">{nivel}</span></> : ", sin nivel mínimo"}.
              {restringe && <span className="mt-1 block text-xs text-warn">Quien la lleve puesta y ya no pueda usarla la verá pasar a su mochila.</span>}
            </p>
          </section>

          <section aria-labelledby="t-bonus" className="space-y-4 border-t border-border pt-6">
            <div>
              <h2 id="t-bonus" className="seccion-titulo">Bonus al llevarlo puesto</h2>
              <p className="mt-1 text-xs text-fg-muted">La calidad multiplica los positivos; los negativos se quedan igual.</p>
            </div>
            <div className="grid grid-cols-2 gap-x-4 gap-y-4 sm:grid-cols-4">
              {STATS.map((s) => (
                <Numero key={s.col} id={s.col} etiqueta={s.nombre} valor={campos[s.col]} error={errores[s.col]} min={-LIMITE_BONUS} max={LIMITE_BONUS} onChange={(v) => poner(s.col, v)} />
              ))}
            </div>
          </section>

          <section aria-labelledby="t-pieza" className="space-y-4 border-t border-border pt-6">
            <div>
              <h2 id="t-pieza" className="seccion-titulo">Valor de la pieza</h2>
              <p className="mt-1 text-xs text-fg-muted">Se suma al valor de Tibia de la pieza. La calidad no lo multiplica.</p>
            </div>
            <div className="grid grid-cols-3 gap-x-4 gap-y-4 sm:grid-cols-4">
              {PIEZA.map((s) => {
                const base = guardado[s.base];
                const suma = numeros[s.col];
                return (
                  <Numero
                    key={s.col}
                    id={s.col}
                    etiqueta={s.nombre}
                    valor={campos[s.col]}
                    error={errores[s.col]}
                    min={-LIMITE_BONUS}
                    max={LIMITE_BONUS}
                    onChange={(v) => poner(s.col, v)}
                    ayuda={<>Tibia <span className="tabular-nums">{base}</span>{suma ? <> → <span className="tabular-nums text-fg">{Math.max(0, base + suma)}</span></> : null}</>}
                  />
                );
              })}
            </div>
          </section>

          <section className="border-t border-border pt-6">
            <div className="mb-2 flex items-baseline justify-between gap-3">
              <label htmlFor="notas" className="ceja">Notas internas</label>
              <span className={`tabular-nums text-xs ${largo(campos.notas.trim()) > NOTAS_MAX ? "text-danger" : "text-fg-faint"}`}>{largo(campos.notas.trim())}/{NOTAS_MAX}</span>
            </div>
            <input
              id="notas"
              className={`campo ${errores.notas ? "campo-error" : ""}`}
              value={campos.notas}
              onChange={(e) => poner("notas", e.target.value)}
              placeholder="Por qué tiene estos valores (no lo ve el jugador)"
              aria-invalid={!!errores.notas}
              aria-describedby={errores.notas ? "notas-error" : undefined}
            />
            {errores.notas && <p id="notas-error" className="mt-1.5 text-xs text-danger">{errores.notas}</p>}
          </section>
        </fieldset>

        {puedeEditar && (
          <div className="space-y-3 border-t border-border pt-5">
            {sucio && (
              <div>
                <div className="text-sm font-medium text-fg-strong">Vas a cambiar</div>
                <ul className="mt-1.5 space-y-1 text-sm">
                  {cambios.map((c) => (
                    <li key={c.campo} className="break-words">
                      {c.campo}: <span className="text-fg-muted line-through decoration-fg-faint">{c.antes}</span> <span className="text-fg-faint">→</span>{" "}
                      <span className="text-accent-fg">{c.despues}</span>
                    </li>
                  ))}
                </ul>
              </div>
            )}
            <div className="flex flex-wrap items-center gap-x-3 gap-y-2">
              <button type="submit" className="boton boton-oro" disabled={ocupado || !sucio}>{ocupado ? "Guardando…" : "Guardar cambios"}</button>
              <button type="button" className="boton" disabled={ocupado || !sucio} onClick={deshacer}>Deshacer</button>
              {!sucio && !msg && <span className="text-xs text-fg-faint">Sin cambios pendientes.</span>}
              <Estado msg={msg} />
            </div>
          </div>
        )}
      </form>

      <aside className="min-w-0 space-y-10">
        <VistaCalidades
          nombre={guardado.nombre}
          ranura={guardado.ranura}
          tipo={campos.tipo}
          base={guardado}
          valores={numeros}
          calidades={calidades}
          sucio={sucio}
        />
        <DatosPieza f={guardado} />
      </aside>

      <HistorialPieza entradas={historial} enlaceRegistro={puedeEditar} />
    </div>
  );
}

function DatosPieza({ f }: { f: FilaEquipo }) {
  const base = PIEZA.filter((x) => f[x.base] > 0);
  const datos: [string, React.ReactNode][] = [
    ["Id de Tibia", <span key="i" className="tabular-nums">#{f.item_id}</span>],
    ["Nombre en Tibia", f.nombre],
    ["Ranura", NOMBRE_RANURA[f.ranura] ?? f.ranura],
    [
      "Valores de Tibia",
      base.length ? (
        <span key="b" className="tabular-nums">{base.map((x) => `${x.nombre.toLowerCase()} ${f[x.base]}`).join(" · ")}</span>
      ) : (
        <span key="b" className="text-fg-faint">sin armadura, ataque ni defensa</span>
      ),
    ],
    ["Se consigue en", f.fuente ?? <span key="f" className="text-fg-faint">Hoy no se consigue en el juego</span>],
    [
      "Última edición",
      f.actualizado_por ? (
        <span key="e"><span suppressHydrationWarning>{fechaMs(f.version)}</span><span className="block text-fg-muted">{f.actualizado_por}</span></span>
      ) : (
        <span key="e" className="text-fg-faint">Sin editar desde la semilla</span>
      ),
    ],
  ];
  return (
    <section className="seccion" aria-labelledby="t-datos">
      <h2 id="t-datos" className="seccion-titulo">Datos de la pieza</h2>
      <dl className="mt-3 divide-y divide-border text-sm">
        {datos.map(([k, v]) => (
          <div key={k} className="flex justify-between gap-4 py-2">
            <dt className="shrink-0 text-fg-muted">{k}</dt>
            <dd className="min-w-0 text-right text-fg-strong">{v}</dd>
          </div>
        ))}
      </dl>
      <p className="mt-3 text-xs leading-relaxed text-fg-faint">El nombre, la ranura y los valores de Tibia los escribe el servidor del juego al arrancar.</p>
    </section>
  );
}

function HistorialPieza({ entradas, enlaceRegistro }: { entradas: EntradaHistorial[]; enlaceRegistro: boolean }) {
  return (
    <section className="seccion min-w-0 xl:col-span-2" aria-labelledby="t-historial">
      <h2 id="t-historial" className="seccion-titulo mb-4">Historial de cambios</h2>
      {entradas.length === 0 ? (
        <Vacio titulo="Nadie la ha cambiado desde el panel">Cada vez que se guarde esta pieza quedará aquí quién lo hizo y qué cambió.</Vacio>
      ) : (
        <div className="desplazable">
          <table className="tabla">
            <thead>
              <tr><th>Cuándo y quién</th><th>Cambios</th></tr>
            </thead>
            <tbody>
              {entradas.map((h) => (
                <tr key={h.id}>
                  <td className="whitespace-nowrap text-xs">
                    <div className="text-fg" suppressHydrationWarning>{fechaMs(h.creado)}</div>
                    <div className="text-fg-muted">{h.quien}</div>
                  </td>
                  <td className="text-sm">
                    {h.cambios.length > 0 ? (
                      <ul className="space-y-0.5">
                        {h.cambios.map((c) => (
                          <li key={c.campo}>
                            {c.campo}: <span className="text-fg-muted">{c.antes}</span> <span className="text-fg-faint">→</span> <span className="text-fg-strong">{c.despues}</span>
                          </li>
                        ))}
                      </ul>
                    ) : (
                      <div className="text-fg-muted">{h.texto || "Sin detalle"}</div>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <p className="mt-3 text-xs text-fg-faint">
        Los últimos 50 cambios guardados (otmmo_panel_log). Los intentos rechazados quedan en{" "}
        {enlaceRegistro ? <a href={`${BASE}/registro`} className="text-fg-muted underline-offset-2 hover:underline">Registro</a> : "Registro"}.
      </p>
    </section>
  );
}

function Numero({
  id,
  etiqueta,
  valor,
  error,
  ayuda,
  min,
  max,
  onChange,
}: {
  id: string;
  etiqueta: string;
  valor: string;
  error?: string;
  ayuda?: React.ReactNode;
  min: number;
  max: number;
  onChange: (v: string) => void;
}) {
  const desc = error ? `${id}-error` : ayuda ? `${id}-ayuda` : undefined;
  return (
    <div className="min-w-0">
      <label htmlFor={id} className="ceja mb-2 block truncate">{etiqueta}</label>
      <input
        id={id}
        type="number"
        inputMode="numeric"
        step={1}
        min={min}
        max={max}
        className={`campo tabular-nums ${error ? "campo-error" : valor === "0" ? "text-fg-faint" : ""}`}
        value={valor}
        onChange={(e) => onChange(e.target.value)}
        aria-invalid={!!error}
        aria-describedby={desc}
      />
      {error ? (
        <p id={`${id}-error`} className="mt-1.5 text-xs text-danger">{error}</p>
      ) : ayuda ? (
        <p id={`${id}-ayuda`} className="mt-1.5 text-xs text-fg-faint">{ayuda}</p>
      ) : null}
    </div>
  );
}

/** Lo que da la pieza en el juego sin calidad y con cada calidad, con los multiplicadores y extras actuales. */
function VistaCalidades({
  nombre,
  ranura,
  tipo,
  base,
  valores,
  calidades,
  sucio,
}: {
  nombre: string;
  ranura: string;
  tipo: string;
  base: { base_armadura: number; base_ataque: number; base_defensa: number };
  valores: Record<ColBonus, number>;
  calidades: FilaCalidad[];
  sucio: boolean;
}) {
  const princ = principal({ tipo, ranura, nombre, base_ataque: base.base_ataque, base_armadura: base.base_armadura });
  const filas = [{ c: null, titulo: "Sin calidad", nota: "kit, tienda, crafteo común" }, ...calidades.map((c) => ({ c, titulo: c.nombre, nota: `${factor(c.multiplicador)} · ${conSigno(c.extra)}` }))].map((x) => ({
    ...x,
    e: efecto(valores, base, princ, x.c),
  }));
  const sin = filas[0].e;
  const cols = [
    ...STATS.filter((s) => filas.some((f) => f.e.stats[s.col] !== 0)).map((s) => ({ col: s.col, nombre: s.nombre, pieza: false, base: 0 })),
    ...PIEZA.filter((s) => s.col === princ || base[s.base] > 0 || filas.some((f) => f.e.pieza[s.col] !== base[s.base])).map((s) => ({
      col: s.col,
      nombre: s.nombre,
      pieza: true,
      base: base[s.base],
    })),
  ];
  const valor = (f: (typeof filas)[number], col: (typeof cols)[number]) =>
    col.pieza ? f.e.pieza[col.col as keyof typeof f.e.pieza] : f.e.stats[col.col as keyof typeof f.e.stats];
  const valorSin = (col: (typeof cols)[number]) => (col.pieza ? sin.pieza[col.col as keyof typeof sin.pieza] : sin.stats[col.col as keyof typeof sin.stats]);

  return (
    <section className="seccion" aria-labelledby="t-efecto">
      <div className="flex items-baseline justify-between gap-3">
        <h2 id="t-efecto" className="seccion-titulo">Efecto en el juego</h2>
        {sucio ? <span className="chip chip-aviso">Sin guardar</span> : <span className="text-xs text-fg-faint">Valores guardados</span>}
      </div>
      <p className="mt-1 text-xs leading-relaxed text-fg-muted">Lo que da esta pieza según la calidad con la que sale.</p>
      {cols.length === 0 ? (
        <p className="mt-4 rounded-xl border border-dashed border-border-strong px-4 py-4 text-sm text-fg-muted">
          No da bonus ni tiene armadura, ataque o defensa: la calidad no le cambia nada.
        </p>
      ) : (
        <div className="desplazable mt-3">
          <table className="tabla">
            <thead>
              <tr>
                <th>Calidad</th>
                {cols.map((c) => (
                  <th key={c.col} className="text-right">{c.nombre}</th>
                ))}
              </tr>
            </thead>
            <tbody>
              {filas.map((f) => (
                <tr key={f.titulo}>
                  <td>
                    <div className={f.c ? "text-fg-strong" : "text-fg-muted"}>{mayuscula(f.titulo)}</div>
                    <div className="text-[11px] text-fg-faint">{f.nota}</div>
                  </td>
                  {cols.map((c) => {
                    const v = valor(f, c);
                    const distinto = f.c && v !== valorSin(c);
                    return (
                      <td key={c.col} className={`tabular-nums text-right ${distinto ? "text-accent-fg" : v < 0 ? "text-danger" : "text-fg"}`}>
                        {c.pieza ? v : conSigno(v)}
                      </td>
                    );
                  })}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      <p className="mt-3 text-xs leading-relaxed text-fg-faint">
        {princ
          ? `El extra de la calidad se suma ${princ === "ataque" ? "al ataque" : `a la ${princ}`} de la pieza.`
          : "Esta pieza no tiene armadura, ataque ni defensa propios: el extra de la calidad no le suma nada."}{" "}
        Deducido del objeto de Tibia; el juego usa su tipo de arma.
      </p>
    </section>
  );
}

// ---------------------------------------------------------------------------------------------------------------
// Calidades de los drops

type CamposCalidad = { id: number; nombre: string; probabilidad: string; multiplicador: string; extra: string };
const aCamposCal = (l: FilaCalidad[]): CamposCalidad[] =>
  l.map((c) => ({ id: c.id, nombre: c.nombre, probabilidad: String(c.probabilidad), multiplicador: String(c.multiplicador), extra: String(c.extra) }));

export function EditorCalidades({ calidades, puedeEditar }: { calidades: FilaCalidad[]; puedeEditar: boolean }) {
  const [guardado, setGuardado] = useState(calidades);
  const [campos, setCampos] = useState(() => aCamposCal(calidades));
  const [errores, setErrores] = useState<Record<string, string>>({});
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [ocupado, setOcupado] = useState(false);

  const cambios = useMemo(() => {
    const out: string[] = [];
    for (const c of campos) {
      const g = guardado.find((x) => x.id === c.id);
      if (!g) continue;
      const partes: string[] = [];
      if (c.nombre.trim() !== g.nombre) partes.push(`nombre «${g.nombre}» → «${c.nombre.trim()}»`);
      if (entero(c.probabilidad) !== g.probabilidad) partes.push(`al caer ${g.probabilidad} % → ${c.probabilidad || "?"} %`);
      if (entero(c.multiplicador) !== g.multiplicador) partes.push(`bonus ${g.multiplicador} % → ${c.multiplicador || "?"} %`);
      if (entero(c.extra) !== g.extra) partes.push(`extra ${conSigno(g.extra)} → ${c.extra ? conSigno(entero(c.extra) ?? 0) : "?"}`);
      if (partes.length) out.push(`${mayuscula(g.nombre)}: ${partes.join(", ")}`);
    }
    return out;
  }, [campos, guardado]);
  const sucio = cambios.length > 0;
  useAvisoAlSalir(sucio && puedeEditar);

  const probs = campos.map((c) => entero(c.probabilidad) ?? 0);
  const suma = probs.reduce((a, b) => a + b, 0);
  // «+1, +1 y +2»: el mismo redondeo que el juego (equipo.lua, bonusDe), con lo que hay escrito en el formulario.
  const ejemplo = (x: number) => {
    const t = campos.map((c) => (
      <span key={c.id} className="tabular-nums text-fg">
        {conSigno(Math.floor((x * (entero(c.multiplicador) ?? 100) + 50) / 100))}
      </span>
    ));
    return t.flatMap((e, i) => (i === 0 ? [e] : [i === t.length - 1 ? " y " : ", ", e]));
  };

  function poner(i: number, k: keyof CamposCalidad, v: string) {
    setCampos((l) => l.map((c, j) => (j === i ? { ...c, [k]: v } : c)));
    setErrores(({ [`${campos[i].id}.${k}`]: _q, general: _g, ...resto }) => resto);
    setMsg(null);
  }

  async function guardar(e: React.FormEvent) {
    e.preventDefault();
    setMsg(null);
    const { valores, errores: err } = validarCalidades(campos, guardado.map((c) => c.id));
    if (!valores) {
      setErrores(err);
      setMsg({ ok: false, t: err.general || "Revisa los campos marcados." });
      return;
    }
    setOcupado(true);
    try {
      const r = await enviar("/api/equipo/calidades", { calidades: valores, version: Math.max(0, ...guardado.map((c) => c.version)) });
      if (!r.ok) {
        if (r.j.errores) setErrores(r.j.errores);
        setMsg({ ok: false, t: r.j.error || `Error ${r.status}` });
        return;
      }
      // La respuesta trae las calidades ya guardadas (con su versión nueva y quién las editó): no hace falta refrescar
      // la página (que además pisaría lo que se esté escribiendo si llegara tarde).
      if (r.j.calidades) {
        setGuardado(r.j.calidades);
        setCampos(aCamposCal(r.j.calidades));
      }
      setErrores({});
      setMsg({ ok: true, t: r.j.mensaje || "Guardado." });
    } catch {
      setMsg({ ok: false, t: "No se pudo contactar con el panel. Revisa la conexión y vuelve a intentarlo." });
    } finally {
      setOcupado(false);
    }
  }

  const cab = "grid grid-cols-[minmax(0,1fr)_4.75rem_4.75rem_4.25rem] items-start gap-2 sm:grid-cols-[minmax(0,1fr)_5.5rem_5.5rem_5rem]";
  const ultima = guardado.reduce((a, c) => (c.version > a.version ? c : a), guardado[0]);
  return (
    <form noValidate onSubmit={guardar} aria-labelledby="t-calidades">
      <div className="mb-3 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1">
        <h2 id="t-calidades" className="seccion-titulo">Calidad de los drops</h2>
        <span className="text-xs text-fg-faint" suppressHydrationWarning>
          {ultima?.actualizado_por ? <>Editado {fechaMs(ultima.version)} por {ultima.actualizado_por}</> : "Valores iniciales"}
        </span>
      </div>
      <div className={`${cab} border-b border-border pb-2 text-[11px] uppercase tracking-[0.1em] text-fg-faint`} aria-hidden>
        <span>Calidad</span>
        <span className="text-right">Al caer</span>
        <span className="text-right">Bonus</span>
        <span className="text-right">Extra</span>
      </div>
      <fieldset disabled={!puedeEditar || ocupado} className="min-w-0">
        <legend className="sr-only">Nombre, probabilidad al caer, multiplicador de bonus y extra de cada calidad</legend>
        {campos.map((c, i) => {
          const e = (k: string) => errores[`${c.id}.${k}`];
          const errs = ["nombre", "probabilidad", "multiplicador", "extra"].map(e).filter(Boolean);
          return (
            <div key={c.id} className="border-b border-border py-2 last:border-b-0">
              <div className={cab}>
                {puedeEditar ? (
                  <>
                    <input aria-label={`Nombre de la calidad ${c.id}`} className={`campo campo-chico ${e("nombre") ? "campo-error" : ""}`} value={c.nombre} maxLength={20} onChange={(ev) => poner(i, "nombre", ev.target.value)} />
                    <ConSufijo sufijo="%" etiqueta={`Probabilidad al caer de ${c.nombre}`} valor={c.probabilidad} error={!!e("probabilidad")} onChange={(v) => poner(i, "probabilidad", v)} />
                    <ConSufijo sufijo="%" etiqueta={`Multiplicador de bonus de ${c.nombre}`} valor={c.multiplicador} error={!!e("multiplicador")} onChange={(v) => poner(i, "multiplicador", v)} />
                    <ConSufijo sufijo="" etiqueta={`Extra a la pieza de ${c.nombre}`} valor={c.extra} error={!!e("extra")} onChange={(v) => poner(i, "extra", v)} />
                  </>
                ) : (
                  <>
                    <span className="py-1 text-sm text-fg-strong">{mayuscula(c.nombre)}</span>
                    <span className="tabular-nums py-1 text-right text-sm">{c.probabilidad} %</span>
                    <span className="tabular-nums py-1 text-right text-sm">{factor(Number(c.multiplicador))}</span>
                    <span className="tabular-nums py-1 text-right text-sm">{conSigno(Number(c.extra))}</span>
                  </>
                )}
              </div>
              {errs.length > 0 && <p className="mt-1 text-xs text-danger">{errs.join(" ")}</p>}
              {puedeEditar && suma > 0 && suma !== 100 && (
                <p className="tabular-nums mt-1 text-[11px] text-fg-faint">en la práctica {porcentaje((probs[i] / suma) * 100, 1)}</p>
              )}
            </div>
          );
        })}
      </fieldset>
      <div className="mt-3 space-y-1.5 text-xs leading-relaxed text-fg-muted">
        <p>
          {suma === 100 ? (
            <>Las probabilidades suman 100 %.</>
          ) : (
            <span className="text-warn">Las probabilidades suman {suma} %: en el juego se reparten en proporción.</span>
          )}{" "}
          Solo cuentan en los dungeons; el crafteo usa las suyas, según el nivel de la profesión.
        </p>
        <p>
          «Bonus» multiplica los bonus positivos de la pieza y redondea al entero más cercano: con estos valores, un{" "}
          <span className="tabular-nums">+1</span> queda en {ejemplo(1)}, y un <span className="tabular-nums">+10</span> en {ejemplo(10)}. «Extra»
          se suma a su armadura, ataque o defensa.
        </p>
        <p className="text-fg-faint">El nombre se graba en el objeto al caer o fabricarse: cambiarlo no renombra los que ya existen.</p>
      </div>
      {puedeEditar && (
        <div className="mt-4 space-y-2">
          {sucio && (
            <ul className="space-y-1 text-sm">
              {cambios.map((c) => (
                <li key={c} className="text-fg">{c}</li>
              ))}
            </ul>
          )}
          <div className="flex flex-wrap items-center gap-x-3 gap-y-2">
            <button type="submit" className="boton boton-oro" disabled={ocupado || !sucio}>{ocupado ? "Guardando…" : "Guardar calidades"}</button>
            {sucio && (
              <button type="button" className="boton" disabled={ocupado} onClick={() => { setCampos(aCamposCal(guardado)); setErrores({}); setMsg(null); }}>
                Deshacer
              </button>
            )}
            <Estado msg={msg} />
          </div>
        </div>
      )}
    </form>
  );
}

function ConSufijo({ sufijo, etiqueta, valor, error, onChange }: { sufijo: string; etiqueta: string; valor: string; error: boolean; onChange: (v: string) => void }) {
  return (
    <div className="relative">
      <input
        type="number"
        inputMode="numeric"
        step={1}
        aria-label={etiqueta}
        aria-invalid={error}
        className={`campo campo-chico tabular-nums text-right ${sufijo ? "pr-6" : ""} ${error ? "campo-error" : ""}`}
        value={valor}
        onChange={(e) => onChange(e.target.value)}
      />
      {sufijo && <span aria-hidden className="pointer-events-none absolute inset-y-0 right-2 flex items-center text-xs text-fg-faint">{sufijo}</span>}
    </div>
  );
}
