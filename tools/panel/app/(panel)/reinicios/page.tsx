import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { Cabecera, Aviso } from "@/components/ui";
import { ReiniciosForm } from "@/components/ReiniciosForm";
import { configReinicio, mensajes, proximo } from "@/lib/reinicios";
import { publicacionHabilitada } from "@/lib/mapas";

export const dynamic = "force-dynamic";

export default async function Reinicios() {
  const u = await exigirPagina("viewer");
  const c = await configReinicio();
  const p = proximo(c);
  const cuando = p ? new Date(p).toLocaleString("es-MX", { timeZone: c.zona, dateStyle: "medium", timeStyle: "short" }) + ` (${c.zona})` : null;
  return (
    <>
      <Cabecera ceja="Servidor" titulo="Reinicios" />
      <Aviso tono="info">
        La configuración se guarda aquí; la ejecuta el host cada minuto (otmmo-panel-reinicio.timer). Mientras «Activado» esté apagado no se reinicia nada.
      </Aviso>
      <div className="mt-6">
        <ReiniciosForm inicial={c} mensajes={mensajes(c.avisoMin)} proximo={cuando} puedeCambiar={puede(u.rol, "admin")} ejecutorListo={publicacionHabilitada()} />
      </div>
    </>
  );
}
