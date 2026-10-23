import { randomBytes } from "node:crypto";
import { promises as fs } from "node:fs";
import path from "node:path";

// Acciones que el panel NO ejecuta él mismo: deja una petición en trabajos/peticiones/<id>.json y el ejecutor del host
// (tools/panel/ejecutor.sh, lanzado por otmmo-panel-ejecutor.path como root) la valida contra su lista blanca, la corre
// y escribe trabajos/<id>.log y trabajos/<id>.fin (código de salida). Así el contenedor del panel no tiene docker.
//   PANEL_EJECUTOR=peticiones  (producción)   |   sin definir = local: el ensayo en seco se lanza con spawn (desarrollo)
export type Accion = "en-seco" | "publicar" | "reiniciar" | "reiniciar-aviso";

export const RAIZ = path.resolve(process.env.OTMMO_RAIZ || path.join(process.cwd(), "..", ".."));
export const TRABAJOS = path.join(RAIZ, "tools", "panel", "trabajos");
const PETICIONES = path.join(TRABAJOS, "peticiones");
export const ID_VALIDO = /^[0-9]{8}T[0-9]{6}-[0-9a-f]{6}$/;

export const conEjecutor = () => process.env.PANEL_EJECUTOR === "peticiones";

export function nuevoId() {
  return `${new Date().toISOString().replace(/[-:]/g, "").replace(/\..*/, "")}-${randomBytes(3).toString("hex")}`;
}

export async function pedir(accion: Accion, id: string, datos: { usuario: string; candidato?: string; minutos?: number }) {
  if (!ID_VALIDO.test(id)) throw new Error("id no válido");
  await fs.mkdir(PETICIONES, { recursive: true });
  const usuario = datos.usuario.replace(/[^A-Za-z0-9_-]/g, "").slice(0, 64) || "desconocido";
  const cuerpo = JSON.stringify({ accion, id, usuario, candidato: datos.candidato || "", minutos: Math.max(0, Math.min(10, Math.floor(datos.minutos ?? 0))), pedido: new Date().toISOString() });
  // Escritura atómica: el .tmp vive fuera de peticiones/ para que el path unit no vea un archivo a medias.
  const tmp = path.join(TRABAJOS, `.${id}.tmp`);
  await fs.writeFile(tmp, cuerpo, { mode: 0o644 });
  await fs.rename(tmp, path.join(PETICIONES, `${id}.json`));
}

export type EstadoAccion = { id: string; estado: "pendiente" | "corriendo" | "ok" | "fallo"; codigo: number | null; log: string };

export async function estadoAccion(id: string): Promise<EstadoAccion | null> {
  if (!ID_VALIDO.test(id)) return null;
  const leer = (f: string) => fs.readFile(path.join(TRABAJOS, f), "utf8").catch(() => null);
  const [fin, log, pendiente] = await Promise.all([
    leer(`${id}.fin`),
    leer(`${id}.log`),
    fs.stat(path.join(PETICIONES, `${id}.json`)).then(() => true, () => false),
  ]);
  if (fin !== null) {
    const codigo = Number(fin.trim());
    return { id, estado: codigo === 0 ? "ok" : "fallo", codigo, log: log || "" };
  }
  if (pendiente) return { id, estado: "pendiente", codigo: null, log: "" };
  if (log !== null) return { id, estado: "corriendo", codigo: null, log };
  return null;
}
