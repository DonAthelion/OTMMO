import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { personaje, nombresConectados } from "@/lib/juego";
import { errorApi } from "@/lib/api";

export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    const p = await personaje(Number((await params).id));
    if (!p) return NextResponse.json({ error: "No existe" }, { status: 404 });
    const c = await nombresConectados();
    return NextResponse.json({ personaje: p, conectado: c ? c.has(p.name.toLowerCase()) : null });
  } catch (e) {
    return errorApi(e);
  }
}
