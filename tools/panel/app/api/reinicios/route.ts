import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { configReinicio, guardarConfig, validarConfig } from "@/lib/reinicios";
import { registrar } from "@/lib/registro";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    return NextResponse.json(await configReinicio());
  } catch (e) {
    return errorApi(e);
  }
}

export async function PUT(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    const v = validarConfig(await req.json().catch(() => null));
    if (!v.ok) return NextResponse.json({ error: v.error }, { status: 400 });
    await guardarConfig(v.c);
    await registrar(actorDe(u), "reinicios.configurar", "reinicio-programado", v.c);
    return NextResponse.json({ ok: true, mensaje: v.c.activado ? "Reinicios programados ACTIVADOS" : "Configuración guardada (desactivado)" });
  } catch (e) {
    return errorApi(e);
  }
}
