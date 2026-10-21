import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { ErrorJuego } from "@/lib/juego";
import { ErrorValidacion, guardarCalidades } from "@/lib/equipo";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

/** Edita las calidades de los drops (otmmo_calidades). El juego las relee en unos 5 s. */
export async function PUT(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const cuerpo = await req.json().catch(() => null);
  try {
    const r = await guardarCalidades(cuerpo, u.nombre || u.id);
    if (!r.cambios) return NextResponse.json({ mensaje: "No había nada que cambiar.", calidades: r.calidades });
    await registrar(actorDe(u), "equipo.calidades", "calidades", { antes: r.antes, despues: r.despues });
    return NextResponse.json({ mensaje: "Guardado. Llega al juego en unos 5 segundos.", calidades: r.calidades });
  } catch (e) {
    const detalle = e instanceof ErrorValidacion ? { error: e.message, errores: e.errores } : (e as Error).message;
    await registrar(actorDe(u), "equipo.calidades", "calidades", detalle, e instanceof ErrorJuego ? "rechazado" : "error");
    if (e instanceof ErrorValidacion) return NextResponse.json({ error: e.message, errores: e.errores }, { status: 400 });
    return errorApi(e);
  }
}
