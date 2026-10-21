"use client";
import { useEffect, useRef, useState } from "react";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
type Trabajo = { id: string; estado: "corriendo" | "ok" | "fallo"; inicio: number; fin?: number };

const PASOS = ["Validar la fuente", "Combinar el mundo", "Validar el combinado", "Canary aislado", "Diferencias", "Jugadores conectados"];

export function PublicarEnSeco({ inicial, puedeLanzar, habilitado, conectados }: { inicial: Trabajo | null; puedeLanzar: boolean; habilitado: boolean; conectados: number | null }) {
  const [t, setT] = useState<Trabajo | null>(inicial);
  const [log, setLog] = useState("");
  const [error, setError] = useState("");
  const [final, setFinal] = useState("");
  const pre = useRef<HTMLPreElement>(null);

  useEffect(() => {
    if (!t) return;
    let vivo = true;
    const tick = async () => {
      const r = await fetch(`${BASE}/api/mapas/en-seco/${t.id}`).then((x) => x.json()).catch(() => null);
      if (!vivo || !r?.trabajo) return;
      setLog(r.log);
      if (r.trabajo.estado !== t.estado) setT(r.trabajo);
      if (r.trabajo.estado === "corriendo") setTimeout(tick, 2000);
    };
    tick();
    return () => {
      vivo = false;
    };
  }, [t?.id, t?.estado]); // eslint-disable-line react-hooks/exhaustive-deps

  useEffect(() => {
    pre.current?.scrollTo({ top: pre.current.scrollHeight });
  }, [log]);

  const hechos = (log.match(/^== PASO (\d)/gm) || []).length;
  const corriendo = t?.estado === "corriendo";

  return (
    <div className="min-w-0 space-y-6">
      <section className="tarjeta">
        <div className="flex flex-col gap-4 sm:flex-row sm:items-center sm:justify-between">
          <div>
            <h2 className="font-semibold text-fg-strong">Ensayo en seco</h2>
            <p className="mt-1 text-sm text-fg-muted">Valida, combina y carga el mapa en un Canary aislado. No toca server/world ni el servidor del juego. Tarda de 1 a 4 minutos.</p>
          </div>
          <button
            className="boton boton-oro shrink-0"
            disabled={!puedeLanzar || corriendo}
            onClick={async () => {
              setError("");
              setFinal("");
              setLog("");
              const r = await fetch(`${BASE}/api/mapas/en-seco`, { method: "POST" });
              const j = await r.json().catch(() => ({}));
              if (!r.ok) return setError(j.error || `Error ${r.status}`);
              setT(j.trabajo);
            }}
          >
            {corriendo ? "En curso…" : "Ejecutar en seco"}
          </button>
        </div>
        {error && <p className="mt-3 text-sm text-danger">{error}</p>}
        <ol className="mt-5 grid grid-cols-2 gap-2 sm:grid-cols-3 lg:grid-cols-6">
          {PASOS.map((p, i) => {
            const n = i + 1;
            const estado = !t ? "" : n < hechos || (n === hechos && t.estado === "ok") ? "ok" : n === hechos ? (t.estado === "fallo" ? "mal" : "corre") : "";
            return (
              <li key={p} className={`rounded-xl border px-3 py-2 text-xs ${estado === "ok" ? "border-success/40 text-[#9fdcb2]" : estado === "mal" ? "border-danger/50 text-[#f3b2bb]" : estado === "corre" ? "border-accent/50 text-accent-fg" : "border-border text-fg-faint"}`}>
                <span className="mono mr-1">{n}</span>
                {p}
              </li>
            );
          })}
        </ol>
        {t && (
          <div className="mt-4 flex items-center gap-2 text-sm">
            <span className={`chip ${t.estado === "ok" ? "chip-ok" : t.estado === "fallo" ? "chip-mal" : "chip-oro"}`}>
              {t.estado === "ok" ? "OK" : t.estado === "fallo" ? "FALLO" : "corriendo"}
            </span>
            <span className="mono text-xs text-fg-faint">{t.id}</span>
          </div>
        )}
        {log && (
          <pre ref={pre} className="mono mt-4 max-h-[460px] overflow-auto rounded-2xl border border-border bg-inset p-4 text-[12px] leading-relaxed text-fg" data-testid="log">
            {log}
          </pre>
        )}
      </section>

      <section className="tarjeta border-dashed">
        <div className="ceja">Paso final</div>
        <h2 className="mt-2 font-semibold text-fg-strong">Copiar a server/world y reiniciar el servidor</h2>
        <p className="mt-2 text-sm text-fg-muted">
          Reinicia Canary: {conectados === null ? "no se sabe cuántos jugadores hay conectados" : conectados === 1 ? "1 jugador conectado se caería" : `${conectados} jugadores conectados se caerían`}.
        </p>
        <div className="mt-4 rounded-2xl border border-warn/40 bg-warn/10 px-4 py-3 text-sm text-[#f2c39a]">
          <strong>Pendiente de autorización.</strong> Este paso está implementado (tools/panel/publicar.sh) pero deshabilitado hasta que el responsable del
          servidor lo apruebe.
        </div>
        <button
          className="boton boton-peligro mt-4"
          disabled={!habilitado || t?.estado !== "ok"}
          title={habilitado ? "" : "Pendiente de autorización"}
          onClick={async () => {
            if (!t || !window.confirm("Esto copia el mapa a server/world y REINICIA el servidor. ¿Seguir?")) return;
            const r = await fetch(`${BASE}/api/mapas/publicar`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ id: t.id }) });
            const j = await r.json().catch(() => ({}));
            setFinal(j.mensaje || j.error || `Error ${r.status}`);
          }}
        >
          Copiar a server/world y reiniciar
        </button>
        {final && <p className="mt-3 text-sm text-fg">{final}</p>}
      </section>
    </div>
  );
}
