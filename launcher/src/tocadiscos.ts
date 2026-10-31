// Ventanita del tocadiscos (launcher/src-tauri/src/tocadiscos.rs). Mete en un iframe el reproductor publicado del juego
// web (mismo origen https que el juego: YouTube no pone pegas) y hace de puente:
//   Rust → evento «tocadiscos-estado» → postMessage al reproductor (con los ms al día)
//   reproductor → postMessage → invoke("tocadiscos_orden" | "tocadiscos_tamano")
//   barra de esta página: Plegar/Desplegar (se recuerda aquí) y Cerrar (= silenciar ese tocadiscos + invoke("tocadiscos_cerrar"))
import { invoke } from "@tauri-apps/api/core";
import { listen } from "@tauri-apps/api/event";

const ORIGEN = (import.meta.env.VITE_TOCADISCOS_ORIGEN as string | undefined) ?? "https://play.valdren-online.com";
const marco = document.getElementById("marco") as HTMLIFrameElement;
marco.src = `${ORIGEN}/tocadiscos/reproductor.html?modo=launcher`;

type Estado = Record<string, string>;
let listo = false;
let ultimo: Estado | null = null;
let leido = 0;

const CLAVE_LS = "tocadiscos.plegado";
let plegado = false;
try {
  plegado = localStorage.getItem(CLAVE_LS) === "1";
} catch {
  /* sin almacenamiento: se abre desplegado */
}
const btnPlegar = document.getElementById("plegar") as HTMLButtonElement;

function ajustes() {
  document.body.classList.toggle("plegado", plegado);
  btnPlegar.textContent = plegado ? "Desplegar" : "Plegar";
  btnPlegar.setAttribute("aria-expanded", plegado ? "false" : "true");
  btnPlegar.setAttribute("aria-label", plegado ? "Desplegar el tocadiscos" : "Plegar el tocadiscos");
  if (listo) marco.contentWindow?.postMessage({ tipo: "ajustes", plegado }, ORIGEN);
}

btnPlegar.onclick = () => {
  plegado = !plegado;
  try {
    localStorage.setItem(CLAVE_LS, plegado ? "1" : "0");
  } catch {
    /* no se recuerda */
  }
  ajustes();
};

// Cerrar = dejar de oír ESTE tocadiscos: la misma orden que «Silenciar este tocadiscos», y la ventana se va.
(document.getElementById("cerrar") as HTMLButtonElement).onclick = () => {
  const clave = ultimo?.clave;
  if (!clave) return;
  invoke("tocadiscos_orden", { texto: `silenciar|${clave}` }).catch(() => {});
  invoke("tocadiscos_cerrar", { clave }).catch(() => {});
};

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
    ajustes();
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

ajustes();
