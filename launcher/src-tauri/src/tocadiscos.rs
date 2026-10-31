//! Tocadiscos de las casas en Windows (plan Portador de Luz, parte 5).
//!
//! El juego (módulo game_tocadiscos de OTClient) no puede poner audio de YouTube: lo pone esta ventanita del launcher,
//! que SIEMPRE se ve mientras suena (términos de la API de YouTube) y se cierra al acabar (nada de audio escondido).
//!
//! Comunicación SIN red: archivos en el directorio de escritura del cliente
//! (`%APPDATA%\otcr\otclient\otclient\tocadiscos\`: `PHYSFS_getPrefDir("otcr", "otclient")` + `otclient\`, de init.lua).
//!   · `estado.txt`  lo escribe el juego (clave=valor): qué vídeo, desde qué ms, a qué volumen, quién lo puso.
//!   · `o-*.txt`     órdenes que dejamos aquí para el juego (silenciar uno, título y duración, error, volumen).
//!   · `latido.txt`  lo reescribimos cada 2 s: el juego sabe así que hay launcher (si no, avisa de abrirlo).
//! No se abre ningún puerto, ni siquiera en 127.0.0.1: solo procesos del propio usuario pueden escribir ahí, igual que
//! en la configuración del juego. Lo que llega del archivo se valida (id de 11 caracteres, números) y la página solo
//! monta el reproductor con ese id.
//!
//! La ventana carga `tocadiscos.html` (local), que mete en un iframe el reproductor publicado en
//! https://play.valdren-online.com/tocadiscos/reproductor.html (mismo que el del juego web; con un origen https de
//! verdad YouTube no pone pegas de «referer»).

use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::Mutex;
use std::time::{Duration, Instant, SystemTime};

use serde_json::{json, Value};
use tauri::{AppHandle, Emitter, LogicalSize, Manager, PhysicalPosition, WebviewUrl, WebviewWindowBuilder, WindowEvent};

pub const ETIQUETA: &str = "tocadiscos";
/// Las mismas para TODAS las ventanas (WebView2 no deja mezclar argumentos en un mismo proceso): las de Tauri por
/// defecto + sonar sin clic (el reproductor arranca solo cuando el jugador se acerca al tocadiscos).
#[cfg_attr(not(windows), allow(dead_code))]
pub const ARGS_NAVEGADOR: &str =
    "--disable-features=msWebOoUI,msPdfOOUI,msSmartScreenProtection --autoplay-policy=no-user-gesture-required";
const BARRA: f64 = 24.0; // barra para arrastrar la ventana (tocadiscos.html)

/// El jugador pulsó «Cerrar» (= silenciar ese tocadiscos para él): la ventana no vuelve hasta que lo oiga otra vez
/// (Opciones › Sound › Tocadiscos) o use otro tocadiscos, o se aleje del todo (`nada`).
struct Cerrado {
    clave: String,
    desde: Instant,
    visto_silencio: bool,
}

#[derive(Default)]
pub struct Estado {
    ultimo: Mutex<Option<(HashMap<String, String>, Instant)>>,
    cerrado: Mutex<Option<Cerrado>>,
    /// La ventana ya no está en su sitio de fábrica (la arrastró el jugador o se leyó su posición guardada): al
    /// cambiar de tamaño se queda la esquina de arriba a la izquierda en vez de la de abajo a la derecha.
    libre: AtomicBool,
    /// Última posición que pusimos nosotros (el evento Moved que devuelve no es del jugador).
    propia: Mutex<Option<(i32, i32)>>,
    /// Contador para guardar la posición un momento después de que deje de arrastrar.
    movs: AtomicU64,
}

/// ¿Sigue cerrado para este estado? Se actualiza según lo que vuelve a escribir el juego.
fn bloqueado(st: &Estado, m: &HashMap<String, String>) -> bool {
    let mut c = st.cerrado.lock().unwrap();
    let Some(x) = c.as_mut() else { return false };
    match m.get("estado").map(String::as_str) {
        Some("suena") => {
            // si todavía es el «suena» de antes de que el juego aplicara el silencio, sigue cerrado (máx. 8 s)
            if x.visto_silencio || m.get("clave").map(String::as_str) != Some(x.clave.as_str()) || x.desde.elapsed() > Duration::from_secs(8) {
                *c = None;
                false
            } else {
                true
            }
        }
        Some("silenciado" | "otros") => {
            x.visto_silencio = true;
            true
        }
        _ => {
            *c = None;
            false
        }
    }
}

/// Dónde se guarda la posición de la ventana (dos enteros). VALDREN_TOCADISCOS (pruebas) la deja junto a esa carpeta.
fn ruta_posicion(app: &AppHandle) -> Option<PathBuf> {
    if let Some(p) = std::env::var_os("VALDREN_TOCADISCOS") {
        return Some(PathBuf::from(p).with_extension("posicion"));
    }
    Some(app.path().app_config_dir().ok()?.join("tocadiscos-posicion.txt"))
}

fn leer_posicion(app: &AppHandle) -> Option<(i32, i32)> {
    let t = std::fs::read_to_string(ruta_posicion(app)?).ok()?;
    let (x, y) = t.trim().split_once(' ')?;
    Some((x.parse().ok()?, y.parse().ok()?))
}

fn guardar_posicion(app: &AppHandle, x: i32, y: i32) {
    if let Some(r) = ruta_posicion(app) {
        if let Some(d) = r.parent() {
            let _ = std::fs::create_dir_all(d);
        }
        let _ = std::fs::write(r, format!("{x} {y}"));
    }
}

/// Mueve la ventana apuntando que la posición es nuestra (no del jugador).
fn poner(app: &AppHandle, win: &tauri::WebviewWindow, x: i32, y: i32) {
    if let Some(st) = app.try_state::<Estado>() {
        *st.propia.lock().unwrap() = Some((x, y));
    }
    let _ = win.set_position(PhysicalPosition::new(x, y));
}

/// Deja la ventana (w×h físicos) dentro del área útil del monitor donde está.
fn dentro(win: &tauri::WebviewWindow, x: i32, y: i32, w: i32, h: i32) -> (i32, i32) {
    let Ok(Some(mon)) = win.current_monitor().or_else(|_| win.primary_monitor()) else { return (x, y) };
    let a = mon.work_area();
    let (ax, ay, aw, ah) = (a.position.x, a.position.y, a.size.width as i32, a.size.height as i32);
    (x.min(ax + aw - w).max(ax), y.min(ay + ah - h).max(ay))
}

/// Carpeta del puente. VALDREN_TOCADISCOS la cambia (pruebas).
pub fn carpeta(app: &AppHandle) -> Option<PathBuf> {
    if let Some(p) = std::env::var_os("VALDREN_TOCADISCOS") {
        return Some(PathBuf::from(p));
    }
    let base = app.path().data_dir().ok()?; // Windows: %APPDATA% (Roaming)
    #[cfg(windows)]
    let rel = ["otcr", "otclient", "otclient", "tocadiscos"];
    #[cfg(not(windows))]
    let rel = ["otclient", ".otclient", "tocadiscos"]; // PhysFS en Linux ignora la organización
    Some(rel.iter().fold(base, |p, r| p.join(r)))
}

fn leer(ruta: &PathBuf) -> Option<HashMap<String, String>> {
    let datos = std::fs::read(ruta).ok()?;
    let texto = String::from_utf8_lossy(&datos);
    let mut m = HashMap::new();
    for l in texto.lines() {
        if let Some((k, v)) = l.split_once('=') {
            m.insert(k.trim().to_string(), v.trim().to_string());
        }
    }
    Some(m)
}

fn valido(m: &HashMap<String, String>) -> bool {
    let num = |k: &str| m.get(k).map(|v| v.chars().all(|c| c.is_ascii_digit()) && v.len() < 16).unwrap_or(true);
    let vid_ok = m
        .get("vid")
        .map(|v| v.len() == 11 && v.chars().all(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-'))
        .unwrap_or(true);
    let clave_ok = m.get("clave").map(|v| v.len() < 32 && v.chars().all(|c| c.is_ascii_digit() || c == '^')).unwrap_or(true);
    vid_ok && clave_ok && ["seq", "ms", "vol", "general", "dentro", "yo"].iter().all(|k| num(k))
}

/// Lo que se manda a la página: el estado con los ms que lleva sonando AHORA.
fn a_json(m: &HashMap<String, String>, leido: Instant) -> Value {
    let mut v = json!({ "tipo": "estado" });
    for (k, val) in m {
        v[k] = Value::String(val.clone());
    }
    if let Some(ms) = m.get("ms").and_then(|s| s.parse::<u64>().ok()) {
        v["ms"] = Value::String((ms + leido.elapsed().as_millis() as u64).to_string());
    }
    v
}

fn hay_musica(m: &HashMap<String, String>) -> bool {
    matches!(m.get("estado").map(String::as_str), Some("suena" | "silenciado" | "otros"))
}

fn abrir_ventana(app: &AppHandle) {
    if app.get_webview_window(ETIQUETA).is_some() {
        return;
    }
    let (w, h) = (388.0, 384.0 + BARRA);
    #[cfg_attr(not(windows), allow(unused_mut))]
    let mut b = WebviewWindowBuilder::new(app, ETIQUETA, WebviewUrl::App("tocadiscos.html".into()))
        .title("VALDREN · Tocadiscos")
        .inner_size(w, h)
        .resizable(false)
        .decorations(false)
        .always_on_top(true)
        .skip_taskbar(true)
        .focused(false) // que no le quite el teclado al juego
        .visible(true)
        // transparente para el modo plegado (55 % de opacidad: lo hace la página); el fondo oscuro lo pone el CSS
        .transparent(true)
        .background_color(tauri::window::Color(0, 0, 0, 0));
    #[cfg(windows)]
    {
        b = b.additional_browser_args(ARGS_NAVEGADOR);
    }
    match b.build() {
        Ok(win) => {
            // la posición que dejó el jugador, si sigue dentro de algún monitor; si no, abajo a la derecha
            let guardada = leer_posicion(app).filter(|(x, y)| {
                app.available_monitors().map(|ms| ms.iter().any(|m| {
                    let a = m.work_area();
                    *x >= a.position.x - 40 && *y >= a.position.y - 40 && *x < a.position.x + a.size.width as i32 - 80 && *y < a.position.y + a.size.height as i32 - 80
                })).unwrap_or(false)
            });
            match guardada {
                Some((x, y)) => {
                    if let Some(st) = app.try_state::<Estado>() {
                        st.libre.store(true, Ordering::Relaxed);
                    }
                    poner(app, &win, x, y);
                }
                None => colocar(app, &win, w, h),
            }
            // el jugador la arrastra por su barra: se recuerda dónde la deja
            let app2 = app.clone();
            win.on_window_event(move |ev| {
                let WindowEvent::Moved(p) = ev else { return };
                let Some(st) = app2.try_state::<Estado>() else { return };
                if *st.propia.lock().unwrap() == Some((p.x, p.y)) {
                    return;
                }
                st.libre.store(true, Ordering::Relaxed);
                let n = st.movs.fetch_add(1, Ordering::Relaxed) + 1;
                let (app3, x, y) = (app2.clone(), p.x, p.y);
                std::thread::spawn(move || {
                    std::thread::sleep(Duration::from_millis(700));
                    if app3.try_state::<Estado>().map(|s| s.movs.load(Ordering::Relaxed)) == Some(n) {
                        guardar_posicion(&app3, x, y);
                    }
                });
            });
        }
        Err(e) => log::error!("tocadiscos: no se pudo abrir la ventana: {e}"),
    }
}

/// Abajo a la derecha del monitor donde está (encima de la barra de tareas).
fn colocar(app: &AppHandle, win: &tauri::WebviewWindow, w: f64, h: f64) {
    if let Ok(Some(mon)) = win.current_monitor().or_else(|_| win.primary_monitor()) {
        let f = mon.scale_factor();
        let area = mon.work_area();
        let x = area.position.x + area.size.width as i32 - ((w + 20.0) * f) as i32;
        let y = area.position.y + area.size.height as i32 - ((h + 20.0) * f) as i32;
        poner(app, win, x, y);
    }
}

fn cerrar_ventana(app: &AppHandle) {
    // se cierra (no se esconde): al destruir la ventana se va el reproductor y su audio; nada queda sonando oculto
    if let Some(win) = app.get_webview_window(ETIQUETA) {
        let _ = win.destroy();
    }
}

/// Bucle del puente: cada 250 ms mira si el juego cambió `estado.txt` y reescribe el latido cada 2 s.
pub fn arrancar(app: AppHandle) {
    std::thread::spawn(move || {
        let mut visto: Option<SystemTime> = None;
        let mut latido: u64 = 0;
        let mut ultimo_latido = Instant::now() - Duration::from_secs(5);
        let mut suena = false; // lo último leído era «suena»
        loop {
            std::thread::sleep(Duration::from_millis(250));
            let Some(dir) = carpeta(&app) else { continue };
            // solo si el juego ya creó su carpeta de escritura (si no, no ensuciamos el disco de quien no juega)
            if !dir.parent().map(|p| p.is_dir()).unwrap_or(false) {
                continue;
            }
            if ultimo_latido.elapsed() >= Duration::from_secs(2) {
                ultimo_latido = Instant::now();
                latido += 1;
                let _ = std::fs::create_dir_all(&dir);
                let _ = std::fs::write(dir.join("latido.txt"), latido.to_string());
            }
            let ruta = dir.join("estado.txt");
            let mtime = std::fs::metadata(&ruta).and_then(|m| m.modified()).ok();
            let edad = mtime.and_then(|t| SystemTime::now().duration_since(t).ok()).unwrap_or_default();
            // el juego reescribe cada 15 s mientras suena: 40 s sin tocarlo = se cerró o se colgó
            // (y lo que quedó de otra partida tampoco suena)
            let callado = edad > Duration::from_secs(40) && (suena || visto.is_none());
            if mtime == visto && !callado {
                continue;
            }
            visto = mtime;
            let m = match leer(&ruta) {
                Some(m) if mtime.is_some() && valido(&m) && !callado => m,
                _ => HashMap::from([("estado".to_string(), "nada".to_string())]),
            };
            // lo escrito hace un rato: se suma a los ms
            let leido = Instant::now().checked_sub(edad).unwrap_or_else(Instant::now);
            suena = m.get("estado").map(String::as_str) == Some("suena");
            let mut musica = hay_musica(&m);
            if let Some(st) = app.try_state::<Estado>() {
                *st.ultimo.lock().unwrap() = if musica { Some((m.clone(), leido)) } else { None };
                // si el jugador lo cerró, la ventana no vuelve (aunque el juego siga contando que hay música)
                if bloqueado(&st, &m) {
                    musica = false;
                }
            }
            let app2 = app.clone();
            let _ = app.run_on_main_thread(move || {
                if musica {
                    abrir_ventana(&app2);
                    if let Some(st) = app2.try_state::<Estado>() {
                        if let Some((m, leido)) = st.ultimo.lock().unwrap().clone() {
                            let _ = app2.emit_to(ETIQUETA, "tocadiscos-estado", a_json(&m, leido));
                        }
                    }
                } else {
                    cerrar_ventana(&app2);
                }
            });
        }
    });
}

// ── Comandos de tocadiscos.html ─────────────────────────────────────────────────────────────────────────────────

/// El último estado (la página lo pide al cargar: el evento pudo llegar antes de que escuchara).
#[tauri::command]
pub fn tocadiscos_ultimo(estado: tauri::State<'_, Estado>) -> Option<Value> {
    estado.ultimo.lock().unwrap().as_ref().map(|(m, leido)| a_json(m, *leido))
}

/// Una orden del reproductor para el juego (un archivo por orden: el juego los lee y los borra).
#[tauri::command]
pub fn tocadiscos_orden(app: AppHandle, texto: String) -> Result<(), String> {
    let (orden, resto) = texto.split_once('|').ok_or("orden no válida")?;
    if !matches!(orden, "silenciar" | "escuchar" | "info" | "error" | "volumen") || resto.len() > 300 || resto.contains(['\n', '\r']) {
        return Err("orden no válida".into());
    }
    let dir = carpeta(&app).ok_or("sin carpeta")?;
    std::fs::create_dir_all(&dir).map_err(|e| e.to_string())?;
    let n = SystemTime::now().duration_since(SystemTime::UNIX_EPOCH).map(|d| d.as_nanos()).unwrap_or(0);
    let tmp = dir.join(format!("t-{n}.tmp"));
    std::fs::write(&tmp, texto.as_bytes()).map_err(|e| e.to_string())?;
    // se escribe aparte y se renombra: el juego nunca lee una orden a medias
    std::fs::rename(&tmp, dir.join(format!("o-{n}.txt"))).map_err(|e| e.to_string())
}

/// La tarjeta cambió de tamaño (sonando / silenciado): la ventana se ajusta sin moverse de su esquina de abajo a la
/// derecha (aunque el jugador la haya arrastrado a otro sitio).
#[tauri::command]
pub fn tocadiscos_tamano(app: AppHandle, w: f64, h: f64) {
    let Some(win) = app.get_webview_window(ETIQUETA) else { return };
    if w < 40.0 || h < 20.0 {
        return;
    }
    let (w, h) = (w.min(440.0), h.min(480.0) + BARRA);
    let f = win.scale_factor().unwrap_or(1.0);
    let (Ok(pos), Ok(antes)) = (win.outer_position(), win.inner_size()) else { return };
    let (nw, nh) = ((w * f) as i32, (h * f) as i32);
    let _ = win.set_size(LogicalSize::new(w, h));
    let libre = app.try_state::<Estado>().map(|s| s.libre.load(Ordering::Relaxed)).unwrap_or(false);
    // de fábrica se queda la esquina de abajo a la derecha; si el jugador la movió, la de arriba a la izquierda
    let (x, y) = if libre { (pos.x, pos.y) } else { (pos.x + antes.width as i32 - nw, pos.y + antes.height as i32 - nh) };
    let (x, y) = dentro(&win, x, y, nw, nh);
    if (x, y) != (pos.x, pos.y) {
        poner(&app, &win, x, y);
    }
}

/// «Cerrar» en la barra: el jugador deja de oír este tocadiscos (la página ya mandó la orden «silenciar») y la
/// ventana se va. Vuelve con «Volver a oír» de Opciones o al usar otro tocadiscos.
#[tauri::command]
pub fn tocadiscos_cerrar(app: AppHandle, estado: tauri::State<'_, Estado>, clave: String) {
    *estado.cerrado.lock().unwrap() = Some(Cerrado { clave, desde: Instant::now(), visto_silencio: false });
    let app2 = app.clone();
    let _ = app.run_on_main_thread(move || cerrar_ventana(&app2));
}
