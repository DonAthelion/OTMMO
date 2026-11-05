import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { ErrorJuego } from "@/lib/juego";
import { crear, enLinea, estadoJuego, historial, validar } from "@/lib/anuncios";
import { registrar } from "@/lib/registro";

// Anuncios del servidor (solo admin). GET: historial y estado del juego; POST: nuevo anuncio (ahora, programado o repetido).
export async function GET(req: Request) {
  const { res } = await exigirApi(req, "admin");
  if (res) return res;
  try {
    const nivel = Number(new URL(req.url).searchParams.get("nivel") || 0);
    const [lista, juego, jugadores] = await Promise.all([historial(), estadoJuego(), enLinea(Number.isFinite(nivel) ? nivel : 0)]);
    return NextResponse.json({ lista, juego, jugadores });
  } catch (e) {
    return errorApi(e);
  }
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const cuerpo = await req.json().catch(() => null);
  try {
    const { zonas } = await estadoJuego();
    const v = validar(cuerpo, zonas);
    if (!v.ok) {
      await registrar(actorDe(u), "anuncio.crear", "", v.error, "rechazado");
      return NextResponse.json({ error: v.error }, { status: 400 });
    }
    const id = await crear(v.a, { id: u.id, nombre: u.nombre });
    await registrar(actorDe(u), "anuncio.crear", `anuncio-${id}`, v.a);
    const ya = v.a.proximo <= Math.floor(Date.now() / 1000) + 5 && v.a.repetir === "no";
    return NextResponse.json({ ok: true, id, mensaje: ya ? "Enviado: sale en el juego en unos segundos." : "Programado." });
  } catch (e) {
    await registrar(actorDe(u), "anuncio.crear", "", (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
