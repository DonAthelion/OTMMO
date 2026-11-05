import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { ErrorJuego } from "@/lib/juego";
import { ordenar, regiones } from "@/lib/clima";
import { registrar } from "@/lib/registro";

// Clima por región (solo admin). GET: el clima vigente de cada región; POST {region, tipo, minutos}: forzarlo (tipo
// «soltar» = volver al ciclo normal). El juego aplica la orden en ≤ 10 s (server/scripts/clima.lua).
export async function GET(req: Request) {
  const { res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    return NextResponse.json({ regiones: await regiones() });
  } catch (e) {
    return errorApi(e);
  }
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const c = (await req.json().catch(() => null)) as { region?: unknown; tipo?: unknown; minutos?: unknown } | null;
  const region = String(c?.region ?? "").slice(0, 48);
  const tipo = String(c?.tipo ?? "");
  const minutos = Number(c?.minutos ?? 30);
  try {
    await ordenar(region, tipo, minutos, u.nombre || u.id);
    await registrar(actorDe(u), tipo === "soltar" ? "clima.soltar" : "clima.forzar", region, tipo === "soltar" ? null : { tipo, minutos });
    return NextResponse.json({ ok: true, mensaje: tipo === "soltar" ? "Vuelve al ciclo normal en unos segundos." : "Hecho: el juego lo aplica en unos segundos." });
  } catch (e) {
    await registrar(actorDe(u), "clima.forzar", region, { tipo, minutos, error: (e as Error).message }, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
