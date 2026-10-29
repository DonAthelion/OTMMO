import Link from "next/link";
import { notFound } from "next/navigation";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { personaje, nombresConectados, esAdminJuego, VOCACIONES, GRUPOS, TEMPLO_VIGILIA } from "@/lib/juego";
import { Cabecera, EnLinea, Aviso, fecha } from "@/components/ui";
import { BotonAccion } from "@/components/Acciones";

export const dynamic = "force-dynamic";

export default async function Ficha({ params }: { params: Promise<{ id: string }> }) {
  const u = await exigirPagina("viewer");
  const id = Number((await params).id);
  if (!Number.isInteger(id) || id <= 0) notFound();
  const [p, conectados, admin] = await Promise.all([personaje(id), nombresConectados(), esAdminJuego(id)]);
  if (!p) notFound();
  const enLinea = conectados ? conectados.has(p.name.toLowerCase()) : null;
  const enTemplo = p.posx === TEMPLO_VIGILIA.x && p.posy === TEMPLO_VIGILIA.y && p.posz === TEMPLO_VIGILIA.z;
  const filas: [string, React.ReactNode][] = [
    ["Cuenta", <Link key="c" href={`/cuentas/${p.account_id}`} className="text-accent-fg hover:underline">{p.cuenta} (#{p.account_id})</Link>],
    ["Grupo", GRUPOS[p.group_id] ?? p.group_id],
    ["Admin del juego", admin ? "sí" : "no"],
    ["Nivel", p.level],
    ["Clase", VOCACIONES[p.vocation] ?? p.vocation],
    ["Vida", `${p.health} / ${p.healthmax}`],
    ["Maná", `${p.mana} / ${p.manamax}`],
    ["Posición", <span key="p" className="mono">{p.posx}, {p.posy}, {p.posz}</span>],
    ["Pueblo", p.town_id === 1 ? "Vigilia (1)" : p.town_id],
    ["Banco", p.balance],
    ["Tiempo jugado", `${Math.round(p.onlinetime / 3600)} h`],
    ["Última entrada", fecha(p.lastlogin)],
    ["Última salida", fecha(p.lastlogout)],
    ["En players_online", p.en_tabla_online ? "sí (tabla, puede ir 10 min atrasada)" : "no"],
  ];
  return (
    <>
      <Cabecera ceja={`Personaje #${p.id}`} titulo={p.name}>
        <EnLinea si={enLinea} />
      </Cabecera>
      <div className="grid gap-6 xl:grid-cols-[1fr_380px]">
        <section className="tarjeta">
          <dl className="grid grid-cols-1 gap-x-8 gap-y-3 sm:grid-cols-2">
            {filas.map(([k, v]) => (
              <div key={k} className="flex justify-between gap-4 border-b border-border pb-2 text-sm">
                <dt className="text-fg-muted">{k}</dt>
                <dd className="text-right text-fg-strong">{v}</dd>
              </div>
            ))}
          </dl>
        </section>
        <div className="space-y-6">
        <section className="tarjeta space-y-4">
          <h2 className="font-semibold text-fg-strong">Mover al templo de Vigilia</h2>
          <p className="text-sm leading-relaxed text-fg-muted">
            Pone su posición en <span className="mono text-fg">{TEMPLO_VIGILIA.x},{TEMPLO_VIGILIA.y},{TEMPLO_VIGILIA.z}</span>. Solo si está
            desconectado: Canary guarda la posición al cerrar sesión y pisaría el cambio.
          </p>
          {enLinea && <Aviso>Está conectado ahora. Pídele que cierre sesión y vuelve a intentarlo.</Aviso>}
          {enLinea === null && <Aviso tono="mal">El servidor no responde al protocolo de estado: no se puede comprobar.</Aviso>}
          {enTemplo && <Aviso tono="info">Ya está en el templo.</Aviso>}
          {puede(u.rol, "admin") ? (
            <BotonAccion
              url={`/api/personajes/${p.id}/templo`}
              texto="Mover al templo"
              clase="boton boton-oro"
              deshabilitado={enLinea !== false}
              confirmar={`¿Mover a ${p.name} al templo de Vigilia?`}
            />
          ) : (
            <p className="text-xs text-fg-faint">Hace falta el rol Administrador.</p>
          )}
        </section>
        <section className="tarjeta space-y-4">
          <h2 className="font-semibold text-fg-strong">Admin del juego</h2>
          <p className="text-sm leading-relaxed text-fg-muted">
            Le da el botón «Admin Panel» en el juego. Sigue jugando normal: no cambia su grupo. Rige desde su próxima entrada.
          </p>
          {p.group_id >= 4 && <Aviso tono="info">Su grupo ({GRUPOS[p.group_id]}) ya le da el Admin Panel.</Aviso>}
          {puede(u.rol, "admin") ? (
            admin ? (
              <BotonAccion
                url={`/api/personajes/${p.id}/admin`}
                metodo="DELETE"
                texto="Quitar admin"
                clase="boton"
                confirmar={`¿Quitarle a ${p.name} el Admin Panel?`}
              />
            ) : (
              <BotonAccion
                url={`/api/personajes/${p.id}/admin`}
                texto="Hacer admin"
                clase="boton boton-oro"
                confirmar={`¿Darle a ${p.name} el Admin Panel del juego?`}
              />
            )
          ) : (
            <p className="text-xs text-fg-faint">Hace falta el rol Administrador.</p>
          )}
        </section>
        </div>
      </div>
    </>
  );
}
