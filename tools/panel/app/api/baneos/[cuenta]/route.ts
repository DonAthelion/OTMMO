import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { levantar, ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

export async function DELETE(req: Request, { params }: { params: Promise<{ cuenta: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const cuentaId = Number((await params).cuenta);
  try {
    if (!Number.isInteger(cuentaId) || cuentaId <= 0) throw new ErrorJuego("Cuenta no válida", 400);
    const r = await levantar(cuentaId);
    await registrar(actorDe(u), "baneo.levantar", `#${cuentaId}`, r);
    return NextResponse.json({ mensaje: "Baneo levantado (pasado al historial)." });
  } catch (e) {
    await registrar(actorDe(u), "baneo.levantar", `#${cuentaId}`, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
