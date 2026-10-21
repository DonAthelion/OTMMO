import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { NextResponse } from "next/server";
import { auth } from "./auth";
import { puede, type Rol } from "./roles";
import { ipCliente } from "./peticion";
import type { Actor } from "./registro";

export type Usuario = { id: string; nombre: string; proveedor: string; rol: Rol; ip: string };

export async function usuarioActual(): Promise<Usuario | null> {
  const s = await auth();
  const u = s?.user;
  if (!u?.id || !u.rol) return null;
  const h = await headers();
  return { id: u.id, nombre: u.nombre, proveedor: u.proveedor, rol: u.rol, ip: ipCliente(h) };
}

/** Para páginas (server components): sin sesión -> /login; sin rol suficiente -> /?sinPermiso. */
export async function exigirPagina(minimo: Rol = "viewer"): Promise<Usuario> {
  const u = await usuarioActual();
  if (!u) redirect("/login");
  if (!puede(u.rol, minimo)) redirect(`/?sinPermiso=${minimo}`);
  return u;
}

/** Para rutas API. Devuelve el usuario o una respuesta 401/403 lista para devolver. */
export async function exigirApi(
  req: Request,
  minimo: Rol = "viewer",
): Promise<{ u: Usuario; res?: undefined } | { u?: undefined; res: NextResponse }> {
  const u = await usuarioActual();
  if (!u) return { res: NextResponse.json({ error: "No autenticado" }, { status: 401 }) };
  if (!puede(u.rol, minimo))
    return { res: NextResponse.json({ error: `Hace falta el rol ${minimo}` }, { status: 403 }) };
  if (req.method !== "GET" && req.method !== "HEAD") {
    // Defensa extra contra CSRF (además de SameSite=Lax): el Origin, si viene, debe ser el propio panel.
    const origin = req.headers.get("origin");
    const host = req.headers.get("x-forwarded-host") || req.headers.get("host");
    if (origin && host && new URL(origin).host !== host)
      return { res: NextResponse.json({ error: "Origen no permitido" }, { status: 403 }) };
  }
  return { u };
}

export function actorDe(u: Usuario): Actor {
  return { id: u.id, nombre: u.nombre, proveedor: u.proveedor, rol: u.rol, ip: u.ip };
}
