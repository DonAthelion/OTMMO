import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { baneosActivos, historialBaneos } from "@/lib/juego";
import { Cabecera, Vacio, fecha } from "@/components/ui";
import { BotonAccion } from "@/components/Acciones";
import { HistorialTabla } from "@/components/HistorialTabla";

export const dynamic = "force-dynamic";

export default async function Baneos() {
  const u = await exigirPagina("viewer");
  const [activos, historial] = await Promise.all([baneosActivos(), historialBaneos()]);
  const ahora = Date.now() / 1000;
  return (
    <>
      <Cabecera ceja="Moderación" titulo="Baneos">
        <Link href="/cuentas" className="boton">Banear una cuenta…</Link>
      </Cabecera>
      <section className="seccion">
        <h2 className="seccion-titulo mb-4">Activos <span className="text-fg-faint">({activos.length})</span></h2>
        {activos.length === 0 ? (
          <Vacio titulo="No hay cuentas baneadas">Para banear, busca la cuenta en <Link href="/cuentas" className="text-accent-fg hover:underline">Cuentas</Link> y usa el panel de la derecha de su ficha.</Vacio>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead><tr><th>Cuenta</th><th>Personajes</th><th>Motivo</th><th>Desde</th><th>Hasta</th><th></th></tr></thead>
              <tbody>
                {activos.map((b) => (
                  <tr key={b.account_id}>
                    <td><Link href={`/cuentas/${b.account_id}`} className="font-medium">{b.cuenta}</Link></td>
                    <td className="text-fg-muted">{b.personajes || "sin personajes"}</td>
                    <td>{b.reason}</td>
                    <td>{fecha(b.banned_at)}</td>
                    <td>
                      {b.expires_at ? fecha(b.expires_at) : <span className="chip chip-mal">Permanente</span>}
                      {b.expires_at && b.expires_at < ahora ? <span className="chip ml-1">caducado</span> : null}
                    </td>
                    <td>{puede(u.rol, "admin") && <BotonAccion url={`/api/baneos/${b.account_id}`} metodo="DELETE" texto="Levantar" confirmar={`¿Levantar el baneo de «${b.cuenta}»?`} />}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </section>
      <section className="seccion mt-10">
        <h2 className="seccion-titulo mb-4">Historial</h2>
        <HistorialTabla filas={historial} />
        <p className="mt-3 text-xs text-fg-faint">Tablas de Canary: account_bans (activos) y account_ban_history. Un baneo caducado pasa al historial cuando la cuenta intenta entrar.</p>
      </section>
    </>
  );
}
