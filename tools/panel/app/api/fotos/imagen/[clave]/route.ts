import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { puedeModerar } from "@/lib/roles";
import { imagen } from "@/lib/fotos";

// Fotos de la cola (también las no aprobadas): solo para quien modera. ?v=t = miniatura.
export async function GET(req: Request, { params }: { params: Promise<{ clave: string }> }) {
  const { u, res } = await exigirApi(req, "viewer");
  if (res) return res;
  if (!puedeModerar(u.rol)) return NextResponse.json({ error: "Solo administradores y moderadores" }, { status: 403 });
  const datos = await imagen((await params).clave, new URL(req.url).searchParams.get("v") === "t");
  if (!datos) return NextResponse.json({ error: "No existe" }, { status: 404 });
  return new NextResponse(new Uint8Array(datos), {
    headers: {
      "Content-Type": "image/webp",
      "Cache-Control": "private, max-age=3600",
      "X-Content-Type-Options": "nosniff",
      "Content-Security-Policy": "default-src 'none'",
    },
  });
}
