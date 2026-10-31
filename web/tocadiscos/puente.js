// Puente del tocadiscos en el juego del navegador (plan Portador de Luz, parte 5). Lo carga el shell del cliente web
// (client/otclient/browser/shell.html) con <script src="/tocadiscos/puente.js">: si no llega, el juego sigue igual.
//
// El cliente (modules/game_tocadiscos) escribe qué tiene que sonar en su directorio de escritura del FS de Emscripten
// (/user/.otclient/tocadiscos/estado.txt, clave=valor) y lee las órdenes que dejamos aquí (o-*.txt, una por archivo) y
// el latido (latido.txt). El sonido lo hace el reproductor de YouTube de /tocadiscos/reproductor.html, que SIEMPRE se
// ve (términos de la API de YouTube):
//   · Chrome y Edge: en un <iframe credentialless> encima del lienzo, arriba a la derecha bajo el minimapa. «credentialless» es lo que
//     deja meter YouTube en una página con COEP require-corp (la que necesita SharedArrayBuffer para el wasm).
//   · Firefox y Safari no tienen iframes credentialless: aviso pequeño encima del lienzo con «Abrir reproductor», que
//     abre el mismo reproductor en una ventana aparte (un clic: si no, el navegador la bloquea). Hablan por
//     BroadcastChannel («valdren-tocadiscos»).
(function () {
  "use strict";
  var DIR = "/user/.otclient/tocadiscos";
  var PAG = location.pathname.replace(/[^/]*$/, "") + "tocadiscos/reproductor.html"; // junto a otclient.html
  var conIframe = "credentialless" in HTMLIFrameElement.prototype;
  var mtimeVisto = 0, estado = null, latido = 0, ultimoLatido = 0;
  var marco = null, listoMarco = false, pendiente = null;
  var canal = null, ventana = null, ventanaViva = 0;
  var aviso = null;

  function fs() { return window.FS || (window.Module && window.Module.FS); }
  function canvas() { return document.getElementById("canvas"); }

  function css() {
    var s = document.createElement("style");
    s.textContent =
      // arriba a la derecha, bajo el minimapa: abajo están el chat y las barras de acciones
      "#tocadiscos-marco{position:fixed;right:16px;top:172px;z-index:5;border:0;background:transparent;width:388px;height:0;color-scheme:normal}" +
      "@media (max-height:640px){#tocadiscos-marco{top:auto;bottom:72px}}" +
      "#tocadiscos-aviso{position:fixed;right:16px;top:172px;z-index:5;display:flex;align-items:center;gap:12px;padding:10px 14px;" +
      "background:#10161C;border:1px solid #6E5B37;box-shadow:0 6px 20px #00000080;color:#E2E5E6;font:13px/1.35 Georgia,serif;max-width:340px}" +
      "#tocadiscos-aviso b{color:#E8D3A2;font-weight:normal}" +
      "#tocadiscos-aviso button{height:28px;padding:0 12px;background:#C7A86B;color:#1B1408;border:1px solid #E8D3A2;font:inherit;cursor:pointer;white-space:nowrap}" +
      "#tocadiscos-aviso button:hover{background:#D6BA80}";
    document.head.appendChild(s);
  }

  // ── Leer y escribir en el FS del juego ───────────────────────────────────────────────────────────────────────
  function leerEstado() {
    var F = fs(); if (!F) return null;
    var st; try { st = F.stat(DIR + "/estado.txt"); } catch (e) { return null; }
    var mt = +st.mtime;
    if (mt === mtimeVisto) return null;
    mtimeVisto = mt;
    var txt; try { txt = new TextDecoder("latin1").decode(F.readFile(DIR + "/estado.txt")); } catch (e) { return null; }
    var e = { tipo: "estado" };
    txt.split("\n").forEach(function (l) { var i = l.indexOf("="); if (i > 0) e[l.slice(0, i)] = l.slice(i + 1); });
    // lo que lleva sonando se escribió hace un rato: se suma
    if (e.ms) e.ms = String(+e.ms + Math.max(0, Date.now() - mt));
    e.escrito = mt; e.leido = Date.now();
    // de otra sesión (el FS /user se guarda en IndexedDB y vuelve al recargar): lo viejo no suena
    if (e.estado !== "nada" && Date.now() - mt > 40000) e = { tipo: "estado", estado: "nada", escrito: mt, leido: Date.now() };
    return e;
  }
  function escribir(nombre, texto) {
    var F = fs(); if (!F) return;
    try { F.mkdir(DIR); } catch (e) {}
    try { F.writeFile(DIR + "/" + nombre, new TextEncoder().encode(texto)); } catch (e) {}
  }
  var nOrden = 0;
  function orden(texto) {
    if (typeof texto !== "string" || !/^(silenciar|escuchar|info|error|volumen)\|[^\n]{0,300}$/.test(texto)) return;
    nOrden++;
    escribir("o-" + Date.now() + "-" + nOrden + ".txt", texto);
  }

  // ── Reproductor: iframe (Chrome, Edge) ───────────────────────────────────────────────────────────────────────
  function abrirMarco() {
    if (marco) return;
    marco = document.createElement("iframe");
    marco.id = "tocadiscos-marco";
    marco.setAttribute("credentialless", "");
    marco.setAttribute("allow", "autoplay; encrypted-media");
    marco.setAttribute("title", "Tocadiscos");
    marco.src = PAG + "?modo=iframe";
    listoMarco = false;
    document.body.appendChild(marco);
  }
  function cerrarMarco() {
    if (marco) { marco.remove(); marco = null; listoMarco = false; }
  }
  function aMarco(m) {
    if (!marco) return;
    if (!listoMarco) { pendiente = m; return; }
    marco.contentWindow.postMessage(m, location.origin);
  }

  // ── Reproductor: ventana aparte (Firefox, Safari) ────────────────────────────────────────────────────────────
  function pintarAviso(e) {
    var mostrar = e && (e.estado === "suena" || e.estado === "silenciado" || e.estado === "otros") && !(ventana && Date.now() - ventanaViva < 6000);
    if (!mostrar) { if (aviso) aviso.hidden = true; return; }
    if (!aviso) {
      aviso = document.createElement("div");
      aviso.id = "tocadiscos-aviso";
      aviso.setAttribute("role", "status");
      aviso.innerHTML = "<span><b>Suena un tocadiscos.</b> Tu navegador lo abre en una ventana pequeña.</span><button type=button>Abrir reproductor</button>";
      aviso.querySelector("button").onclick = function () {
        ventana = window.open(PAG + "?modo=ventana", "valdren-tocadiscos", "popup,width=420,height=440");
        ventanaViva = Date.now();
        aviso.hidden = true;
        setTimeout(function () { canvas() && canvas().focus(); }, 300);
      };
      document.body.appendChild(aviso);
    }
    aviso.hidden = false;
  }

  // ── Mensajes del reproductor ─────────────────────────────────────────────────────────────────────────────────
  function recibir(m) {
    if (!m || typeof m !== "object") return;
    if (m.tipo === "hola") { listoMarco = true; ventanaViva = Date.now(); if (estado) enviarEstado(); else if (pendiente) aMarco(pendiente); pendiente = null; }
    else if (m.tipo === "orden") orden(m.texto);
    else if (m.tipo === "tamano" && marco) { marco.style.width = Math.min(420, m.w | 0) + "px"; marco.style.height = Math.min(480, m.h | 0) + "px"; }
    else if (m.tipo === "foco") { var c = canvas(); if (c) c.focus(); }
    else if (m.tipo === "adios") { ventana = null; ventanaViva = 0; pintarAviso(estado); }
  }
  window.addEventListener("message", function (ev) {
    if (!marco || ev.source !== marco.contentWindow || ev.origin !== location.origin) return;
    recibir(ev.data);
  });
  try { canal = new BroadcastChannel("valdren-tocadiscos"); canal.onmessage = function (ev) { ventanaViva = Date.now(); recibir(ev.data); }; } catch (e) {}

  function enviarEstado() {
    if (!estado) return;
    var m = Object.assign({}, estado);
    if (m.ms && m.leido) m.ms = String(+m.ms + (Date.now() - m.leido));
    if (conIframe) aMarco(m);
    else if (canal) canal.postMessage(m);
  }

  function paso() {
    var F = fs();
    if (F) {
      var t = Date.now();
      if (t - ultimoLatido > 2000) { ultimoLatido = t; latido++; escribir("latido.txt", String(latido)); }
      var e = leerEstado();
      // el juego reescribe cada 15 s mientras suena; si se calla 40 s (pestaña colgada, desconexión), se para
      if (!e && estado && estado.estado !== "nada" && t - estado.escrito > 40000) e = { tipo: "estado", estado: "nada", escrito: t };
      if (e) {
        estado = e;
        var hay = e.estado === "suena" || e.estado === "silenciado" || e.estado === "otros";
        if (conIframe) {
          if (hay) { abrirMarco(); enviarEstado(); }
          else cerrarMarco(); // sin canción no hay reproductor (ni escondido)
        } else {
          enviarEstado();
          pintarAviso(e);
        }
      }
    }
    setTimeout(paso, 250);
  }

  function arrancar() { css(); paso(); }
  if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", arrancar); else arrancar();
})();
