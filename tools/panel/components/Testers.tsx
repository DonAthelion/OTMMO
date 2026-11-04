"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

export function FormTester() {
  const router = useRouter();
  const [id, setId] = useState("");
  const [nombre, setNombre] = useState("");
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
          const r = await fetch(BASE + "/api/testers", { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ discordId: id, nombre }) });
          const j = await r.json().catch(() => ({}));
          if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
          setMsg({ ok: true, t: j.mensaje });
          setId("");
          setNombre("");
          router.refresh();
        } catch (er) {
          setMsg({ ok: false, t: (er as Error).message });
        } finally {
          setOcupado(false);
        }
      }}
    >
      <div>
        <label className="ceja mb-2 block" htmlFor="discord-id">ID de Discord</label>
        <input id="discord-id" className="campo font-mono" inputMode="numeric" required value={id} onChange={(e) => setId(e.target.value.trim())} placeholder="Clic derecho → Copiar ID" />
      </div>
      <div>
        <label className="ceja mb-2 block" htmlFor="discord-nombre">Nombre (para reconocerlo)</label>
        <input id="discord-nombre" className="campo" maxLength={64} value={nombre} onChange={(e) => setNombre(e.target.value)} />
      </div>
      <button className="boton" disabled={ocupado || !id}>{ocupado ? "…" : "Dar acceso"}</button>
      {msg && <p className={`w-full text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</p>}
    </form>
  );
}
