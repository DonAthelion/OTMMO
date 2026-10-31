"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

async function enviar(accion: string, dato: string, motivo = "") {
  const r = await fetch(`${BASE}/api/tocadiscos`, {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ accion, dato, motivo }),
  });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
  return String(j.mensaje || "Hecho");
}

/** Un botón (apagar un tocadiscos, bloquear el vídeo que suena, desbloquear) con confirmación y resultado. */
export function BotonTocadiscos({ accion, dato, texto, confirmar, peligro }: { accion: string; dato: string; texto: string; confirmar?: string; peligro?: boolean }) {
  const router = useRouter();
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  return (
    <span className="inline-flex flex-col items-start gap-1">
      <button
        className={`boton ${peligro ? "boton-peligro" : ""}`}
        disabled={ocupado}
        onClick={async () => {
          if (confirmar && !window.confirm(confirmar)) return;
          setOcupado(true);
          setMsg(null);
          try {
            setMsg({ ok: true, t: await enviar(accion, dato) });
            setTimeout(() => router.refresh(), 6000);
          } catch (e) {
            setMsg({ ok: false, t: (e as Error).message });
          } finally {
            setOcupado(false);
          }
        }}
      >
        {ocupado ? "…" : texto}
      </button>
      {msg && (
        <span className={`text-xs ${msg.ok ? "text-success" : "text-danger"}`} role="status">
          {msg.t}
        </span>
      )}
    </span>
  );
}

/** Bloquear un vídeo por enlace o id, con motivo (queda en la lista negra). */
export function BloquearVideo() {
  const router = useRouter();
  const [enlace, setEnlace] = useState("");
  const [motivo, setMotivo] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);
  return (
    <form
      className="flex flex-wrap items-end gap-3"
      onSubmit={async (e) => {
        e.preventDefault();
        setOcupado(true);
        setMsg(null);
        try {
          setMsg({ ok: true, t: await enviar("bloquear", enlace, motivo) });
          setEnlace("");
          setMotivo("");
          router.refresh();
        } catch (er) {
          setMsg({ ok: false, t: (er as Error).message });
        } finally {
          setOcupado(false);
        }
      }}
    >
      <label className="flex min-w-[260px] flex-1 flex-col gap-1">
        <span className="ceja">Enlace de YouTube o id</span>
        <input className="campo" required value={enlace} onChange={(e) => setEnlace(e.target.value)} placeholder="https://youtu.be/…" />
      </label>
      <label className="flex min-w-[220px] flex-1 flex-col gap-1">
        <span className="ceja">Motivo (solo lo ve el staff)</span>
        <input className="campo" maxLength={255} value={motivo} onChange={(e) => setMotivo(e.target.value)} placeholder="Ofensivo, ruido, spam…" />
      </label>
      <button className="boton boton-peligro" disabled={ocupado || !enlace.trim()}>
        {ocupado ? "…" : "Bloquear vídeo"}
      </button>
      {msg && (
        <p className={`basis-full text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">
          {msg.t}
        </p>
      )}
    </form>
  );
}
