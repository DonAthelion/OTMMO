// Autoactualización del propio launcher (tauri-plugin-updater, firma minisign). Al abrir: si hay versión nueva la
// baja, la instala en modo pasivo y se reinicia. Si falla, el launcher sigue con la versión actual.
import { enTauri } from "./api";

export type EstadoLauncher =
  | { k: "nada" }
  | { k: "bajando"; version: string; p: number }
  | { k: "reiniciando"; version: string }
  | { k: "error"; msg: string };

export async function autoActualizar(set: (e: EstadoLauncher) => void) {
  if (!enTauri) {
    if (new URLSearchParams(location.search).has("launcher")) set({ k: "bajando", version: "0.1.1", p: 0.63 });
    return;
  }
  try {
    const { check } = await import("@tauri-apps/plugin-updater");
    const { relaunch } = await import("@tauri-apps/plugin-process");
    const u = await check();
    if (!u) return;
    let total = 0;
    let hecho = 0;
    set({ k: "bajando", version: u.version, p: 0 });
    await u.downloadAndInstall((ev) => {
      if (ev.event === "Started") total = ev.data.contentLength ?? 0;
      if (ev.event === "Progress") {
        hecho += ev.data.chunkLength;
        set({ k: "bajando", version: u.version, p: total ? hecho / total : 0 });
      }
      if (ev.event === "Finished") set({ k: "reiniciando", version: u.version });
    });
    await relaunch();
  } catch (e) {
    set({ k: "error", msg: String(e) });
  }
}
