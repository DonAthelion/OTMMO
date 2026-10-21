import { exigirPagina } from "@/lib/guard";
import { ultimasAcciones } from "@/lib/registro";
import { Cabecera, Vacio, fechaMs } from "@/components/ui";

export const dynamic = "force-dynamic";

export default async function Registro() {
  await exigirPagina("admin");
  const filas = await ultimasAcciones(200);
  return (
    <>
      <Cabecera ceja="Auditoría" titulo="Registro de acciones" />
      <section className="tarjeta p-1 sm:p-2">
        <div className="desplazable">
          <table className="tabla">
            <thead><tr><th>Cuándo</th><th>Quién</th><th>Acción</th><th>Objetivo</th><th>Resultado</th><th>Detalle</th><th>IP</th></tr></thead>
            <tbody>
              {filas.map((f) => (
                <tr key={f.id}>
                  <td className="whitespace-nowrap text-xs">{fechaMs(f.creado)}</td>
                  <td className="text-xs">{f.usuario_nombre || f.usuario}<div className="text-fg-faint">{f.proveedor}{f.rol ? ` · ${f.rol}` : ""}</div></td>
                  <td className="mono text-xs text-accent-fg">{f.accion}</td>
                  <td className="text-xs">{f.objetivo}</td>
                  <td><span className={`chip ${f.resultado === "ok" ? "chip-ok" : f.resultado === "rechazado" ? "chip-aviso" : "chip-mal"}`}>{f.resultado}</span></td>
                  <td className="mono max-w-[360px] break-all text-[11px] text-fg-muted">{f.detalle}</td>
                  <td className="mono text-[11px] text-fg-faint">{f.ip}</td>
                </tr>
              ))}
              {filas.length === 0 && <tr><td colSpan={7} className="p-4"><Vacio titulo="Todavía no hay acciones">Cada inicio de sesión, baneo, movimiento al templo o publicación en seco queda aquí.</Vacio></td></tr>}
            </tbody>
          </table>
        </div>
      </section>
      <p className="mt-3 text-xs text-fg-faint">Tabla otmmo_panel_log en la MariaDB del juego. Últimas 200.</p>
    </>
  );
}
