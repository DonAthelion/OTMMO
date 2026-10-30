import { exigirPagina } from "@/lib/guard";
import {
  CALIDAD,
  CLASES,
  FUENTES,
  NOMBRE_FUENTE,
  NOMBRE_RANURA,
  RANURAS,
  TRAMOS,
  auditoriaAntes,
  consultaBotin,
  cuentaDesbalances,
  desbalancesDe,
  dungeonsDe,
  escalera,
  filasBotin,
  leerFiltroBotin,
  nombreClases,
  type Fuente,
} from "@/lib/botin";
import { Cabecera, Vacio } from "@/components/ui";
import { FiltrosBotin } from "@/components/FiltrosBotin";

export const dynamic = "force-dynamic";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const num = (x: number) => x.toLocaleString("es-MX", { maximumFractionDigits: 1 });
const CORTO: Record<string, string> = { cabeza: "Cab", cuerpo: "Cue", piernas: "Pier", pies: "Pies", arma: "Arma", escudo: "Esc", collar: "Col", anillo: "Ani" };
const GRAVEDAD = { alta: { chip: "chip-mal", texto: "Alta" }, media: { chip: "chip-aviso", texto: "Media" }, baja: { chip: "", texto: "Baja" } };

/** Cómo se consigue, en una línea: probabilidad por vuelta, a elegir, fabricado, precio. */
function Obtencion({ x }: { x: Fuente }) {
  if (x.tipo === "dungeon" || x.tipo === "heroica" || x.tipo === "raid")
    return <><span className="tabular-nums text-fg-strong">{num(x.prob ?? 0)} %</span> <span className="text-fg-faint">por vuelta</span></>;
  if (x.tipo === "monstruo") return <><span className="tabular-nums text-fg-strong">{num(x.prob ?? 0)} %</span> <span className="text-fg-faint">por muerte</span></>;
  if (x.tipo === "mision") return <span className="text-fg">{x.detalle}</span>;
  if (x.tipo === "crafteo") return <span className="text-fg">Fabricado</span>;
  if (x.tipo === "aurelia") return <span className="text-fg">{x.precio} emblemas</span>;
  return <span className="text-fg">Seguro</span>;
}

function Marca({ estado }: { estado: "si" | "otra" | "nadie" | "no" }) {
  if (estado === "si") return <span aria-hidden className="block h-2.5 w-2.5 rounded-[3px] bg-accent" />;
  if (estado === "otra") return <span aria-hidden className="block h-2.5 w-2.5 rounded-[3px] border border-warn" />;
  if (estado === "nadie") return <span aria-hidden className="block h-2.5 w-2.5 rounded-full bg-danger" />;
  return <span aria-hidden className="block h-px w-2.5 bg-[var(--border-strong)]" />;
}

function Calidades({ c }: { c: Record<string, number> }) {
  const l = Object.entries(c).filter(([, v]) => v > 0).sort(([a], [b]) => Number(a) - Number(b));
  if (l.length === 1) return <span className="text-fg">{CALIDAD[l[0][0]]}</span>;
  return (
    <span className="whitespace-nowrap tabular-nums text-fg" title={l.map(([k, v]) => `${CALIDAD[k]} ${v} %`).join(" · ")}>
      {l.map(([, v]) => Math.round(v)).join(" / ")} <span className="text-fg-faint">%</span>
    </span>
  );
}

export default async function Botin({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  await exigirPagina("viewer");
  const f = leerFiltroBotin(await searchParams);
  const t = TRAMOS.find((x) => x.id === f.tramo)!;
  const esc = escalera(f.tramo);
  const des = desbalancesDe(f.tramo);
  const antes = auditoriaAntes(f.tramo);
  const dgs = dungeonsDe(f.tramo);
  const cuentas = cuentaDesbalances();
  const { filas, total } = filasBotin(f);
  const filtrado = !!(f.ranura || f.clase || f.fuente || f.q || f.desbalance);
  const enlace = (extra: Partial<typeof f>) => `${BASE}/botin?${consultaBotin({ ...f, ...extra })}`;

  // Escalera: ¿la dungeon da el mejor rating medio del tramo frente a misiones y crafteo?
  const medio = (id: string) => esc.find((e) => e.id === id)?.medio;
  const dun = medio("dungeon");
  const rivales = esc.filter((e) => e.id === "mision" || e.id === "crafteo");
  const escaleraOk = dun !== undefined && rivales.every((r) => r.medio < dun);
  const tope = Math.max(...esc.map((e) => e.max), 1);

  // Cobertura de la dungeon del tramo: qué ranuras da a cada clase.
  const todas = filasBotin({ ...f, ranura: "", clase: 0, fuente: "", q: "", desbalance: false }).filas;
  const cubre = (clase: number, ranura: string, tipos: string[]) =>
    todas.some((r) => r.o.ranura === ranura && r.o.clases.includes(clase) && r.fuentes.some((x) => tipos.includes(x.tipo)));
  const principal = f.tramo === "110" ? ["heroica"] : f.tramo === "120" ? ["raid"] : ["dungeon"];
  const ranurasClase = (c: number) => RANURAS.filter((r) => r !== "escudo" || c === 4);
  const huecos = CLASES.reduce((n, c) => n + ranurasClase(c.id).filter((r) => !cubre(c.id, r, principal)).length, 0);

  return (
    <>
      <Cabecera ceja="Juego" titulo="Botín por tramo" />
      <p className="-mt-2 mb-6 max-w-[70ch] text-[15px] leading-relaxed text-fg">
        Qué objeto da quién y dónde en cada tramo de nivel, con su rating (índice de objeto × calidad) y su probabilidad. La
        dungeon del tramo debe ser la fuente principal: el mejor rating y todas las ranuras para las 7 clases.
      </p>

      <nav aria-label="Tramos" className="desplazable -mx-1 mb-8">
        <ul className="flex min-w-max gap-1 px-1">
          {TRAMOS.map((x) => {
            const c = cuentas[x.id];
            const activo = x.id === f.tramo;
            return (
              <li key={x.id}>
                <a
                  href={`${BASE}/botin?${consultaBotin({ tramo: x.id })}`}
                  aria-current={activo ? "page" : undefined}
                  title={x.region}
                  className={`flex min-w-[4.5rem] flex-col rounded-lg px-3 py-2 text-sm transition-colors duration-150 ${
                    activo ? "bg-accent-soft text-accent-fg" : "text-fg-muted hover:bg-surface-2 hover:text-fg-strong"
                  }`}
                >
                  <span className="font-medium tabular-nums">{x.id}</span>
                  <span className={`text-[11px] ${c.alta ? "text-danger" : c.media ? "text-warn" : "text-fg-faint"}`}>
                    {c.alta + c.media ? `${c.alta + c.media} aviso${c.alta + c.media === 1 ? "" : "s"}` : "en orden"}
                  </span>
                </a>
              </li>
            );
          })}
        </ul>
      </nav>

      <div className="grid gap-x-12 gap-y-10 xl:grid-cols-[minmax(0,1fr)_minmax(0,25rem)]">
        <section aria-labelledby="t-escalera" className="min-w-0">
          <div className="flex flex-wrap items-baseline justify-between gap-x-6 gap-y-1">
            <h2 id="t-escalera" className="seccion-titulo">{t.region} · nivel {t.id}</h2>
            <span className="text-sm text-fg-muted">
              {dgs.length ? dgs.map((d) => `${d.nombre} (${d.nivel[0]}-${d.nivel[1]}, ${d.jefes.reduce((n, j) => n + j.piezas, 0)} piezas por vuelta)`).join(" · ") : "Sin dungeon normal"}
            </span>
          </div>
          <p className={`mt-2 text-sm ${escaleraOk || dun === undefined ? "text-fg" : "text-danger"}`}>
            {dun === undefined
              ? f.tramo === "110"
                ? "Sin dungeon normal: las heroicas son la fuente principal; Aurelia y el crafteo del Crisol, las otras dos vías a la raid."
                : "Sin dungeon normal: la raid es la única fuente de equipo de índice 120."
              : escaleraOk
                ? `La dungeon da el mejor rating medio del tramo (${num(dun)})${huecos ? `, con ${huecos} ranuras sin cubrir` : " y cubre todas las ranuras de las 7 clases"}.`
                : `La dungeon (${num(dun)}) no da el mejor rating medio: ${rivales.filter((r) => r.medio >= dun).map((r) => `${r.nombre.toLowerCase()} ${num(r.medio)}`).join(", ")}.`}
          </p>

          <table className="mt-5 w-full text-sm">
            <caption className="sr-only">Rating por fuente: rango de mínimo a máximo y rating medio de la mejor pieza</caption>
            <thead>
              <tr className="text-left text-xs text-fg-faint">
                <th className="pb-2 font-normal">Fuente</th>
                <th className="pb-2 font-normal">Rating</th>
                <th className="w-16 pb-2 pl-4 text-right font-normal">Medio</th>
                <th className="w-16 pb-2 pl-4 text-right font-normal">Objetos</th>
              </tr>
            </thead>
            <tbody>
              {esc.map((e) => {
                const fuerte = e.id === "dungeon" || (e.id === "heroica" && f.tramo === "110") || e.id === "raid";
                return (
                  <tr key={e.id}>
                    <td className="py-1.5 pr-4 align-middle whitespace-nowrap">
                      <a href={enlace({ fuente: e.id })} className={`hover:underline ${fuerte ? "font-medium text-fg-strong" : "text-fg"}`}>{e.nombre}</a>
                      <div className="text-[11px] text-fg-faint">{e.papel}</div>
                    </td>
                    <td className="w-full py-1.5 align-middle">
                      <div className="relative h-2 rounded-full bg-surface-2" aria-hidden>
                        <div
                          className={`absolute inset-y-0 rounded-full ${fuerte ? "bg-accent/45" : "bg-[var(--border-strong)]"}`}
                          style={{ left: `${(e.min / tope) * 100}%`, width: `${Math.max(((e.max - e.min) / tope) * 100, 1)}%` }}
                        />
                        <div
                          className={`absolute -top-1 h-4 w-[3px] rounded-full ${fuerte ? "bg-accent" : "bg-fg-muted"}`}
                          style={{ left: `calc(${(e.medio / tope) * 100}% - 1px)` }}
                        />
                      </div>
                      <div className="mt-1 flex justify-between text-[11px] tabular-nums text-fg-faint">
                        <span>{e.min}</span>
                        <span>{e.max}</span>
                      </div>
                    </td>
                    <td className={`py-1.5 pl-4 text-right align-middle tabular-nums ${fuerte ? "font-semibold text-accent-fg" : "text-fg-strong"}`}>{num(e.medio)}</td>
                    <td className="py-1.5 pl-4 text-right align-middle tabular-nums text-fg-muted">{e.objetos}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </section>

        <section aria-labelledby="t-cobertura" className="min-w-0">
          <h2 id="t-cobertura" className="seccion-titulo">Qué da la {principal[0] === "dungeon" ? "dungeon" : principal[0] === "heroica" ? "heroica" : "raid"} a cada clase</h2>
          <div className="desplazable mt-4">
            <table className="text-xs">
              <thead>
                <tr>
                  <th className="pb-2 pr-3 text-left font-normal text-fg-faint"><span className="sr-only">Clase</span></th>
                  {RANURAS.map((r) => (
                    <th key={r} className="px-1 pb-2 text-center font-normal text-fg-faint">
                      <abbr title={NOMBRE_RANURA[r]} className="no-underline">{CORTO[r]}</abbr>
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {CLASES.map((c) => (
                  <tr key={c.id}>
                    <th scope="row" className="py-1 pr-3 text-left font-normal">
                      <a href={enlace({ clase: c.id })} className="text-fg hover:underline">{c.nombre}</a>
                    </th>
                    {RANURAS.map((r) => {
                      const aplica = r !== "escudo" || c.id === 4;
                      const si = aplica && cubre(c.id, r, principal);
                      const otra = aplica && !si && cubre(c.id, r, FUENTES.map((x) => x.id));
                      return (
                        <td key={r} className="px-1 py-1 text-center">
                          <a
                            href={enlace({ clase: c.id, ranura: r })}
                            title={`${c.nombre} · ${NOMBRE_RANURA[r]}: ${!aplica ? "no usa" : si ? "la da" : otra ? "solo en otras fuentes" : "nadie la da"}`}
                            className="inline-flex h-7 w-7 items-center justify-center rounded-md hover:bg-surface-2"
                          >
                            <Marca estado={!aplica ? "no" : si ? "si" : otra ? "otra" : "nadie"} />
                            <span className="sr-only">{!aplica ? "no usa" : si ? "la da" : otra ? "solo en otras fuentes" : "nadie la da"}</span>
                          </a>
                        </td>
                      );
                    })}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          <p className="mt-3 text-xs leading-relaxed text-fg-muted">
            <span className="inline-flex items-center gap-1.5"><Marca estado="si" /> la da</span>
            <span className="ml-3 inline-flex items-center gap-1.5"><Marca estado="otra" /> solo en otras fuentes</span>
            <span className="ml-3 inline-flex items-center gap-1.5"><Marca estado="nadie" /> nadie</span>
            <span className="ml-3 text-fg-faint">El escudo solo lo usa el Guardián.</span>
          </p>
        </section>
      </div>

      <section aria-labelledby="t-desbalances" className="seccion mt-10">
        <h2 id="t-desbalances" className="seccion-titulo">Desbalances del tramo</h2>
        {des.length ? (
          <ul className="mt-3 space-y-2">
            {des.map((d, i) => (
              <li key={i} className="flex gap-3 text-sm leading-relaxed">
                <span className={`chip ${GRAVEDAD[d.gravedad].chip} mt-0.5 h-fit shrink-0`}>{GRAVEDAD[d.gravedad].texto}</span>
                <span className="text-fg">
                  {d.texto}
                  {d.items.length > 0 && (
                    <> <a href={enlace({ desbalance: true, ranura: "", clase: 0, fuente: "", q: "" })} className="text-accent-fg hover:underline">Ver objetos</a></>
                  )}
                </span>
              </li>
            ))}
          </ul>
        ) : (
          <p className="mt-2 text-sm text-fg-muted">Ninguno: la escalera se cumple en este tramo.</p>
        )}
        {antes.length > 0 && (
          <details className="mt-4 text-sm">
            <summary className="cursor-pointer text-fg-muted hover:text-fg-strong">
              Auditoría del 30-oct, antes del balance: {antes.length} en este tramo ({antes.filter((d) => d.gravedad === "alta").length} de gravedad alta)
            </summary>
            <ul className="mt-3 space-y-2 border-l border-border pl-4">
              {antes.map((d, i) => (
                <li key={i} className="flex gap-3 leading-relaxed">
                  <span className={`chip ${GRAVEDAD[d.gravedad].chip} mt-0.5 h-fit shrink-0`}>{GRAVEDAD[d.gravedad].texto}</span>
                  <span className="text-fg-muted">{d.texto}</span>
                </li>
              ))}
            </ul>
          </details>
        )}
      </section>

      <section aria-labelledby="t-objetos" className="mt-10">
        <h2 id="t-objetos" className="sr-only">Objetos</h2>
        <FiltrosBotin
          tramo={f.tramo}
          valores={{ ranura: f.ranura, clase: f.clase ? String(f.clase) : "", fuente: f.fuente, q: f.q, desbalance: f.desbalance }}
          ranuras={RANURAS.map((r) => ({ valor: r, texto: NOMBRE_RANURA[r] }))}
          clases={CLASES.map((c) => ({ valor: String(c.id), texto: c.nombre }))}
          fuentes={FUENTES.filter((x) => esc.some((e) => e.id === x.id)).map((x) => ({ valor: x.id, texto: x.nombre }))}
        />
        <div className="mb-3 mt-5 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 text-sm">
          <p className="text-fg-muted">
            <span className="tabular-nums text-fg-strong">{filas.length}</span> {filas.length === 1 ? "objeto" : "objetos"}
            {filtrado && <span className="text-fg-faint"> de {total} en el tramo</span>} · ordenados por rating medio
          </p>
          {filtrado && <a href={`${BASE}/botin?${consultaBotin({ tramo: f.tramo })}`} className="text-accent-fg underline-offset-2 hover:underline">Quitar filtros</a>}
        </div>

        <ul className="space-y-3 md:hidden">
          {filas.map(({ o, fuentes, mejor, desbalances }) => (
            <li key={o.id} className="tarjeta p-4">
              <div className="flex items-start gap-3">
                <span className="grid h-10 w-10 shrink-0 place-items-center rounded-lg bg-[var(--bg-inset)]">
                  {/* eslint-disable-next-line @next/next/no-img-element */}
                  <img src={`${BASE}/api/botin/icono/${o.id}`} alt="" width={32} height={32} loading="lazy" style={{ imageRendering: "pixelated" }} />
                </span>
                <div className="min-w-0 flex-1">
                  <div className="flex items-baseline justify-between gap-3">
                    <span className="font-medium text-fg-strong">{o.nombre}</span>
                    <span className="tabular-nums font-semibold text-fg-strong">{num(mejor.ratingMedio)}</span>
                  </div>
                  <div className="text-xs text-fg-muted">
                    {NOMBRE_RANURA[o.ranura] ?? o.ranura} · nivel {o.nivel} · {nombreClases(o.clases)}
                  </div>
                </div>
              </div>
              {desbalances.map((d, i) => (
                <p key={i} className={`mt-2 text-xs leading-snug ${d.gravedad === "alta" ? "text-danger" : d.gravedad === "media" ? "text-warn" : "text-fg-muted"}`}>{d.texto}</p>
              ))}
              <ul className="mt-3 space-y-1.5">
                {fuentes.map((x, i) => (
                  <li key={i} className="text-xs leading-snug">
                    <span className={`chip mr-2 ${x.tipo === "dungeon" || x.tipo === "heroica" || x.tipo === "raid" ? "chip-oro" : ""}`}>{NOMBRE_FUENTE[x.tipo]}</span>
                    <span className="text-fg-strong">{x.tipo === "crafteo" ? `${x.profesion} ${x.oficio}` : x.donde}</span>{" "}
                    <Obtencion x={x} />
                  </li>
                ))}
              </ul>
            </li>
          ))}
          {filas.length === 0 && <Vacio titulo="Ningún objeto con estos filtros">Prueba con otra ranura o fuente.</Vacio>}
        </ul>

        <div className="tarjeta hidden p-1 sm:p-2 md:block">
          <div className="desplazable">
            <table className="tabla tabla-filas">
              <thead>
                <tr>
                  <th>Objeto</th>
                  <th>Ranura</th>
                  <th>Clases</th>
                  <th className="text-right">Nivel</th>
                  <th className="text-right">Rating</th>
                  <th>Calidad</th>
                  <th>Dónde se obtiene</th>
                </tr>
              </thead>
              <tbody>
                {filas.map(({ o, fuentes, mejor, desbalances }) => (
                  <tr key={o.id}>
                    <td className="min-w-[13rem]">
                      <div className="flex items-start gap-3">
                        <span className="grid h-10 w-10 shrink-0 place-items-center rounded-lg bg-[var(--bg-inset)]">
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img src={`${BASE}/api/botin/icono/${o.id}`} alt="" width={32} height={32} loading="lazy" style={{ imageRendering: "pixelated" }} />
                        </span>
                        <div className="min-w-0">
                          <div className="font-medium text-fg-strong">{o.nombre}</div>
                          <div className="text-[11px] text-fg-faint">
                            <span className="tabular-nums">#{o.id}</span> · {o.tibia}
                          </div>
                          {desbalances.map((d, i) => (
                            <div key={i} className={`mt-1 max-w-[18rem] text-xs leading-snug ${d.gravedad === "alta" ? "text-danger" : d.gravedad === "media" ? "text-warn" : "text-fg-muted"}`} title={d.texto}>
                              {d.gravedad === "alta" ? "Desbalance" : "Aviso"}: {d.texto.length > 90 ? d.texto.slice(0, 88) + "…" : d.texto}
                            </div>
                          ))}
                        </div>
                      </div>
                    </td>
                    <td className="whitespace-nowrap">{NOMBRE_RANURA[o.ranura] ?? o.ranura}</td>
                    <td className="min-w-[7rem] text-xs leading-relaxed">{nombreClases(o.clases)}</td>
                    <td className="text-right tabular-nums text-fg-strong">{o.nivel}{o.indice !== o.nivel && <div className="text-[11px] text-fg-faint">índice {o.indice}</div>}</td>
                    <td className="whitespace-nowrap text-right">
                      <div className="tabular-nums font-semibold text-fg-strong">{num(mejor.ratingMedio)}</div>
                      <div className="text-[11px] tabular-nums text-fg-faint">{mejor.ratingMin}–{mejor.ratingMax}</div>
                    </td>
                    <td className="text-xs"><Calidades c={mejor.calidades} /></td>
                    <td className="min-w-[20rem]">
                      <ul className="space-y-1.5">
                        {fuentes.map((x, i) => (
                          <li key={i} className="text-xs leading-snug">
                            <div className="flex flex-wrap items-baseline gap-x-2">
                              <span className={`chip ${x.tipo === "dungeon" || x.tipo === "heroica" || x.tipo === "raid" ? "chip-oro" : ""}`}>{NOMBRE_FUENTE[x.tipo]}</span>
                              <span className="text-fg-strong">{x.tipo === "crafteo" ? `${x.profesion} ${x.oficio}` : x.donde}</span>
                              <span><Obtencion x={x} /></span>
                            </div>
                            <div className="mt-0.5 text-fg-faint">
                              {x.tipo === "crafteo" ? `Receta «${x.donde}»` : [x.tipo === "mision" ? "" : x.detalle, x.region !== t.region ? x.region : ""].filter(Boolean).join(" · ")}
                              {fuentes.length > 1 && x !== mejor && x.ratingMedio !== mejor.ratingMedio && <> · rating {num(x.ratingMedio)}</>}
                            </div>
                          </li>
                        ))}
                      </ul>
                    </td>
                  </tr>
                ))}
                {filas.length === 0 && (
                  <tr>
                    <td colSpan={7} className="p-4">
                      <Vacio titulo="Ningún objeto con estos filtros">
                        Prueba con otra ranura o fuente, o quita «Solo con desbalance». Cada tramo lista lo que se consigue en él, no lo
                        que se puede equipar.
                      </Vacio>
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
        <p className="mt-3 max-w-[90ch] text-xs leading-relaxed text-fg-faint">
          Datos de scripts/generar-botin.py (los scripts del servidor, no la base: lo editado a mano en Equipo no se ve aquí).
          Probabilidad por vuelta: simulación del reparto a dados con un grupo de 4 de clases al azar; el arma del Bardo y del
          Gunslinger, para uno de esa rama. Calidad de dungeon: poco común / rara / épica.
        </p>
      </section>
    </>
  );
}
