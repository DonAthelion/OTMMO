import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { testers } from "@/lib/testers";
import { Cabecera, Vacio, fecha } from "@/components/ui";
import { BotonAccion } from "@/components/Acciones";
import { FormTester } from "@/components/Testers";

export const dynamic = "force-dynamic";

export default async function Testers() {
  const u = await exigirPagina("viewer");
  const lista = await testers();
  const admin = puede(u.rol, "admin");
  return (
    <>
      <Cabecera ceja="Acceso cerrado" titulo="Testers" />
      <p className="mb-6 max-w-[70ch] text-sm text-fg-muted">
        Con el acceso cerrado solo entran al mundo las cuentas ligadas a un Discord de esta lista. Entra quien tenga el rol
        <strong> Tester</strong> en el Discord (el bot lo copia cada 5 minutos) o quien des de alta aquí. Las cuentas se ligan en
        valdren-online.com/mi-cuenta.
      </p>
      {admin && (
        <section className="seccion mb-8">
          <h2 className="seccion-titulo mb-4">Dar acceso a mano</h2>
          <FormTester />
        </section>
      )}
      <section className="seccion">
        <h2 className="seccion-titulo mb-4">Con acceso <span className="text-fg-faint">({lista.length})</span></h2>
        {lista.length === 0 ? (
          <Vacio titulo="Nadie tiene acceso todavía">Dale el rol Tester a alguien en Discord o dalo de alta arriba.</Vacio>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead><tr><th>Discord</th><th>Por</th><th>Cuenta del juego</th><th>Desde</th><th></th></tr></thead>
              <tbody>
                {lista.map((t) => (
                  <tr key={t.discord_id}>
                    <td><span className="font-medium">{t.nombre || "sin nombre"}</span> <span className="font-mono text-xs text-fg-faint">{t.discord_id}</span></td>
                    <td><span className="chip">{t.origen === "rol" ? "Rol Tester" : "Panel"}</span></td>
                    <td>{t.cuenta ? <>{t.cuenta} <span className="text-fg-muted">{t.personajes || ""}</span></> : <span className="text-fg-faint">sin ligar todavía</span>}</td>
                    <td>{fecha(t.alta)}</td>
                    <td>{admin && t.origen === "panel" && <BotonAccion url={`/api/testers/${t.discord_id}`} metodo="DELETE" texto="Quitar" confirmar={`¿Quitar el acceso a «${t.nombre || t.discord_id}»?`} />}</td>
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
