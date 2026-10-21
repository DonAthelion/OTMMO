import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { publicacionHabilitada, publicarDeVerdad } from "@/lib/mapas";
import { comprobarConfirmacion } from "@/lib/confirmar";
import { registrar } from "@/lib/registro";

// Paso final: copiar el candidato a server/world y reiniciar el juego, por el ejecutor del host.
export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const cuerpo = (await req.json().catch(() => ({}))) as { id?: string; confirmacion?: string; conectadosVistos?: string[] };
  if (!publicacionHabilitada()) {
    await registrar(actorDe(u), "mapa.publicar", String(cuerpo.id || ""), "deshabilitado: pendiente de autorización", "rechazado");
    return NextResponse.json({ error: "Pendiente de autorización: copiar a server/world y reiniciar está deshabilitado." }, { status: 423 });
  }
  const c = await comprobarConfirmacion(cuerpo, "PUBLICAR");
  if (c.res) return c.res;
  try {
    const id = await publicarDeVerdad(String(cuerpo.id || ""), u.id);
    await registrar(actorDe(u), "mapa.publicar", String(cuerpo.id), { peticion: id, conectados: c.conectados });
    return NextResponse.json({ id, mensaje: "Publicación pedida al ejecutor del host" });
  } catch (e) {
    return NextResponse.json({ error: (e as Error).message }, { status: 409 });
  }
}
