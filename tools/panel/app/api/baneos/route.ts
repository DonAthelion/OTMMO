import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { banear, baneosActivos, historialBaneos, ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    const [activos, historial] = await Promise.all([baneosActivos(), historialBaneos()]);
    return NextResponse.json({ activos, historial });
  } catch (e) {
    return errorApi(e);
  }
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const b = (await req.json().catch(() => ({}))) as { cuentaId?: number; motivo?: string; horas?: number };
  const cuentaId = Number(b.cuentaId);
  try {
    if (!Number.isInteger(cuentaId) || cuentaId <= 0) throw new ErrorJuego("cuentaId no válido", 400);
    const r = await banear(cuentaId, String(b.motivo || ""), Number(b.horas ?? -1));
    await registrar(actorDe(u), "baneo.crear", `${r.cuenta} (#${cuentaId})`, { motivo: b.motivo, horas: b.horas, expires_at: r.expires_at, banned_by: r.banned_by });
    return NextResponse.json({ mensaje: `Cuenta «${r.cuenta}» baneada${r.expires_at ? "" : " de forma permanente"}.`, ...r });
  } catch (e) {
    await registrar(actorDe(u), "baneo.crear", `#${cuentaId}`, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
