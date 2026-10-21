import { NextResponse } from "next/server";
import { auth } from "@/lib/auth";

// Primera barrera: toda la API (salvo /api/auth/*) exige sesión con rol -> 401 JSON. Las páginas las protege el layout
// de app/(panel) con exigirPagina() (redirect a /login). No se redirige desde aquí porque Next reescribe el Location
// del middleware a «localhost» y la cookie de 127.0.0.1 no viajaría. Rutas API y páginas vuelven a comprobar el rol
// en vivo (lib/guard.ts). Runtime Node (estable en Next 15.5) para usar la misma config de Auth.js.
export default auth((req) => {
  const p = req.nextUrl.pathname;
  // /api/verificar (puerta del editor para forward_auth) decide ella misma: 302 al login o 401/403.
  if (!p.startsWith("/api/") || p.startsWith("/api/auth/") || p === "/api/verificar") return NextResponse.next();
  if (req.auth?.user?.rol) return NextResponse.next();
  return NextResponse.json({ error: "No autenticado" }, { status: 401 });
});

export const config = {
  runtime: "nodejs",
  matcher: ["/api/:path*"],
};
