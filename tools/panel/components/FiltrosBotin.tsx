"use client";
// Filtros de /botin: un formulario GET normal (funciona sin JavaScript con «Filtrar»); con JavaScript se envía solo al
// cambiar un desplegable o la casilla.
import { useRef } from "react";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";

type Opcion = { valor: string; texto: string };

export function FiltrosBotin({
  tramo,
  valores,
  ranuras,
  clases,
  fuentes,
}: {
  tramo: string;
  valores: { ranura: string; clase: string; fuente: string; q: string; desbalance: boolean };
  ranuras: Opcion[];
  clases: Opcion[];
  fuentes: Opcion[];
}) {
  const form = useRef<HTMLFormElement>(null);
  const enviar = () => form.current?.requestSubmit();
  const sel = (nombre: string, etiqueta: string, todas: string, opciones: Opcion[], valor: string) => (
    <label className="flex min-w-[9rem] flex-1 flex-col gap-1 text-xs text-fg-muted sm:flex-none">
      {etiqueta}
      <select name={nombre} defaultValue={valor} onChange={enviar} className="campo campo-chico">
        <option value="">{todas}</option>
        {opciones.map((o) => (
          <option key={o.valor} value={o.valor}>{o.texto}</option>
        ))}
      </select>
    </label>
  );
  return (
    <form ref={form} method="get" action={`${BASE}/botin`} role="search" className="flex flex-wrap items-end gap-3">
      <input type="hidden" name="tramo" value={tramo} />
      <label className="flex min-w-[12rem] flex-[2] flex-col gap-1 text-xs text-fg-muted sm:max-w-[16rem]">
        Buscar
        <input name="q" defaultValue={valores.q} placeholder="Nombre o id" className="campo campo-chico" autoComplete="off" />
      </label>
      {sel("ranura", "Ranura", "Todas", ranuras, valores.ranura)}
      {sel("clase", "Clase", "Todas", clases, valores.clase)}
      {sel("fuente", "Fuente", "Todas", fuentes, valores.fuente)}
      <label className="casilla pb-1 text-sm">
        <input type="checkbox" name="desbalance" value="1" defaultChecked={valores.desbalance} onChange={enviar} />
        Solo con desbalance
      </label>
      <button className="boton campo-chico">Filtrar</button>
    </form>
  );
}
