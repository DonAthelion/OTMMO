import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { publicacionHabilitada } from "@/lib/mapas";
import { comprobarConfirmacion } from "@/lib/confirmar";
import { nuevoId, pedir } from "@/lib/ejecutor";
import { registrar } from "@/lib/registro";

// «Reiniciar ahora»: avisos en el juego (cuenta atrás de 0-10 min) y restart del servidor, por el ejecutor del host.
export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  if (!publicacionHabilitada()) {
    await registrar(actorDe(u), "servidor.reiniciar-aviso", "server", "deshabilitado", "rechazado");
    return NextResponse.json({ error: "Reiniciar está deshabilitado (PANEL_PUBLICAR_HABILITADO / ejecutor)." }, { status: 423 });
  }
  const cuerpo = await req.json().catch(() => ({}));
  const minutos = Number(cuerpo.minutos ?? 0);
  if (!Number.isInteger(minutos) || minutos < 0 || minutos > 10) return NextResponse.json({ error: "Los minutos de aviso van de 0 a 10" }, { status: 400 });
  const c = await comprobarConfirmacion(cuerpo, "REINICIAR");
  if (c.res) return c.res;
  const id = nuevoId();
  await pedir("reiniciar-aviso", id, { usuario: u.id, minutos });
  await registrar(actorDe(u), "servidor.reiniciar-aviso", "server", { peticion: id, minutos, conectados: c.conectados });
  return NextResponse.json({ id, mensaje: minutos ? `Reinicio en ${minutos} min pedido al ejecutor del host` : "Reinicio inmediato pedido al ejecutor del host" });
}
