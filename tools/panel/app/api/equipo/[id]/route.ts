import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { ErrorJuego } from "@/lib/juego";
import { ErrorValidacion, guardarPieza, objetivoPieza, pieza } from "@/lib/equipo";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

/** Edita una pieza de otmmo_equipo. El servidor del juego la relee en unos 5 s, sin reiniciar. */
export async function PUT(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const id = Number((await params).id);
  const cuerpo = await req.json().catch(() => null);
  try {
    if (!Number.isInteger(id) || id <= 0 || id > 0xffffffff) throw new ErrorJuego("Objeto no válido", 400);
    const r = await guardarPieza(id, cuerpo, u.nombre || u.id);
    if (!r.cambios) return NextResponse.json({ mensaje: "No había nada que cambiar.", fila: r.fila });
    await registrar(actorDe(u), "equipo.editar", objetivoPieza(r.fila), { antes: r.antes, despues: r.despues });
    return NextResponse.json({ mensaje: "Guardado. Llega al juego en unos 5 segundos.", fila: r.fila, antes: r.antes, despues: r.despues, por: u.nombre || u.id });
  } catch (e) {
    const p = Number.isInteger(id) && id > 0 ? await pieza(id).catch(() => null) : null;
    const detalle = e instanceof ErrorValidacion ? { error: e.message, errores: e.errores } : (e as Error).message;
    await registrar(actorDe(u), "equipo.editar", p ? objetivoPieza(p) : `#${(await params).id}`, detalle, e instanceof ErrorJuego ? "rechazado" : "error");
    if (e instanceof ErrorValidacion) return NextResponse.json({ error: e.message, errores: e.errores }, { status: 400 });
    return errorApi(e);
  }
}
