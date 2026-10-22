"use client";
import { useEffect, useMemo, useState } from "react";

// Catálogo del OpenTibia Sprite Pack (CC-BY 4.0). Datos: /api/sprites-otsp/catalogo.json, generado por
// tools/sprites/otsp_catalogo.py. Estilo: guía de diseño de OT-MMO (pizarra, Geist), con tokens locales en .pizarra.
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const API = `${BASE}/api/sprites-otsp`;
const PAGINA = 240;

type Tipo = "item" | "criatura" | "efecto" | "misil";
type Cosa = {
  t: Tipo; id: number; n: string; c: string; w: number; h: number; f: number; ms: number;
  a: string[]; cob: number; sp: number; fl: string[]; srv?: number; sub?: string; at?: Record<string, string>;
};
type Lamina = { archivo: string; autor: string; celdas: number; w: number; h: number };
type Catalogo = {
  meta: { fuente: string; licencia: string; protocolo: string; sprites: number; sprites_con_autor: number; sprites_vistos: number; laminas: Lamina[]; autores_lista: string[] };
  cosas: Cosa[];
};

const TIPO: Record<Tipo, string> = { item: "Ítem", criatura: "Criatura", efecto: "Efecto", misil: "Misil" };
const ORDEN_CAT = ["Suelo", "Borde", "Muro", "Techo", "Montaña", "Piedra", "Cambio de piso", "Puerta y ventana", "Ciudad",
  "Naturaleza", "Arma", "Equipo", "Charco y líquido", "Cadáver", "Criatura", "Efecto", "Misil"];

const clave = (c: Cosa) => `${c.t}-${c.id}`;
const quitarAcentos = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();

/** Sprite con su animación (tira horizontal recorrida con steps). escala = px de pantalla por px del sprite. */
function Sprite({ c, escala, animar = true }: { c: Cosa; escala: number; animar?: boolean }) {
  const w = c.w * 32 * escala;
  const h = c.h * 32 * escala;
  const anima = animar && c.f > 1 && c.ms > 0;
  return (
    <span className="relative block overflow-hidden" style={{ width: w, height: h }}>
      {/* eslint-disable-next-line @next/next/no-img-element */}
      <img
        src={`${API}/t/${c.t}-${c.id}.png`}
        alt=""
        loading="lazy"
        decoding="async"
        draggable={false}
        className="tira absolute left-0 top-0 max-w-none"
        style={{
          width: w * c.f,
          height: h,
          animation: anima ? `otsp-tira ${c.f * c.ms}ms steps(${c.f}) infinite` : undefined,
        }}
      />
    </span>
  );
}

function escalaCelda(c: Cosa) {
  const m = Math.max(c.w, c.h);
  return m <= 1 ? 2 : m === 2 ? 1 : 64 / (32 * m);
}

export function CatalogoSprites() {
  const [datos, setDatos] = useState<Catalogo | null>(null);
  const [error, setError] = useState("");
  const [q, setQ] = useState("");
  const [cats, setCats] = useState<Set<string>>(new Set());
  const [autor, setAutor] = useState("");
  const [soloAnim, setSoloAnim] = useState(false);
  const [fondo, setFondo] = useState<"liso" | "cuadros">("liso");
  const [limite, setLimite] = useState(PAGINA);
  const [sel, setSel] = useState<string | null>(null);

  useEffect(() => {
    fetch(`${API}/catalogo.json`)
      .then((r) => (r.ok ? r.json() : Promise.reject(new Error(r.status === 404 ? "Falta generar el catálogo" : `HTTP ${r.status}`))))
      .then(setDatos)
      .catch((e) => setError(e.message));
  }, []);

  const porCat = useMemo(() => {
    const m = new Map<string, number>();
    datos?.cosas.forEach((c) => m.set(c.c, (m.get(c.c) || 0) + 1));
    return m;
  }, [datos]);
  const porAutor = useMemo(() => {
    const m = new Map<string, number>();
    datos?.cosas.forEach((c) => c.a.forEach((a) => m.set(a, (m.get(a) || 0) + 1)));
    return m;
  }, [datos]);

  const filtradas = useMemo(() => {
    if (!datos) return [];
    const t = quitarAcentos(q.trim());
    const num = /^#?\d+$/.test(t) ? Number(t.replace("#", "")) : null;
    return datos.cosas.filter((c) => {
      if (cats.size && !cats.has(c.c)) return false;
      if (autor === "—" ? c.a.length > 0 : autor && !c.a.includes(autor)) return false;
      if (soloAnim && c.f < 2) return false;
      if (!t) return true;
      if (num !== null) return c.id === num || c.srv === num;
      const texto = quitarAcentos(`${c.n} ${c.c} ${c.sub || ""} ${TIPO[c.t]} ${c.a.join(" ")}`);
      return t.split(/\s+/).every((p) => texto.includes(p));
    });
  }, [datos, q, cats, autor, soloAnim]);

  useEffect(() => setLimite(PAGINA), [q, cats, autor, soloAnim]);

  const elegida = useMemo(() => datos?.cosas.find((c) => clave(c) === sel) || null, [datos, sel]);

  const alternar = (c: string) =>
    setCats((s) => {
      const n = new Set(s);
      if (n.has(c)) n.delete(c);
      else n.add(c);
      return n;
    });

  return (
    <div className="pizarra">
      <Credito meta={datos?.meta} />

      {error && (
        <div className="mt-4 rounded border border-[var(--warn)]/50 px-4 py-3 text-sm text-[var(--warn)]">
          {error}. En el host: <span className="mono">python3 -I tools/sprites/otsp_catalogo.py &lt;pack&gt; /var/lib/otmmo-panel/sprites-otsp</span>
        </div>
      )}

      {/* Filtros */}
      <div className="mt-6 grid gap-3 lg:grid-cols-[minmax(0,1fr)_auto_auto] lg:items-center">
        <label className="block">
          <span className="sr-only">Buscar</span>
          <input
            className="campo-p"
            type="search"
            value={q}
            onChange={(e) => setQ(e.target.value)}
            placeholder="Buscar por nombre, ID o autor (sword, 1700, Madarada)"
            autoComplete="off"
          />
        </label>
        <label className="flex items-center gap-2 text-sm text-[var(--text-2)]">
          Autor
          <select className="campo-p w-auto min-w-44" value={autor} onChange={(e) => setAutor(e.target.value)}>
            <option value="">Todos</option>
            {datos?.meta.autores_lista.map((a) => (
              <option key={a} value={a}>{a} ({porAutor.get(a) || 0})</option>
            ))}
            <option value="—">Sin autor identificado</option>
          </select>
        </label>
        <div className="flex items-center gap-4 text-sm">
          <label className="flex cursor-pointer items-center gap-2 text-[var(--text-2)]">
            <input type="checkbox" className="accent-[var(--accent)]" checked={soloAnim} onChange={(e) => setSoloAnim(e.target.checked)} />
            Solo animados
          </label>
          <button type="button" className="boton-p" onClick={() => setFondo(fondo === "liso" ? "cuadros" : "liso")} aria-pressed={fondo === "cuadros"}>
            Fondo: {fondo === "liso" ? "liso" : "cuadros"}
          </button>
        </div>
      </div>

      <div className="mt-3 flex flex-wrap gap-1.5" role="group" aria-label="Categorías">
        {ORDEN_CAT.filter((c) => porCat.has(c)).map((c) => (
          <button key={c} type="button" className="filtro-p" aria-pressed={cats.has(c)} onClick={() => alternar(c)}>
            {c} <span className="num text-[11px] opacity-70">{porCat.get(c)}</span>
          </button>
        ))}
        {cats.size > 0 && (
          <button type="button" className="px-2 text-sm text-[var(--text-2)] underline-offset-2 hover:text-[var(--text)] hover:underline" onClick={() => setCats(new Set())}>
            Quitar filtros
          </button>
        )}
      </div>

      <div className="mt-4 flex items-baseline justify-between gap-3 border-b border-[var(--border)] pb-2 text-sm">
        <span className="text-[var(--text-2)]" aria-live="polite">
          {datos ? <><span className="num text-[var(--text)]">{filtradas.length.toLocaleString("es-MX")}</span> de <span className="num">{datos.cosas.length.toLocaleString("es-MX")}</span></> : "Cargando…"}
        </span>
        <span className="hidden text-xs text-[var(--text-2)] sm:inline">Toca un sprite para ver su ficha</span>
      </div>

      <div className="mt-4 grid gap-6 xl:grid-cols-[minmax(0,1fr)_320px]">
        <div>
          {!datos && !error && <div className="grid grid-cols-[repeat(auto-fill,minmax(88px,1fr))] gap-1.5">{Array.from({ length: 48 }, (_, i) => <div key={i} className="ranura-p h-[104px] opacity-50" />)}</div>}
          {datos && filtradas.length === 0 && (
            <div className="rounded border border-dashed border-[var(--border)] px-5 py-6 text-sm text-[var(--text-2)]">
              Nada coincide. Prueba con otra palabra o quita filtros. Los nombres vienen en inglés del pack (sword, tree, wall).
            </div>
          )}
          <ul className={`grid grid-cols-[repeat(auto-fill,minmax(88px,1fr))] gap-1.5 ${fondo === "cuadros" ? "fondo-cuadros" : ""}`}>
            {filtradas.slice(0, limite).map((c) => (
              <li key={clave(c)}>
                <button
                  type="button"
                  className="ranura-p flex h-[104px] w-full flex-col items-center justify-between px-1 pb-1.5 pt-2"
                  aria-pressed={sel === clave(c)}
                  onClick={() => setSel(sel === clave(c) ? null : clave(c))}
                  title={`${TIPO[c.t]} ${c.id}${c.n ? " · " + c.n : ""}${c.a.length ? " · " + c.a.join(", ") : ""}`}
                >
                  <span className="flex h-16 items-end justify-center"><Sprite c={c} escala={escalaCelda(c)} /></span>
                  <span className="w-full truncate text-center text-[11px] leading-tight text-[var(--text-2)]">
                    <span className="num text-[var(--text)]">{c.id}</span> {c.n || TIPO[c.t].toLowerCase()}
                  </span>
                </button>
              </li>
            ))}
          </ul>
          {filtradas.length > limite && (
            <div className="mt-4 flex justify-center">
              <button type="button" className="boton-p" onClick={() => setLimite(limite + PAGINA)}>
                Mostrar {Math.min(PAGINA, filtradas.length - limite)} más
              </button>
            </div>
          )}
        </div>

        <aside className="xl:sticky xl:top-6 xl:self-start" aria-label="Ficha">
          {elegida ? <Ficha c={elegida} fondo={fondo} cerrar={() => setSel(null)} /> : (
            <div className="hidden rounded border border-dashed border-[var(--border)] px-4 py-5 text-sm leading-relaxed text-[var(--text-2)] xl:block">
              Elige un sprite para ver tamaño, cuadros, autor y la línea de crédito para copiar.
            </div>
          )}
        </aside>
      </div>

      <p className="mt-8 max-w-[80ch] text-xs leading-relaxed text-[var(--text-2)]">
        Sin marca de «ya está en el juego»: el pack usa su propia numeración (protocolo {datos?.meta.protocolo || "10.41"}) y arte original
        de la comunidad, así que ningún ID coincide con los appearances de Canary 15.25 y comparar por nombre daría falsos positivos.
        Todo lo que aparece aquí es nuevo para OT-MMO. El autor se asigna por coincidencia exacta de píxeles con las láminas de
        sprites_by_author ({datos ? `${datos.meta.sprites_con_autor.toLocaleString("es-MX")} de ${datos.meta.sprites_vistos.toLocaleString("es-MX")} sprites` : "…"}); si no aparece, el sprite no está en ninguna lámina.
      </p>
    </div>
  );
}

function Credito({ meta }: { meta?: Catalogo["meta"] }) {
  return (
    <section className="rounded border border-[var(--border)] bg-[var(--bg-2)] px-4 py-3 text-sm leading-relaxed">
      <div className="flex flex-wrap items-baseline gap-x-3 gap-y-1">
        <span className="font-semibold text-[var(--text)]">OpenTibia Sprite Pack</span>
        <a className="chip-licencia" href="https://creativecommons.org/licenses/by/4.0/deed.es" target="_blank" rel="noopener noreferrer">CC-BY 4.0</a>
        <a className="text-[var(--accent)] underline-offset-2 hover:underline" href="https://github.com/peonso/opentibia_sprite_pack" target="_blank" rel="noopener noreferrer">github.com/peonso/opentibia_sprite_pack ↗</a>
      </div>
      <p className="mt-1.5 text-[var(--text-2)]">
        Sprites de la comunidad OpenTibia, de uso libre con atribución: al usar uno hay que nombrar a su autor, enlazar la licencia y
        el pack, e indicar si se modificó. Autores ({meta?.autores_lista.length ?? "…"}):{" "}
        <span className="text-[var(--text)]">{meta?.autores_lista.join(", ") ?? "…"}</span>. Mecenas: Sajgon.
      </p>
    </section>
  );
}

function Ficha({ c, fondo, cerrar }: { c: Cosa; fondo: string; cerrar: () => void }) {
  const [copiado, setCopiado] = useState(false);
  const m = Math.max(c.w, c.h);
  const escala = m <= 1 ? 4 : m === 2 ? 2 : 1;
  const credito = `${c.n ? `«${c.n}» ` : ""}(${TIPO[c.t].toLowerCase()} ${c.id} del OpenTibia Sprite Pack) por ${c.a.length ? c.a.join(", ") : "la comunidad OpenTibia"}, CC-BY 4.0, https://github.com/peonso/opentibia_sprite_pack`;
  const filas: [string, React.ReactNode][] = [
    ["Tipo", TIPO[c.t]],
    ["Categoría", c.sub ? `${c.c} · ${c.sub}` : c.c],
    ["ID en el pack", <span key="i" className="num">{c.id}{c.srv ? ` (servidor ${c.srv})` : ""}</span>],
    ["Tamaño", <span key="t" className="num">{c.w}×{c.h} casillas · {c.w * 32}×{c.h * 32} px</span>],
    ["Cuadros", <span key="c" className="num">{c.f}{c.f > 1 ? ` · ${c.ms} ms` : ""}</span>],
    ["Sprites", <span key="s" className="num">{c.sp}</span>],
    ["Autor", c.a.length ? <>{c.a.join(", ")}{c.cob < 1 && <span className="text-[var(--text-2)]"> · {Math.round(c.cob * 100)} % de sus sprites coinciden</span>}</> : <span className="text-[var(--text-2)]">Sin identificar</span>],
  ];
  return (
    <div className="rounded border border-[var(--border)] bg-[var(--bg-2)]">
      <div className="flex items-center justify-between border-b border-[var(--border)] bg-[var(--surface)] px-3 py-2">
        <h2 className="truncate text-[15px] font-semibold text-[var(--text)]">{c.n ? c.n.charAt(0).toUpperCase() + c.n.slice(1) : `${TIPO[c.t]} ${c.id}`}</h2>
        <button type="button" onClick={cerrar} className="rounded px-2 py-0.5 text-sm text-[var(--text-2)] hover:bg-[var(--bg)] hover:text-[var(--text)]" aria-label="Cerrar ficha">Cerrar</button>
      </div>
      <div className={`flex min-h-40 items-center justify-center border-b border-[var(--border)] p-4 ${fondo === "cuadros" ? "fondo-cuadros" : "bg-[var(--bg)]"}`}>
        <Sprite c={c} escala={escala} />
      </div>
      <dl className="grid grid-cols-[auto_minmax(0,1fr)] gap-x-4 gap-y-1.5 px-3 py-3 text-[13px]">
        {filas.map(([k, v]) => (
          <div key={k} className="contents">
            <dt className="text-[var(--text-2)]">{k}</dt>
            <dd className="min-w-0 text-[var(--text)]">{v}</dd>
          </div>
        ))}
      </dl>
      {(c.fl.length > 0 || c.at) && (
        <div className="border-t border-[var(--border)] px-3 py-3 text-xs">
          {c.fl.length > 0 && <div className="flex flex-wrap gap-1">{c.fl.map((f) => <span key={f} className="etiqueta-p">{f}</span>)}</div>}
          {c.at && <div className="mono mt-2 text-[var(--text-2)]">{Object.entries(c.at).map(([k, v]) => `${k}=${v}`).join(" · ")}</div>}
        </div>
      )}
      <div className="border-t border-[var(--border)] px-3 py-3">
        <div className="mb-1 text-xs text-[var(--text-2)]">Crédito para copiar</div>
        <p className="text-xs leading-relaxed text-[var(--text)]">{credito}</p>
        <button
          type="button"
          className="boton-p mt-2"
          onClick={() => navigator.clipboard?.writeText(credito).then(() => { setCopiado(true); setTimeout(() => setCopiado(false), 1500); })}
        >
          {copiado ? "Copiado" : "Copiar crédito"}
        </button>
      </div>
    </div>
  );
}
