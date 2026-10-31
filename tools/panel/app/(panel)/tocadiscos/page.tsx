import Link from "next/link";
import { redirect } from "next/navigation";
import { exigirPagina } from "@/lib/guard";
import { puedeModerar } from "@/lib/roles";
import { bloqueados, hayTocadiscos, registro, sonando, titulo } from "@/lib/tocadiscos";
import { Cabecera, Vacio, fecha } from "@/components/ui";
import { BloquearVideo, BotonTocadiscos } from "@/components/AccionTocadiscos";

export const dynamic = "force-dynamic";

function Video({ id, t }: { id: string; t: string | null }) {
  return (
    <a href={`https://www.youtube.com/watch?v=${id}`} target="_blank" rel="noopener noreferrer" className="hover:text-accent-fg hover:underline">
      {t ? <span className="font-medium text-fg-strong">{t}</span> : <span className="num text-fg-muted">{id}</span>}
    </a>
  );
}

function Lugar({ x, y, z, casa, house_id }: { x: number; y: number; z: number; casa: string | null; house_id: number }) {
  return (
    <span className="text-fg-muted">
      {casa || (house_id ? `casa ${house_id}` : "sin casa")} · <span className="num">{x}, {y}, {z}</span>
    </span>
  );
}

export default async function Tocadiscos({ searchParams }: { searchParams: Promise<{ video?: string }> }) {
  const u = await exigirPagina("viewer");
  if (!puedeModerar(u.rol)) redirect("/?sinPermiso=moderador");
  if (!(await hayTocadiscos())) {
    return (
      <>
        <Cabecera ceja="Moderación" titulo="Tocadiscos" />
        <Vacio titulo="Los tocadiscos todavía no están encendidos">
          Las tablas otmmo_tocadiscos_* aparecen cuando el juego arranca con Tocadiscos.ACTIVO. Desde aquí se apaga un tocadiscos, se bloquea un vídeo y se ve qué se puso, quién y dónde.
        </Vacio>
      </>
    );
  }
  const { video } = await searchParams;
  const [ahora, filas, negra] = await Promise.all([sonando(), registro(video), bloqueados()]);
  const ids = [...new Set([...ahora.map((s) => s.video_id), ...filas.slice(0, 40).map((r) => r.video_id), ...negra.map((b) => b.video_id)])];
  const t = Object.fromEntries(await Promise.all(ids.map(async (id) => [id, await titulo(id)] as const)));
  return (
    <>
      <Cabecera ceja="Moderación" titulo="Tocadiscos" />
      <p className="-mt-3 mb-8 max-w-[72ch] text-sm leading-relaxed text-fg-muted">
        Música de YouTube que los jugadores ponen en sus casas. Apagar para el tocadiscos y vacía su cola; bloquear un vídeo impide ponerlo y lo quita de
        donde suene. El juego aplica las dos cosas en unos 5 segundos. En el juego, el staff tiene «/tocadiscos».
      </p>

      <section className="mb-10">
        <h2 className="mb-3 text-[15px] font-semibold text-fg-strong">Sonando ahora</h2>
        {ahora.length === 0 ? (
          <p className="text-sm text-fg-muted">No suena ningún tocadiscos.</p>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead>
                <tr><th>Vídeo</th><th>Puesto por</th><th>Dónde</th><th>Desde</th><th>Cola</th><th></th></tr>
              </thead>
              <tbody>
                {ahora.map((s) => (
                  <tr key={s.clave}>
                    <td><Video id={s.video_id} t={t[s.video_id]} /></td>
                    <td><Link href={`/personajes/${s.player_id}`} className="hover:text-accent-fg hover:underline">{s.nombre}</Link></td>
                    <td className="text-sm"><Lugar {...s} /></td>
                    <td className="text-sm">{fecha(s.inicio)}</td>
                    <td className="num">{s.cola}</td>
                    <td className="w-[300px]">
                      <div className="flex flex-wrap gap-2">
                        <BotonTocadiscos accion="apagar" dato={s.clave} texto="Apagar" confirmar={`¿Apagar el tocadiscos de ${s.casa || `la casa ${s.house_id}`}? Se vacía su cola.`} />
                        <BotonTocadiscos accion="bloquear" dato={s.video_id} texto="Bloquear vídeo" peligro confirmar="¿Bloquear este vídeo en todos los tocadiscos?" />
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section className="mb-10">
        <h2 className="mb-3 text-[15px] font-semibold text-fg-strong">Lista negra</h2>
        <div className="tarjeta mb-4 p-5"><BloquearVideo /></div>
        {negra.length === 0 ? (
          <p className="text-sm text-fg-muted">Ningún vídeo bloqueado.</p>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead><tr><th>Vídeo</th><th>Motivo</th><th>Quién y cuándo</th><th></th></tr></thead>
              <tbody>
                {negra.map((b) => (
                  <tr key={b.video_id}>
                    <td><Video id={b.video_id} t={t[b.video_id]} /></td>
                    <td className="text-sm">{b.motivo || <span className="text-fg-faint">—</span>}</td>
                    <td className="text-sm text-fg-muted">{b.moderador} · {fecha(b.fecha)}</td>
                    <td className="w-[160px]"><BotonTocadiscos accion="desbloquear" dato={b.video_id} texto="Desbloquear" /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>

      <section>
        <h2 className="mb-3 text-[15px] font-semibold text-fg-strong">
          Registro {video && <span className="font-normal text-fg-muted">· solo {t[video] || video} · <Link href="/tocadiscos" className="underline">ver todo</Link></span>}
        </h2>
        {filas.length === 0 ? (
          <p className="text-sm text-fg-muted">Nada todavía.</p>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead><tr><th>Cuándo</th><th>Quién</th><th>Qué</th><th>Vídeo</th><th>Dónde</th></tr></thead>
              <tbody>
                {filas.map((r) => (
                  <tr key={r.id}>
                    <td className="text-sm">{fecha(r.fecha)}</td>
                    <td className="text-sm">{r.player_id ? <Link href={`/personajes/${r.player_id}`} className="hover:text-accent-fg hover:underline">{r.nombre}</Link> : r.nombre}</td>
                    <td className="text-sm">{r.accion}</td>
                    <td className="text-sm">
                      <Video id={r.video_id} t={t[r.video_id] ?? null} />{" "}
                      <Link href={`/tocadiscos?video=${r.video_id}`} className="text-xs text-fg-faint hover:underline">filtrar</Link>
                    </td>
                    <td className="text-sm"><Lugar {...r} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
