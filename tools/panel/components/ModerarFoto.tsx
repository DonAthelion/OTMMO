"use client";
import { useState } from "react";
import { useRouter } from "next/navigation";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

// Acciones de una foto en la cola: aprobar (un clic), rechazar (motivo obligatorio: lo lee el jugador en una carta) y
// borrar (con confirmación). Los motivos frecuentes se eligen de una lista y se pueden retocar.
export function ModerarFoto({ id, estado, titulo, motivos }: { id: number; estado: number; titulo: string; motivos: string[] }) {
  const router = useRouter();
  const [rechazando, setRechazando] = useState(false);
  const [motivo, setMotivo] = useState("");
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);

  async function hacer(accion: "aprobar" | "rechazar" | "borrar") {
    if (accion === "borrar" && !window.confirm(`¿Borrar «${titulo || "sin título"}»? Sale de la web, de los marcos y del juego.`)) return;
    setOcupado(true);
    setMsg(null);
    try {
      const r = await fetch(`${BASE}/api/fotos/${id}`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ accion, motivo }),
      });
      const j = await r.json().catch(() => ({}));
      if (!r.ok) throw new Error(j.error || `Error ${r.status}`);
      setMsg({ ok: true, t: j.mensaje || "Hecho" });
      setRechazando(false);
      router.refresh();
    } catch (e) {
      setMsg({ ok: false, t: (e as Error).message });
    } finally {
      setOcupado(false);
    }
  }

  return (
    <div className="space-y-3">
      {!rechazando ? (
        <div className="flex flex-wrap items-center gap-2">
          {estado !== 1 && (
            <button className="boton boton-oro" disabled={ocupado} onClick={() => hacer("aprobar")}>
              Aprobar
            </button>
          )}
          {estado !== 2 && (
            <button className="boton" disabled={ocupado} onClick={() => setRechazando(true)}>
              Rechazar…
            </button>
          )}
          <button className="ml-auto text-sm text-fg-muted underline-offset-2 hover:text-danger hover:underline disabled:opacity-50" disabled={ocupado} onClick={() => hacer("borrar")}>
            Borrar
          </button>
        </div>
      ) : (
        <form
          className="space-y-2"
          onSubmit={(e) => {
            e.preventDefault();
            hacer("rechazar");
          }}
        >
          <label className="ceja block" htmlFor={`motivo-${id}`}>
            Motivo (le llega al jugador en una carta)
          </label>
          <input
            id={`motivo-${id}`}
            className="campo"
            list={`motivos-${id}`}
            maxLength={255}
            required
            autoFocus
            value={motivo}
            onChange={(e) => setMotivo(e.target.value)}
            placeholder="Elige uno o escríbelo"
          />
          <datalist id={`motivos-${id}`}>
            {motivos.map((m) => (
              <option key={m} value={m} />
            ))}
          </datalist>
          <div className="flex gap-2">
            <button className="boton boton-peligro" disabled={ocupado || !motivo.trim()}>
              {ocupado ? "…" : "Rechazar"}
            </button>
            <button type="button" className="boton" onClick={() => setRechazando(false)}>
              Cancelar
            </button>
          </div>
        </form>
      )}
      {msg && (
        <p className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">
          {msg.t}
        </p>
      )}
    </div>
  );
}
