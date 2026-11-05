"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

// Sección «Clima por región» de /anuncios: el clima vigente de cada región (otmmo_clima, lo escribe server/scripts/
// clima.lua) y, por fila, forzar uno durante N minutos o devolver la región a su ciclo. El juego lo recoge en ≤ 10 s.
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

type Fila = { region: string; nombre: string; tipo: string; hasta: number; forzado_por: string; orden: string };

function quedan(hasta: number) {
  const s = hasta - Math.floor(Date.now() / 1000);
  return s <= 0 ? "cambiando" : `${Math.ceil(s / 60)} min`;
}

function FilaClima({ f, tipos }: { f: Fila; tipos: Record<string, string> }) {
  const router = useRouter();
  const [tipo, setTipo] = useState(f.tipo === "despejado" ? "lluvia" : f.tipo);
  const [minutos, setMinutos] = useState(30);
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);

  async function mandar(t: string) {
    setOcupado(true);
    setMsg(null);
    try {
      const r = await fetch(`${BASE}/api/clima`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ region: f.region, tipo: t, minutos }),
      });
      const j = await r.json().catch(() => ({}));
      setMsg({ ok: r.ok, t: r.ok ? j.mensaje : j.error || `Error ${r.status}` });
      if (r.ok) setTimeout(() => router.refresh(), 11000);
    } finally {
      setOcupado(false);
    }
  }

  return (
    <tr>
      <td className="font-medium text-fg-strong">{f.nombre}</td>
      <td>
        <span className={`chip ${f.forzado_por ? "chip-oro" : ""}`}>{tipos[f.tipo] || f.tipo}</span>
        {f.orden && <div className="mt-1 text-xs text-fg-faint">orden pendiente: {f.orden === "soltar" ? "volver al ciclo" : tipos[f.orden] || f.orden}</div>}
      </td>
      <td className="whitespace-nowrap tabular-nums">{quedan(f.hasta)}</td>
      <td className="text-sm">{f.forzado_por || <span className="text-fg-faint">ciclo normal</span>}</td>
      <td>
        <div className="flex flex-wrap items-center gap-2">
          <select className="campo w-[150px]" value={tipo} onChange={(e) => setTipo(e.target.value)} aria-label={`Clima para ${f.nombre}`}>
            {Object.entries(tipos).map(([id, n]) => <option key={id} value={id}>{n}</option>)}
          </select>
          <input className="campo w-[80px]" type="number" min={5} max={240} value={minutos} onChange={(e) => setMinutos(Number(e.target.value))} aria-label="Minutos" title="Minutos (5-240)" />
          <button className="boton boton-oro" disabled={ocupado} onClick={() => mandar(tipo)}>{ocupado ? "…" : "Forzar"}</button>
          <button className="boton" disabled={ocupado || !f.forzado_por} onClick={() => mandar("soltar")} title="Sortea ya un clima de su tabla y sigue cambiando sola">Volver al ciclo</button>
        </div>
        {msg && <div className={`mt-1 text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</div>}
      </td>
    </tr>
  );
}

export function ClimaForm({ filas, tipos }: { filas: Fila[]; tipos: Record<string, string> }) {
  if (filas.length === 0)
    return <p className="text-sm text-fg-muted">El juego todavía no ha escrito el clima (server/scripts/clima.lua lo hace al arrancar).</p>;
  return (
    <div className="desplazable">
      <table className="tabla">
        <thead>
          <tr><th>Región</th><th>Ahora</th><th>Queda</th><th>Forzado por</th><th>Forzar</th></tr>
        </thead>
        <tbody>
          {filas.map((f) => <FilaClima key={f.region} f={f} tipos={tipos} />)}
        </tbody>
      </table>
    </div>
  );
}
