import NextAuth, { CredentialsSignin, type DefaultSession } from "next-auth";
import Discord from "next-auth/providers/discord";
import Credentials from "next-auth/providers/credentials";
import { createHash, timingSafeEqual } from "node:crypto";
import { rolDeDiscord, rolDeUsuario, loginLocalHabilitado, discordConfigurado, type Rol } from "./roles";
import { esPeticionLocal, ipCliente } from "./peticion";
import { registrar } from "./registro";

declare module "next-auth" {
  interface Session {
    user: DefaultSession["user"] & { id: string; nombre: string; proveedor: string; rol: Rol | null };
  }
}

// Límite de intentos del login de emergencia: 5 fallos por IP -> 15 min bloqueado.
const INTENTOS = 5;
const BLOQUEO_MS = 15 * 60_000;
const g = globalThis as unknown as { __otmmoIntentos?: Map<string, { fallos: number; hasta: number }> };
g.__otmmoIntentos ??= new Map();
const intentos = g.__otmmoIntentos;

class Bloqueado extends CredentialsSignin {
  code = "bloqueado";
}
class NoLocal extends CredentialsSignin {
  code = "solo_local";
}

function igual(a: string, b: string) {
  const ha = createHash("sha256").update(a).digest();
  const hb = createHash("sha256").update(b).digest();
  return timingSafeEqual(ha, hb);
}

const BASE = process.env.PANEL_BASE_PATH || "";

// Cookies propias (nombre «otadmin.*» y ruta del panel): en cacas.duckhosting.com.mx conviven otras apps con Auth.js
// bajo el mismo dominio y los nombres por defecto (authjs.*) chocarían. HttpOnly + SameSite=Lax (Strict rompería la
// vuelta desde Discord). Secure + prefijo __Secure- cuando AUTH_URL es https (producción).
const SEGURO = (process.env.AUTH_URL || "").startsWith("https://");
const PRE = SEGURO ? "__Secure-" : "";
const opc = (extra: Record<string, unknown> = {}) => ({ httpOnly: true, sameSite: "lax" as const, path: BASE || "/", secure: SEGURO, ...extra });
const cookies = {
  sessionToken: { name: `${PRE}otadmin.session-token`, options: opc() },
  callbackUrl: { name: `${PRE}otadmin.callback-url`, options: opc() },
  csrfToken: { name: `${PRE}otadmin.csrf-token`, options: opc() },
  pkceCodeVerifier: { name: `${PRE}otadmin.pkce.code_verifier`, options: opc({ maxAge: 900 }) },
  state: { name: `${PRE}otadmin.state`, options: opc({ maxAge: 900 }) },
  nonce: { name: `${PRE}otadmin.nonce`, options: opc() },
};

// Next normaliza 127.0.0.1 a «localhost» en la URL interna de cada petición (NextURL), así que Auth.js armaría el
// redirect_uri de Discord y las redirecciones finales con «localhost» (otra cookie, otro origen). En local se fija el
// redirect_uri con redirectProxyUrl (= AUTH_URL) y las redirecciones con el origen de AUTH_URL. En producción (dominio
// real) no hace falta y no se activa.
const ORIGEN = process.env.AUTH_URL ? new URL(process.env.AUTH_URL).origin : "";
const LOOPBACK = /^https?:\/\/(127\.0\.0\.1|\[::1\])(:\d+)?$/.test(ORIGEN);

const providers = [];
if (discordConfigurado()) {
  providers.push(
    Discord({
      clientId: process.env.DISCORD_CLIENT_ID,
      clientSecret: process.env.DISCORD_CLIENT_SECRET,
      // Discord devuelve `iss` en el callback: sin issuer declarado Auth.js rechaza el login.
      issuer: "https://discord.com",
      authorization: { params: { scope: "identify" } },
      ...(LOOPBACK ? { redirectProxyUrl: process.env.AUTH_URL } : {}),
    }),
  );
}
providers.push(
  Credentials({
    id: "local",
    name: "Acceso de emergencia",
    credentials: { password: { label: "Contraseña", type: "password" } },
    async authorize(credenciales, request) {
      const h = request.headers;
      const ip = ipCliente(h);
      const actor = { id: "local-admin", nombre: "Admin local", proveedor: "local", ip };
      if (!loginLocalHabilitado()) return null;
      if (!esPeticionLocal(h)) {
        await registrar(actor, "login", "local", "fuera de 127.0.0.1", "rechazado");
        throw new NoLocal();
      }
      const ahora = Date.now();
      const r = intentos.get(ip);
      if (r && r.hasta > ahora) throw new Bloqueado();
      const pw = String(credenciales?.password || "");
      if (pw && igual(pw, process.env.PANEL_LOCAL_PASSWORD || "")) {
        intentos.delete(ip);
        await registrar({ ...actor, rol: "admin" }, "login", "local", null, "ok");
        return { id: "local-admin", name: "Admin local" };
      }
      const fallos = (r && r.hasta <= ahora && r.fallos >= INTENTOS ? 0 : r?.fallos || 0) + 1;
      intentos.set(ip, { fallos, hasta: fallos >= INTENTOS ? ahora + BLOQUEO_MS : 0 });
      await registrar(actor, "login", "local", `contraseña incorrecta (${fallos}/${INTENTOS})`, "rechazado");
      if (fallos >= INTENTOS) throw new Bloqueado();
      return null;
    },
  }),
);

export const { handlers, auth, signIn, signOut } = NextAuth({
  trustHost: true,
  basePath: `${BASE}/api/auth`,
  useSecureCookies: SEGURO,
  cookies,
  providers,
  session: { strategy: "jwt", maxAge: 8 * 60 * 60 },
  pages: { signIn: `${BASE}/login`, error: `${BASE}/login` },
  callbacks: {
    // Solo se redirige dentro del propio panel. Las rutas relativas («/», «/login») reciben el basePath (/ot-admin).
    redirect({ url, baseUrl }) {
      const origen = ORIGEN || baseUrl;
      const conBase = (p: string) => (BASE && !(p === BASE || p.startsWith(BASE + "/")) ? BASE + p : p);
      if (url.startsWith("/")) return origen + conBase(url);
      try {
        const u = new URL(url);
        if (u.origin === baseUrl || u.origin === origen) return origen + conBase(u.pathname) + u.search;
      } catch {}
      return origen + (BASE || "") + "/";
    },
    async signIn({ account, user }) {
      if (account?.provider === "discord") {
        const id = account.providerAccountId;
        const ok = !!rolDeDiscord(id);
        await registrar(
          { id, nombre: user?.name || "", proveedor: "discord", rol: rolDeDiscord(id) || "" },
          "login",
          "discord",
          ok ? null : "no está en la lista blanca",
          ok ? "ok" : "rechazado",
        );
        return ok ? true : `${ORIGEN}${BASE}/login?error=NoAutorizado`;
      }
      return account?.provider === "local";
    },
    async jwt({ token, account, user, profile }) {
      if (account) {
        token.proveedor = account.provider;
        token.uid = account.provider === "discord" ? account.providerAccountId : "local-admin";
        token.nombre =
          (profile as { global_name?: string; username?: string } | undefined)?.global_name ||
          (profile as { username?: string } | undefined)?.username ||
          user?.name ||
          "";
      }
      return token;
    },
    async session({ session, token }) {
      const u = { id: String(token.uid || ""), proveedor: String(token.proveedor || "") };
      session.user = {
        ...session.user,
        id: u.id,
        nombre: String(token.nombre || ""),
        proveedor: u.proveedor,
        rol: rolDeUsuario(u), // en vivo contra la lista blanca de .env.local
      };
      return session;
    },
  },
});
