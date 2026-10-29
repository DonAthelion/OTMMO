import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { fijarAdminJuego, ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

// POST = darle el Admin Panel del juego; DELETE = quitárselo. Rige desde su próxima entrada al juego.
async function fijar(req: Request, params: Promise<{ id: string }>, si: boolean) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const id = Number((await params).id);
  const accion = si ? "personaje.admin.dar" : "personaje.admin.quitar";
  try {
    const pj = await fijarAdminJuego(id, si, u.nombre || u.id);
    await registrar(actorDe(u), accion, `${pj.name} (#${id})`);
    return NextResponse.json({
      mensaje: si
        ? `${pj.name} ya es admin del juego. Verá el Admin Panel la próxima vez que entre.`
        : `${pj.name} ya no es admin del juego (desde su próxima entrada).`,
    });
  } catch (e) {
    await registrar(actorDe(u), accion, `#${id}`, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}

export async function POST(req: Request, { params }: { params: Promise<{ id: string }> }) {
  return fijar(req, params, true);
}

export async function DELETE(req: Request, { params }: { params: Promise<{ id: string }> }) {
  return fijar(req, params, false);
}
