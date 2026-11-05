"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";
import { BotonAccion } from "@/components/Acciones";

// Una fila por red en /redes: estado, la URI de redirección para copiar en la app de desarrollador, el formulario de
// claves (el secreto nunca se muestra: solo se sobrescribe) y Conectar / Desconectar.
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

export type FilaRed = {
  red: string; nombre: string; portal: string; etiquetaId: string; etiquetaSecreto: string; etiquetaExtra?: string; extra: string; vuelta: string;
  tieneClaves: boolean; clientId: string; conectado: boolean; cuenta: string; nota: string;
};

export function RedesConexion({ f }: { f: FilaRed }) {
  const router = useRouter();
  const [abierto, setAbierto] = useState(!f.tieneClaves);
  const [id, setId] = useState(f.clientId);
  const [secreto, setSecreto] = useState("");
  const [extra, setExtra] = useState(f.extra);
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  const [copiado, setCopiado] = useState(false);

  const estado = f.conectado
    ? { t: `Conectado · ${f.cuenta}`, c: "chip chip-ok" }
    : f.tieneClaves ? { t: "Claves guardadas, sin conectar", c: "chip chip-oro" } : { t: "Sin claves", c: "chip" };

  async function guardar(e: React.FormEvent) {
    e.preventDefault();
    setOcupado(true);
    setMsg(null);
    try {
      const r = await fetch(`${BASE}/api/redes/claves`, {
        method: "POST", headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ red: f.red, clientId: id, clientSecret: secreto, extra }),
      });
      const j = await r.json().catch(() => ({}));
      if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
      setMsg({ ok: true, t: j.mensaje });
      setSecreto("");
      setAbierto(false);
      router.refresh();
    } catch (err) {
      setMsg({ ok: false, t: (err as Error).message });
    } finally {
      setOcupado(false);
    }
  }

  return (
    <div className="grid gap-4 py-6 first:pt-0 last:pb-0 md:grid-cols-[200px_1fr]">
      <div>
        <h3 className="text-lg font-semibold text-fg-strong">{f.nombre}</h3>
        <span className={`${estado.c} mt-2 inline-block`}>{estado.t}</span>
      </div>
      <div className="min-w-0 space-y-4">
        <p className="text-sm text-fg-muted">{f.nota}</p>
        <div>
          <span className="ceja mb-1 block">URI de redirección (pégala en la app de {f.portal})</span>
          <div className="flex flex-wrap items-center gap-2">
            <code className="mono break-all rounded bg-surface-2 px-2 py-1 text-sm text-fg-strong">{f.vuelta}</code>
            <button className="boton" type="button" onClick={() => { navigator.clipboard?.writeText(f.vuelta); setCopiado(true); setTimeout(() => setCopiado(false), 1500); }}>
              {copiado ? "Copiada" : "Copiar"}
            </button>
          </div>
        </div>
        {abierto ? (
          <form onSubmit={guardar} className="grid max-w-[640px] gap-4 sm:grid-cols-2">
            <label className="block">
              <span className="ceja mb-2 block">{f.etiquetaId}</span>
              <input className="campo mono" autoComplete="off" spellCheck={false} value={id} onChange={(e) => setId(e.target.value)} required />
            </label>
            <label className="block">
              <span className="ceja mb-2 block">{f.etiquetaSecreto}</span>
              <input className="campo mono" type="password" autoComplete="new-password" spellCheck={false} value={secreto} onChange={(e) => setSecreto(e.target.value)} required
                placeholder={f.tieneClaves ? "Guardado: escribe uno nuevo para cambiarlo" : ""} />
            </label>
            {f.etiquetaExtra && (
              <label className="block sm:col-span-2">
                <span className="ceja mb-2 block">{f.etiquetaExtra}</span>
                <input className="campo mono" autoComplete="off" spellCheck={false} inputMode="numeric" value={extra} onChange={(e) => setExtra(e.target.value)} required />
              </label>
            )}
            <div className="flex gap-2 sm:col-span-2">
              <button className="boton boton-oro" disabled={ocupado}>{ocupado ? "…" : "Guardar claves"}</button>
              {f.tieneClaves && <button className="boton" type="button" onClick={() => setAbierto(false)}>Cancelar</button>}
            </div>
          </form>
        ) : (
          <div className="flex flex-wrap items-start gap-2">
            <a className={`boton ${f.conectado ? "" : "boton-oro"}`} href={`${BASE}/api/redes/conectar/${f.red}`}>{f.conectado ? "Volver a conectar" : "Conectar"}</a>
            <button className="boton" type="button" onClick={() => setAbierto(true)}>Cambiar claves</button>
            {f.conectado && <BotonAccion url={`/api/redes/desconectar/${f.red}`} texto="Desconectar" confirmar={`¿Desconectar ${f.nombre}? La cola no podrá publicar ahí hasta que vuelvas a conectar.`} />}
          </div>
        )}
        {msg && <p className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</p>}
      </div>
    </div>
  );
}
