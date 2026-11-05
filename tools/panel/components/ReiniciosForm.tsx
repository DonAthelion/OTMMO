"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import { AccionPeligrosa } from "./AccionPeligrosa";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
type Cfg = { activado: boolean; horas: string[]; zona: string; avisoMin: number };

export function ReiniciosForm({ inicial, mensajes, proximo, puedeCambiar, ejecutorListo }: { inicial: Cfg; mensajes: string[]; proximo: string | null; puedeCambiar: boolean; ejecutorListo: boolean }) {
  const router = useRouter();
  const [c, setC] = useState<Cfg>(inicial);
  const [nueva, setNueva] = useState("");
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [minAhora, setMinAhora] = useState(0);

  function añadir() {
    if (!/^([01][0-9]|2[0-3]):[0-5][0-9]$/.test(nueva)) return setMsg({ ok: false, t: "Escribe la hora como HH:MM (24 h)" });
    if (c.horas.includes(nueva)) return;
    setC({ ...c, horas: [...c.horas, nueva].sort() });
    setNueva("");
    setMsg(null);
  }
  async function guardar() {
    setMsg(null);
    const r = await fetch(`${BASE}/api/reinicios`, { method: "PUT", headers: { "content-type": "application/json" }, body: JSON.stringify(c) });
    const j = await r.json().catch(() => ({}));
    if (!r.ok) return setMsg({ ok: false, t: j.error || `Error ${r.status}` });
    setMsg({ ok: true, t: j.mensaje });
    router.refresh();
  }

  return (
    <div className="space-y-8">
      <section className="seccion">
        <h2 className="seccion-titulo mb-4">Reinicio automático</h2>
        <label className="opcion mb-5 max-w-md">
          <input type="checkbox" checked={c.activado} disabled={!puedeCambiar} onChange={(e) => setC({ ...c, activado: e.target.checked })} />
          <span className="marca" />
          <span>Activado {c.activado ? "" : <span className="text-fg-faint">(desactivado: el temporizador del host no hace nada)</span>}</span>
        </label>
        <div className="grid gap-5 md:grid-cols-2">
          <div>
            <div className="ceja mb-2">Horas diarias</div>
            <div className="mb-3 flex flex-wrap gap-2" data-testid="horas">
              {c.horas.length === 0 && <span className="text-sm text-fg-faint">Ninguna</span>}
              {c.horas.map((h) => (
                <span key={h} className="chip chip-oro mono">
                  {h}
                  {puedeCambiar && <button aria-label={`Quitar ${h}`} className="ml-2 text-fg-muted hover:text-fg-strong" onClick={() => setC({ ...c, horas: c.horas.filter((x) => x !== h) })}>×</button>}
                </span>
              ))}
            </div>
            {puedeCambiar && (
              <div className="flex gap-2">
                <input className="campo max-w-[8rem]" placeholder="06:00" value={nueva} onChange={(e) => setNueva(e.target.value)} onKeyDown={(e) => e.key === "Enter" && añadir()} aria-label="Nueva hora" />
                <button className="boton" onClick={añadir}>Añadir hora</button>
              </div>
            )}
          </div>
          <div className="space-y-4">
            <label className="block">
              <span className="ceja mb-2 block">Zona horaria</span>
              <input className="campo max-w-xs" value={c.zona} disabled={!puedeCambiar} onChange={(e) => setC({ ...c, zona: e.target.value })} />
            </label>
            <label className="block">
              <span className="ceja mb-2 block">Avisar a los jugadores (minutos antes, 0-60)</span>
              <input className="campo max-w-[8rem]" type="number" min={0} max={60} value={c.avisoMin} disabled={!puedeCambiar} onChange={(e) => setC({ ...c, avisoMin: Number(e.target.value) })} />
            </label>
          </div>
        </div>
        {puedeCambiar && (
          <div className="mt-5 flex items-center gap-3">
            <button className="boton boton-oro" onClick={guardar}>Guardar configuración</button>
            {msg && <span className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</span>}
          </div>
        )}
        <p className="mt-4 text-sm text-fg-muted">{proximo ? <>Próximo reinicio: <strong className="text-fg-strong">{proximo}</strong>.</> : "Sin reinicio programado."}</p>
      </section>

      <section className="seccion">
        <h2 className="seccion-titulo mb-3">Mensajes de la cuenta atrás</h2>
        <ol className="space-y-1 text-sm text-fg-muted" data-testid="mensajes">
          {mensajes.map((m) => <li key={m}>{m}</li>)}
        </ol>
        <p className="mt-3 text-xs text-fg-faint">Con el juego al día sale UN anuncio de mantenimiento (banner con cuenta atrás que vuelve en cada marca; ver Anuncios) y se copia en #avisos de Discord; con scripts viejos, como antes, texto global en cada marca (tabla otmmo_avisos). Con 0 minutos solo se avisa en el instante del reinicio.</p>
      </section>

      {puedeCambiar && (
        <section className="seccion">
          <h2 className="seccion-titulo mb-3">Reiniciar ahora</h2>
          <label className="mb-4 block">
            <span className="ceja mb-2 block">Cuenta atrás antes de reiniciar (0 = inmediato, máx. 10 min)</span>
            <input className="campo max-w-[8rem]" type="number" min={0} max={10} value={minAhora} onChange={(e) => setMinAhora(Math.max(0, Math.min(10, Number(e.target.value) || 0)))} />
          </label>
          <AccionPeligrosa texto="Reiniciar el servidor" palabra="REINICIAR" url="/api/reinicios/ahora" extra={{ minutos: minAhora }} deshabilitado={!ejecutorListo}
            motivo="El ejecutor del host no está habilitado en este panel (PANEL_PUBLICAR_HABILITADO / PANEL_EJECUTOR)." />
        </section>
      )}
    </div>
  );
}
