import Link from "next/link";
import { notFound } from "next/navigation";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { cuenta, VOCACIONES } from "@/lib/juego";
import { Cabecera, Aviso, fecha } from "@/components/ui";
import { BotonAccion, FormBaneo } from "@/components/Acciones";
import { HistorialTabla } from "@/components/HistorialTabla";

export const dynamic = "force-dynamic";

export default async function FichaCuenta({ params }: { params: Promise<{ id: string }> }) {
  const u = await exigirPagina("viewer");
  const id = Number((await params).id);
  if (!Number.isInteger(id) || id <= 0) notFound();
  const a = await cuenta(id);
  if (!a) notFound();
  const admin = puede(u.rol, "admin");
  return (
    <>
      <Cabecera ceja={`Cuenta #${a.id}`} titulo={a.name}>
        {a.ban ? <span className="chip chip-mal">Baneada</span> : <span className="chip chip-ok">Sin baneo</span>}
      </Cabecera>
      <div className="grid gap-6 xl:grid-cols-[1fr_380px]">
        <div className="min-w-0 space-y-10">
          <section className="seccion">
            <h2 className="seccion-titulo mb-3">Personajes</h2>
            <div className="desplazable">
              <table className="tabla">
                <thead><tr><th>Nombre</th><th>Nivel</th><th>Clase</th><th>Última entrada</th></tr></thead>
                <tbody>
                  {a.pjs.map((p) => (
                    <tr key={p.id}>
                      <td><Link href={`/personajes/${p.id}`}>{p.name}</Link></td>
                      <td className="tabular-nums">{p.level}</td>
                      <td>{VOCACIONES[p.vocation] ?? p.vocation}</td>
                      <td>{fecha(p.lastlogin)}</td>
                    </tr>
                  ))}
                  {a.pjs.length === 0 && <tr><td colSpan={4} className="text-fg-muted">Sin personajes.</td></tr>}
                </tbody>
              </table>
            </div>
            <p className="mt-3 break-all text-xs text-fg-faint">Creada {fecha(a.creation)} · tipo {a.type}{a.email ? ` · ${a.email}` : ""}</p>
          </section>
          <section className="seccion">
            <h2 className="seccion-titulo mb-3">Historial de baneos</h2>
            <HistorialTabla filas={a.historial} />
          </section>
        </div>
        <section className="tarjeta space-y-4" id="baneo">
          <h2 className="font-semibold text-fg-strong">{a.ban ? "Baneo activo" : "Banear"}</h2>
          {a.ban ? (
            <>
              <dl className="space-y-2 text-sm">
                <div><dt className="ceja">Motivo</dt><dd className="mt-1 text-fg-strong">{a.ban.reason}</dd></div>
                <div><dt className="ceja">Desde</dt><dd className="mt-1">{fecha(a.ban.banned_at)}</dd></div>
                <div><dt className="ceja">Hasta</dt><dd className="mt-1">{a.ban.expires_at ? fecha(a.ban.expires_at) : "Permanente"}</dd></div>
                <div><dt className="ceja">Figura como autor</dt><dd className="mt-1">{a.ban.baneado_por || a.ban.banned_by}</dd></div>
              </dl>
              {admin && (
                <BotonAccion url={`/api/baneos/${a.id}`} metodo="DELETE" texto="Levantar baneo" clase="boton boton-oro" confirmar={`¿Levantar el baneo de «${a.name}»?`} />
              )}
            </>
          ) : admin ? (
            <>
              <FormBaneo cuentaId={a.id} cuenta={a.name} />
              <Aviso tono="info">
                Canary comprueba el baneo al ENTRAR al juego. Si alguno de sus personajes está conectado ahora, no lo expulsa: el baneo
                se aplica en su próxima entrada.
              </Aviso>
            </>
          ) : (
            <p className="text-xs text-fg-faint">Hace falta el rol Administrador para banear.</p>
          )}
        </section>
      </div>
    </>
  );
}
