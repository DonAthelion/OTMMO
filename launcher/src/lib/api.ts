// Puente con el backend de Tauri. Fuera de Tauri (vite dev / capturas) usa datos de muestra: ?estado=listo|descargando|comprobando|error|instalar
import { invoke as tauriInvoke } from "@tauri-apps/api/core";
import { listen as tauriListen } from "@tauri-apps/api/event";

export type ManifestFile = { path: string; sha256: string; size: number; url: string };
export type Plan = {
  manifest: { client_version: string; released_at: string; files: ManifestFile[] };
  to_download: ManifestFile[];
  up_to_date: number;
  total_bytes: number;
};
export type Progreso = {
  phase: "comprobando" | "descargando" | "listo";
  current_file: string;
  bytes_done: number;
  bytes_total: number;
  files_done: number;
  files_total: number;
};
export type Noticia = { fecha: string; fecha_txt: string; titulo: string; resumen: string; url: string };
export type Portada = { noticias: Noticia[]; en_linea: boolean | null; jugadores: number | null };
export type Estado = { carpeta: string; version_instalada: string | null; launcher: string };

export const enTauri = typeof window !== "undefined" && "__TAURI_INTERNALS__" in window;
export const muestra = new URLSearchParams(location.search).get("estado") ?? "listo";

const espera = (ms: number) => new Promise((r) => setTimeout(r, ms));
const NOTICIAS: Noticia[] = [
  { fecha: "2026-10-22", fecha_txt: "22 oct 2026", titulo: "Llega el Brujo", resumen: "Una clase nueva que roba vida, la guarda como Reserva de Ceniza y la gasta en sus demonios. También: aggro con medidor, intercambio entre jugadores, logros con títulos y el mapa pulido.", url: "https://cacas.duckhosting.com.mx/novedades/2" },
  { fecha: "2026-10-21", fecha_txt: "21 oct 2026", titulo: "Monturas y pociones con espera", resumen: "Caballos en el establo de Gaspar desde nivel 10 y monturas raras de jefe desde nivel 30. Las pociones comparten una espera de 60 segundos en combate.", url: "https://cacas.duckhosting.com.mx/novedades/1" },
];
const listeners: ((p: Progreso) => void)[] = [];

async function falso<T>(cmd: string, args?: Record<string, unknown>): Promise<T> {
  await espera(300);
  const plan: Plan = {
    manifest: { client_version: "2026.10.26-e809ede", released_at: "2026-10-26T23:00:00Z", files: [] },
    to_download: muestra === "listo" ? [] : [{ path: "data/things/1525/appearances.dat", sha256: "", size: 4_868_770, url: "" }],
    up_to_date: 3650,
    total_bytes: muestra === "instalar" ? 171_337_000 : 38_412_908,
  };
  switch (cmd) {
    case "estado":
      return { carpeta: "C:\\Users\\Aldara\\AppData\\Local\\Valdren\\cliente", version_instalada: muestra === "instalar" ? null : "2026.10.24-6eed364", launcher: "0.1.0" } as T;
    case "portada":
      return { noticias: NOTICIAS, en_linea: true, jugadores: 14 } as T;
    case "comprobar":
      for (let i = 0; i <= 10; i++) {
        listeners.forEach((l) => l({ phase: "comprobando", current_file: "modules/game_hud/game_hud.lua", bytes_done: 0, bytes_total: 0, files_done: i * 365, files_total: 3650 }));
        await espera(muestra === "comprobando" ? 4000 : 60);
      }
      if (muestra === "error") throw "No hay conexión con el servidor de VALDREN (el manifest).";
      return plan as T;
    case "aplicar": {
      const total = (args?.plan as Plan).total_bytes;
      const parar = muestra === "descargando" ? 0.42 : 1;
      for (let i = 0; i <= 50; i++) {
        const f = Math.min(i / 50, parar);
        listeners.forEach((l) => l({ phase: "descargando", current_file: "data/things/1525/appearances-aa44a154f30c.dat", bytes_done: Math.round(total * f), bytes_total: total, files_done: Math.round(f * 37), files_total: 37 }));
        if (f >= parar && parar < 1) await espera(1e9);
        await espera(40);
      }
      return undefined as T;
    }
    default:
      return undefined as T;
  }
}

export function invoke<T>(cmd: string, args?: Record<string, unknown>): Promise<T> {
  return enTauri ? tauriInvoke<T>(cmd, args) : falso<T>(cmd, args);
}

export async function onProgreso(cb: (p: Progreso) => void): Promise<() => void> {
  if (enTauri) return tauriListen<Progreso>("progreso", (e) => cb(e.payload));
  listeners.push(cb);
  return () => listeners.splice(listeners.indexOf(cb), 1);
}

export async function abrirWeb(url: string) {
  if (enTauri) {
    const { openUrl } = await import("@tauri-apps/plugin-opener");
    await openUrl(url);
  } else window.open(url, "_blank");
}

export function bytes(n: number): string {
  if (n < 1024) return `${n} B`;
  if (n < 1024 ** 2) return `${(n / 1024).toFixed(0)} KB`;
  if (n < 1024 ** 3) return `${(n / 1024 ** 2).toFixed(1)} MB`;
  return `${(n / 1024 ** 3).toFixed(2)} GB`;
}
