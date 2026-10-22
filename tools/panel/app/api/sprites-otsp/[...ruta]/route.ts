import { readFile } from "node:fs/promises";
import path from "node:path";
import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";

// Archivos del catálogo del OpenTibia Sprite Pack (CC-BY 4.0) generados por tools/sprites/otsp_catalogo.py en el host
// (/var/lib/otmmo-panel/sprites-otsp) y montados de solo lectura. Detrás de la sesión del panel, como el resto.
const DIR = process.env.PANEL_OTSP_DIR || "/sprites-otsp";
// Lista blanca estricta: nada de rutas arbitrarias.
const PERMITIDO = /^(catalogo\.json|t\/(item|criatura|efecto|misil)-\d{1,5}\.png|autores\/[A-Za-z0-9 _'.-]{1,40}\.png)$/;

export async function GET(req: Request, ctx: { params: Promise<{ ruta: string[] }> }) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  const rel = (await ctx.params).ruta.map(decodeURIComponent).join("/");
  if (!PERMITIDO.test(rel) || rel.includes("..")) return NextResponse.json({ error: "No encontrado" }, { status: 404 });
  try {
    const datos = await readFile(path.join(DIR, rel));
    const json = rel.endsWith(".json");
    return new NextResponse(new Uint8Array(datos), {
      headers: {
        "Content-Type": json ? "application/json; charset=utf-8" : "image/png",
        // Privado (va con cookie de sesión). Las imágenes no cambian salvo que se regenere el catálogo.
        "Cache-Control": json ? "private, max-age=300" : "private, max-age=86400",
      },
    });
  } catch {
    return NextResponse.json({ error: "No encontrado" }, { status: 404 });
  }
}
