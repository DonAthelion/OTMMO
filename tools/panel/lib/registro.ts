import { leer, escribir } from "./db";

// Registro de acciones del panel en la MariaDB del juego (tabla propia, no la toca Canary).
let creada = false;

async function asegurarTabla() {
  if (creada) return;
  await escribir(`CREATE TABLE IF NOT EXISTS otmmo_panel_log (
    id BIGINT UNSIGNED NOT NULL AUTO_INCREMENT PRIMARY KEY,
    creado DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
    usuario VARCHAR(64) NOT NULL,
    usuario_nombre VARCHAR(100) NOT NULL DEFAULT '',
    proveedor VARCHAR(16) NOT NULL DEFAULT '',
    rol VARCHAR(16) NOT NULL DEFAULT '',
    accion VARCHAR(48) NOT NULL,
    objetivo VARCHAR(128) NOT NULL DEFAULT '',
    detalle TEXT NULL,
    ip VARCHAR(64) NOT NULL DEFAULT '',
    resultado VARCHAR(16) NOT NULL DEFAULT 'ok',
    INDEX otmmo_panel_log_creado (creado),
    INDEX otmmo_panel_log_accion (accion)
  ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4`);
  creada = true;
}

export type Actor = { id: string; nombre?: string; proveedor?: string; rol?: string; ip?: string };

export async function registrar(
  actor: Actor,
  accion: string,
  objetivo: string,
  detalle: unknown = null,
  resultado: "ok" | "error" | "rechazado" = "ok",
) {
  try {
    await asegurarTabla();
    await escribir(
      `INSERT INTO otmmo_panel_log (creado, usuario, usuario_nombre, proveedor, rol, accion, objetivo, detalle, ip, resultado)
       VALUES (UTC_TIMESTAMP(3), ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        actor.id.slice(0, 64),
        (actor.nombre || "").slice(0, 100),
        actor.proveedor || "",
        actor.rol || "",
        accion,
        objetivo.slice(0, 128),
        detalle == null ? null : typeof detalle === "string" ? detalle : JSON.stringify(detalle),
        (actor.ip || "").slice(0, 64),
        resultado,
      ],
    );
  } catch (e) {
    console.error("[registro] no se pudo escribir otmmo_panel_log:", (e as Error).message);
  }
}

export type FilaRegistro = {
  id: number;
  creado: Date;
  usuario: string;
  usuario_nombre: string;
  proveedor: string;
  rol: string;
  accion: string;
  objetivo: string;
  detalle: string | null;
  ip: string;
  resultado: string;
};

export async function ultimasAcciones(limite = 100): Promise<FilaRegistro[]> {
  try {
    await asegurarTabla();
    return await leer<FilaRegistro>("SELECT * FROM otmmo_panel_log ORDER BY id DESC LIMIT ?", [limite]);
  } catch {
    return [];
  }
}
