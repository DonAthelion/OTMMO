import { NextResponse } from "next/server";
import { randomBytes } from "node:crypto";
import { exigirApi } from "@/lib/guard";
import { credenciales, esRed, urlAutorizar, urlPanel } from "@/lib/redes";

// Empieza el OAuth: guarda un «state» en una cookie (contra CSRF) y manda a la página de permiso de la red.
export async function GET(req: Request, { params }: { params: Promise<{ red: string }> }) {
  const { res } = await exigirApi(req, "admin");
  if (res) return res;
  const { red } = await params;
  if (!esRed(red)) return NextResponse.json({ error: "Red desconocida" }, { status: 400 });
  const c = await credenciales(red);
  if (!c?.client_id || !c?.client_secret) return NextResponse.redirect(urlPanel(`/redes?error=${encodeURIComponent("Primero guarda las claves de la app.")}`));
  const state = randomBytes(18).toString("base64url");
  const r = NextResponse.redirect(urlAutorizar(red, c.client_id, state, c.extra));
  r.cookies.set(`redes_state_${red}`, state, { httpOnly: true, secure: true, sameSite: "lax", maxAge: 600, path: "/" });
  return r;
}
