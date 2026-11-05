import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { ErrorJuego } from "@/lib/juego";
import { cancelar, reenviar } from "@/lib/anuncios";
import { registrar } from "@/lib/registro";

async function idDe(params: Promise<{ id: string }>) {
  const id = Number((await params).id);
  if (!Number.isInteger(id) || id <= 0) throw new ErrorJuego("Id no válido", 400);
  return id;
}

/** Cancelar un anuncio pendiente (programado o repetible): no se vuelve a emitir. */
export async function DELETE(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    const id = await idDe(params);
    await cancelar(id);
    await registrar(actorDe(u), "anuncio.cancelar", `anuncio-${id}`, null);
    return NextResponse.json({ mensaje: "Cancelado." });
  } catch (e) {
    await registrar(actorDe(u), "anuncio.cancelar", (await params).id, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}

/** Reenviar: copia de una sola vez, ahora. */
export async function POST(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    const id = await idDe(params);
    const nuevo = await reenviar(id, { id: u.id, nombre: u.nombre });
    await registrar(actorDe(u), "anuncio.reenviar", `anuncio-${nuevo}`, { de: id });
    return NextResponse.json({ mensaje: "Reenviado: sale en unos segundos." });
  } catch (e) {
    await registrar(actorDe(u), "anuncio.reenviar", (await params).id, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
