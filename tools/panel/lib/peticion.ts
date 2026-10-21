// Utilidades sobre la petición HTTP: IP del cliente y si viene de la propia máquina.
const LOCALES = new Set(["127.0.0.1", "::1", "::ffff:127.0.0.1"]);

type ConHeaders = { get(n: string): string | null };

export function ipCliente(h: ConHeaders): string {
  // El panel escucha SOLO en 127.0.0.1. Next rellena x-forwarded-for con la IP del socket si no viene;
  // detrás del Caddy viene la IP real del visitante (Caddy no confía en el X-Forwarded-For que mande el cliente).
  const xff = h.get("x-forwarded-for") || "";
  return xff.split(",")[0].trim() || "desconocida";
}

function hostSinPuerto(h: string): string {
  if (h.startsWith("[")) return h.slice(0, h.indexOf("]") + 1);
  return h.split(":")[0];
}

// El login de emergencia solo se acepta si TODO apunta a una conexión local directa:
// Host = 127.0.0.1/localhost, ningún X-Forwarded-For ajeno y sin cabeceras de proxy (Caddy añade X-Forwarded-Host).
export function esPeticionLocal(h: ConHeaders): boolean {
  const host = hostSinPuerto(h.get("host") || "");
  if (!["127.0.0.1", "localhost", "[::1]"].includes(host)) return false;
  const xff = (h.get("x-forwarded-for") || "")
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
  if (xff.some((ip) => !LOCALES.has(ip))) return false;
  if (h.get("via") || h.get("forwarded") || h.get("x-real-ip")) return false;
  const fwdHost = h.get("x-forwarded-host");
  if (fwdHost && !["127.0.0.1", "localhost", "[::1]"].includes(hostSinPuerto(fwdHost))) return false;
  return true;
}
