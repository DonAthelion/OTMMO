"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

export function InterruptorDungeon({ id, nombre, habilitada, puedeCambiar }: { id: string; nombre: string; habilitada: boolean; puedeCambiar: boolean }) {
  const router = useRouter();
  const [ocupado, setOcupado] = useState(false);
  const [error, setError] = useState("");
  async function cambiar() {
    const nueva = !habilitada;
    if (!nueva && !confirm(`¿Cerrar «${nombre}» por mantenimiento? Nadie podrá entrar (las copias abiertas terminan). Rige en el servidor en unos 15 s.`)) return;
    setOcupado(true);
    setError("");
    const r = await fetch(`${BASE}/api/dungeons/${id}`, { method: "PATCH", headers: { "content-type": "application/json" }, body: JSON.stringify({ habilitada: nueva }) });
    const j = await r.json().catch(() => ({}));
    setOcupado(false);
    if (!r.ok) return setError(j.error || `Error ${r.status}`);
    router.refresh();
  }
  return (
    <div className="flex items-center gap-3">
      <button
        role="switch"
        aria-checked={habilitada}
        aria-label={`${habilitada ? "Cerrar" : "Abrir"} ${nombre}`}
        disabled={!puedeCambiar || ocupado}
        title={puedeCambiar ? undefined : "Hace falta el rol Administrador"}
        onClick={cambiar}
        className={`relative h-6 w-11 shrink-0 rounded-full border transition-colors duration-150 disabled:opacity-50 ${habilitada ? "border-success/60 bg-success/30" : "border-border-strong bg-surface-2"}`}
      >
        <span className={`absolute top-0.5 h-4 w-4 rounded-full bg-fg-strong transition-all duration-150 ${habilitada ? "left-6" : "left-0.5"}`} />
      </button>
      <span className={`chip ${habilitada ? "chip-ok" : "chip-mal"}`}>{habilitada ? "Habilitada" : "Cerrada por mantenimiento"}</span>
      {error && <span className="text-sm text-danger" role="alert">{error}</span>}
    </div>
  );
}
