import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { estadoJuego, contenedores } from "@/lib/estado";
import { resumenDb } from "@/lib/juego";
import { Cabecera, Aviso, Vacio, fecha, fechaMs, estadoDocker } from "@/components/ui";
import { AccionPeligrosa } from "@/components/AccionPeligrosa";
import { puede } from "@/lib/roles";
import { publicacionHabilitada } from "@/lib/mapas";

export const dynamic = "force-dynamic";

export default async function Resumen({ searchParams }: { searchParams: Promise<{ sinPermiso?: string }> }) {
  const u = await exigirPagina("viewer");
  const sp = await searchParams;
  const [estado, db, docker] = await Promise.all([
    estadoJuego(),
    resumenDb().catch((e: Error) => ({ error: e.message })),
    contenedores(),
  ]);
  const d = "error" in db ? null : db;
  const servidor = docker.lista.find((c) => c.servicio === "server");
  const cifras: [string, React.ReactNode, string?][] = [
    ["Personajes", d?.personajes ?? "?", "/personajes"],
    ["Cuentas", d?.cuentas ?? "?", "/cuentas"],
    ["Baneos activos", d?.baneos ?? "?", "/baneos"],
    ["Récord de conectados", estado.ok ? estado.record : "?"],
  ];
  return (
    <>
      <Cabecera ceja="Servidor" titulo="Resumen" />
      <div className="space-y-4">
        {sp.sinPermiso && <Aviso tono="mal">No tienes permiso para esa sección (hace falta el rol «{sp.sinPermiso}»).</Aviso>}
        {!d && <Aviso tono="mal">No se pudo leer la base de datos: {"error" in db ? db.error : ""}</Aviso>}
      </div>

      {/* Franja de estado: lo primero que se mira es si el juego está vivo y quién está dentro. */}
      <section className="tarjeta flex flex-col gap-6 p-6 md:flex-row md:items-center md:justify-between">
        <div className="flex items-center gap-4">
          <span
            aria-hidden
            className={`h-3 w-3 shrink-0 rounded-full ${estado.ok ? "bg-success shadow-[0_0_0_4px_oklch(0.72_0.12_150/0.15)]" : "bg-danger"}`}
          />
          <div>
            <div className="text-lg font-semibold text-fg-strong">
              {estado.ok ? (
                <>
                  En línea · <span className="num">{estado.jugadores.length}</span>{" "}
                  {estado.jugadores.length === 1 ? "jugador conectado" : "jugadores conectados"}
                </>
              ) : (
                "El servidor no responde"
              )}
            </div>
            <div className="mt-0.5 text-sm text-fg-muted">
              {estado.ok ? `Protocolo de estado de Canary, consultado ${fechaMs(estado.consultado)}` : `Puerto de estado 7173: ${estado.error}`}
              {servidor && ` · contenedor ${estadoDocker(servidor.estado).texto.toLowerCase()}`}
              {estado.ok && estado.enLinea !== estado.jugadores.length && ` · el contador público de Canary (sin inactivos de más de 15 min, máx. 4 por IP) dice ${estado.enLinea}`}
            </div>
          </div>
        </div>
        <dl className="grid grid-cols-2 gap-x-8 gap-y-3 sm:grid-cols-4 md:shrink-0">
          {cifras.map(([k, v, href]) => (
            <div key={k}>
              <dt className="text-xs text-fg-faint">{k}</dt>
              <dd className="num mt-0.5 text-xl text-fg-strong">
                {href ? <Link href={href} className="hover:text-accent-fg">{v}</Link> : v}
              </dd>
            </div>
          ))}
        </dl>
      </section>

      <div className="mt-10 grid gap-10 lg:grid-cols-[minmax(0,1.3fr)_minmax(0,1fr)]">
        <section className="seccion">
          <h2 className="seccion-titulo">Jugadores conectados</h2>
          <div className="mt-4">
            {!estado.ok && <Vacio titulo="Sin datos del servidor">El protocolo de estado no respondió. Revisa el contenedor «server» a la derecha.</Vacio>}
            {estado.ok && estado.jugadores.length === 0 && <Vacio titulo="Nadie conectado ahora" />}
            {estado.ok && estado.jugadores.length > 0 && (
              <ul className="divide-y divide-border">
                {estado.jugadores.map((j) => (
                  <li key={j.nombre} className="flex items-center justify-between py-2.5 text-sm">
                    <Link href={`/personajes?q=${encodeURIComponent(j.nombre)}`} className="font-medium text-fg-strong hover:text-accent-fg">
                      {j.nombre}
                    </Link>
                    <span className="num text-fg-muted">nivel {j.nivel}</span>
                  </li>
                ))}
              </ul>
            )}
          </div>
          {d && (
            <p className="mt-4 max-w-[65ch] text-xs leading-relaxed text-fg-faint">
              La tabla players_online dice {d.tabla.length ? d.tabla.map((t) => t.name).join(", ") : "nadie"}. Canary solo la reescribe cada 10 minutos;
              si no coincide, manda la lista de arriba.
            </p>
          )}
        </section>

        <section className="seccion">
          <div className="flex items-baseline justify-between gap-3">
            <h2 className="seccion-titulo">Contenedores</h2>
            <span className="text-xs text-fg-faint">proyecto otmmo · docker ps</span>
          </div>
          {!docker.ok && <div className="mt-4"><Aviso tono="mal">No se pudo consultar docker: {docker.error}</Aviso></div>}
          <ul className="mt-4 divide-y divide-border">
            {docker.lista.map((c) => {
              const e = estadoDocker(c.estado);
              return (
                <li key={c.nombre} className="flex items-center justify-between gap-3 py-2.5 text-sm">
                  <div className="min-w-0">
                    <div className="font-medium text-fg-strong">{c.servicio}</div>
                    <div className="mono truncate text-[11px] text-fg-faint" title={c.imagen}>{c.imagen}</div>
                  </div>
                  <span className={`chip shrink-0 ${e.tono === "ok" ? "chip-ok" : e.tono === "mal" ? "chip-mal" : "chip-aviso"}`}>{e.texto}</span>
                </li>
              );
            })}
          </ul>
        </section>
      </div>

      {puede(u.rol, "admin") && (
        <section className="seccion mt-10">
          <h2 className="seccion-titulo">Reiniciar el servidor del juego</h2>
          <p className="mt-1 max-w-[65ch] text-sm text-fg-muted">
            docker compose restart server, ejecutado por el servicio del host. Canary guarda a los jugadores al cerrar y tarda
            unos minutos en volver; los conectados se caen.
          </p>
          <div className="mt-4">
            <AccionPeligrosa
              texto="Reiniciar servidor"
              palabra="REINICIAR"
              url="/api/servidor/reiniciar"
              deshabilitado={!publicacionHabilitada()}
              motivo="Deshabilitado en esta instalación (PANEL_PUBLICAR_HABILITADO o ejecutor del host)."
            />
          </div>
        </section>
      )}

      {d && (
        <section className="seccion mt-10">
          <h2 className="seccion-titulo">Actividad reciente</h2>
          <div className="desplazable mt-3">
            <table className="tabla">
              <thead><tr><th>Personaje</th><th>Nivel</th><th>Última entrada</th><th>Última salida</th></tr></thead>
              <tbody>
                {d.recientes.map((r) => (
                  <tr key={r.id}>
                    <td><Link href={`/personajes/${r.id}`}>{r.name}</Link></td>
                    <td className="num">{r.level}</td>
                    <td className={r.lastlogin ? "" : "text-fg-faint"}>{fecha(r.lastlogin)}</td>
                    <td className={r.lastlogout ? "" : "text-fg-faint"}>{fecha(r.lastlogout)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
    </>
  );
}
