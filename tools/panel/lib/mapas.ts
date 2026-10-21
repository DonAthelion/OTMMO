import { spawn } from "node:child_process";
import { createHash, randomBytes } from "node:crypto";
import { promises as fs, createWriteStream } from "node:fs";
import path from "node:path";
import { ejecutar } from "./red";

export const RAIZ = path.resolve(process.env.OTMMO_RAIZ || path.join(process.cwd(), "..", ".."));
const PANEL = path.join(RAIZ, "tools", "panel");
const TRABAJOS = path.join(PANEL, "trabajos");

export const CARPETAS = [
  { id: "vigilia", ruta: "maps/vigilia", titulo: "Vigilia (fuente del editor)", nota: "Lo que se edita en YATME." },
  { id: "staging", ruta: "maps/staging", titulo: "Staging (combinado candidato)", nota: "Salida de combinar_mundo.py, versionada." },
  { id: "world", ruta: "server/world", titulo: "Servidor (en vivo)", nota: "Lo que carga Canary al arrancar (solo lectura en el contenedor)." },
];

export type Archivo = { nombre: string; bytes: number; modificado: number; sha?: string };

export async function listarCarpeta(rel: string): Promise<Archivo[]> {
  const dir = path.join(RAIZ, rel);
  const nombres = (await fs.readdir(dir)).filter((n) => /\.(otbm|xml|json)$/.test(n)).sort();
  return Promise.all(
    nombres.map(async (nombre) => {
      const st = await fs.stat(path.join(dir, nombre));
      let sha: string | undefined;
      if (nombre.endsWith(".otbm")) sha = createHash("sha256").update(await fs.readFile(path.join(dir, nombre))).digest("hex").slice(0, 12);
      return { nombre, bytes: st.size, modificado: st.mtimeMs, sha };
    }),
  );
}

export type Commit = { hash: string; autor: string; fecha: string; asunto: string; archivos: string[] };

export async function historialMapas(limite = 30): Promise<Commit[]> {
  const { stdout } = await ejecutar(
    "git",
    ["-C", RAIZ, "log", `-n${limite}`, "--date=iso-strict", "--name-only", "--format=@@%h%x1f%an%x1f%ad%x1f%s", "--", "maps/", "server/world/"],
    { maxBuffer: 4 << 20 },
  );
  return stdout
    .split("@@")
    .filter((b) => b.trim())
    .map((b) => {
      const [cab, ...resto] = b.split("\n");
      const [hash, autor, fecha, asunto] = cab.split("\x1f");
      return { hash, autor, fecha, asunto, archivos: resto.map((s) => s.trim()).filter(Boolean) };
    });
}

// ---------- Publicar EN SECO: tools/panel/publicar-en-seco.sh en segundo plano, un trabajo a la vez ----------

export type Trabajo = {
  id: string;
  estado: "corriendo" | "ok" | "fallo";
  inicio: number;
  fin?: number;
  usuario: string;
  codigo?: number | null;
  candidato: string; // carpeta con el mundo combinado de esta ejecución
};

const g = globalThis as unknown as { __otmmoTrabajo?: Trabajo };

export function trabajoActual() {
  return g.__otmmoTrabajo || null;
}

async function guardar(t: Trabajo) {
  await fs.writeFile(path.join(TRABAJOS, `${t.id}.json`), JSON.stringify(t, null, 2));
}

export async function iniciarEnSeco(usuario: string): Promise<Trabajo> {
  const actual = g.__otmmoTrabajo;
  if (actual?.estado === "corriendo") throw new Error("Ya hay una publicación en seco en curso");
  await fs.mkdir(TRABAJOS, { recursive: true });
  const id = `${new Date().toISOString().replace(/[-:]/g, "").replace(/\..*/, "")}-${randomBytes(3).toString("hex")}`;
  const candidato = path.join(TRABAJOS, id);
  const t: Trabajo = { id, estado: "corriendo", inicio: Date.now(), usuario, candidato };
  g.__otmmoTrabajo = t;
  await guardar(t);
  const log = createWriteStream(path.join(TRABAJOS, `${id}.log`));
  const hijo = spawn("bash", [path.join(PANEL, "publicar-en-seco.sh"), candidato], {
    cwd: RAIZ,
    // Sin heredar .env.local: el script no necesita credenciales.
    env: { PATH: process.env.PATH, HOME: process.env.HOME, LANG: "C.UTF-8" } as unknown as NodeJS.ProcessEnv,
    stdio: ["ignore", "pipe", "pipe"],
  });
  hijo.stdout.pipe(log, { end: false });
  hijo.stderr.pipe(log, { end: false });
  hijo.on("close", async (codigo) => {
    t.estado = codigo === 0 ? "ok" : "fallo";
    t.codigo = codigo;
    t.fin = Date.now();
    log.end();
    await guardar(t).catch(() => {});
  });
  return t;
}

export async function leerTrabajo(id: string): Promise<{ t: Trabajo; log: string } | null> {
  if (!/^[0-9TZ]+-[0-9a-f]{6}$/.test(id)) return null;
  try {
    const t = g.__otmmoTrabajo?.id === id ? g.__otmmoTrabajo : (JSON.parse(await fs.readFile(path.join(TRABAJOS, `${id}.json`), "utf8")) as Trabajo);
    const log = await fs.readFile(path.join(TRABAJOS, `${id}.log`), "utf8").catch(() => "");
    return { t, log };
  } catch {
    return null;
  }
}

export async function ultimosTrabajos(n = 8): Promise<Trabajo[]> {
  try {
    const js = (await fs.readdir(TRABAJOS)).filter((f) => f.endsWith(".json")).sort().reverse().slice(0, n);
    return Promise.all(js.map(async (f) => JSON.parse(await fs.readFile(path.join(TRABAJOS, f), "utf8")) as Trabajo));
  } catch {
    return [];
  }
}

/**
 * Paso final REAL: copiar el candidato a server/world y reiniciar el servidor del juego.
 * Implementado pero DESHABILITADO: solo corre con PANEL_PUBLICAR_HABILITADO=1 (pendiente de autorización).
 * Llama a tools/panel/publicar.sh --go <candidato>, que reinicia Canary (los jugadores conectados se caen).
 */
export function publicacionHabilitada() {
  return process.env.PANEL_PUBLICAR_HABILITADO === "1";
}

export async function publicarDeVerdad(id: string): Promise<{ codigo: number | null; salida: string }> {
  if (!publicacionHabilitada()) throw new Error("Pendiente de autorización: el paso final está deshabilitado");
  const r = await leerTrabajo(id);
  if (!r || r.t.estado !== "ok") throw new Error("Solo se publica un ensayo en seco terminado en OK");
  return new Promise((ok) => {
    const hijo = spawn("bash", [path.join(PANEL, "publicar.sh"), "--go", r.t.candidato], {
      cwd: RAIZ,
      env: { PATH: process.env.PATH, HOME: process.env.HOME, LANG: "C.UTF-8" } as unknown as NodeJS.ProcessEnv,
    });
    let salida = "";
    hijo.stdout.on("data", (d) => (salida += d));
    hijo.stderr.on("data", (d) => (salida += d));
    hijo.on("close", (codigo) => ok({ codigo, salida }));
  });
}
