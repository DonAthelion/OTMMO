import { execFile } from "node:child_process";
import { promisify } from "node:util";

const ejecutar = promisify(execFile);

// "docker:<contenedor>" -> IP del contenedor en su red de Compose (solo lectura: docker inspect).
// Sirve en desarrollo, donde la MariaDB y el puerto de estado (7173) NO están publicados en el host.
// En producción se usará un host/puerto normal (ver docs/panel/PUBLICAR.md) y esto no se ejecuta.
const cache = new Map<string, { ip: string; hasta: number }>();

export async function resolverHost(h: string): Promise<string> {
  if (!h.startsWith("docker:")) return h;
  const nombre = h.slice("docker:".length);
  const c = cache.get(nombre);
  if (c && c.hasta > Date.now()) return c.ip;
  const { stdout } = await ejecutar("docker", [
    "inspect",
    "-f",
    "{{range .NetworkSettings.Networks}}{{.IPAddress}} {{end}}",
    nombre,
  ]);
  const ip = stdout.trim().split(/\s+/)[0];
  if (!ip) throw new Error(`El contenedor ${nombre} no tiene IP (¿está apagado?)`);
  cache.set(nombre, { ip, hasta: Date.now() + 60_000 });
  return ip;
}

export function olvidarHost(h: string) {
  if (h.startsWith("docker:")) cache.delete(h.slice("docker:".length));
}

export { ejecutar };
