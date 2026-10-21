import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { buscarEquipo, calidades as leerCalidades } from "@/lib/equipo";
import {
  BONUS,
  NOMBRE_RANURA,
  NOMBRE_TIPO,
  PIEZA,
  POR_PAGINA,
  TIPOS,
  conSigno,
  consultaDe,
  leerFiltro,
  listaClases,
  type FilaEquipo,
} from "@/lib/equipo-reglas";
import { Cabecera, Vacio, fechaMs } from "@/components/ui";
import { EditorCalidades, FiltrosEquipo } from "@/components/Equipo";

export const dynamic = "force-dynamic";

const n = (x: number) => x.toLocaleString("es-MX");
// Enlaces que cambian la consulta de esta misma lista: <a> normal y no <Link> (ver FiltrosEquipo en components/Equipo.tsx).
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const ABREV: Record<string, string> = { base_armadura: "arm", base_ataque: "atq", base_defensa: "def" };
const ORDEN_BASE = ["armadura", "ataque", "defensa"] as const;

function Bonus({ f }: { f: FilaEquipo }) {
  const lista = BONUS.filter((b) => f[b.col] !== 0);
  if (!lista.length) return <span className="text-fg-faint">sin bonus</span>;
  return (
    <div className="flex max-w-[16rem] flex-wrap gap-x-3 gap-y-0.5">
      {lista.map((b) => (
        <span key={b.col} className="whitespace-nowrap">
          <span className={`tabular-nums ${f[b.col] < 0 ? "text-danger" : "text-fg-strong"}`}>{conSigno(f[b.col])}</span>{" "}
          <span className="text-fg-muted">{b.nombre.toLowerCase()}</span>
        </span>
      ))}
    </div>
  );
}

function Base({ f }: { f: FilaEquipo }) {
  const lista = ORDEN_BASE.map((c) => PIEZA.find((p) => p.col === c)!).filter((p) => f[p.base] > 0);
  if (!lista.length) return null;
  return (
    <span className="whitespace-nowrap">
      {lista.map((p, i) => (
        <span key={p.col}>
          {i > 0 && " "}
          <span className="text-fg-faint">{ABREV[p.base]}</span> <span className="tabular-nums">{f[p.base]}</span>
        </span>
      ))}
    </span>
  );
}

export default async function Equipo({ searchParams }: { searchParams: Promise<Record<string, string | string[] | undefined>> }) {
  const u = await exigirPagina("viewer");
  const f = leerFiltro(await searchParams);
  const [r, cal] = await Promise.all([buscarEquipo(f), leerCalidades()]);
  const admin = puede(u.rol, "admin");
  const qs = consultaDe({ ...f, p: r.pagina });
  const enlace = (p: number) => {
    const q = consultaDe(f, p);
    return `${BASE}/equipo${q ? `?${q}` : ""}`;
  };
  const desde = r.total ? (r.pagina - 1) * POR_PAGINA + 1 : 0;
  const hasta = Math.min(r.total, r.pagina * POR_PAGINA);
  const filtrado = consultaDe({ ...f, p: 1 }) !== "";

  return (
    <>
      <Cabecera ceja="Juego" titulo="Equipo" />

      <div className="grid gap-x-14 gap-y-10 lg:grid-cols-[minmax(0,1fr)_minmax(0,27rem)]">
        <section className="min-w-0 space-y-5">
          <p className="max-w-[62ch] text-[15px] leading-relaxed text-fg">
            Quién puede usar cada pieza, desde qué nivel y qué bonus da. Lo que guardes llega al juego en unos 5 segundos, sin
            reiniciar, y cambia también las copias que ya tienen los jugadores.
          </p>
          <div className="hidden sm:block">
            <h2 className="ceja mb-2">Clases que se proponen al elegir el tipo</h2>
            <dl className="grid max-w-xl grid-cols-[auto_1fr] gap-x-6 gap-y-1 text-sm">
              {TIPOS.map((t) => (
                <div key={t.id} className="contents">
                  <dt className="text-fg-muted">{t.nombre}</dt>
                  <dd className="text-fg">{t.clases === null ? <span className="text-fg-faint">cada arma, según su clase</span> : listaClases(t.clases)}</dd>
                </div>
              ))}
            </dl>
          </div>
        </section>

        <section className="tarjeta min-w-0 p-5" aria-labelledby="t-calidades">
          <EditorCalidades calidades={cal} puedeEditar={admin} />
        </section>
      </div>

      <section className="mt-12" aria-labelledby="t-piezas">
        <h2 id="t-piezas" className="sr-only">Piezas</h2>
        <FiltrosEquipo f={f} />
        <div className="mb-3 mt-5 flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 text-sm">
          <p className="text-fg-muted">
            {r.total === 0 ? (
              "Ningún objeto"
            ) : (
              <>
                <span className="tabular-nums text-fg-strong">{n(r.total)}</span> {r.total === 1 ? "objeto" : "objetos"}
                {r.paginas > 1 && (
                  <>
                    {" "}· mostrando <span className="tabular-nums">{n(desde)}–{n(hasta)}</span>
                  </>
                )}
              </>
            )}
            <span className="text-fg-faint">
              {" "}· en la tabla hay <span className="tabular-nums">{n(r.tabla)}</span> y <span className="tabular-nums">{n(r.enJuego)}</span> se consiguen hoy en el juego
            </span>
          </p>
          {filtrado && <a href={`${BASE}/equipo`} className="text-sm text-accent-fg underline-offset-2 hover:underline">Quitar filtros</a>}
        </div>

        <div className="tarjeta p-1 sm:p-2">
          <div className="desplazable">
            <table className="tabla tabla-filas">
              <thead>
                <tr>
                  <th>Objeto</th>
                  <th>Ranura</th>
                  <th>Tipo</th>
                  <th>Clases</th>
                  <th className="text-right">Nivel</th>
                  <th>Bonus</th>
                  <th>Tibia</th>
                  <th>Se consigue en</th>
                  <th>Última edición</th>
                </tr>
              </thead>
              <tbody>
                {r.filas.map((p) => (
                  <tr key={p.item_id}>
                    <td className="min-w-[10rem]">
                      <Link href={`/equipo/${p.item_id}${qs ? `?${qs}` : ""}`} prefetch={false} className="font-medium">{p.nombre}</Link>
                      <div className="tabular-nums text-[11px] text-fg-faint">#{p.item_id}</div>
                      {p.notas && <div className="mt-0.5 max-w-[14rem] truncate text-xs text-fg-muted" title={p.notas}>{p.notas}</div>}
                    </td>
                    <td className="whitespace-nowrap">{NOMBRE_RANURA[p.ranura] ?? p.ranura}</td>
                    <td className="whitespace-nowrap">{p.tipo ? NOMBRE_TIPO[p.tipo] ?? p.tipo : <span className="text-fg-faint">Sin tipo</span>}</td>
                    <td className="min-w-[8rem]">{p.clases.length ? listaClases(p.clases) : <span className="text-fg-muted">Todas</span>}</td>
                    <td className={`tabular-nums text-right ${p.nivel ? "text-fg-strong" : "text-fg-faint"}`}>{p.nivel}</td>
                    <td><Bonus f={p} /></td>
                    <td className="text-xs"><Base f={p} /></td>
                    <td className="min-w-[9rem] text-xs leading-relaxed">{p.fuente ? <span className="text-fg">{p.fuente}</span> : <span className="text-fg-faint">No se consigue</span>}</td>
                    <td className="whitespace-nowrap text-xs">
                      {p.actualizado_por ? (
                        <>
                          <div className="text-fg">{fechaMs(p.version)}</div>
                          <div className="text-fg-faint">{p.actualizado_por}</div>
                        </>
                      ) : (
                        <span className="text-fg-faint">Sin editar</span>
                      )}
                    </td>
                  </tr>
                ))}
                {r.filas.length === 0 && (
                  <tr>
                    <td colSpan={9} className="p-4">
                      <Vacio titulo={f.q ? `Ningún objeto coincide con «${f.q}»` : "Ningún objeto con estos filtros"}>
                        {f.existe ? (
                          <>
                            Solo se ven los que hoy se consiguen en el juego. Desmarca «Solo lo que existe en el juego» para buscar entre los{" "}
                            <span className="tabular-nums">{n(r.tabla)}</span> de la tabla.
                          </>
                        ) : (
                          "Busca por parte del nombre en inglés (como en Tibia) o por el id exacto, y prueba a quitar filtros."
                        )}
                      </Vacio>
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>

        {r.paginas > 1 && (
          <nav aria-label="Páginas" className="mt-4 flex flex-wrap items-center justify-between gap-3">
            <span className="text-sm text-fg-muted">
              Página <span className="tabular-nums text-fg-strong">{r.pagina}</span> de <span className="tabular-nums">{r.paginas}</span>
            </span>
            <div className="flex gap-2">
              {r.pagina > 1 ? <a href={enlace(r.pagina - 1)} className="boton" rel="prev">Anterior</a> : <span className="boton opacity-45" aria-disabled>Anterior</span>}
              {r.pagina < r.paginas ? <a href={enlace(r.pagina + 1)} className="boton" rel="next">Siguiente</a> : <span className="boton opacity-45" aria-disabled>Siguiente</span>}
            </div>
          </nav>
        )}
        <p className="mt-3 text-xs leading-relaxed text-fg-faint">
          «Se consigue en» lo escribe el servidor al arrancar (kit, tiendas, crafteo y dungeons). «Tibia» son los valores de la pieza
          original; los bonus de la tabla se suman a ellos.
        </p>
      </section>
    </>
  );
}
