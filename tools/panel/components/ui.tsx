// Piezas de presentación compartidas (server-safe).
export function Cabecera({ ceja, titulo, children }: { ceja?: string; titulo: string; children?: React.ReactNode }) {
  return (
    <header className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div>
        {ceja && <div className="ceja mb-2">{ceja}</div>}
        <h1 className="text-[26px] font-semibold leading-tight tracking-tight text-fg-strong">{titulo}</h1>
      </div>
      {children && <div className="flex flex-wrap gap-2">{children}</div>}
    </header>
  );
}

/** Estado vacío que enseña qué hacer, no solo «no hay nada». */
export function Vacio({ titulo, children }: { titulo: string; children?: React.ReactNode }) {
  return (
    <div className="rounded-xl border border-dashed border-border-strong px-5 py-6">
      <div className="text-sm font-medium text-fg-strong">{titulo}</div>
      {children && <div className="mt-1 max-w-[60ch] text-sm leading-relaxed text-fg-muted">{children}</div>}
    </div>
  );
}

/** Traduce el Status de docker ps («Up 25 hours (healthy)», «Exited (0) 2 hours ago»). */
export function estadoDocker(s: string): { texto: string; tono: "ok" | "aviso" | "mal" } {
  const dur = (t: string) =>
    t
      .replace(/About an? /i, "1 ")
      .replace(/Less than a second/i, "<1 s")
      .replace(/ seconds?/, " s")
      .replace(/ minutes?/, " min")
      .replace(/ hours?/, " h")
      .replace(/ days?/, " d")
      .replace(/ weeks?/, " sem")
      .replace(/ months?/, " meses");
  const up = /^Up (.+?)(?: \((healthy|unhealthy|health: starting)\))?$/.exec(s);
  if (up) {
    const salud = up[2] === "unhealthy" ? " · no sano" : up[2] === "health: starting" ? " · arrancando" : up[2] === "healthy" ? " · sano" : "";
    return { texto: `Activo ${dur(up[1])}${salud}`, tono: up[2] === "unhealthy" ? "aviso" : "ok" };
  }
  if (/^Exited/.test(s)) return { texto: `Detenido (${/\((\d+)\)/.exec(s)?.[1] ?? "?"})`, tono: "mal" };
  if (/^Restarting/.test(s)) return { texto: "Reiniciándose", tono: "aviso" };
  return { texto: s, tono: "aviso" };
}

export function Dato({ etiqueta, valor, nota, tono }: { etiqueta: string; valor: React.ReactNode; nota?: React.ReactNode; tono?: "oro" | "ok" | "mal" }) {
  const color = tono === "oro" ? "text-accent" : tono === "ok" ? "text-success" : tono === "mal" ? "text-danger" : "text-fg-strong";
  return (
    <div className="tarjeta">
      <div className="ceja">{etiqueta}</div>
      <div className={`mt-3 text-3xl font-semibold tabular-nums ${color}`}>{valor}</div>
      {nota && <div className="mt-2 text-xs leading-relaxed text-fg-muted">{nota}</div>}
    </div>
  );
}

export function Aviso({ tono = "aviso", children }: { tono?: "aviso" | "mal" | "ok" | "info"; children: React.ReactNode }) {
  const c =
    tono === "mal"
      ? "border-danger/40 bg-danger/10 text-[#f3b2bb]"
      : tono === "ok"
        ? "border-success/40 bg-success/10 text-[#9fdcb2]"
        : tono === "info"
          ? "border-border-strong bg-surface-2 text-fg"
          : "border-warn/40 bg-warn/10 text-[#f2c39a]";
  return <div className={`rounded-2xl border px-4 py-3 text-sm leading-relaxed ${c}`}>{children}</div>;
}

export function fecha(seg: number | null | undefined): string {
  if (!seg) return "nunca";
  return new Date(seg * 1000).toLocaleString("es-MX", { timeZone: "America/Mazatlan", dateStyle: "short", timeStyle: "short" });
}

export function fechaMs(ms: number | Date): string {
  return new Date(ms).toLocaleString("es-MX", { timeZone: "America/Mazatlan", dateStyle: "short", timeStyle: "medium" });
}

export function bytes(n: number) {
  return n > 1 << 20 ? `${(n / (1 << 20)).toFixed(1)} MB` : n > 1024 ? `${(n / 1024).toFixed(1)} KB` : `${n} B`;
}

export function EnLinea({ si, dudoso }: { si: boolean | null; dudoso?: boolean }) {
  if (si === null) return <span className="chip chip-aviso" title="El servidor no responde al protocolo de estado">Sin dato{dudoso ? " (tabla)" : ""}</span>;
  return si ? (
    <span className="chip chip-ok"><span aria-hidden className="h-1.5 w-1.5 rounded-full bg-success" />Conectado</span>
  ) : (
    <span className="chip">Desconectado</span>
  );
}
