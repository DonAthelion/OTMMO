import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { publicacionHabilitada, publicarDeVerdad } from "@/lib/mapas";
import { registrar } from "@/lib/registro";

// Paso final: copiar a server/world y reiniciar el juego. PENDIENTE DE AUTORIZACIÓN (PANEL_PUBLICAR_HABILITADO).
export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const { id } = (await req.json().catch(() => ({}))) as { id?: string };
  if (!publicacionHabilitada()) {
    await registrar(actorDe(u), "mapa.publicar", String(id || ""), "deshabilitado: pendiente de autorización", "rechazado");
    return NextResponse.json({ error: "Pendiente de autorización: copiar a server/world y reiniciar está deshabilitado." }, { status: 423 });
  }
  try {
    const r = await publicarDeVerdad(String(id || ""));
    await registrar(actorDe(u), "mapa.publicar", String(id), { codigo: r.codigo }, r.codigo === 0 ? "ok" : "error");
    return NextResponse.json({ mensaje: r.codigo === 0 ? "Publicado y servidor reiniciado" : "Falló la publicación", salida: r.salida }, { status: r.codigo === 0 ? 200 : 500 });
  } catch (e) {
    return NextResponse.json({ error: (e as Error).message }, { status: 409 });
  }
}
