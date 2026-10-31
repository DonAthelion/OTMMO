mod error;
mod hash;
mod manifest;
mod news;
mod tocadiscos;
mod updater;

use std::path::PathBuf;

use serde::Serialize;
use tauri::{AppHandle, Manager};

use crate::error::{LauncherError, LauncherResult};
use crate::updater::UpdatePlan;

/// Carpeta del cliente: %LOCALAPPDATA%\Valdren\cliente (con permisos de escritura, sin pedir administrador).
/// El launcher se instala aparte, en %LOCALAPPDATA%\ValdrenLauncher (NSIS en modo usuario).
/// VALDREN_CLIENTE la cambia (pruebas).
fn client_dir(app: &AppHandle) -> LauncherResult<PathBuf> {
    if let Some(p) = std::env::var_os("VALDREN_CLIENTE") {
        return Ok(PathBuf::from(p));
    }
    let base = app
        .path()
        .local_data_dir()
        .map_err(|e| LauncherError::Other(format!("sin carpeta de datos local: {e}")))?;
    Ok(base.join("Valdren").join("cliente"))
}

#[derive(Serialize)]
struct Estado {
    carpeta: String,
    version_instalada: Option<String>,
    launcher: String,
}

#[tauri::command]
fn estado(app: AppHandle) -> LauncherResult<Estado> {
    let dir = client_dir(&app)?;
    Ok(Estado {
        carpeta: dir.display().to_string(),
        version_instalada: updater::installed_version(&dir),
        launcher: env!("CARGO_PKG_VERSION").to_string(),
    })
}

/// `reparar` = vuelve a calcular el sha256 de todo, sin fiarse del índice local.
#[tauri::command]
async fn comprobar(app: AppHandle, reparar: bool) -> LauncherResult<UpdatePlan> {
    let dir = client_dir(&app)?;
    std::fs::create_dir_all(&dir)?;
    updater::check(&app, &dir, reparar).await
}

#[tauri::command]
async fn aplicar(app: AppHandle, plan: UpdatePlan) -> LauncherResult<()> {
    let dir = client_dir(&app)?;
    updater::apply(&app, &dir, plan).await
}

#[tauri::command]
fn jugar(app: AppHandle) -> LauncherResult<()> {
    let dir = client_dir(&app)?;
    let exe = dir.join(updater::installed_exe(&dir));
    if !exe.is_file() {
        return Err(LauncherError::Other("El cliente no está instalado todavía.".into()));
    }
    let mut cmd = std::process::Command::new(&exe);
    cmd.current_dir(&dir);
    #[cfg(windows)]
    {
        use std::os::windows::process::CommandExt;
        const DETACHED_PROCESS: u32 = 0x0000_0008;
        cmd.creation_flags(DETACHED_PROCESS);
    }
    cmd.spawn()
        .map_err(|e| LauncherError::Other(format!("No se pudo abrir VALDREN: {e}")))?;
    Ok(())
}

#[tauri::command]
fn abrir_carpeta(app: AppHandle) -> LauncherResult<()> {
    let dir = client_dir(&app)?;
    std::fs::create_dir_all(&dir)?;
    #[cfg(windows)]
    let prog = "explorer";
    #[cfg(not(windows))]
    let prog = "xdg-open";
    std::process::Command::new(prog).arg(&dir).spawn()?;
    Ok(())
}

#[tauri::command]
async fn portada() -> Result<news::Portada, String> {
    news::fetch().await
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    env_logger::init();
    tauri::Builder::default()
        .plugin(tauri_plugin_single_instance::init(|app, _argv, _cwd| {
            if let Some(w) = app.get_webview_window("main") {
                let _ = w.unminimize();
                let _ = w.set_focus();
            }
        }))
        .plugin(tauri_plugin_opener::init())
        .plugin(tauri_plugin_process::init())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .manage(tocadiscos::Estado::default())
        .setup(|app| {
            // Tocadiscos: el puente con el juego (archivos, sin red) y la ventanita con el reproductor de YouTube.
            tocadiscos::arrancar(app.handle().clone());
            Ok(())
        })
        // Al cerrar el launcher se cierra todo (también la ventanita del tocadiscos si sonaba algo).
        .on_window_event(|w, ev| {
            if w.label() == "main" && matches!(ev, tauri::WindowEvent::Destroyed) {
                w.app_handle().exit(0);
            }
        })
        .invoke_handler(tauri::generate_handler![
            estado,
            comprobar,
            aplicar,
            jugar,
            abrir_carpeta,
            portada,
            tocadiscos::tocadiscos_ultimo,
            tocadiscos::tocadiscos_orden,
            tocadiscos::tocadiscos_tamano,
            tocadiscos::tocadiscos_cerrar
        ])
        .run(tauri::generate_context!())
        .expect("no se pudo arrancar ValdrenLauncher");
}
