import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { desconectar, esRed } from "@/lib/redes";
import { registrar } from "@/lib/registro";

export async function POST(req: Request, { params }: { params: Promise<{ red: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const { red } = await params;
  if (!esRed(red)) return NextResponse.json({ error: "Red desconocida" }, { status: 400 });
  await desconectar(red);
  await registrar(actorDe(u), "redes.desconectar", red, {});
  return NextResponse.json({ ok: true, mensaje: "Desconectado." });
}
