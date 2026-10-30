import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import iconos from "@/lib/botin-iconos.json";

// Icono de un objeto para la página «Botín»: PNG sacado del appearances.dat del cliente por scripts/generar-botin.py.
const ICONOS = iconos as Record<string, string>;

export async function GET(req: Request, ctx: { params: Promise<{ id: string }> }) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  const id = (await ctx.params).id.replace(/\.png$/, "");
  const b64 = /^\d{1,6}$/.test(id) ? ICONOS[id] : undefined;
  if (!b64) return NextResponse.json({ error: "No encontrado" }, { status: 404 });
  return new NextResponse(new Uint8Array(Buffer.from(b64, "base64")), {
    headers: { "Content-Type": "image/png", "Cache-Control": "private, max-age=86400" },
  });
}
