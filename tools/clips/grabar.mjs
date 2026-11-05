// GRABADOR DE CLIPS de Ulric: gameplay REAL de Valdren, nuevo en cada clip.
//
//   tools/clips/grabar.sh GUION.json [--solo id1,id2]        (prepara el arnés y la web si hace falta y llama a esto)
//   node tools/clips/grabar.mjs GUION.json [--solo id1,id2]  (solo graba: arnés y web ya arrancados)
//
// El cliente web PUBLICADO (web/dist-release) corre en Chrome sobre una pantalla virtual (Xvfb 1920x1080) y juega contra el
// Canary AISLADO del arnés (tools/map-editor/probar-juego.sh, PROYECTO=otmmo-juego-clips), así que se puede teletransportar,
// forzar clima y crear monstruos con «!qa …» sin molestar a nadie. ffmpeg graba la pantalla (x11grab, 30 fps, CRF 16).
//
// GUION (JSON): { "personaje": {"email","clave"}, "preparar": ["!qa nivel 40", …], "tomas": [TOMA, …] }
// TOMA: { "id", "nota", "antes": [PASO…], "segundos": 10, "durante": [PASO…], "variantes": 2 }
// PASO: "!qa …" / cualquier texto  → se escribe en el chat y Enter
//       {"tecla": "ArrowUp", "veces": 3, "cada": 300}   → pulsa una tecla (andar, F1-F12 de hechizos, Escape…)
//       {"atajo": "Control+t"}                          → combinación (abrir ventanas)
//       {"esperar": 1500}                               → pausa en ms
//       {"clic": [x, y], "boton": "right"}              → clic en la pantalla de 1920x1080
//       {"foto": "nombre"}                              → captura suelta (para ubicar botones al escribir un guion)
// Salida: tools/clips/salida/<fecha>/<id>-<n>.mp4, un PNG del medio de cada toma, registro.json y hoja.png (contacto).
import fs from "node:fs";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { abrir, foto, grabar, ANCHO, ALTO } from "./navegador.mjs";

const espera = (ms) => new Promise((r) => setTimeout(r, ms));
const args = process.argv.slice(2);
const GUION = JSON.parse(fs.readFileSync(args[0], "utf8"));
const SOLO = args.includes("--solo") ? new Set(args[args.indexOf("--solo") + 1].split(",")) : null;
const FECHA = new Date().toISOString().slice(0, 16).replace(/[:T]/g, "-");
const SALIDA = path.resolve(new URL("./salida", import.meta.url).pathname, FECHA);
fs.mkdirSync(SALIDA, { recursive: true });
const registro = [];
const log = (...a) => { console.log(new Date().toISOString().slice(11, 19), ...a); };

const { pg, cerrar } = await abrir();
const listo = new Promise((r) => pg.on("console", (m) => { if (m.text().includes("Startup done")) r(); }));
await pg.mouse.move(ANCHO - 2, ALTO - 2); // el cursor fuera de cuadro (ffmpeg ya lo oculta; esto es para las fotos)

async function paso(p) {
  // texto: el chat empieza cerrado (las letras son atajos: N talentos, O buscador…), Enter lo abre y Enter envía y lo cierra
  if (typeof p === "string") { await pg.keyboard.press("Enter"); await espera(150); await pg.keyboard.type(p, { delay: 8 }); await pg.keyboard.press("Enter"); await espera(400); return; }
  if (p.esperar) return espera(p.esperar);
  if (p.foto) { await pg.mouse.move(ANCHO - 2, ALTO - 2); foto(path.join(SALIDA, `${p.foto}.png`)); return; }
  if (p.tecla) { for (let i = 0; i < (p.veces || 1); i++) { await pg.keyboard.press(p.tecla); await espera(p.cada || 250); } return; }
  if (p.mantener) { await pg.keyboard.down(p.mantener); await espera(p.ms || 1000); await pg.keyboard.up(p.mantener); return; }
  if (p.atajo) { const t = p.atajo.split("+"); for (const k of t) await pg.keyboard.down(k); for (const k of t.reverse()) await pg.keyboard.up(k); await espera(400); return; }
  if (p.clic) {
    // los botones del cliente necesitan el ratón encima un momento (hover) antes de pulsar
    await pg.mouse.move(p.clic[0], p.clic[1], { steps: 4 }); await espera(250);
    await pg.mouse.down({ button: p.boton || "left" }); await espera(90); await pg.mouse.up({ button: p.boton || "left" });
    await espera(250); if (!p.quedarse) await pg.mouse.move(ANCHO - 2, ALTO - 2); await espera(300); return;
  }
}

try {
  await Promise.race([listo, espera(300000)]);
  await espera(4000);
  foto(path.join(SALIDA, "00a-login.png"));
  // Login: el foco empieza en «Email»
  await pg.mouse.click(960, 555);
  await pg.keyboard.type(GUION.personaje.email, { delay: 15 });
  await pg.mouse.click(940, 618);
  await pg.keyboard.type(GUION.personaje.clave, { delay: 15 });
  await pg.keyboard.press("Enter");
  await espera(10000);
  foto(path.join(SALIDA, "00b-personajes.png"));
  await pg.mouse.click(1270, 730); // lista de personajes: «Entrar» con el primero (el único de la cuenta de grabación)
  await espera(20000);
  await pg.keyboard.press("Escape");
  await pg.mouse.move(ANCHO - 2, ALTO - 2);
  foto(path.join(SALIDA, "00-dentro.png"));
  log("dentro");
  for (const p of GUION.preparar || []) await paso(p);

  for (const t of GUION.tomas) {
    if (SOLO && !SOLO.has(t.id)) continue;
    for (let v = 1; v <= (t.variantes || 1); v++) {
      for (const p of t.antes || []) await paso(p);
      await espera(t.asentar ?? 7000); // que cargue el entorno y el clima y se borre lo dicho sobre la cabeza («!qa …» se ve unos segundos)
      const archivo = path.join(SALIDA, `${t.id}-${v}.mp4`);
      const parar = grabar(archivo);
      const t0 = Date.now();
      for (const p of t.durante || []) await paso(p);
      const resto = (t.segundos || 10) * 1000 - (Date.now() - t0);
      if (resto > 0) await espera(resto);
      await parar();
      const png = archivo.replace(/\.mp4$/, ".png");
      execFileSync("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y", "-ss", String((t.segundos || 10) / 2), "-i", archivo, "-frames:v", "1", png]);
      registro.push({ id: t.id, variante: v, archivo, nota: t.nota || "", segundos: t.segundos || 10 });
      log("toma", t.id, v);
      for (const p of t.despues || []) await paso(p);
    }
  }
} finally {
  fs.writeFileSync(path.join(SALIDA, "registro.json"), JSON.stringify(registro, null, 1));
  await cerrar();
}
// Hoja de contacto: un fotograma por toma (3 columnas, 640x360 cada uno)
const pngs = registro.map((r) => r.archivo.replace(/\.mp4$/, ".png")).filter((f) => fs.existsSync(f));
if (pngs.length === 1) fs.copyFileSync(pngs[0], path.join(SALIDA, "hoja.png"));
else if (pngs.length) {
  const cols = 3, filas = Math.ceil(pngs.length / cols);
  const entradas = pngs.flatMap((f) => ["-i", f]);
  const escalas = pngs.map((_, i) => `[${i}:v]scale=640:360,drawtext=text='${path.basename(pngs[i], ".png")}':x=8:y=8:fontsize=22:fontcolor=white:box=1:boxcolor=black@0.6[v${i}]`).join(";");
  const lay = pngs.map((_, i) => `${(i % cols) * 640}_${Math.floor(i / cols) * 360}`).join("|");
  execFileSync("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y", ...entradas, "-filter_complex",
    `${escalas};${pngs.map((_, i) => `[v${i}]`).join("")}xstack=inputs=${pngs.length}:layout=${lay}:fill=black`, "-frames:v", "1", path.join(SALIDA, "hoja.png")]);
  void filas;
}
log("listo:", SALIDA);
