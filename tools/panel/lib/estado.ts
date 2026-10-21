import net from "node:net";
import { resolverHost, olvidarHost, ejecutar } from "./red";

// Jugadores conectados AHORA, preguntando a Canary por su protocolo de estado (puerto 7173).
// Es la fuente fiable: la tabla players_online solo se reescribe cada 10 min (UPDATE_PLAYERS_ONLINE_DB en
// server/canary/src/game/game.hpp), así que puede decir 0 con gente dentro o seguir listando a quien ya salió.
// Petición 0x01 con REQUEST_PLAYERS_INFO (0x08) + REQUEST_EXT_PLAYERS_INFO (0x20): cuenta + lista nombre/nivel.
// Canary limita a 1 consulta cada statusTimeout (5 s) por IP: se cachea y, si se pide fresca, se reintenta.
export type EstadoJuego = {
  ok: boolean;
  error?: string;
  enLinea: number;
  maximo: number;
  record: number;
  jugadores: { nombre: string; nivel: number }[];
  consultado: number;
};

const HOST = () => process.env.GAME_STATUS_HOST || "docker:otmmo-server-1";
const PUERTO = () => Number(process.env.GAME_STATUS_PORT || 7173);

const g = globalThis as unknown as { __otmmoEstado?: EstadoJuego };

function consultar(host: string, puerto: number): Promise<Buffer> {
  return new Promise((ok, mal) => {
    const s = net.createConnection({ host, port: puerto, timeout: 4000 });
    const trozos: Buffer[] = [];
    s.on("connect", () => s.write(Buffer.from([0x04, 0x00, 0xff, 0x01, 0x28, 0x00])));
    s.on("data", (d) => trozos.push(d));
    s.on("timeout", () => {
      s.destroy();
      mal(new Error("Sin respuesta del puerto de estado"));
    });
    s.on("error", mal);
    s.on("close", () => ok(Buffer.concat(trozos)));
  });
}

export function interpretar(b: Buffer): Omit<EstadoJuego, "ok" | "consultado"> {
  if (b.length < 3) throw new Error("Respuesta vacía (¿límite de 5 s de Canary?)");
  let i = 2; // cabecera de longitud
  const r = { enLinea: 0, maximo: 0, record: 0, jugadores: [] as { nombre: string; nivel: number }[] };
  while (i < b.length) {
    const tipo = b[i++];
    if (tipo === 0x20) {
      r.enLinea = b.readUInt32LE(i);
      r.maximo = b.readUInt32LE(i + 4);
      r.record = b.readUInt32LE(i + 8);
      i += 12;
    } else if (tipo === 0x21) {
      const n = b.readUInt32LE(i);
      i += 4;
      for (let k = 0; k < n; k++) {
        const largo = b.readUInt16LE(i);
        const nombre = b.subarray(i + 2, i + 2 + largo).toString("latin1");
        i += 2 + largo;
        r.jugadores.push({ nombre, nivel: b.readUInt32LE(i) });
        i += 4;
      }
    } else break;
  }
  return r;
}

const espera = (ms: number) => new Promise((r) => setTimeout(r, ms));

export async function estadoJuego(opciones: { fresco?: boolean } = {}): Promise<EstadoJuego> {
  const c = g.__otmmoEstado;
  const maxEdad = opciones.fresco ? 0 : 10_000;
  if (c && c.ok && Date.now() - c.consultado <= maxEdad) return c;
  let ultimoError = "";
  for (let intento = 0; intento < 2; intento++) {
    try {
      const host = await resolverHost(HOST());
      const r = { ok: true, ...interpretar(await consultar(host, PUERTO())), consultado: Date.now() };
      g.__otmmoEstado = r;
      return r;
    } catch (e) {
      ultimoError = (e as Error).message;
      olvidarHost(HOST());
      await espera(5500);
    }
  }
  return { ok: false, error: ultimoError, enLinea: 0, maximo: 0, record: 0, jugadores: [], consultado: Date.now() };
}

export type Contenedor = { nombre: string; servicio: string; estado: string; imagen: string; puertos: string };

// Desarrollo: `docker ps` (solo lectura) desde el host. En producción el panel NO tendrá el socket de docker:
// ver docs/panel/PUBLICAR.md (se leerá un archivo de estado que escribe un timer del host).
// Producción: el panel no tiene docker; un timer del host (otmmo-panel-docker.timer) escribe ese mismo `docker ps` en
// PANEL_DOCKER_ESTADO cada 30 s y aquí solo se lee.
export async function contenedores(): Promise<{ ok: boolean; error?: string; lista: Contenedor[]; edad?: number }> {
  try {
    let stdout: string;
    let edad: number | undefined;
    const archivo = process.env.PANEL_DOCKER_ESTADO;
    if (archivo) {
      const { readFile, stat } = await import("node:fs/promises");
      stdout = await readFile(archivo, "utf8");
      edad = Date.now() - (await stat(archivo)).mtimeMs;
      if (edad > 180_000) throw new Error(`el estado de docker tiene ${Math.round(edad / 60000)} min (¿timer parado?)`);
    } else {
      ({ stdout } = await ejecutar(
        "docker",
        ["ps", "-a", "--filter", "label=com.docker.compose.project=otmmo", "--format", "{{json .}}"],
        { timeout: 5000 },
      ));
    }
    const lista = stdout
      .split("\n")
      .filter(Boolean)
      .map((l) => JSON.parse(l) as Record<string, string>)
      .map((o) => ({
        nombre: o.Names,
        servicio: /com\.docker\.compose\.service=([^,]+)/.exec(o.Labels || "")?.[1] || o.Names,
        estado: o.Status,
        imagen: o.Image,
        puertos: o.Ports || "",
      }))
      .sort((a, b) => a.servicio.localeCompare(b.servicio));
    return { ok: true, lista, edad };
  } catch (e) {
    return { ok: false, error: (e as Error).message.split("\n")[0], lista: [] };
  }
}
