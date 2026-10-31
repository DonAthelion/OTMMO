import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { puedeModerar } from "@/lib/roles";
import { moderar, type Accion } from "@/lib/fotos";
import { ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

const ACCIONES: Accion[] = ["aprobar", "rechazar", "borrar"];
const MENSAJE: Record<Accion, string> = {
  aprobar: "Aprobada: ya sale en la galería. El autor recibe un aviso en el juego.",
  rechazar: "Rechazada. El autor recibe una carta con el motivo.",
  borrar: "Borrada de la web, de los marcos y del juego.",
};

export async function POST(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "viewer");
  if (res) return res;
  if (!puedeModerar(u.rol)) return NextResponse.json({ error: "Solo administradores y moderadores" }, { status: 403 });
  const id = Number((await params).id);
  let accion: Accion = "aprobar";
  try {
    if (!Number.isInteger(id) || id <= 0) throw new ErrorJuego("Foto no válida", 400);
    const b = (await req.json().catch(() => ({}))) as { accion?: string; motivo?: string };
    if (!ACCIONES.includes(b.accion as Accion)) throw new ErrorJuego("Acción no válida", 400);
    accion = b.accion as Accion;
    const r = await moderar(id, accion, String(b.motivo || ""), u.nombre || u.id);
    await registrar(actorDe(u), `foto.${accion}`, `#${id}`, r);
    return NextResponse.json({ mensaje: MENSAJE[accion] });
  } catch (e) {
    await registrar(actorDe(u), `foto.${accion}`, `#${id}`, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
