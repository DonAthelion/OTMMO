"use client";
import { useEffect, useState } from "react";
import { useRouter } from "next/navigation";

// Formulario de /anuncios con vista previa viva del banner del juego (mismo aspecto que client/otclient/modules/
// game_anuncios/anuncios.otui: caja oscura, borde de 1 px teñido por tipo, etiqueta del tipo, título, texto y barra fina
// abajo; sin franja lateral, guía de diseño §C). Los colores son los tokens del cliente (data/styles/0-vars.otui).
const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

type Tipo = "aviso" | "evento" | "mantenimiento" | "celebracion";
const TIPOS: { id: Tipo; texto: string }[] = [
  { id: "aviso", texto: "Aviso" },
  { id: "evento", texto: "Evento" },
  { id: "mantenimiento", texto: "Mantenimiento" },
  { id: "celebracion", texto: "Celebración" },
];
const DURACION: Record<Tipo, number> = { aviso: 8, evento: 10, mantenimiento: 10, celebracion: 8 };
const SONIDO: Record<Tipo, string> = { aviso: "campana", evento: "cuerno", mantenimiento: "alerta", celebracion: "fanfarria" };
const SONIDOS = [
  { id: "", texto: "Ninguno" },
  { id: "fanfarria", texto: "Fanfarria" },
  { id: "campana", texto: "Campana" },
  { id: "acierto", texto: "Acierto" },
  { id: "alerta", texto: "Alerta" },
  { id: "cuerno", texto: "Cuerno" },
];
// etiqueta/barra, borde (como game_anuncios.lua)
const COLOR: Record<Tipo, [string, string]> = {
  aviso: ["#E2E5E6", "#9AA7AE99"],
  evento: ["#C1A16B", "#C1A16B99"],
  mantenimiento: ["#DC6B6B", "#C94242B3"],
  celebracion: ["#C1A16B", "#C1A16B99"],
};

export function BannerVista({ tipo, titulo, texto, cuenta }: { tipo: Tipo; titulo: string; texto: string; cuenta?: string }) {
  const [c, borde] = COLOR[tipo];
  return (
    <div className="relative w-full max-w-[520px] overflow-hidden" style={{ background: "#10161CEB", border: `1px solid ${borde}`, borderRadius: 3, fontFamily: "var(--font-geist-sans), Verdana, sans-serif" }}>
      <div className="px-4 pb-[14px] pt-3">
        <div className="flex items-start justify-between gap-3">
          <div className="min-w-0">
            <div className="text-[11px] font-semibold leading-[14px]" style={{ color: c }}>{TIPOS.find((t) => t.id === tipo)?.texto}</div>
            <div className="mt-[2px] truncate text-[18px] font-semibold leading-[22px]" style={{ color: "#E2E5E6" }}>{titulo || "Título del anuncio"}</div>
          </div>
          {cuenta && <div className="mt-[2px] text-[18px] tabular-nums" style={{ color: c, fontFamily: "var(--font-geist-mono), ui-monospace, monospace" }}>{cuenta}</div>}
        </div>
        {texto && <div className="mt-1 text-[13px] leading-[17px]" style={{ color: "#9AA7AE" }}>{texto}</div>}
      </div>
      <div className="absolute bottom-px left-px h-[2px]" style={{ width: "62%", background: c }} />
    </div>
  );
}

export function AnunciosForm({ zonas, juegoVivo }: { zonas: string[]; juegoVivo: boolean }) {
  const router = useRouter();
  const [tipo, setTipo] = useState<Tipo>("evento");
  const [titulo, setTitulo] = useState("");
  const [texto, setTexto] = useState("");
  const [duracion, setDuracion] = useState(DURACION.evento);
  const [sonido, setSonido] = useState(SONIDO.evento);
  const [destino, setDestino] = useState<"todos" | "nivel" | "zona">("todos");
  const [nivelMin, setNivelMin] = useState(40);
  const [zona, setZona] = useState(zonas[0] || "");
  const [cuentaMin, setCuentaMin] = useState(10);
  const [programar, setProgramar] = useState(false);
  const [cuando, setCuando] = useState("");
  const [repetir, setRepetir] = useState<"no" | "diario" | "intervalo">("no");
  const [cadaMin, setCadaMin] = useState(30);
  const [hasta, setHasta] = useState("");
  const [espejo, setEspejo] = useState(true);
  const [jugadores, setJugadores] = useState<number | null>(null);
  const [ocupado, setOcupado] = useState(false);
  const [msg, setMsg] = useState<{ ok: boolean; t: string } | null>(null);

  useEffect(() => {
    const nivel = destino === "nivel" ? nivelMin : 0;
    const c = new AbortController();
    fetch(`${BASE}/api/anuncios?nivel=${nivel}`, { signal: c.signal }).then((r) => r.json()).then((j) => setJugadores(j.jugadores ?? null)).catch(() => {});
    return () => c.abort();
  }, [destino, nivelMin]);

  function elegir(t: Tipo) {
    setTipo(t);
    setDuracion(DURACION[t]);
    setSonido(SONIDO[t]);
  }

  async function enviar() {
    setMsg(null);
    if (!titulo.trim()) return setMsg({ ok: false, t: "Falta el título" });
    if (programar && !cuando) return setMsg({ ok: false, t: "Elige la fecha y la hora" });
    const atodos = destino === "todos";
    if ((tipo === "mantenimiento" || atodos) && !window.confirm(`${tipo === "mantenimiento" ? "Anuncio de MANTENIMIENTO" : "Anuncio"} para ${atodos ? "TODOS los jugadores" : destino === "nivel" ? `nivel ${nivelMin}+` : zona}. ¿Enviar?`)) return;
    setOcupado(true);
    try {
      const r = await fetch(`${BASE}/api/anuncios`, {
        method: "POST",
        headers: { "content-type": "application/json" },
        body: JSON.stringify({ tipo, titulo, texto, duracion, sonido, destino, nivelMin, zona, cuentaMin, espejo,
          cuando: programar ? cuando : "", repetir, cadaMin, hasta: repetir === "no" ? "" : hasta }),
      });
      const j = await r.json().catch(() => ({}));
      if (!r.ok) return setMsg({ ok: false, t: j.error || `Error ${r.status}` });
      setMsg({ ok: true, t: j.mensaje });
      setTitulo("");
      setTexto("");
      router.refresh();
    } finally {
      setOcupado(false);
    }
  }

  const n = [...titulo].length;
  const m = [...texto].length;
  return (
    <div className="grid gap-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,520px)]">
      <div className="space-y-5">
        <div>
          <div className="ceja mb-2">Tipo</div>
          <div className="flex flex-wrap gap-2" role="radiogroup" aria-label="Tipo">
            {TIPOS.map((t) => (
              <button key={t.id} role="radio" aria-checked={tipo === t.id} className={`boton ${tipo === t.id ? "boton-oro" : ""}`} onClick={() => elegir(t.id)}>{t.texto}</button>
            ))}
          </div>
        </div>
        <label className="block">
          <span className="ceja mb-2 block">Título <span className="mono">({n}/40)</span></span>
          <input className="campo" maxLength={40} value={titulo} onChange={(e) => setTitulo(e.target.value)} placeholder="Invasión en Calzada Vieja" />
        </label>
        <label className="block">
          <span className="ceja mb-2 block">Texto <span className="mono">({m}/160)</span></span>
          <textarea className="campo min-h-[72px]" maxLength={160} value={texto} onChange={(e) => setTexto(e.target.value.replace(/\n/g, " "))} placeholder="Una o dos frases. Sin saltos de línea." />
        </label>
        <div className="grid gap-5 sm:grid-cols-2">
          <label className="block">
            <span className="ceja mb-2 block">Duración en pantalla (s, 5-30)</span>
            <input className="campo" type="number" min={5} max={30} value={duracion} onChange={(e) => setDuracion(Number(e.target.value))} />
          </label>
          <label className="block">
            <span className="ceja mb-2 block">Sonido</span>
            <div className="flex gap-2">
              <select className="campo" value={sonido} onChange={(e) => setSonido(e.target.value)}>
                {SONIDOS.map((s) => <option key={s.id} value={s.id}>{s.texto}</option>)}
              </select>
              <button type="button" className="boton" disabled={!sonido} onClick={() => new Audio(`${BASE}/sonidos/anuncios/${sonido}.ogg`).play().catch(() => setMsg({ ok: false, t: "Este navegador no reproduce .ogg" }))}>Oír</button>
            </div>
          </label>
          <label className="block">
            <span className="ceja mb-2 block">Destinatarios</span>
            <select className="campo" value={destino} onChange={(e) => setDestino(e.target.value as typeof destino)}>
              <option value="todos">Todos</option>
              <option value="nivel">Nivel mínimo</option>
              <option value="zona" disabled={!zonas.length}>Zona{zonas.length ? "" : " (el juego aún no publicó la lista)"}</option>
            </select>
          </label>
          {destino === "nivel" && (
            <label className="block">
              <span className="ceja mb-2 block">Nivel mínimo</span>
              <input className="campo" type="number" min={1} max={1000} value={nivelMin} onChange={(e) => setNivelMin(Number(e.target.value))} />
            </label>
          )}
          {destino === "zona" && (
            <label className="block">
              <span className="ceja mb-2 block">Zona</span>
              <select className="campo" value={zona} onChange={(e) => setZona(e.target.value)}>
                {zonas.map((z) => <option key={z} value={z}>{z}</option>)}
              </select>
            </label>
          )}
          {tipo === "mantenimiento" && (
            <label className="block">
              <span className="ceja mb-2 block">Cuenta atrás (min, 0-60)</span>
              <input className="campo" type="number" min={0} max={60} value={cuentaMin} onChange={(e) => setCuentaMin(Number(e.target.value))} />
            </label>
          )}
        </div>
        <div className="grid gap-5 sm:grid-cols-2">
          <label className="block">
            <span className="ceja mb-2 block">Cuándo</span>
            <select className="campo" value={programar ? "hora" : "ahora"} onChange={(e) => setProgramar(e.target.value === "hora")}>
              <option value="ahora">Ahora</option>
              <option value="hora">Fecha y hora (Mazatlán)</option>
            </select>
          </label>
          {programar && (
            <label className="block">
              <span className="ceja mb-2 block">Primera emisión</span>
              <input className="campo" type="datetime-local" value={cuando} onChange={(e) => setCuando(e.target.value)} />
            </label>
          )}
          <label className="block">
            <span className="ceja mb-2 block">Repetir</span>
            <select className="campo" value={repetir} onChange={(e) => setRepetir(e.target.value as typeof repetir)}>
              <option value="no">Una vez</option>
              <option value="diario">Cada día a la misma hora</option>
              <option value="intervalo">Cada N minutos</option>
            </select>
          </label>
          {repetir === "intervalo" && (
            <label className="block">
              <span className="ceja mb-2 block">Cada (min, 5-1440)</span>
              <input className="campo" type="number" min={5} max={1440} value={cadaMin} onChange={(e) => setCadaMin(Number(e.target.value))} />
            </label>
          )}
          {repetir !== "no" && (
            <label className="block">
              <span className="ceja mb-2 block">Hasta {repetir === "diario" ? "(opcional)" : ""}</span>
              <input className="campo" type="datetime-local" value={hasta} onChange={(e) => setHasta(e.target.value)} />
            </label>
          )}
        </div>
        <label className="opcion max-w-md">
          <input type="checkbox" checked={espejo} onChange={(e) => setEspejo(e.target.checked)} />
          <span className="marca" />
          <span>Copiar en #avisos de Discord (con tu nombre y la hora)</span>
        </label>
      </div>

      <div className="space-y-4">
        <div className="ceja">Vista previa</div>
        <div className="rounded-xl border border-border bg-inset p-6">
          <BannerVista tipo={tipo} titulo={titulo} texto={texto} cuenta={tipo === "mantenimiento" && cuentaMin > 0 ? `${String(cuentaMin).padStart(2, "0")}:00` : undefined} />
        </div>
        <p className="text-sm text-fg-muted">
          {jugadores === null ? "No se pudo contar a los jugadores en línea." : destino === "zona" ? `Hay ${jugadores} jugadores en línea; le llega a los que estén en ${zona || "la zona"}.` : `Se enviará a ${jugadores} jugador${jugadores === 1 ? "" : "es"} en línea.`}{" "}
          También queda en la pestaña Server Log del chat{espejo ? " y en #avisos de Discord" : ""}.
        </p>
        {!juegoVivo && (
          <p className="text-sm text-warn">El servidor del juego no da señal de los anuncios (sin latido en 2 min): se guardará y saldrá cuando el juego arranque con server/scripts/anuncios.lua. Los de una vez con más de 10 min de retraso se descartan.</p>
        )}
        <div className="flex flex-wrap items-center gap-3">
          <button className="boton boton-oro" disabled={ocupado} onClick={enviar}>{ocupado ? "…" : programar || repetir !== "no" ? "Programar" : "Enviar ahora"}</button>
          {msg && <span className={`text-sm ${msg.ok ? "text-success" : "text-danger"}`} role="status">{msg.t}</span>}
        </div>
      </div>
    </div>
  );
}
