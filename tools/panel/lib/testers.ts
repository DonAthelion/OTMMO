// Acceso cerrado (Roadmap 0.5): lista de testers. La lee server/scripts/acceso.lua al entrar al mundo.
// origen «panel» = alta a mano aquí; «rol» = la mantiene el bot El Faro con el rol Tester (tools/bot/juego.js).
import { leer, escribir } from "./db";
import { ErrorJuego } from "./juego";

export type Tester = { discord_id: string; origen: "panel" | "rol"; nombre: string; alta: number; cuenta: string | null; personajes: string | null };

async function tabla() {
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_testers (
    discord_id VARCHAR(24) NOT NULL PRIMARY KEY, origen VARCHAR(8) NOT NULL DEFAULT 'panel',
    nombre VARCHAR(64) NOT NULL DEFAULT '', alta INT NOT NULL DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
}

export async function testers(): Promise<Tester[]> {
  await tabla();
  return leer<Tester>(
    `SELECT t.discord_id, t.origen, t.nombre, t.alta, a.name AS cuenta,
            (SELECT GROUP_CONCAT(name ORDER BY level DESC SEPARATOR ', ') FROM players WHERE account_id = v.account_id) AS personajes
     FROM otmmo_testers t LEFT JOIN otmmo_discord_vinculos v ON v.discord_id = t.discord_id LEFT JOIN accounts a ON a.id = v.account_id
     ORDER BY t.alta DESC`,
  );
}

export async function darAlta(discordId: string, nombre: string) {
  if (!/^\d{15,22}$/.test(discordId)) throw new ErrorJuego("El ID de Discord son 15-22 cifras (clic derecho en el usuario → Copiar ID).", 400);
  await tabla();
  await escribir(
    "INSERT INTO otmmo_testers (discord_id, origen, nombre, alta) VALUES (?, 'panel', ?, UNIX_TIMESTAMP()) ON DUPLICATE KEY UPDATE nombre = IF(VALUES(nombre) = '', nombre, VALUES(nombre))",
    [discordId, nombre.trim().slice(0, 64)],
  );
}

export async function darBaja(discordId: string) {
  const r = await escribir("DELETE FROM otmmo_testers WHERE discord_id = ? AND origen = 'panel'", [discordId]);
  if (!r.affectedRows) throw new ErrorJuego("No está dado de alta desde el panel (si es por rol, quítale el rol Tester en Discord).", 404);
}
