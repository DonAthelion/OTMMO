"use client";
import { useEffect, useMemo, useRef, useState } from "react";

// Pixel Studio, paso 1: visor de atuendos (looktypes) del cliente 15.25. Solo lectura.
// Datos: /api/atuendos/catalogo.json + láminas a/<id>-z<z>-y<y>-c<c>.png (tools/sprites/atuendos_catalogo.py).
// Lámina: filas = direcciones N, E, S, O; columnas = cuadros de todos los grupos seguidos; celda 64×64.
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const API = `${BASE}/api/atuendos`;
const PAGINA = 240;
export const CELDA = 64;
const DIRS = ["N", "E", "S", "O"];

type Atuendo = { id: number; n: string; px: number; py: number; pz: number; capas: number; g: number[]; h: string[] };
type Mascara = "no" | "encima" | "sola";

export const url = (id: number, z: number, y: number, c: number) => `${API}/a/${id}-z${z}-y${y}-c${c}.png`;
// Solo se piden las láminas que el catálogo dice que tienen dibujo (sin 404 ni botones de addons vacíos).
const tiene = (a: Atuendo, z: number, y: number, c: number) => a.h.includes(`${z}-${y}-${c}`);
const quitarAcentos = (s: string) => s.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
const nombreGrupo = (a: Atuendo, i: number) =>
  a.g.length === 2 ? (i === 0 ? "Reposo" : "Caminar") : `Grupo ${i + 1}`;

// Imágenes cargadas una sola vez; null = esa lámina no existe (p. ej. atuendo sin montado o sin máscara).
const cache = new Map<string, Promise<HTMLImageElement | null>>();
export function cargar(src: string) {
  if (!cache.has(src)) {
    cache.set(src, new Promise((ok) => {
      const im = new Image();
      im.onload = () => ok(im);
      im.onerror = () => ok(null);
      im.src = src;
    }));
  }
  return cache.get(src)!;
}

export function VisorAtuendos() {
  const [datos, setDatos] = useState<Atuendo[] | null>(null);
  const [error, setError] = useState("");
  const [q, setQ] = useState("");
  const [soloPropios, setSoloPropios] = useState(false);
  const [limite, setLimite] = useState(PAGINA);
  const [sel, setSel] = useState<number | null>(null);

  useEffect(() => {
    fetch(`${API}/catalogo.json`)
      .then((r) => (r.ok ? r.json() : Promise.reject(new Error(r.status === 404 ? "Falta generar el catálogo de atuendos" : `HTTP ${r.status}`))))
      .then((d) => setDatos(d.atuendos))
      .catch((e) => setError(e.message));
  }, []);

  const filtrados = useMemo(() => {
    if (!datos) return [];
    const t = quitarAcentos(q.trim());
    const num = /^#?\d+$/.test(t) ? Number(t.replace("#", "")) : null;
    return datos.filter((a) => {
      if (soloPropios && a.id < 2000) return false;
      if (!t) return true;
      if (num !== null) return a.id === num;
      return t.split(/\s+/).every((p) => quitarAcentos(a.n).includes(p));
    });
  }, [datos, q, soloPropios]);

  useEffect(() => setLimite(PAGINA), [q, soloPropios]);
  const elegido = useMemo(() => datos?.find((a) => a.id === sel) || null, [datos, sel]);

  return (
    <div className="pizarra">
      {error && (
        <div className="mt-4 rounded border border-[var(--warn)]/50 px-4 py-3 text-sm text-[var(--warn)]">
          {error}. En el host: <span className="mono">python3 -I tools/sprites/atuendos_catalogo.py /var/lib/otmmo-panel/atuendos</span>
        </div>
      )}

      {elegido && <Visor a={elegido} cerrar={() => setSel(null)} />}

      <div className="mt-6 grid gap-3 lg:grid-cols-[minmax(0,1fr)_auto] lg:items-center">
        <label className="block">
          <span className="sr-only">Buscar</span>
          <input className="campo-p" type="search" value={q} onChange={(e) => setQ(e.target.value)}
            placeholder="Buscar por looktype o nombre (2100, citizen, dragon)" autoComplete="off" />
        </label>
        <label className="flex cursor-pointer items-center gap-2 text-sm text-[var(--text-2)]">
          <input type="checkbox" className="accent-[var(--accent)]" checked={soloPropios} onChange={(e) => setSoloPropios(e.target.checked)} />
          Solo propios de Valdren (2000+)
        </label>
      </div>

      <div className="mt-4 flex items-baseline justify-between gap-3 border-b border-[var(--border)] pb-2 text-sm">
        <span className="text-[var(--text-2)]" aria-live="polite">
          {datos ? <><span className="num text-[var(--text)]">{filtrados.length.toLocaleString("es-MX")}</span> de <span className="num">{datos.length.toLocaleString("es-MX")}</span></> : "Cargando…"}
        </span>
        <span className="hidden text-xs text-[var(--text-2)] sm:inline">Toca un atuendo para verlo animado</span>
      </div>

      <ul className="mt-4 grid grid-cols-[repeat(auto-fill,minmax(88px,1fr))] gap-1.5">
        {filtrados.slice(0, limite).map((a) => (
          <li key={a.id}>
            <button type="button" className="ranura-p flex h-[104px] w-full flex-col items-center justify-between px-1 pb-1.5 pt-2"
              aria-pressed={sel === a.id} onClick={() => { setSel(a.id); window.scrollTo({ top: 0, behavior: "smooth" }); }}
              title={`${a.id}${a.n ? " · " + a.n : ""}`}>
              {/* Miniatura: cuadro de reposo mirando al sur (fila 2) de la lámina base. */}
              <span className="block h-16 w-16 shrink-0" style={{
                backgroundImage: tiene(a, 0, 0, 0) ? `url(${url(a.id, 0, 0, 0)})` : undefined,
                backgroundPosition: `0 -${Math.min(2, a.px - 1) * CELDA}px`,
                backgroundRepeat: "no-repeat", imageRendering: "pixelated",
              }} />
              <span className="w-full truncate text-center text-[11px] leading-tight text-[var(--text-2)]">
                <span className="num text-[var(--text)]">{a.id}</span> {a.n}
              </span>
            </button>
          </li>
        ))}
      </ul>
      {filtrados.length > limite && (
        <div className="mt-4 flex justify-center">
          <button type="button" className="boton-p" onClick={() => setLimite(limite + PAGINA)}>
            Mostrar {Math.min(PAGINA, filtrados.length - limite)} más
          </button>
        </div>
      )}

      <p className="mt-8 max-w-[80ch] text-xs leading-relaxed text-[var(--text-2)]">
        Sprites del cliente 15.25 (CipSoft) y propios de Valdren: referencia PRIVADA, solo dentro del panel. No se publican, no se
        suben a servicios de IA. Nombres: outfits.xml y monstruos de Canary (varios monstruos comparten un mismo looktype).
      </p>
    </div>
  );
}

function Visor({ a, cerrar }: { a: Atuendo; cerrar: () => void }) {
  const [z, setZ] = useState(0);
  const [addons, setAddons] = useState<number[]>([]);
  const [mascara, setMascara] = useState<Mascara>("no");
  const [grupo, setGrupo] = useState(a.g.length > 1 ? 1 : 0);
  const [cuadro, setCuadro] = useState(0);
  const [play, setPlay] = useState(true);
  const [ms, setMs] = useState(120);
  const [escala, setEscala] = useState(3);
  const [suelo, setSuelo] = useState(true);
  const lienzo = useRef<HTMLCanvasElement>(null);

  useEffect(() => { setZ(0); setAddons([]); setMascara("no"); setGrupo(a.g.length > 1 ? 1 : 0); setCuadro(0); }, [a.id, a.g.length]);
  const n = a.g[grupo] || 1;
  useEffect(() => {
    if (!play || n < 2) return;
    const t = setInterval(() => setCuadro((c) => (c + 1) % n), ms);
    return () => clearInterval(t);
  }, [play, n, ms]);
  const col = a.g.slice(0, grupo).reduce((s, v) => s + v, 0) + (cuadro % n);

  // Dibuja las 4 direcciones en fila: suelo 2×2 casillas de 32 (el personaje pisa la de abajo a la derecha),
  // base, addons encima y la máscara (encima semitransparente o sola).
  useEffect(() => {
    let vivo = true;
    const capas: string[] = [];
    const ys = [0, ...addons];
    if (mascara !== "sola") ys.forEach((y) => tiene(a, z, y, 0) && capas.push(url(a.id, z, y, 0)));
    if (mascara !== "no") ys.forEach((y) => tiene(a, z, y, 1) && capas.push(url(a.id, z, y, 1)));
    Promise.all(capas.map(cargar)).then((ims) => {
      const cv = lienzo.current;
      if (!vivo || !cv) return;
      const ctx = cv.getContext("2d")!;
      const filas = a.px;
      cv.width = CELDA * escala * filas + (filas - 1) * 8 * escala;
      cv.height = CELDA * escala;
      ctx.imageSmoothingEnabled = false;
      ctx.clearRect(0, 0, cv.width, cv.height);
      for (let d = 0; d < filas; d++) {
        const x0 = d * (CELDA + 8) * escala;
        if (suelo) {
          for (let ty = 0; ty < 2; ty++) for (let tx = 0; tx < 2; tx++) {
            ctx.fillStyle = tx === 1 && ty === 1 ? "#3b4a3a" : (tx + ty) % 2 ? "#26302a" : "#2c3730";
            ctx.fillRect(x0 + tx * 32 * escala, ty * 32 * escala, 32 * escala, 32 * escala);
          }
          ctx.strokeStyle = "rgba(255,255,255,.08)";
          ctx.lineWidth = 1;
          ctx.strokeRect(x0 + 32 * escala + 0.5, 32 * escala + 0.5, 32 * escala - 1, 32 * escala - 1);
        }
        ims.forEach((im, k) => {
          if (!im) return;
          const esMascara = capas[k].endsWith("-c1.png");
          ctx.globalAlpha = esMascara && mascara === "encima" ? 0.4 : 1;
          ctx.drawImage(im, col * CELDA, d * CELDA, CELDA, CELDA, x0, 0, CELDA * escala, CELDA * escala);
        });
        ctx.globalAlpha = 1;
      }
    });
    return () => { vivo = false; };
  }, [a, z, addons, mascara, col, escala, suelo]);

  const montado = a.h.some((k) => k.startsWith("1-"));
  const ysAddon = Array.from({ length: a.py - 1 }, (_, i) => i + 1).filter((y) => tiene(a, z, y, 0));
  const hayMascara = a.h.some((k) => k.endsWith("-1"));
  const alternarAddon = (y: number) => setAddons((s) => (s.includes(y) ? s.filter((v) => v !== y) : [...s, y].sort()));

  return (
    <section className="mt-4 rounded border border-[var(--border)] bg-[var(--bg-2)]" aria-label={`Atuendo ${a.id}`}>
      <div className="flex items-center justify-between gap-3 border-b border-[var(--border)] bg-[var(--surface)] px-3 py-2">
        <h2 className="truncate text-[15px] font-semibold text-[var(--text)]">
          <span className="num">{a.id}</span> {a.n || "Sin nombre"}
        </h2>
        <button type="button" onClick={cerrar} className="rounded px-2 py-0.5 text-sm text-[var(--text-2)] hover:bg-[var(--bg)] hover:text-[var(--text)]">Cerrar</button>
      </div>

      <div className="flex flex-wrap items-center gap-x-5 gap-y-2 border-b border-[var(--border)] px-3 py-2.5 text-sm">
        {a.g.length > 1 && (
          <Grupo etiqueta="Animación">
            {a.g.map((f, i) => (
              <button key={i} type="button" className="filtro-p" aria-pressed={grupo === i} onClick={() => { setGrupo(i); setCuadro(0); }}>
                {nombreGrupo(a, i)} <span className="num text-[11px] opacity-70">{f}</span>
              </button>
            ))}
          </Grupo>
        )}
        {montado && (
          <Grupo etiqueta="Estado">
            <button type="button" className="filtro-p" aria-pressed={z === 0} onClick={() => setZ(0)}>A pie</button>
            <button type="button" className="filtro-p" aria-pressed={z === 1} onClick={() => setZ(1)}>Montado</button>
          </Grupo>
        )}
        {ysAddon.length > 0 && (
          <Grupo etiqueta="Addons">
            {ysAddon.map((y) => (
              <button key={y} type="button" className="filtro-p" aria-pressed={addons.includes(y)} onClick={() => alternarAddon(y)}>Addon {y}</button>
            ))}
          </Grupo>
        )}
        {hayMascara && (
          <Grupo etiqueta="Máscara">
            {(["no", "encima", "sola"] as Mascara[]).map((m) => (
              <button key={m} type="button" className="filtro-p" aria-pressed={mascara === m} onClick={() => setMascara(m)}>
                {m === "no" ? "No" : m === "encima" ? "Encima" : "Sola"}
              </button>
            ))}
          </Grupo>
        )}
      </div>

      <div className="flex flex-wrap items-center gap-x-5 gap-y-2 border-b border-[var(--border)] px-3 py-2.5 text-sm">
        <Grupo etiqueta="Cuadro">
          <button type="button" className="boton-p" onClick={() => setPlay(!play)} disabled={n < 2}>{play && n > 1 ? "Pausa" : "Reproducir"}</button>
          <button type="button" className="boton-p" aria-label="Cuadro anterior" onClick={() => { setPlay(false); setCuadro((c) => (c - 1 + n) % n); }} disabled={n < 2}>◀</button>
          <span className="num w-12 text-center text-[var(--text)]">{(cuadro % n) + 1}/{n}</span>
          <button type="button" className="boton-p" aria-label="Cuadro siguiente" onClick={() => { setPlay(false); setCuadro((c) => (c + 1) % n); }} disabled={n < 2}>▶</button>
        </Grupo>
        <label className="flex items-center gap-2 text-[var(--text-2)]">
          Velocidad
          <select className="campo-p w-auto" value={ms} onChange={(e) => setMs(Number(e.target.value))}>
            {[60, 90, 120, 180, 300].map((v) => <option key={v} value={v}>{v} ms</option>)}
          </select>
        </label>
        <Grupo etiqueta="Zoom">
          {[1, 2, 3, 4, 8].map((e) => (
            <button key={e} type="button" className="filtro-p" aria-pressed={escala === e} onClick={() => setEscala(e)}>{e}×</button>
          ))}
        </Grupo>
        <label className="flex cursor-pointer items-center gap-2 text-[var(--text-2)]">
          <input type="checkbox" className="accent-[var(--accent)]" checked={suelo} onChange={(e) => setSuelo(e.target.checked)} />
          Suelo 32×32
        </label>
      </div>

      <div className="overflow-x-auto p-4">
        <div className="flex gap-0" style={{ width: "max-content" }}>
          {DIRS.slice(0, a.px).map((d) => (
            <span key={d} className="num text-center text-xs text-[var(--text-2)]" style={{ width: (CELDA + 8) * escala }}>{d}</span>
          ))}
        </div>
        <canvas ref={lienzo} className="mt-1 block" style={{ imageRendering: "pixelated" }} />
      </div>

      <details className="border-t border-[var(--border)] px-3 py-2.5 text-sm">
        <summary className="cursor-pointer text-[var(--text-2)]">Láminas completas ({z ? "montado" : "a pie"})</summary>
        <div className="mt-3 flex flex-col gap-3 overflow-x-auto">
          {[0, ...ysAddon].flatMap((y) =>
            [0, 1].filter((c) => tiene(a, z, y, c)).map((c) => (
              <figure key={`${y}-${c}`}>
                <figcaption className="mb-1 text-xs text-[var(--text-2)]">{y ? `Addon ${y}` : "Base"}{c ? " · máscara" : ""}</figcaption>
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={url(a.id, z, y, c)} alt="" className="fondo-cuadros max-w-none" style={{ imageRendering: "pixelated", zoom: 2 }} />
              </figure>
            )),
          )}
        </div>
      </details>
    </section>
  );
}

function Grupo({ etiqueta, children }: { etiqueta: string; children: React.ReactNode }) {
  return (
    <div className="flex items-center gap-1.5" role="group" aria-label={etiqueta}>
      <span className="mr-1 text-[var(--text-2)]">{etiqueta}</span>
      {children}
    </div>
  );
}
