import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { CARPETAS, listarCarpeta, historialMapas } from "@/lib/mapas";
import { Cabecera, bytes, fechaMs } from "@/components/ui";

export const dynamic = "force-dynamic";

const EDITOR = process.env.PANEL_MAP_EDITOR_URL || "http://127.0.0.1:5180/";

export default async function Mapas() {
  const u = await exigirPagina("viewer");
  const [carpetas, historial] = await Promise.all([
    Promise.all(CARPETAS.map(async (c) => ({ ...c, archivos: await listarCarpeta(c.ruta).catch(() => []) }))),
    historialMapas().catch(() => []),
  ]);
  const shaVivo = carpetas.find((c) => c.id === "world")?.archivos.find((a) => a.nombre.endsWith(".otbm"))?.sha;
  return (
    <>
      <Cabecera ceja="Mundo" titulo="Mapas">
        <a href={EDITOR} target="_blank" rel="noopener" className="boton">Editar en YATME ↗</a>
        {puede(u.rol, "mapper") && <Link href="/mapas/publicar" className="boton boton-oro">Publicar…</Link>}
      </Cabecera>
      {/* Una fila por carpeta: lo que importa es si el candidato coincide con lo que carga el servidor. */}
      <section className="tarjeta p-1 sm:p-2">
        <div className="desplazable">
          <table className="tabla">
            <thead>
              <tr><th>Carpeta</th><th>Mapa (.otbm)</th><th>Huella</th><th>Modificado</th><th>Archivos</th><th></th></tr>
            </thead>
            <tbody>
              {carpetas.map((c) => {
                const otbm = c.archivos.find((a) => a.nombre.endsWith(".otbm"));
                const igual = otbm?.sha && otbm.sha === shaVivo;
                return (
                  <tr key={c.id}>
                    <td>
                      <div className="font-medium text-fg-strong">{c.titulo}</div>
                      <div className="mono text-[11px] text-fg-faint">{c.ruta}</div>
                    </td>
                    <td className="mono text-xs">{otbm ? <>{otbm.nombre} <span className="text-fg-faint">· {bytes(otbm.bytes)}</span></> : <span className="text-danger">falta</span>}</td>
                    <td>
                      {otbm?.sha && <span className="mono text-xs">{otbm.sha}</span>}
                      {c.id !== "world" && otbm?.sha && (
                        <span className={`chip ml-2 ${igual ? "chip-ok" : ""}`}>{igual ? "igual que el servidor" : "distinto del servidor"}</span>
                      )}
                    </td>
                    <td className="whitespace-nowrap text-xs">{otbm ? fechaMs(otbm.modificado) : ""}</td>
                    <td className="text-xs text-fg-muted" title={c.archivos.map((a) => a.nombre).join("\n")}>{c.archivos.length}</td>
                    <td>{c.id === "vigilia" && <a href={EDITOR} target="_blank" rel="noopener" className="boton py-1.5">Editar</a>}</td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>
      </section>
      <p className="mt-3 max-w-[75ch] text-xs leading-relaxed text-fg-faint">
        Vigilia es lo que se edita en YATME; staging es el combinado versionado (combinar_mundo.py); servidor es lo que Canary carga al
        arrancar. El editor corre aparte en 127.0.0.1:5180 (tools/map-editor/arrancar.sh): si no está arrancado, «Editar» no abre.
      </p>

      <section className="seccion mt-10">
        <h2 className="seccion-titulo mb-4">Historial <span className="font-normal text-fg-faint">· git log de maps/ y server/world/</span></h2>
        <ol className="space-y-3">
          {historial.map((h) => (
            <li key={h.hash} className="border-b border-border pb-3 text-sm last:border-0">
              <div className="flex flex-wrap items-baseline gap-x-3">
                <span className="mono text-accent">{h.hash}</span>
                <span className="text-fg-strong">{h.asunto}</span>
              </div>
              <div className="mt-1 text-xs text-fg-faint">
                {h.autor} · {fechaMs(new Date(h.fecha))} · {h.archivos.length} archivo(s): <span className="mono">{h.archivos.slice(0, 4).join(", ")}{h.archivos.length > 4 ? "…" : ""}</span>
              </div>
            </li>
          ))}
        </ol>
      </section>
    </>
  );
}
