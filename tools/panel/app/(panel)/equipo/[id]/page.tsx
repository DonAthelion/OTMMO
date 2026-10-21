import { notFound } from "next/navigation";
import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { calidades as leerCalidades, historialPieza, pieza } from "@/lib/equipo";
import { NOMBRE_RANURA, cambiosPieza, consultaDe, leerFiltro, type Cambio } from "@/lib/equipo-reglas";
import { Cabecera } from "@/components/ui";
import { EditorPieza, type EntradaHistorial } from "@/components/Equipo";

export const dynamic = "force-dynamic";

function leerDetalle(d: string | null): { cambios: Cambio[]; texto: string } {
  if (!d) return { cambios: [], texto: "" };
  try {
    const j = JSON.parse(d);
    if (j && typeof j === "object" && j.antes && j.despues) return { cambios: cambiosPieza(j.antes, j.despues), texto: "" };
    if (j && typeof j === "object" && typeof j.error === "string") return { cambios: [], texto: j.error };
    return { cambios: [], texto: typeof j === "string" ? j : d };
  } catch {
    return { cambios: [], texto: d };
  }
}

export default async function FichaEquipo({
  params,
  searchParams,
}: {
  params: Promise<{ id: string }>;
  searchParams: Promise<Record<string, string | string[] | undefined>>;
}) {
  const u = await exigirPagina("viewer");
  const id = Number((await params).id);
  if (!Number.isInteger(id) || id <= 0 || id > 0xffffffff) notFound();
  const [p, cal, historial] = await Promise.all([pieza(id), leerCalidades(), historialPieza(id)]);
  if (!p) notFound();
  const volver = consultaDe(leerFiltro(await searchParams));
  const entradas: EntradaHistorial[] = historial.map((h) => ({
    id: h.id,
    creado: new Date(h.creado).getTime(),
    quien: h.usuario_nombre || h.usuario,
    ...leerDetalle(h.detalle),
  }));

  return (
    <>
      {/* <a> y no <Link>: ver FiltrosEquipo en components/Equipo.tsx. */}
      <a href={`${process.env.NEXT_PUBLIC_BASE_PATH || ""}/equipo${volver ? `?${volver}` : ""}`} className="mb-4 inline-flex items-center gap-1.5 text-sm text-fg-muted hover:text-fg-strong">
        <svg aria-hidden viewBox="0 0 16 16" className="h-3.5 w-3.5"><path d="M10 3.5L5.5 8l4.5 4.5" fill="none" stroke="currentColor" strokeWidth="1.6" strokeLinecap="round" strokeLinejoin="round" /></svg>
        Equipo
      </a>
      <Cabecera ceja={`Equipo · ${NOMBRE_RANURA[p.ranura] ?? p.ranura}`} titulo={p.nombre}>
        {p.fuente ? <span className="chip chip-ok">En el juego</span> : <span className="chip">No se consigue</span>}
      </Cabecera>
      <EditorPieza fila={p} calidades={cal} puedeEditar={puede(u.rol, "admin")} historial={entradas} />
    </>
  );
}
