import { readFile } from "node:fs/promises";
import path from "node:path";
import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";

// Pixel Studio, paso 1: láminas de atuendos del cliente 15.25 generadas por tools/sprites/atuendos_catalogo.py en el host
// (/var/lib/otmmo-panel/atuendos), montadas de solo lectura. Son sprites de CipSoft: SOLO detrás de la sesión, nunca públicos.
const DIR = process.env.PANEL_ATUENDOS_DIR || "/atuendos";
const PERMITIDO = /^(catalogo\.json|a\/\d{1,5}-z[0-9]-y[0-9]-c[0-9]\.png)$/;

export async function GET(req: Request, ctx: { params: Promise<{ ruta: string[] }> }) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  const rel = (await ctx.params).ruta.map(decodeURIComponent).join("/");
  if (!PERMITIDO.test(rel)) return NextResponse.json({ error: "No encontrado" }, { status: 404 });
  try {
    const datos = await readFile(path.join(DIR, rel));
    const json = rel.endsWith(".json");
    return new NextResponse(new Uint8Array(datos), {
      headers: {
        "Content-Type": json ? "application/json; charset=utf-8" : "image/png",
        "Cache-Control": json ? "private, max-age=300" : "private, max-age=3600",
      },
    });
  } catch {
    return NextResponse.json({ error: "No encontrado" }, { status: 404 });
  }
}
