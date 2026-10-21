"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

async function llamar(url: string, metodo: string, cuerpo?: unknown) {
  const r = await fetch(BASE + url, {
    method: metodo,
    headers: { "content-type": "application/json" },
    body: cuerpo === undefined ? undefined : JSON.stringify(cuerpo),
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
  return j;
}

export function BotonAccion({
  url,
  metodo = "POST",
  texto,
  confirmar,
  clase = "boton",
  deshabilitado,
  titulo,
}: {
  url: string;
  metodo?: string;
  texto: string;
  confirmar?: string;
  clase?: string;
  deshabilitado?: boolean;
  titulo?: string;
}) {
  const router = useRouter();
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  return (
    <div className="flex flex-col items-start gap-2">
      <button
        className={clase}
        disabled={ocupado || deshabilitado}
        title={titulo}
        onClick={async () => {
          if (confirmar && !window.confirm(confirmar)) return;
          setOcupado(true);
          setMsg(null);
          try {
            const j = await llamar(url, metodo);
            setMsg({ ok: true, t: j.mensaje || "Hecho" });
            router.refresh();
          } catch (e) {
            setMsg({ ok: false, t: (e as Error).message });
          } finally {
            setOcupado(false);
          }
        }}
      >
        {ocupado ? "…" : texto}
      </button>
      {msg && <span className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</span>}
    </div>
  );
}

const DURACIONES = [
  { h: 1, t: "1 hora" },
  { h: 24, t: "1 día" },
  { h: 72, t: "3 días" },
  { h: 168, t: "7 días" },
  { h: 720, t: "30 días" },
  { h: 0, t: "Permanente" },
];

export function FormBaneo({ cuentaId, cuenta }: { cuentaId: number; cuenta: string }) {
  const router = useRouter();
  const [motivo, setMotivo] = useState("");
  const [horas, setHoras] = useState(24);
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  return (
    <form
      className="space-y-3"
      onSubmit={async (e) => {
        e.preventDefault();
        const dur = DURACIONES.find((d) => d.h === horas)?.t || `${horas} h`;
        if (!window.confirm(`¿Banear la cuenta «${cuenta}» (${dur})?\nMotivo: ${motivo}`)) return;
        setOcupado(true);
        setMsg(null);
        try {
          const j = await llamar("/api/baneos", "POST", { cuentaId, motivo, horas });
          setMsg({ ok: true, t: j.mensaje });
          setMotivo("");
          router.refresh();
        } catch (er) {
          setMsg({ ok: false, t: (er as Error).message });
        } finally {
          setOcupado(false);
        }
      }}
    >
      <div>
        <label className="ceja mb-2 block" htmlFor="motivo">Motivo (lo verá el jugador al entrar)</label>
        <input id="motivo" name="motivo" className="campo" maxLength={255} required value={motivo} onChange={(e) => setMotivo(e.target.value)} />
      </div>
      <div>
        <label className="ceja mb-2 block" htmlFor="duracion">Duración</label>
        <select id="duracion" name="duracion" className="campo" value={horas} onChange={(e) => setHoras(Number(e.target.value))}>
          {DURACIONES.map((d) => (
            <option key={d.h} value={d.h}>{d.t}</option>
          ))}
        </select>
      </div>
      <button className="boton boton-peligro" disabled={ocupado || !motivo.trim()}>{ocupado ? "…" : "Banear cuenta"}</button>
      {msg && <p className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</p>}
    </form>
  );
}
