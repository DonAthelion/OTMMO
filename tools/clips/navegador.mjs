// Pantalla virtual + Chrome con el cliente web de Valdren contra el Canary AISLADO del arnés (tools/clips/web.sh).
// Chrome sale por un proxy propio que manda play.valdren-online.com al Caddy local (127.0.0.1:18443) y corta todo lo
// demás: así el cliente publicado (que tiene esa dirección fija en init.lua) juega contra el arnés sin tocar Producción.
import net from "node:net";
import { spawn, execFileSync } from "node:child_process";
import fs from "node:fs";
import puppeteer from "puppeteer-core";

export const PANTALLA = process.env.PANTALLA_CLIPS || ":88";
export const ANCHO = 1920, ALTO = 1080;
const PUERTO_WEB = Number(process.env.PUERTO_CLIPS || 18443);
const PUERTO_PROXY = 18480;
const CHROME = process.env.CHROME || `${process.env.HOME}/.cache/puppeteer/chrome/linux-148.0.7778.97/chrome-linux64/chrome`;
const espera = (ms) => new Promise((r) => setTimeout(r, ms));

function proxy() {
  const s = net.createServer((c) => {
    c.once("data", (buf) => {
      const linea = buf.toString("latin1").split("\r\n")[0];
      const m = /^CONNECT ([^:\s]+):(\d+)/.exec(linea);
      if (!m || m[1] !== "play.valdren-online.com") { c.end("HTTP/1.1 403 Forbidden\r\n\r\n"); return; }
      const d = net.connect(PUERTO_WEB, "127.0.0.1", () => { c.write("HTTP/1.1 200 Connection Established\r\n\r\n"); d.pipe(c); c.pipe(d); });
      d.on("error", () => c.destroy()); c.on("error", () => d.destroy());
    });
  });
  s.listen(PUERTO_PROXY, "127.0.0.1");
  return s;
}

export async function abrir() {
  let xvfb = null;
  if (!fs.existsSync(`/tmp/.X11-unix/X${PANTALLA.slice(1)}`)) {
    xvfb = spawn("Xvfb", [PANTALLA, "-screen", "0", `${ANCHO}x${ALTO}x24`, "-nolisten", "tcp"], { stdio: "ignore" });
    await espera(1500);
  }
  const px = proxy();
  // perfil nuevo en cada sesión (el estado guardado del cliente dejaba la pantalla en blanco al volver a entrar); solo se
  // reutiliza la caché HTTP (--disk-cache-dir), así el .data de 176 MB no se vuelve a descargar.
  const perfil = fs.mkdtempSync("/tmp/clips-perfil-");
  const br = await puppeteer.launch({
    executablePath: CHROME, headless: false, defaultViewport: null, userDataDir: perfil, env: { ...process.env, DISPLAY: PANTALLA },
    ignoreDefaultArgs: ["--enable-automation"],
    args: ["--no-sandbox", "--kiosk", "--window-position=0,0", `--window-size=${ANCHO},${ALTO}`, `--proxy-server=http://127.0.0.1:${PUERTO_PROXY}`,
      "--proxy-bypass-list=<-loopback>", "--ignore-certificate-errors", "--use-angle=swiftshader", "--enable-unsafe-swiftshader",
      `--disk-cache-dir=${new URL("./data/cache-chrome", import.meta.url).pathname}`, "--disable-infobars", "--hide-scrollbars", "--noerrdialogs", "--lang=es-MX", "--disable-features=Translate,TranslateUI", "--mute-audio"],
  });
  const [pg] = await br.pages();
  pg.on("pageerror", (e) => console.error("cliente:", e.message));
  await pg.goto("https://play.valdren-online.com/", { waitUntil: "domcontentloaded", timeout: 120000 });
  const cerrar = async () => { await br.close().catch(() => {}); px.close(); xvfb?.kill(); fs.rmSync(perfil, { recursive: true, force: true }); };
  return { br, pg, cerrar };
}

/** Captura de la pantalla virtual (lo mismo que graba ffmpeg). */
export function foto(ruta) {
  execFileSync("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y", "-f", "x11grab", "-video_size", `${ANCHO}x${ALTO}`, "-i", PANTALLA, "-frames:v", "1", ruta]);
}

/** Graba la pantalla virtual: devuelve una función que detiene y espera a que se cierre el archivo. */
export function grabar(ruta, crf = 16) {
  const f = spawn("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y", "-f", "x11grab", "-draw_mouse", "0", "-video_size", `${ANCHO}x${ALTO}`,
    "-framerate", "30", "-i", PANTALLA, "-c:v", "libx264", "-preset", "veryfast", "-crf", String(crf), "-pix_fmt", "yuv420p", ruta], { stdio: ["pipe", "ignore", "inherit"] });
  return () => new Promise((r) => { f.on("close", r); f.stdin.write("q"); });
}
