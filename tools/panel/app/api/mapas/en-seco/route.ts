import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { iniciarEnSeco, trabajoActual } from "@/lib/mapas";
import { registrar } from "@/lib/registro";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "mapper");
  if (res) return res;
  return NextResponse.json({ trabajo: trabajoActual() });
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "mapper");
  if (res) return res;
  try {
    const t = await iniciarEnSeco(u.id);
    await registrar(actorDe(u), "mapa.en_seco", t.id);
    return NextResponse.json({ trabajo: t, mensaje: "Publicación en seco iniciada" });
  } catch (e) {
    return NextResponse.json({ error: (e as Error).message }, { status: 409 });
  }
}
