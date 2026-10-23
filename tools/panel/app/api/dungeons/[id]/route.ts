import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { fijarHabilitada } from "@/lib/dungeons";
import { registrar } from "@/lib/registro";

// Abre o cierra una dungeon. El servidor la rechaza («cerrada por mantenimiento») leyendo otmmo_dungeon_estado (caché 15 s).
export async function PATCH(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    const { id } = await params;
    if (!/^[a-z0-9_-]{1,32}$/.test(id)) return NextResponse.json({ error: "Dungeon no válida" }, { status: 400 });
    const cuerpo = await req.json().catch(() => ({}));
    if (typeof cuerpo.habilitada !== "boolean") return NextResponse.json({ error: "Falta habilitada (true/false)" }, { status: 400 });
    if (!(await fijarHabilitada(id, cuerpo.habilitada))) return NextResponse.json({ error: "Esa dungeon no existe" }, { status: 404 });
    await registrar(actorDe(u), cuerpo.habilitada ? "dungeon.habilitar" : "dungeon.deshabilitar", id);
    return NextResponse.json({ ok: true, mensaje: cuerpo.habilitada ? "Dungeon habilitada" : "Dungeon cerrada por mantenimiento" });
  } catch (e) {
    return errorApi(e);
  }
}
