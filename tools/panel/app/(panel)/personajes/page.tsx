import Link from "next/link";
import { exigirPagina } from "@/lib/guard";
import { buscarPersonajes, nombresConectados, VOCACIONES } from "@/lib/juego";
import { Cabecera, EnLinea, Vacio, fecha } from "@/components/ui";

export const dynamic = "force-dynamic";

export default async function Personajes({ searchParams }: { searchParams: Promise<{ q?: string }> }) {
  await exigirPagina("viewer");
  const q = ((await searchParams).q || "").slice(0, 60);
  const [lista, conectados] = await Promise.all([buscarPersonajes(q), nombresConectados()]);
  return (
    <>
      <Cabecera ceja="Juego" titulo="Personajes" />
      <form className="mb-6 flex max-w-xl gap-2" role="search">
        <label htmlFor="q" className="sr-only">Buscar personaje</label>
        <input id="q" name="q" defaultValue={q} placeholder="Nombre del personaje o de la cuenta" className="campo" />
        <button className="boton boton-oro">Buscar</button>
      </form>
      <section className="tarjeta p-1 sm:p-2">
        <div className="desplazable">
          <table className="tabla">
            <thead>
              <tr><th>Nombre</th><th>Estado</th><th>Nivel</th><th>Clase</th><th>Cuenta</th><th>Posición</th><th>Última entrada</th></tr>
            </thead>
            <tbody>
              {lista.map((p) => (
                <tr key={p.id}>
                  <td><Link href={`/personajes/${p.id}`} className="font-medium">{p.name}</Link>{p.deletion ? <span className="chip chip-mal ml-2">borrado</span> : null}</td>
                  <td><EnLinea si={conectados ? conectados.has(p.name.toLowerCase()) : null} /></td>
                  <td className="tabular-nums">{p.level}</td>
                  <td>{VOCACIONES[p.vocation] ?? p.vocation}</td>
                  <td><Link href={`/cuentas/${p.account_id}`}>{p.cuenta}</Link></td>
                  <td className="mono text-xs">{p.posx},{p.posy},{p.posz}</td>
                  <td>{fecha(p.lastlogin)}</td>
                </tr>
              ))}
              {lista.length === 0 && (
                <tr><td colSpan={7} className="p-4"><Vacio titulo={q ? `Ningún personaje coincide con «${q}»` : "No hay personajes"}>Busca por parte del nombre del personaje o de la cuenta; no distingue mayúsculas.</Vacio></td></tr>
              )}
            </tbody>
          </table>
        </div>
      </section>
      <p className="mt-3 text-xs text-fg-faint">Hasta 100 resultados, ordenados por última entrada. «Conectado» sale del protocolo de estado de Canary.</p>
    </>
  );
}
