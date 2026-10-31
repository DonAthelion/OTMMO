// Ventanita del tocadiscos (launcher/src-tauri/src/tocadiscos.rs). Mete en un iframe el reproductor publicado del juego
// web (mismo origen https que el juego: YouTube no pone pegas) y hace de puente:
//   Rust → evento «tocadiscos-estado» → postMessage al reproductor (con los ms al día)
//   reproductor → postMessage → invoke("tocadiscos_orden" | "tocadiscos_tamano")
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";

const ORIGEN = (import.meta.env.VITE_TOCADISCOS_ORIGEN as string | undefined) ?? "https://play.valdren-online.com";
const marco = document.getElementById("marco") as HTMLIFrameElement;
marco.src = `${ORIGEN}/tocadiscos/reproductor.html?modo=launcher`;

type Estado = Record<string, string>;
let listo = false;
let ultimo: Estado | null = null;
let leido = 0;

function enviar() {
  if (!listo || !ultimo || !marco.contentWindow) return;
  const m: Estado = { ...ultimo };
  if (m.ms) m.ms = String(Number(m.ms) + (Date.now() - leido));
  marco.contentWindow.postMessage(m, ORIGEN);
}

listen<Estado>("tocadiscos-estado", (e) => {
  ultimo = e.payload;
  leido = Date.now();
  enviar();
});

window.addEventListener("message", (ev) => {
  if (ev.source !== marco.contentWindow || ev.origin !== ORIGEN) return;
  const m = ev.data as { tipo?: string; texto?: string; w?: number; h?: number };
  if (m.tipo === "hola") {
    listo = true;
    invoke<Estado | null>("tocadiscos_ultimo").then((e) => {
      if (e) {
        ultimo = e;
        leido = Date.now();
      }
      enviar();
    });
  } else if (m.tipo === "orden" && typeof m.texto === "string") {
    invoke("tocadiscos_orden", { texto: m.texto }).catch(() => {});
  } else if (m.tipo === "tamano" && m.w && m.h) {
    invoke("tocadiscos_tamano", { w: m.w, h: m.h }).catch(() => {});
  }
});
