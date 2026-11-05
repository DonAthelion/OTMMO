import { NextResponse } from "next/server";
import { cookies } from "next/headers";
import { exigirApi, actorDe } from "@/lib/guard";
import { canjear, credenciales, esRed, guardarConexion, NOMBRE, urlPanel } from "@/lib/redes";
import { registrar } from "@/lib/registro";

// Vuelta del OAuth (la «URI de redirección» que se registra en cada app): comprueba el state, canjea el código y guarda
// los tokens. Siempre termina en /redes con un mensaje.
export async function GET(req: Request, { params }: { params: Promise<{ red: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const { red } = await params;
  const vuelta = (q: string) => NextResponse.redirect(urlPanel(`/redes?${q}`));
  if (!esRed(red)) return vuelta("error=" + encodeURIComponent("Red desconocida"));
  const url = new URL(req.url);
  const jar = await cookies();
  const esperado = jar.get(`redes_state_${red}`)?.value;
  jar.delete(`redes_state_${red}`);
  const err = url.searchParams.get("error_description") || url.searchParams.get("error");
  if (err) return vuelta("error=" + encodeURIComponent(`${NOMBRE[red]}: ${err}`));
  const code = url.searchParams.get("code"), state = url.searchParams.get("state");
  if (!code || !state || state !== esperado) return vuelta("error=" + encodeURIComponent("La conexión caducó o no empezó aquí. Vuelve a pulsar Conectar."));
  try {
    const c = await credenciales(red);
    if (!c) return vuelta("error=" + encodeURIComponent("Faltan las claves de la app."));
    const t = await canjear(red, code, c.client_id, c.client_secret);
    await guardarConexion(red, t, u.nombre);
    await registrar(actorDe(u), "redes.conectar", red, { cuenta: t.cuenta });
    return vuelta("ok=" + encodeURIComponent(`${NOMBRE[red]} conectado como ${t.cuenta}.`));
  } catch (e) {
    await registrar(actorDe(u), "redes.conectar", red, (e as Error).message, "error");
    return vuelta("error=" + encodeURIComponent(`${NOMBRE[red]}: ${(e as Error).message}`));
  }
}
