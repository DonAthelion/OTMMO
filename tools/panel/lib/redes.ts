import { leer, escribir } from "./db";

// Redes de Valdren (YouTube, Instagram, TikTok): claves de cada app de desarrollador, la conexión OAuth y la cola de
// clips de Ulric con aprobación. Los secretos y tokens solo viven en la base de datos: nunca salen al navegador.
// Diseño: vault OT-MMO/redes/perfiles.md. Los endpoints de cada red son los públicos de su documentación (nov-2026).

export const REDES = ["youtube", "instagram", "tiktok"] as const;
export type Red = (typeof REDES)[number];
export const esRed = (s: string): s is Red => (REDES as readonly string[]).includes(s);

export const NOMBRE: Record<Red, string> = { youtube: "YouTube", instagram: "Instagram", tiktok: "TikTok" };
export const PORTAL: Record<Red, string> = {
  youtube: "console.cloud.google.com",
  instagram: "developers.facebook.com",
  tiktok: "developers.tiktok.com",
};
export const ETIQUETA_ID: Record<Red, string> = { youtube: "ID de cliente", instagram: "Identificador de la app (Meta)", tiktok: "Client key" };
export const ETIQUETA_SECRETO: Record<Red, string> = { youtube: "Secreto del cliente", instagram: "Clave secreta de la app (Meta)", tiktok: "Client secret" };
/** Instagram con «API setup with Unified login» (apps nuevas de Meta, 2026): Facebook Login para empresas con un
 *  identificador de configuración en vez de scope. El login clásico de instagram.com ya no acepta apps nuevas. */
export const ETIQUETA_EXTRA: Partial<Record<Red, string>> = { instagram: "Identificador de configuración" };
const GRAPH = "https://graph.facebook.com/v23.0";

/** https://admin.valdren-online.com/ot-admin/api/redes/oauth/<red> (sale de AUTH_URL, que ya apunta al panel público). */
export function urlVuelta(red: Red): string {
  const base = (process.env.AUTH_URL || "https://admin.valdren-online.com/ot-admin/api/auth").replace(/\/api\/auth\/?$/, "");
  return `${base}/api/redes/oauth/${red}`;
}
export function urlPanel(ruta = "/redes"): string {
  return (process.env.AUTH_URL || "https://admin.valdren-online.com/ot-admin/api/auth").replace(/\/api\/auth\/?$/, "") + ruta;
}

let listo = false;
async function asegurar() {
  if (listo) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_redes (
    red VARCHAR(16) NOT NULL PRIMARY KEY, client_id VARCHAR(255) NOT NULL DEFAULT '', client_secret VARCHAR(255) NOT NULL DEFAULT '',
    access_token TEXT NULL, refresh_token TEXT NULL, expira INT NOT NULL DEFAULT 0, cuenta VARCHAR(120) NOT NULL DEFAULT '',
    cuenta_id VARCHAR(80) NOT NULL DEFAULT '', conectado_por VARCHAR(100) NOT NULL DEFAULT '', actualizado INT NOT NULL DEFAULT 0
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_redes_cola (
    id INT NOT NULL AUTO_INCREMENT PRIMARY KEY, titulo VARCHAR(120) NOT NULL, texto TEXT NOT NULL, video VARCHAR(255) NOT NULL DEFAULT '',
    portada VARCHAR(255) NOT NULL DEFAULT '', redes VARCHAR(64) NOT NULL DEFAULT '', estado VARCHAR(12) NOT NULL DEFAULT 'pendiente',
    programado INT NOT NULL DEFAULT 0, aprobado_por VARCHAR(100) NOT NULL DEFAULT '', resultado TEXT NULL, creado INT NOT NULL,
    KEY cola (estado, programado)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  await escribir("ALTER TABLE otmmo_redes ADD COLUMN IF NOT EXISTS extra VARCHAR(80) NOT NULL DEFAULT ''");
  listo = true;
}

const ahora = () => Math.floor(Date.now() / 1000);

export type Estado = { red: Red; tieneClaves: boolean; clientId: string; extra: string; conectado: boolean; cuenta: string; expira: number; actualizado: number };

/** Para la página: nada de secretos ni tokens, solo si existen. */
export async function estados(): Promise<Estado[]> {
  await asegurar();
  const filas = await leer<{ red: string; client_id: string; client_secret: string; extra: string; refresh_token: string | null; access_token: string | null; cuenta: string; expira: number; actualizado: number }>(
    "SELECT red, client_id, client_secret, extra, refresh_token, access_token, cuenta, expira, actualizado FROM otmmo_redes",
  );
  return REDES.map((red) => {
    const f = filas.find((x) => x.red === red);
    return {
      red, tieneClaves: !!(f?.client_id && f?.client_secret && (!ETIQUETA_EXTRA[red] || f?.extra)), clientId: f?.client_id || "", extra: f?.extra || "",
      conectado: !!(f?.access_token || f?.refresh_token), cuenta: f?.cuenta || "", expira: f?.expira || 0, actualizado: f?.actualizado || 0,
    };
  });
}

export async function credenciales(red: Red) {
  await asegurar();
  const [f] = await leer<{ client_id: string; client_secret: string; extra: string; access_token: string | null; refresh_token: string | null; expira: number; cuenta_id: string }>(
    "SELECT client_id, client_secret, extra, access_token, refresh_token, expira, cuenta_id FROM otmmo_redes WHERE red = ?", [red]);
  return f || null;
}

/** Guarda las claves de la app. Si cambian, la conexión anterior deja de valer y se borra. */
export async function guardarClaves(red: Red, clientId: string, clientSecret: string, extra = "") {
  await asegurar();
  await escribir(
    `INSERT INTO otmmo_redes (red, client_id, client_secret, extra, actualizado) VALUES (?, ?, ?, ?, ?)
     ON DUPLICATE KEY UPDATE access_token = IF(client_id = VALUES(client_id), access_token, NULL),
       refresh_token = IF(client_id = VALUES(client_id), refresh_token, NULL), cuenta = IF(client_id = VALUES(client_id), cuenta, ''),
       client_id = VALUES(client_id), client_secret = VALUES(client_secret), extra = VALUES(extra), actualizado = VALUES(actualizado)`,
    [red, clientId, clientSecret, extra, ahora()],
  );
}

export async function guardarConexion(red: Red, t: { access: string; refresh?: string; expiraEn?: number; cuenta: string; cuentaId: string }, por: string) {
  await asegurar();
  await escribir(
    `UPDATE otmmo_redes SET access_token = ?, refresh_token = COALESCE(?, refresh_token), expira = ?, cuenta = ?, cuenta_id = ?,
       conectado_por = ?, actualizado = ? WHERE red = ?`,
    [t.access, t.refresh ?? null, t.expiraEn ? ahora() + t.expiraEn : 0, t.cuenta, t.cuentaId, por, ahora(), red],
  );
}

export async function desconectar(red: Red) {
  await asegurar();
  await escribir("UPDATE otmmo_redes SET access_token = NULL, refresh_token = NULL, cuenta = '', cuenta_id = '', expira = 0, actualizado = ? WHERE red = ?", [ahora(), red]);
}

/** URL de autorización de cada red. */
export function urlAutorizar(red: Red, clientId: string, state: string, extra = ""): string {
  const v = urlVuelta(red);
  const q = (o: Record<string, string>) => new URLSearchParams(o).toString();
  if (red === "youtube")
    return "https://accounts.google.com/o/oauth2/v2/auth?" + q({
      client_id: clientId, redirect_uri: v, response_type: "code", access_type: "offline", prompt: "consent", state,
      scope: "https://www.googleapis.com/auth/youtube.upload https://www.googleapis.com/auth/youtube.readonly",
    });
  if (red === "instagram")
    return "https://www.facebook.com/v23.0/dialog/oauth?" + q({
      client_id: clientId, redirect_uri: v, response_type: "code", state, config_id: extra, override_default_response_type: "true",
    });
  return "https://www.tiktok.com/v2/auth/authorize/?" + q({
    client_key: clientId, redirect_uri: v, response_type: "code", state, scope: "user.info.basic,video.upload,video.publish",
  });
}

async function json(r: Response) {
  const t = await r.text();
  let d: any = null;
  try { d = JSON.parse(t); } catch { /* respuesta no JSON */ }
  if (!r.ok) throw new Error(`${r.status}: ${(d && (d.error_description || d.error?.message || d.error_message || d.error)) || t.slice(0, 200)}`);
  return d;
}

/** Cambia el código de la vuelta por tokens y averigua el nombre de la cuenta conectada. */
export async function canjear(red: Red, code: string, clientId: string, secreto: string) {
  const v = urlVuelta(red);
  const form = (o: Record<string, string>) => ({ method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" }, body: new URLSearchParams(o) });
  if (red === "youtube") {
    const t = await json(await fetch("https://oauth2.googleapis.com/token", form({ code, client_id: clientId, client_secret: secreto, redirect_uri: v, grant_type: "authorization_code" })));
    const c = await json(await fetch("https://www.googleapis.com/youtube/v3/channels?part=snippet&mine=true", { headers: { Authorization: `Bearer ${t.access_token}` } }));
    const canal = c.items?.[0];
    return { access: t.access_token, refresh: t.refresh_token, expiraEn: t.expires_in, cuenta: canal?.snippet?.title || "(sin canal)", cuentaId: canal?.id || "" };
  }
  if (red === "instagram") {
    const corto = await json(await fetch(`${GRAPH}/oauth/access_token?` + new URLSearchParams({ client_id: clientId, client_secret: secreto, redirect_uri: v, code })));
    const largo = await json(await fetch(`${GRAPH}/oauth/access_token?` + new URLSearchParams({ grant_type: "fb_exchange_token", client_id: clientId, client_secret: secreto, fb_exchange_token: corto.access_token })));
    const tok = largo.access_token || corto.access_token;
    // La cuenta de Instagram elegida al dar permiso: primero las asignadas a la configuración; si no, la ligada a una página.
    let ig: { id: string; username: string } | null = null;
    try {
      const a = await json(await fetch(`${GRAPH}/me/assigned_instagram_accounts?` + new URLSearchParams({ fields: "id,username", access_token: tok })));
      ig = a.data?.[0] || null;
    } catch { /* sigue con las páginas */ }
    if (!ig) {
      const p = await json(await fetch(`${GRAPH}/me/accounts?` + new URLSearchParams({ fields: "instagram_business_account{id,username}", access_token: tok })));
      ig = p.data?.map((x: any) => x.instagram_business_account).find(Boolean) || null;
    }
    if (!ig) throw new Error("Meta no devolvió ninguna cuenta de Instagram. Al dar permiso, elige la cuenta de Instagram de Valdren (y que sea profesional).");
    return { access: tok, expiraEn: largo.expires_in || corto.expires_in, cuenta: "@" + ig.username, cuentaId: String(ig.id) };
  }
  const t = await json(await fetch("https://open.tiktokapis.com/v2/oauth/token/", form({ client_key: clientId, client_secret: secreto, code, grant_type: "authorization_code", redirect_uri: v })));
  const u = await json(await fetch("https://open.tiktokapis.com/v2/user/info/?fields=open_id,display_name", { headers: { Authorization: `Bearer ${t.access_token}` } }));
  return { access: t.access_token, refresh: t.refresh_token, expiraEn: t.expires_in, cuenta: u.data?.user?.display_name || "(TikTok)", cuentaId: t.open_id || "" };
}

export type Clip = { id: number; titulo: string; texto: string; video: string; portada: string; redes: string; estado: string; programado: number; aprobado_por: string; creado: number };
export async function cola(): Promise<Clip[]> {
  await asegurar();
  return leer<Clip>("SELECT id, titulo, texto, video, portada, redes, estado, programado, aprobado_por, creado FROM otmmo_redes_cola ORDER BY creado DESC LIMIT 100");
}
