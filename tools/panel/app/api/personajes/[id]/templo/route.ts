import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { moverAlTemplo, ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

export async function POST(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const id = Number((await params).id);
  try {
    const r = await moverAlTemplo(id);
    await registrar(actorDe(u), "personaje.templo", `${r.pj.name} (#${id})`, { antes: r.antes, despues: r.despues });
    return NextResponse.json({ mensaje: `${r.pj.name} movido al templo de Vigilia (antes en ${r.antes.x},${r.antes.y},${r.antes.z}).` });
  } catch (e) {
    await registrar(actorDe(u), "personaje.templo", `#${id}`, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
