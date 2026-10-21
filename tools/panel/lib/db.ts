import mysql, { type Pool, type RowDataPacket, type ResultSetHeader, type PoolConnection } from "mysql2/promise";
import { resolverHost, olvidarHost } from "./red";

// Dos cuentas de MariaDB:
//  - lectura (DB_RO_USER): usuario con SOLO SELECT, para todas las vistas.
//  - escritura (DB_USER): la cuenta normal del juego, solo para banear/levantar/mover y el registro del panel.
type Clase = "ro" | "rw";
const g = globalThis as unknown as { __otmmoPools?: Partial<Record<Clase, Pool>> };
g.__otmmoPools ??= {};

const HOST = () => process.env.DB_HOST || "docker:otmmo-db-1";

async function pool(clase: Clase): Promise<Pool> {
  const p = g.__otmmoPools![clase];
  if (p) return p;
  const usarRo = clase === "ro" && process.env.DB_RO_USER;
  const nuevo = mysql.createPool({
    host: await resolverHost(HOST()),
    port: Number(process.env.DB_PORT || 3306),
    database: process.env.DB_NAME || "otmmo",
    user: usarRo ? process.env.DB_RO_USER : process.env.DB_USER,
    password: usarRo ? process.env.DB_RO_PASSWORD : process.env.DB_PASSWORD,
    connectionLimit: clase === "ro" ? 5 : 2,
    connectTimeout: 5000,
    charset: "utf8mb4",
    timezone: "Z", // otmmo_panel_log.creado se guarda en UTC
    supportBigNumbers: true,
    bigNumberStrings: false,
  });
  g.__otmmoPools![clase] = nuevo;
  return nuevo;
}

const DE_RED = new Set(["ECONNREFUSED", "ETIMEDOUT", "EHOSTUNREACH", "ENOTFOUND", "PROTOCOL_CONNECTION_LOST"]);

async function conReintento<T>(clase: Clase, fn: (p: Pool) => Promise<T>): Promise<T> {
  try {
    return await fn(await pool(clase));
  } catch (e) {
    const code = (e as { code?: string }).code || "";
    if (!DE_RED.has(code)) throw e;
    // La IP del contenedor pudo cambiar (recreado): se descarta el pool y se reintenta una vez.
    await g.__otmmoPools![clase]?.end().catch(() => {});
    delete g.__otmmoPools![clase];
    olvidarHost(HOST());
    return fn(await pool(clase));
  }
}

export async function leer<T = RowDataPacket>(sql: string, params: unknown[] = []): Promise<T[]> {
  return conReintento("ro", async (p) => {
    const [rows] = await p.query<RowDataPacket[]>(sql, params);
    return rows as unknown as T[];
  });
}

export async function escribir(sql: string, params: unknown[] = []): Promise<ResultSetHeader> {
  return conReintento("rw", async (p) => {
    const [r] = await p.query<ResultSetHeader>(sql, params);
    return r;
  });
}

export async function transaccion<T>(fn: (c: PoolConnection) => Promise<T>): Promise<T> {
  return conReintento("rw", async (p) => {
    const c = await p.getConnection();
    try {
      await c.beginTransaction();
      const r = await fn(c);
      await c.commit();
      return r;
    } catch (e) {
      await c.rollback().catch(() => {});
      throw e;
    } finally {
      c.release();
    }
  });
}
