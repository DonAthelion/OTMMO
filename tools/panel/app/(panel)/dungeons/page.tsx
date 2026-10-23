import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { Cabecera, Aviso, Vacio, fecha } from "@/components/ui";
import { InterruptorDungeon } from "@/components/InterruptorDungeon";
import { dungeons } from "@/lib/dungeons";

export const dynamic = "force-dynamic";

const dur = (s: number | null) => (s == null ? "—" : `${Math.floor(s / 60)} min ${String(s % 60).padStart(2, "0")} s`);

export default async function Dungeons() {
  const u = await exigirPagina("viewer");
  const lista = await dungeons();
  return (
    <>
      <Cabecera ceja="Juego" titulo="Dungeons" />
      <Aviso tono="info">
        Cerrar una dungeon la deja «cerrada por mantenimiento» en la sala de entrada y en el buscador, sin reiniciar el servidor (relee el estado cada 15 s).
        El registro de partidas, las copias activas y el cierre rigen desde el primer reinicio del servidor con dungeon_admin.lua; el historial anterior sale del botín del jefe final.
      </Aviso>
      <div className="mt-6 space-y-8">
        {lista.length === 0 && <Vacio titulo="No hay dungeons registradas" />}
        {lista.map((d) => (
          <section key={d.id} className="seccion" data-testid={`dungeon-${d.id}`}>
            <div className="mb-4 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
              <h2 className="seccion-titulo">{d.nombre}</h2>
              <InterruptorDungeon id={d.id} nombre={d.nombre} habilitada={d.habilitada} puedeCambiar={puede(u.rol, "admin")} />
            </div>
            {!d.registrada && <p className="mb-3 text-xs text-fg-faint">El servidor aún no la ha dado de alta: se registrará en su próximo reinicio. El estado elegido ya queda guardado.</p>}
            <dl className="mb-5 grid grid-cols-2 gap-4 text-sm md:grid-cols-6">
              {[
                ["Copias activas", d.registrada ? d.copias : "—"],
                ["Completadas", d.total],
                ["Últimos 7 días", d.ultimos7],
                ["Última vez", d.ultima ? fecha(d.ultima) : "nunca"],
                ["Finalización", d.tasa == null ? "—" : `${d.tasa} %`],
                ["Duración media", dur(d.mediaDuracion)],
              ].map(([k, v]) => (
                <div key={String(k)}>
                  <dt className="ceja">{k}</dt>
                  <dd className="mt-1 text-lg font-semibold tabular-nums text-fg-strong">{v}</dd>
                </div>
              ))}
            </dl>
            {d.completadas.length === 0 ? (
              <Vacio titulo="Nadie la ha completado todavía" />
            ) : (
              <div className="desplazable">
                <table className="tabla">
                  <thead><tr><th>Personaje</th><th>Clase</th><th>Fecha</th><th>Duración</th><th>Grupo</th></tr></thead>
                  <tbody>
                    {d.completadas.map((c, i) => (
                      <tr key={i}>
                        <td className="font-medium">{c.personaje}</td><td>{c.clase}</td><td>{fecha(c.fecha)}</td><td>{dur(c.duracion)}</td><td>{c.grupo}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
            <p className="mt-3 text-xs text-fg-faint">Finalización = completadas ÷ entradas desde que el servidor registra (iniciadas: {d.iniciadas}). Últimas 50 filas.</p>
          </section>
        ))}
      </div>
    </>
  );
}
