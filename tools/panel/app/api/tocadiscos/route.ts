import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { puedeModerar } from "@/lib/roles";
import { actuar, type Accion } from "@/lib/tocadiscos";
import { ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

const ACCIONES: Accion[] = ["apagar", "bloquear", "desbloquear"];
const MENSAJE: Record<Accion, string> = {
  apagar: "Orden enviada: el tocadiscos se apaga en unos segundos.",
  bloquear: "Bloqueado: no se puede poner y deja de sonar donde suene.",
  desbloquear: "Desbloqueado.",
};

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "viewer");
  if (res) return res;
  if (!puedeModerar(u.rol)) return NextResponse.json({ error: "Solo administradores y moderadores" }, { status: 403 });
  let accion: Accion = "apagar";
  let dato = "";
  try {
    const b = (await req.json().catch(() => ({}))) as { accion?: string; dato?: string; motivo?: string };
    if (!ACCIONES.includes(b.accion as Accion)) throw new ErrorJuego("Acción no válida", 400);
    accion = b.accion as Accion;
    dato = String(b.dato || "");
    const r = await actuar(accion, dato, String(b.motivo || ""), u.nombre || u.id);
    await registrar(actorDe(u), `tocadiscos.${accion}`, dato.slice(0, 80), r);
    return NextResponse.json({ mensaje: MENSAJE[accion] });
  } catch (e) {
    await registrar(actorDe(u), `tocadiscos.${accion}`, dato.slice(0, 80), (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
