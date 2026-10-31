// Roles del panel. La lista blanca vive en .env.local (ids de Discord separados por comas):
//   PANEL_ADMINS, PANEL_MAPPERS, PANEL_MODERADORES, PANEL_VIEWERS. Quien no está en ninguna lista no entra.
// «moderador» (31-oct, fotos): ve lo mismo que un lector y además modera las fotos (puedeModerar); no publica mapas.
// Se relee en cada petición (process.env), así que quitar a alguien de la lista + reiniciar el panel le corta el acceso
// aunque su cookie siga viva.
export type Rol = "viewer" | "moderador" | "mapper" | "admin";

const NIVEL: Record<Rol, number> = { viewer: 1, moderador: 1, mapper: 2, admin: 3 };

export const NOMBRE_ROL: Record<Rol, string> = {
  viewer: "Lector",
  moderador: "Moderador",
  mapper: "Mapeador",
  admin: "Administrador",
};

function lista(v: string | undefined): string[] {
  return (v || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

export function rolDeDiscord(id: string): Rol | null {
  if (!id) return null;
  if (lista(process.env.PANEL_ADMINS).includes(id)) return "admin";
  if (lista(process.env.PANEL_MAPPERS).includes(id)) return "mapper";
  if (lista(process.env.PANEL_MODERADORES).includes(id)) return "moderador";
  if (lista(process.env.PANEL_VIEWERS).includes(id)) return "viewer";
  return null;
}

export function loginLocalHabilitado(): boolean {
  return process.env.PANEL_LOCAL_LOGIN === "1" && (process.env.PANEL_LOCAL_PASSWORD || "").length >= 16;
}

export function discordConfigurado(): boolean {
  return !!(process.env.DISCORD_CLIENT_ID && process.env.DISCORD_CLIENT_SECRET);
}

export function rolDeUsuario(u: { id?: string; proveedor?: string } | null | undefined): Rol | null {
  if (!u?.id) return null;
  if (u.proveedor === "local") return u.id === "local-admin" && loginLocalHabilitado() ? "admin" : null;
  if (u.proveedor === "discord") return rolDeDiscord(u.id);
  return null;
}

export function puede(rol: Rol | null | undefined, minimo: Rol): boolean {
  return !!rol && NIVEL[rol] >= NIVEL[minimo];
}

/** Moderar fotos (aprobar, rechazar, borrar): administradores y moderadores. */
export function puedeModerar(rol: Rol | null | undefined): boolean {
  return rol === "admin" || rol === "moderador";
}
