import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { buscarCuentas, baneosActivos } from "@/lib/juego";
import { Cabecera, Vacio, fecha } from "@/components/ui";

export const dynamic = "force-dynamic";

export default async function Cuentas({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  await exigirPagina("viewer");
  const q = ((await searchParams).q || "").slice(0, 60);
  const [lista, baneos] = await Promise.all([buscarCuentas(q), baneosActivos()]);
  const baneadas = new Set(baneos.map((b) => b.account_id));
  return (
    <>
      <Cabecera ceja="Juego" titulo="Cuentas" />
      <form className="mb-6 flex max-w-xl gap-2" role="search">
        <label htmlFor="q" className="sr-only">Buscar cuenta</label>
        <input id="q" name="q" defaultValue={q} placeholder="Cuenta, correo o personaje" className="campo" />
        <button className="boton boton-oro">Buscar</button>
      </form>
      <section className="tarjeta p-1 sm:p-2">
        <div className="desplazable">
          <table className="tabla">
            <thead><tr><th>#</th><th>Cuenta</th><th>Personajes</th><th>Creada</th><th>Estado</th></tr></thead>
            <tbody>
              {lista.map((a) => (
                <tr key={a.id}>
                  <td className="tabular-nums text-fg-muted">{a.id}</td>
                  <td><Link href={`/cuentas/${a.id}`} className="font-medium">{a.name}</Link></td>
                  <td className="text-fg-muted">{a.personajes || "sin personajes"}</td>
                  <td>{fecha(a.creation)}</td>
                  <td>{baneadas.has(a.id) ? <span className="chip chip-mal">Baneada</span> : <span className="chip">Normal</span>}</td>
                </tr>
              ))}
              {lista.length === 0 && <tr><td colSpan={5} className="p-4"><Vacio titulo={`Ninguna cuenta coincide con «${q}»`}>Prueba con el nombre de la cuenta, el correo o el de uno de sus personajes.</Vacio></td></tr>}
            </tbody>
          </table>
        </div>
      </section>
    </>
  );
}
