import { exigirPagina } from "@/lib/guard";
import { Cabecera, Aviso, Vacio, fecha } from "@/components/ui";
import { BotonAccion } from "@/components/Acciones";
import { AnunciosForm } from "@/components/AnunciosForm";
import { ETIQUETA, estadoJuego, historial, textoRepetir } from "@/lib/anuncios";
import { ClimaForm } from "@/components/ClimaForm";
import { TIPOS as TIPOS_CLIMA, regiones as regionesClima } from "@/lib/clima";

export const dynamic = "force-dynamic";

const ESTADO: Record<string, { texto: string; clase: string }> = {
  pendiente: { texto: "Programado", clase: "chip-oro" },
  emitido: { texto: "Emitido", clase: "chip-ok" },
  cancelado: { texto: "Cancelado", clase: "" },
  caducado: { texto: "Caducado", clase: "chip-aviso" },
};

export default async function Anuncios() {
  await exigirPagina("admin");
  const [lista, juego, clima] = await Promise.all([historial(), estadoJuego(), regionesClima().catch(() => [])]);
  return (
    <>
      <Cabecera ceja="Servidor" titulo="Anuncios" />
      <Aviso tono="info">
        Banner arriba al centro de la pantalla de los jugadores, con sonido. El juego lo recoge en menos de 5 s
        (server/scripts/anuncios.lua). Los reinicios programados usan el mismo banner con la cuenta atrás.
      </Aviso>
      <section className="seccion mt-6">
        <h2 className="seccion-titulo mb-4">Nuevo anuncio</h2>
        <AnunciosForm zonas={juego.zonas} juegoVivo={juego.vivo} />
      </section>
      <section className="seccion">
        <h2 className="seccion-titulo mb-2">Clima por región</h2>
        <p className="mb-4 text-sm text-fg-muted">
          Cada región cambia sola cada 20-40 min (server/scripts/clima.lua). Forzar uno lo deja esos minutos y luego vuelve
          al ciclo; el juego lo aplica en menos de 10 s. Para avisar de una tormenta, manda además un anuncio con destino «Zona».
        </p>
        <ClimaForm filas={clima.map((f) => ({ region: f.region, nombre: f.nombre, tipo: f.tipo, hasta: f.hasta, forzado_por: f.forzado_por, orden: f.orden }))} tipos={TIPOS_CLIMA} />
      </section>
      <section className="seccion">
        <h2 className="seccion-titulo mb-4">Historial <span className="text-fg-faint">({lista.length})</span></h2>
        {lista.length === 0 ? (
          <Vacio titulo="Todavía no hay anuncios">El primero que mandes desde aquí, desde el Admin Panel del juego o un reinicio programado aparecerá en esta lista.</Vacio>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead>
                <tr><th>Creado</th><th>Tipo</th><th>Título</th><th>Para</th><th>Cuándo</th><th>Por</th><th>Estado</th><th></th></tr>
              </thead>
              <tbody>
                {lista.map((f) => {
                  const e = ESTADO[f.estado] || { texto: f.estado, clase: "" };
                  const para = f.destino === "nivel" ? `Nivel ${f.nivel_min}+` : f.destino === "zona" ? f.destino_valor : "Todos";
                  return (
                    <tr key={f.id}>
                      <td className="whitespace-nowrap tabular-nums">{fecha(f.creado)}</td>
                      <td><span className="chip">{ETIQUETA[f.tipo] || f.tipo}</span></td>
                      <td>
                        <div className="font-medium text-fg-strong">{f.titulo}</div>
                        {f.texto && <div className="max-w-[48ch] truncate text-xs text-fg-muted">{f.texto}</div>}
                      </td>
                      <td>{para}</td>
                      <td className="text-sm">
                        {f.estado === "pendiente" ? <span className="tabular-nums">{fecha(f.proximo)}</span> : f.ultimo ? <span className="tabular-nums">{fecha(f.ultimo)}</span> : "—"}
                        {f.repetir !== "no" && <div className="text-xs text-fg-faint">{textoRepetir(f)} · {f.emisiones} emitidos</div>}
                        {f.cuenta > 0 && <div className="text-xs text-fg-faint">Cuenta atrás {Math.round(f.cuenta / 60)} min</div>}
                      </td>
                      <td>{f.creado_por || f.origen}</td>
                      <td>
                        <span className={`chip ${e.clase}`}>{e.texto}</span>
                        {f.estado === "emitido" && <div className="mt-1 text-xs text-fg-faint tabular-nums">{f.alcance} jugadores</div>}
                      </td>
                      <td>
                        <div className="flex gap-2">
                          {f.estado === "pendiente" && <BotonAccion url={`/api/anuncios/${f.id}`} metodo="DELETE" texto="Cancelar" confirmar={`¿Cancelar «${f.titulo}»? No se volverá a emitir.`} />}
                          {f.estado !== "pendiente" && <BotonAccion url={`/api/anuncios/${f.id}`} texto="Reenviar" confirmar={`¿Reenviar «${f.titulo}» ahora, una vez?`} />}
                        </div>
                      </td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
