import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { trabajoActual, ultimosTrabajos, publicacionHabilitada } from "@/lib/mapas";
import { estadoJuego } from "@/lib/estado";
import { Cabecera, fechaMs } from "@/components/ui";
import { PublicarEnSeco } from "@/components/PublicarEnSeco";

export const dynamic = "force-dynamic";

export default async function Publicar() {
  const u = await exigirPagina("mapper");
  const [estado, previos] = await Promise.all([estadoJuego(), ultimosTrabajos()]);
  const actual = trabajoActual() || previos[0] || null;
  return (
    <>
      <Cabecera ceja="Mundo" titulo="Publicar mapa" />
      <div className="grid gap-6 xl:grid-cols-[minmax(0,1fr)_300px]">
        <PublicarEnSeco
          inicial={actual}
          puedeLanzar={puede(u.rol, "mapper")}
          habilitado={publicacionHabilitada() && puede(u.rol, "admin")}
          conectados={estado.ok ? estado.jugadores.length : null}
        />
        <aside className="space-y-6">
          <section className="tarjeta">
            <h2 className="font-semibold text-fg-strong">Conectados ahora</h2>
            {estado.ok ? (
              <ul className="mt-3 space-y-1 text-sm">
                {estado.jugadores.map((j) => <li key={j.nombre}>{j.nombre} <span className="text-fg-faint">· nivel {j.nivel}</span></li>)}
                {estado.jugadores.length === 0 && <li className="text-fg-muted">Nadie</li>}
              </ul>
            ) : (
              <p className="mt-3 text-sm text-danger">Sin respuesta del servidor</p>
            )}
          </section>
          <section className="tarjeta">
            <h2 className="font-semibold text-fg-strong">Ensayos anteriores</h2>
            <ul className="mt-3 space-y-2 text-sm">
              {previos.map((p) => (
                <li key={p.id} className="flex items-center justify-between gap-2">
                  <span className="text-xs text-fg-muted">{fechaMs(p.inicio)}</span>
                  <span className={`chip ${p.estado === "ok" ? "chip-ok" : p.estado === "fallo" ? "chip-mal" : "chip-oro"}`}>{p.estado}</span>
                </li>
              ))}
              {previos.length === 0 && <li className="text-fg-muted">Ninguno</li>}
            </ul>
          </section>
        </aside>
      </div>
    </>
  );
}
