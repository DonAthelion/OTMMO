import { NextRequest, NextResponse } from "next/server";
import { auth } from "@/lib/auth";
import { puede } from "@/lib/roles";

// Puerta del editor de mapas (YATME) para el `forward_auth` de Caddy: el Caddy pregunta aquí antes de pasar cada
// petición de /ot-admin/editor/* (página, JS, sprites, /data, /api). 200 = adelante; cualquier otra cosa se devuelve
// tal cual al navegador. Next entrega esta ruta sin el basePath (/api/verificar), por eso el middleware la deja pasar
// sin su 401 genérico: la decisión (y la redirección al login) es de esta ruta.
const BASE = process.env.PANEL_BASE_PATH || "";
export const dynamic = "force-dynamic";

export async function GET(req: NextRequest) {
  const s = await auth();
  const rol = s?.user?.rol ?? null;
  if (rol && puede(rol, "mapper")) {
    // Caddy copia estas cabeceras a la petición que llega al editor (copy_headers): sirven para el registro de guardados.
    return new NextResponse(null, {
      status: 200,
      headers: {
        "X-Otmmo-Usuario": encodeURIComponent(s?.user?.nombre || s?.user?.id || ""),
        "X-Otmmo-Rol": rol,
        "Cache-Control": "no-store",
      },
    });
  }
  // Navegación del usuario (página HTML) sin sesión: al login, volviendo al editor. Recursos y API: 401/403 a secas.
  const metodo = req.headers.get("x-forwarded-method") || "GET";
  const acepta = req.headers.get("accept") || "";
  if (!rol && metodo === "GET" && acepta.includes("text/html")) {
    const vuelta = req.headers.get("x-forwarded-uri") || `${BASE}/editor/`;
    const destino = `${BASE}/login?callbackUrl=${encodeURIComponent(vuelta.startsWith(`${BASE}/editor`) ? vuelta : `${BASE}/editor/`)}`;
    return new NextResponse(null, { status: 302, headers: { Location: destino, "Cache-Control": "no-store" } });
  }
  return NextResponse.json(
    rol ? { error: "Hace falta el rol mapper" } : { error: "No autenticado" },
    { status: rol ? 403 : 401, headers: { "Cache-Control": "no-store" } },
  );
}
