import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { reiniciarServidor, publicacionHabilitada } from "@/lib/mapas";
import { comprobarConfirmacion } from "@/lib/confirmar";
import { registrar } from "@/lib/registro";

// Reinicia el contenedor del juego (docker compose restart server) por el ejecutor del host. Los conectados se caen.
export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  if (!publicacionHabilitada()) {
    await registrar(actorDe(u), "servidor.reiniciar", "server", "deshabilitado", "rechazado");
    return NextResponse.json({ error: "Reiniciar está deshabilitado (PANEL_PUBLICAR_HABILITADO / ejecutor)." }, { status: 423 });
  }
  const cuerpo = await req.json().catch(() => ({}));
  const c = await comprobarConfirmacion(cuerpo, "REINICIAR");
  if (c.res) return c.res;
  try {
    const id = await reiniciarServidor(u.id);
    await registrar(actorDe(u), "servidor.reiniciar", "server", { peticion: id, conectados: c.conectados });
    return NextResponse.json({ id, mensaje: "Reinicio pedido al ejecutor del host" });
  } catch (e) {
    return NextResponse.json({ error: (e as Error).message }, { status: 409 });
  }
}
