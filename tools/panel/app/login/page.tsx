import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { AuthError } from "next-auth";
import { signIn } from "@/lib/auth";
import { usuarioActual } from "@/lib/guard";
import { discordConfigurado, loginLocalHabilitado } from "@/lib/roles";
import { esPeticionLocal } from "@/lib/peticion";

export const dynamic = "force-dynamic";

const MENSAJES: Record<string, string> = {
  NoAutorizado: "Tu cuenta de Discord no está en la lista de administradores del panel.",
  AccessDenied: "Tu cuenta de Discord no está en la lista de administradores del panel.",
  CredentialsSignin: "Contraseña incorrecta.",
  credentials: "Contraseña incorrecta.",
  bloqueado: "Demasiados intentos fallidos. Espera 15 minutos.",
  solo_local: "El acceso de emergencia solo funciona desde la propia máquina (127.0.0.1).",
  Configuration: "Error de configuración del inicio de sesión (revisa .env.local).",
};

// Vuelta tras el login: SOLO al editor de mapas (/ot-admin/editor/…), que vive fuera de Next (forward_auth de Caddy).
// Cualquier otro callbackUrl se ignora (nada de redirecciones abiertas).
const BASE = process.env.PANEL_BASE_PATH || "";
function vueltaEditor(cb?: string): string | null {
  if (!cb || !cb.startsWith(`${BASE}/editor/`) || cb.includes("//") || cb.includes("\\")) return null;
  return cb.slice(BASE.length); // sin basePath: el callback redirect de Auth.js se lo vuelve a poner
}

export default async function Login({ searchParams }: { searchParams: Promise<{ error?: string; code?: string; callbackUrl?: string }> }) {
  const sp = await searchParams;
  const h = await headers();
  const vuelta = vueltaEditor(sp.callbackUrl);
  if (await usuarioActual()) {
    if (vuelta) {
      const origen = process.env.AUTH_URL ? new URL(process.env.AUTH_URL).origin : `${h.get("x-forwarded-proto") || "http"}://${h.get("host")}`;
      redirect(`${origen}${BASE}${vuelta}`); // URL absoluta: Next no le antepone el basePath
    }
    redirect("/");
  }
  const local = loginLocalHabilitado() && esPeticionLocal(h);
  const discord = discordConfigurado();
  const error = sp.code && MENSAJES[sp.code] ? MENSAJES[sp.code] : sp.error ? MENSAJES[sp.error] || "No se pudo iniciar sesión." : "";

  async function conDiscord() {
    "use server";
    await signIn("discord", { redirectTo: vuelta || "/" });
  }
  async function conContrasena(fd: FormData) {
    "use server";
    try {
      await signIn("local", { password: String(fd.get("password") || ""), redirectTo: vuelta || "/" });
    } catch (e) {
      if (e instanceof AuthError) {
        const code = (e as { code?: string }).code || "";
        redirect(`/login?error=${encodeURIComponent(e.type)}${code ? `&code=${encodeURIComponent(code)}` : ""}`);
      }
      throw e;
    }
  }

  return (
    <main className="flex min-h-[100dvh] items-center justify-center px-4 py-10">
      <div className="w-full max-w-sm">
        <div className="mb-8 text-center">
          <div className="text-3xl font-semibold tracking-tight text-fg-strong">
            OT<span className="text-accent">·</span>MMO
          </div>
          <div className="ceja mt-2">Panel de administración</div>
        </div>
        <div className="tarjeta space-y-5 p-6">
          {error && <div className="rounded-xl border border-danger/40 bg-danger/10 px-3 py-2 text-sm text-[#f3b2bb]">{error}</div>}
          {discord ? (
            <form action={conDiscord}>
              <button className="boton w-full border-[#5865F2]/60 bg-[#5865F2]/15 py-3 hover:!border-[#5865F2]">Entrar con Discord</button>
            </form>
          ) : (
            <p className="text-sm leading-relaxed text-fg-muted">
              El inicio de sesión con Discord aún no está configurado (faltan <span className="mono text-fg">DISCORD_CLIENT_ID</span> y{" "}
              <span className="mono text-fg">DISCORD_CLIENT_SECRET</span>).
            </p>
          )}
          {local && (
            <form action={conContrasena} className="space-y-3 border-t border-border pt-5">
              <div>
                <div className="ceja mb-2">Acceso de emergencia · solo 127.0.0.1</div>
                <input name="password" type="password" required autoComplete="current-password" placeholder="Contraseña del administrador" className="campo" />
              </div>
              <button className="boton boton-oro w-full">Entrar</button>
            </form>
          )}
          {!discord && !local && <p className="text-sm text-fg-muted">No hay ningún método de acceso disponible desde aquí.</p>}
        </div>
        <p className="mt-6 text-center text-xs text-fg-faint">Acceso restringido. Cada acción queda registrada.</p>
      </div>
    </main>
  );
}
