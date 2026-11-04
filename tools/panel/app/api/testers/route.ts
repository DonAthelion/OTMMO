import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { testers, darAlta } from "@/lib/testers";
import { ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    return NextResponse.json({ testers: await testers() });
  } catch (e) {
    return errorApi(e);
  }
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const b = (await req.json().catch(() => ({}))) as { discordId?: string; nombre?: string };
  const id = String(b.discordId || "").trim();
  try {
    await darAlta(id, String(b.nombre || ""));
    await registrar(actorDe(u), "tester.alta", id, { nombre: b.nombre });
    return NextResponse.json({ mensaje: "Tester dado de alta." });
  } catch (e) {
    await registrar(actorDe(u), "tester.alta", id, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
