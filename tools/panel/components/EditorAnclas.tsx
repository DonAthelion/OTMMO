"use client";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import { CELDA, cargar, url } from "@/components/VisorAtuendos";

// Pixel Studio, paso 2: editor de anclas de sombreros. Mismo cálculo que arte/bardo/fuente/capa_sombrero.py:
// ancla = (x más a la izquierda de las 6 filas de arriba del amarillo de la máscara, fila de arriba) + ajuste [dx, dy]
// por fila (sexo) × z (a pie/montado) × dirección × cuadro. Guarda en arte/anclas/<grupo>-<V>.json vía /api/anclas.
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const DIRS = ["N", "E", "S", "O"] as const;
const COLS = 9; // plantilla del Ciudadano: reposo + 8 pasos
const CUERPO = [128, 136]; // fila 0 = Ciudadano, 1 = Ciudadana (lo que usa rehacer.sh)

type Capa = { id: string; enUso: boolean; pixeles: Record<string, number[][]>; ajustes: Record<string, [number, number]> };
type Punto = [number, number];
const clave = (fila: number, z: number, d: number, c: number) => `${fila}-z${z}-${DIRS[d]}-${c}`;

function anclas(masc: HTMLImageElement): (Punto | null)[][] {
  const cv = document.createElement("canvas");
  cv.width = masc.width;
  cv.height = masc.height;
  const ctx = cv.getContext("2d", { willReadFrequently: true })!;
  ctx.drawImage(masc, 0, 0);
  const px = ctx.getImageData(0, 0, cv.width, cv.height).data;
  const amarillo = (x: number, y: number) => {
    const i = (y * cv.width + x) * 4;
    return px[i] === 255 && px[i + 1] === 255 && px[i + 2] === 0 && px[i + 3] === 255;
  };
  return DIRS.map((_, d) =>
    Array.from({ length: COLS }, (_, c) => {
      let y0 = -1;
      for (let y = 0; y < CELDA && y0 < 0; y++) for (let x = 0; x < CELDA; x++) if (amarillo(c * CELDA + x, d * CELDA + y)) { y0 = y; break; }
      if (y0 < 0) return null;
      let x0 = CELDA;
      for (let y = y0; y < Math.min(CELDA, y0 + 6); y++) for (let x = 0; x < x0; x++) if (amarillo(c * CELDA + x, d * CELDA + y)) { x0 = x; break; }
      return [x0, y0] as Punto;
    }),
  );
}

/** Dibuja una celda (cuerpo + sombrero desplazado) en ctx, en (x0, y0), a escala e. */
function celda(ctx: CanvasRenderingContext2D, base: HTMLImageElement, d: number, c: number, a: Punto | null,
  aj: Punto, pixeles: number[][], e: number, x0: number, y0: number, alfa = 1) {
  const tmp = document.createElement("canvas");
  tmp.width = tmp.height = CELDA;
  const t = tmp.getContext("2d")!;
  t.drawImage(base, c * CELDA, d * CELDA, CELDA, CELDA, 0, 0, CELDA, CELDA);
  if (a) {
    for (const [dx, dy, r, g, b] of pixeles) {
      const X = a[0] + aj[0] + dx, Y = a[1] + aj[1] + dy;
      if (X < 0 || Y < 0 || X >= CELDA || Y >= CELDA) continue;
      if (r < 0) t.clearRect(X, Y, 1, 1);
      else { t.fillStyle = `rgb(${r},${g},${b})`; t.fillRect(X, Y, 1, 1); }
    }
  }
  ctx.imageSmoothingEnabled = false;
  ctx.globalAlpha = alfa;
  ctx.drawImage(tmp, x0, y0, CELDA * e, CELDA * e);
  ctx.globalAlpha = 1;
}

function suelo(ctx: CanvasRenderingContext2D, e: number, x0: number, y0: number) {
  for (let ty = 0; ty < 2; ty++) for (let tx = 0; tx < 2; tx++) {
    ctx.fillStyle = tx === 1 && ty === 1 ? "#3b4a3a" : (tx + ty) % 2 ? "#26302a" : "#2c3730";
    ctx.fillRect(x0 + tx * 32 * e, y0 + ty * 32 * e, 32 * e, 32 * e);
  }
}

export function EditorAnclas({ puedeGuardar }: { puedeGuardar: boolean }) {
  const [capas, setCapas] = useState<Capa[] | null>(null);
  const [error, setError] = useState("");
  const [capaId, setCapaId] = useState("");
  const [fila, setFila] = useState(0);
  const [z, setZ] = useState(0);
  const [sel, setSel] = useState<[number, number]>([2, 0]); // [dirección, cuadro]
  const [aj, setAj] = useState<Record<string, [number, number]>>({});
  const [sucio, setSucio] = useState(false);
  const [aviso, setAviso] = useState("");
  const [cebolla, setCebolla] = useState(true);
  const [imgs, setImgs] = useState<{ base: HTMLImageElement; an: (Punto | null)[][] } | null>(null);
  const [paso, setPaso] = useState(1);
  const rejilla = useRef<HTMLCanvasElement>(null);
  const zoom = useRef<HTMLCanvasElement>(null);
  const vivo = useRef<HTMLCanvasElement>(null);

  useEffect(() => {
    fetch(`${BASE}/api/anclas`, { cache: "no-store" })
      .then((r) => (r.ok ? r.json() : Promise.reject(new Error(`HTTP ${r.status}`))))
      .then((d: { capas: Capa[] }) => {
        setCapas(d.capas);
        const c = d.capas.find((x) => x.enUso) || d.capas[0];
        if (c) { setCapaId(c.id); setAj(c.ajustes); }
      })
      .catch((e) => setError(e.message));
  }, []);

  const capa = useMemo(() => capas?.find((c) => c.id === capaId) || null, [capas, capaId]);
  const pixeles = capa?.pixeles[`${fila}${DIRS[sel[0]]}`] || [];
  const pixelesDe = useCallback((d: number) => capa?.pixeles[`${fila}${DIRS[d]}`] || [], [capa, fila]);
  const ajDe = useCallback((d: number, c: number): Punto => aj[clave(fila, z, d, c)] || [0, 0], [aj, fila, z]);

  // Cuerpo y anclas iniciales (de la máscara) para el sexo y estado elegidos.
  useEffect(() => {
    let ok = true;
    setImgs(null);
    Promise.all([cargar(url(CUERPO[fila], z, 0, 0)), cargar(url(CUERPO[fila], z, 0, 1))]).then(([b, m]) => {
      if (ok && b && m) setImgs({ base: b, an: anclas(m) });
      else if (ok) setError("Faltan las láminas del Ciudadano en el catálogo de atuendos");
    });
    return () => { ok = false; };
  }, [fila, z]);

  // Avisar al salir con cambios sin guardar.
  useEffect(() => {
    if (!sucio) return;
    const f = (e: BeforeUnloadEvent) => e.preventDefault();
    window.addEventListener("beforeunload", f);
    return () => window.removeEventListener("beforeunload", f);
  }, [sucio]);

  // Rejilla 4 × 9 a 2×: borde dorado = cuadro con ajuste; borde claro = seleccionado.
  useEffect(() => {
    const cv = rejilla.current;
    if (!cv || !imgs) return;
    const e = 2, s = CELDA * e;
    cv.width = s * COLS; cv.height = s * 4;
    const ctx = cv.getContext("2d")!;
    for (let d = 0; d < 4; d++) for (let c = 0; c < COLS; c++) {
      suelo(ctx, e, c * s, d * s);
      celda(ctx, imgs.base, d, c, imgs.an[d][c], ajDe(d, c), pixelesDe(d), e, c * s, d * s);
      const a = ajDe(d, c);
      const marcado = d === sel[0] && c === sel[1];
      if (a[0] || a[1] || marcado) {
        ctx.strokeStyle = marcado ? "#e8e2d4" : "#c7a86b";
        ctx.lineWidth = marcado ? 3 : 2;
        ctx.strokeRect(c * s + 1.5, d * s + 1.5, s - 3, s - 3);
      }
    }
  }, [imgs, ajDe, pixelesDe, sel]);

  // Cuadro elegido a 8× con rejilla de píxeles, ancla y (opcional) el cuadro anterior en transparencia.
  useEffect(() => {
    const cv = zoom.current;
    if (!cv || !imgs) return;
    const e = 8;
    cv.width = cv.height = CELDA * e;
    const ctx = cv.getContext("2d")!;
    const [d, c] = sel;
    suelo(ctx, e, 0, 0);
    if (cebolla && c > 0) {
      const p = c === 1 ? 8 : c - 1; // en la caminata, antes del paso 1 va el 8
      celda(ctx, imgs.base, d, p, imgs.an[d][p], ajDe(d, p), pixeles, e, 0, 0, 0.3);
    }
    celda(ctx, imgs.base, d, c, imgs.an[d][c], ajDe(d, c), pixeles, e, 0, 0);
    ctx.strokeStyle = "rgba(255,255,255,.06)";
    ctx.lineWidth = 1;
    for (let i = 1; i < CELDA; i++) {
      ctx.beginPath(); ctx.moveTo(i * e + 0.5, 0); ctx.lineTo(i * e + 0.5, CELDA * e); ctx.stroke();
      ctx.beginPath(); ctx.moveTo(0, i * e + 0.5); ctx.lineTo(CELDA * e, i * e + 0.5); ctx.stroke();
    }
    const a = imgs.an[d][c];
    if (a) {
      const aa = ajDe(d, c);
      ctx.strokeStyle = "#e05d5d";
      ctx.lineWidth = 2;
      ctx.strokeRect((a[0] + aa[0]) * e + 1, (a[1] + aa[1]) * e + 1, e - 2, e - 2);
    }
  }, [imgs, sel, ajDe, pixeles, cebolla]);

  // Caminata en vivo de las 4 direcciones a 3× (pasos 1-8).
  useEffect(() => {
    const t = setInterval(() => setPaso((p) => (p % 8) + 1), 120);
    return () => clearInterval(t);
  }, []);
  useEffect(() => {
    const cv = vivo.current;
    if (!cv || !imgs) return;
    const e = 3, s = CELDA * e, h = 8 * e;
    cv.width = 4 * s + 3 * h; cv.height = s;
    const ctx = cv.getContext("2d")!;
    ctx.clearRect(0, 0, cv.width, cv.height);
    for (let d = 0; d < 4; d++) {
      suelo(ctx, e, d * (s + h), 0);
      celda(ctx, imgs.base, d, paso, imgs.an[d][paso], ajDe(d, paso), pixelesDe(d), e, d * (s + h), 0);
    }
  }, [imgs, paso, ajDe, pixelesDe]);

  const mover = useCallback((dx: number, dy: number) => {
    const k = clave(fila, z, sel[0], sel[1]);
    setAj((s) => {
      const v = s[k] || [0, 0];
      const n = { ...s, [k]: [v[0] + dx, v[1] + dy] as [number, number] };
      if (!n[k][0] && !n[k][1]) delete n[k];
      return n;
    });
    setSucio(true);
  }, [fila, z, sel]);

  // Teclado: flechas mueven el sombrero; Tab/Mayús+Tab no se tocan; A/D cambian de cuadro, W/S de dirección.
  useEffect(() => {
    const f = (e: KeyboardEvent) => {
      if ((e.target as HTMLElement)?.closest("input, select, textarea")) return;
      const m: Record<string, () => void> = {
        ArrowLeft: () => mover(-1, 0), ArrowRight: () => mover(1, 0), ArrowUp: () => mover(0, -1), ArrowDown: () => mover(0, 1),
        a: () => setSel(([d, c]) => [d, (c + COLS - 1) % COLS]), d: () => setSel(([d, c]) => [d, (c + 1) % COLS]),
        w: () => setSel(([d, c]) => [(d + 3) % 4, c]), s: () => setSel(([d, c]) => [(d + 1) % 4, c]),
      };
      const accion = m[e.key];
      if (accion) { e.preventDefault(); accion(); }
    };
    window.addEventListener("keydown", f);
    return () => window.removeEventListener("keydown", f);
  }, [mover]);

  const aDireccion = () => {
    const v = ajDe(sel[0], sel[1]);
    setAj((s) => {
      const n = { ...s };
      for (let c = 0; c < COLS; c++) {
        const k = clave(fila, z, sel[0], c);
        if (v[0] || v[1]) n[k] = [v[0], v[1]]; else delete n[k];
      }
      return n;
    });
    setSucio(true);
  };
  const reiniciar = () => mover(-ajDe(sel[0], sel[1])[0], -ajDe(sel[0], sel[1])[1]);

  const cambiarCapa = (id: string) => {
    if (sucio && !confirm("Hay cambios sin guardar en esta capa. ¿Descartarlos?")) return;
    setCapaId(id);
    setAj(capas?.find((c) => c.id === id)?.ajustes || {});
    setSucio(false);
    setAviso("");
  };

  const guardar = async () => {
    setAviso("Guardando…");
    const r = await fetch(`${BASE}/api/anclas`, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify({ capa: capaId, ajustes: aj }) });
    const d = await r.json().catch(() => ({}));
    if (!r.ok) { setAviso(d.error || `Error ${r.status}`); return; }
    setCapas((cs) => cs?.map((c) => (c.id === capaId ? { ...c, ajustes: aj } : c)) || null);
    setSucio(false);
    setAviso(`Guardado: ${d.cambios} cuadros con ajuste en arte/anclas/${capaId.replace("/", "-")}.json`);
  };

  const clic = (e: React.MouseEvent<HTMLCanvasElement>) => {
    const r = e.currentTarget.getBoundingClientRect();
    const c = Math.floor(((e.clientX - r.left) / r.width) * COLS);
    const d = Math.floor(((e.clientY - r.top) / r.height) * 4);
    if (c >= 0 && c < COLS && d >= 0 && d < 4) setSel([d, c]);
  };

  const v = ajDe(sel[0], sel[1]);
  const total = Object.keys(aj).length;

  return (
    <div className="pizarra">
      {error && <div className="mt-4 rounded border border-[var(--warn)]/50 px-4 py-3 text-sm text-[var(--warn)]">{error}</div>}

      <div className="mt-2 flex flex-wrap items-center gap-x-5 gap-y-2 text-sm">
        <label className="flex items-center gap-2 text-[var(--text-2)]">
          Sombrero
          <select className="campo-p w-auto" value={capaId} onChange={(e) => cambiarCapa(e.target.value)}>
            {capas?.map((c) => <option key={c.id} value={c.id}>{c.id}{c.enUso ? " (en uso)" : ""}{Object.keys(c.ajustes).length ? ` · ${Object.keys(c.ajustes).length} ajustes` : ""}</option>)}
          </select>
        </label>
        <div className="flex items-center gap-1.5" role="group" aria-label="Cuerpo">
          <span className="mr-1 text-[var(--text-2)]">Cuerpo</span>
          <button type="button" className="filtro-p" aria-pressed={fila === 0} onClick={() => setFila(0)}>Hombre <span className="num text-[11px] opacity-70">128</span></button>
          <button type="button" className="filtro-p" aria-pressed={fila === 1} onClick={() => setFila(1)}>Mujer <span className="num text-[11px] opacity-70">136</span></button>
        </div>
        <div className="flex items-center gap-1.5" role="group" aria-label="Estado">
          <span className="mr-1 text-[var(--text-2)]">Estado</span>
          <button type="button" className="filtro-p" aria-pressed={z === 0} onClick={() => setZ(0)}>A pie</button>
          <button type="button" className="filtro-p" aria-pressed={z === 1} onClick={() => setZ(1)}>Montado</button>
        </div>
        <div className="ml-auto flex items-center gap-3">
          <span className="text-xs text-[var(--text-2)]" aria-live="polite">{aviso || (sucio ? "Cambios sin guardar" : `${total} cuadros con ajuste`)}</span>
          <button type="button" className="boton-p" onClick={guardar} disabled={!puedeGuardar || !sucio}
            title={puedeGuardar ? "" : "Hace falta el rol mapeador o admin"}>Guardar</button>
        </div>
      </div>

      <div className="mt-4 grid gap-5 2xl:grid-cols-[auto_minmax(0,1fr)]">
        <section className="self-start rounded border border-[var(--border)] bg-[var(--bg-2)]">
          <div className="flex flex-wrap items-center gap-2 border-b border-[var(--border)] px-3 py-2 text-sm">
            <span className="text-[var(--text)]">{DIRS[sel[0]]} · {sel[1] === 0 ? "reposo" : `paso ${sel[1]}`}</span>
            <span className="num text-[var(--text-2)]">dx {v[0] > 0 ? "+" : ""}{v[0]} · dy {v[1] > 0 ? "+" : ""}{v[1]}</span>
            <span className="ml-auto flex gap-1">
              <button type="button" className="boton-p" aria-label="Izquierda" onClick={() => mover(-1, 0)}>←</button>
              <button type="button" className="boton-p" aria-label="Arriba" onClick={() => mover(0, -1)}>↑</button>
              <button type="button" className="boton-p" aria-label="Abajo" onClick={() => mover(0, 1)}>↓</button>
              <button type="button" className="boton-p" aria-label="Derecha" onClick={() => mover(1, 0)}>→</button>
            </span>
          </div>
          <canvas ref={zoom} className="block max-w-full" style={{ imageRendering: "pixelated", width: 512, aspectRatio: "1" }} />
          <div className="flex flex-wrap items-center gap-2 border-t border-[var(--border)] px-3 py-2 text-sm">
            <button type="button" className="boton-p" onClick={reiniciar} disabled={!v[0] && !v[1]}>Quitar ajuste</button>
            <button type="button" className="boton-p" onClick={aDireccion}>Igual en los 9 cuadros de {DIRS[sel[0]]}</button>
            <label className="ml-auto flex cursor-pointer items-center gap-2 text-[var(--text-2)]">
              <input type="checkbox" className="accent-[var(--accent)]" checked={cebolla} onChange={(e) => setCebolla(e.target.checked)} />
              Cuadro anterior
            </label>
          </div>
        </section>

        <div className="min-w-0 space-y-5">
          <section>
            <h2 className="mb-2 text-sm text-[var(--text-2)]">Caminata en vivo · N E S O</h2>
            <canvas ref={vivo} className="block max-w-full" style={{ imageRendering: "pixelated" }} />
          </section>
          <section>
            <h2 className="mb-2 text-sm text-[var(--text-2)]">Todos los cuadros · filas N E S O, columnas reposo y pasos 1-8 · toca uno para editarlo</h2>
            <div className="overflow-x-auto">
              <canvas ref={rejilla} onClick={clic} className="block cursor-pointer" style={{ imageRendering: "pixelated", width: COLS * 96 }} />
            </div>
          </section>
          <p className="max-w-[80ch] text-xs leading-relaxed text-[var(--text-2)]">
            Flechas: mover el sombrero 1 píxel · A/D: cuadro anterior/siguiente · W/S: dirección. El punto de partida es el ancla de
            la máscara (cuadrito rojo), igual que capa_sombrero.py; aquí solo se guarda la corrección. Guardar escribe en
            arte/anclas/; para verlo en el juego hay que rehacer el atuendo (rehacer.sh + anadir-criaturas.py), que sigue
            siendo un paso aparte con tu OK.
          </p>
        </div>
      </div>
    </div>
  );
}
