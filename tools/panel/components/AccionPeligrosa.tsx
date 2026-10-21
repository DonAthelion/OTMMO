"use client";
import { useEffect, useRef, useState } from "react";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
type Jugador = { nombre: string; nivel: number };
type Estado = { estado: "pendiente" | "corriendo" | "ok" | "fallo"; codigo: number | null; log: string };

/**
 * Confirmación en línea (sin modal) para lo que reinicia el juego: enseña la lista REAL de conectados (consulta fresca),
 * pide escribir la palabra y manda esa misma lista; el servidor la vuelve a comprobar antes de pedir la acción.
 */
export function AccionPeligrosa({
  texto,
  palabra,
  url,
  extra,
  deshabilitado,
  motivo,
}: {
  texto: string;
  palabra: string;
  url: string;
  extra?: Record<string, unknown>;
  deshabilitado?: boolean;
  motivo?: string;
}) {
  const [abierto, setAbierto] = useState(false);
  const [lista, setLista] = useState<Jugador[] | null>(null);
  const [errorLista, setErrorLista] = useState("");
  const [escrito, setEscrito] = useState("");
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [accion, setAccion] = useState<string | null>(null);
  const [estado, setEstado] = useState<Estado | null>(null);
  const pre = useRef<HTMLPreElement>(null);

  async function cargar() {
    setErrorLista("");
    const r = await fetch(`${BASE}/api/conectados`).then((x) => x.json()).catch(() => null);
    if (!r?.ok) return setErrorLista(r?.error || "El servidor no responde al protocolo de estado");
    setLista(r.jugadores);
  }

  useEffect(() => {
    if (!accion) return;
    let vivo = true;
    const tick = async () => {
      const r = await fetch(`${BASE}/api/acciones/${accion}`).then((x) => (x.ok ? x.json() : null)).catch(() => null);
      if (!vivo) return;
      if (r) setEstado(r);
      if (!r || r.estado === "pendiente" || r.estado === "corriendo") setTimeout(tick, 2500);
    };
    tick();
    return () => {
      vivo = false;
    };
  }, [accion]);

  useEffect(() => {
    pre.current?.scrollTo({ top: pre.current.scrollHeight });
  }, [estado?.log]);

  if (!abierto)
    return (
      <div className="space-y-2">
        <button
          className="boton boton-peligro"
          disabled={deshabilitado}
          title={deshabilitado ? motivo : undefined}
          onClick={() => {
            setAbierto(true);
            cargar();
          }}
        >
          {texto}…
        </button>
        {deshabilitado && motivo && <p className="text-xs text-fg-faint">{motivo}</p>}
      </div>
    );

  return (
    <div className="space-y-4 rounded-2xl border border-danger/40 bg-danger/5 p-4">
      <div>
        <div className="text-sm font-semibold text-fg-strong">Conectados ahora (se caerán)</div>
        {errorLista && <p className="mt-2 text-sm text-danger">{errorLista}</p>}
        {lista === null && !errorLista && <div className="esqueleto mt-2 h-6 w-48" />}
        {lista && (
          <ul className="mt-2 text-sm" data-testid="conectados">
            {lista.length === 0 ? <li className="text-fg-muted">Nadie</li> : lista.map((j) => <li key={j.nombre}>{j.nombre} <span className="text-fg-faint">· nivel {j.nivel}</span></li>)}
          </ul>
        )}
        <button className="mt-2 text-xs text-fg-muted underline-offset-2 hover:underline" onClick={cargar}>Actualizar lista</button>
      </div>
      {!accion && (
        <form
          className="space-y-3"
          onSubmit={async (e) => {
            e.preventDefault();
            setMsg(null);
            const r = await fetch(BASE + url, {
              method: "POST",
              headers: { "content-type": "application/json" },
              body: JSON.stringify({ ...extra, confirmacion: escrito, conectadosVistos: (lista || []).map((j) => j.nombre) }),
            });
            const j = await r.json().catch(() => ({}));
            if (r.status === 409 && j.conectados) cargar();
            if (!r.ok) return setMsg({ ok: false, t: j.error || `Error ${r.status}` });
            setMsg({ ok: true, t: j.mensaje });
            setAccion(j.id);
          }}
        >
          <label className="block">
            <span className="ceja mb-2 block">Escribe {palabra} para confirmar</span>
            <input className="campo max-w-xs" value={escrito} onChange={(e) => setEscrito(e.target.value)} autoComplete="off" />
          </label>
          <div className="flex flex-wrap gap-2">
            <button className="boton boton-peligro" disabled={escrito.trim().toUpperCase() !== palabra || lista === null}>{texto}</button>
            <button type="button" className="boton" onClick={() => setAbierto(false)}>Cancelar</button>
          </div>
        </form>
      )}
      {msg && <p className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</p>}
      {estado && (
        <div>
          <span className={`chip ${estado.estado === "ok" ? "chip-ok" : estado.estado === "fallo" ? "chip-mal" : "chip-oro"}`}>
            {estado.estado === "pendiente" ? "en cola del ejecutor" : estado.estado}
          </span>
          {estado.log && <pre ref={pre} className="mono mt-3 max-h-72 overflow-auto rounded-xl border border-border bg-inset p-3 text-[12px]">{estado.log}</pre>}
        </div>
      )}
    </div>
  );
}
