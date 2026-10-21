import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { estadoJuego } from "@/lib/estado";

// Lista REAL de conectados en este momento (consulta fresca), para las confirmaciones de reinicio/publicación.
export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  const e = await estadoJuego({ fresco: true });
  return NextResponse.json({ ok: e.ok, error: e.error, jugadores: e.jugadores, consultado: e.consultado });
}
