//! Comprobar y bajar el cliente: solo lo que cambió (sha256), con reintentos y progreso.
//!
//! Para no recalcular el sha256 de ~170 MB en cada arranque se guarda un índice local (tamaño + fecha de
//! modificación → sha256). «Reparar» ignora el índice y vuelve a hashear todo.
use std::collections::{HashMap, HashSet};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, AtomicUsize, Ordering};
use std::time::{Duration, UNIX_EPOCH};

use futures_util::StreamExt;
use serde::{Deserialize, Serialize};
use tauri::{AppHandle, Emitter};
use tokio::fs;
use tokio::io::AsyncWriteExt;

use crate::error::{LauncherError, LauncherResult};
use crate::hash::sha256_file;
use crate::manifest::{absolute_url, fetch_manifest, ClientManifest, ManifestFile};

const STALL_SECS: u64 = 60;
const MAX_ATTEMPTS: u32 = 4;
const META_DIR: &str = ".valdren";

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdatePlan {
    pub manifest: ClientManifest,
    pub to_download: Vec<ManifestFile>,
    pub up_to_date: usize,
    pub total_bytes: u64,
}

#[derive(Debug, Clone, Serialize)]
pub struct Progress {
    /// "comprobando" | "descargando" | "listo"
    pub phase: &'static str,
    pub current_file: String,
    pub bytes_done: u64,
    pub bytes_total: u64,
    pub files_done: usize,
    pub files_total: usize,
}

fn emit(app: &AppHandle, p: Progress) {
    let _ = app.emit("progreso", p);
}

#[derive(Debug, Default, Serialize, Deserialize)]
struct HashIndex {
    #[serde(default)]
    files: HashMap<String, (u64, u64, String)>, // path -> (size, mtime_secs, sha256)
}

fn index_path(dir: &Path) -> PathBuf {
    dir.join(META_DIR).join("indice.json")
}

fn load_index(dir: &Path) -> HashIndex {
    std::fs::read(index_path(dir))
        .ok()
        .and_then(|b| serde_json::from_slice(&b).ok())
        .unwrap_or_default()
}

fn save_index(dir: &Path, idx: &HashIndex) {
    let p = index_path(dir);
    if let Some(parent) = p.parent() {
        let _ = std::fs::create_dir_all(parent);
    }
    if let Ok(body) = serde_json::to_vec(idx) {
        let _ = std::fs::write(p, body);
    }
}

fn native(dir: &Path, rel: &str) -> PathBuf {
    let mut p = dir.to_path_buf();
    for c in rel.split('/').filter(|s| !s.is_empty() && *s != "." && *s != "..") {
        p.push(c);
    }
    p
}

fn stat(p: &Path) -> Option<(u64, u64)> {
    let m = std::fs::metadata(p).ok()?;
    let mtime = m.modified().ok()?.duration_since(UNIX_EPOCH).ok()?.as_secs();
    Some((m.len(), mtime))
}

/// Compara el manifest con lo que hay en disco. `full` = reparar (sin índice: hashea todo).
pub async fn check(app: &AppHandle, dir: &Path, full: bool) -> LauncherResult<UpdatePlan> {
    let manifest = fetch_manifest().await.map_err(|e| net_err("el manifest", e))?;
    let dir = dir.to_path_buf();
    let app2 = app.clone();
    tokio::task::spawn_blocking(move || diff(&app2, &dir, manifest, full))
        .await
        .map_err(|e| LauncherError::Other(e.to_string()))?
}

fn diff(app: &AppHandle, dir: &Path, manifest: ClientManifest, full: bool) -> LauncherResult<UpdatePlan> {
    let mut idx = if full { HashIndex::default() } else { load_index(dir) };
    let mut to_download = Vec::new();
    let mut total_bytes = 0;
    let files_total = manifest.files.len();
    for (i, f) in manifest.files.iter().enumerate() {
        if i % 8 == 0 {
            emit(app, Progress { phase: "comprobando", current_file: f.path.clone(), bytes_done: 0, bytes_total: 0, files_done: i, files_total });
        }
        let local = native(dir, &f.path);
        let ok = match stat(&local) {
            None => false,
            Some((size, _)) if size != f.size => false,
            Some((size, mtime)) => {
                let cached = idx.files.get(&f.path).filter(|(s, m, _)| *s == size && *m == mtime).map(|c| c.2.clone());
                let sha = match cached {
                    Some(s) => Some(s),
                    None => sha256_file(&local).ok(),
                };
                match sha {
                    Some(s) => {
                        idx.files.insert(f.path.clone(), (size, mtime, s.clone()));
                        s == f.sha256
                    }
                    None => false,
                }
            }
        };
        if !ok {
            total_bytes += f.size;
            to_download.push(f.clone());
        }
    }
    save_index(dir, &idx);
    emit(app, Progress { phase: "comprobando", current_file: String::new(), bytes_done: 0, bytes_total: 0, files_done: files_total, files_total });
    Ok(UpdatePlan { up_to_date: files_total - to_download.len(), manifest, to_download, total_bytes })
}

fn net_err(what: &str, e: reqwest::Error) -> LauncherError {
    if e.is_connect() {
        LauncherError::Other(format!("No hay conexión con el servidor de VALDREN ({what})."))
    } else if e.is_timeout() {
        LauncherError::Other(format!("El servidor de VALDREN no respondió a tiempo ({what})."))
    } else if e.is_decode() {
        LauncherError::Other(format!("Respuesta inesperada del servidor ({what})."))
    } else {
        LauncherError::Http(e)
    }
}

/// Descargas a la vez: el cliente son ~9 000 archivos (casi todos pequeños), y de uno en uno la latencia manda.
const PARALELO: usize = 8;

struct Contador {
    bytes: AtomicU64,
    files: AtomicUsize,
    total: u64,
    files_total: usize,
    last_emit: std::sync::Mutex<std::time::Instant>,
}

impl Contador {
    fn sumar(&self, app: &AppHandle, n: u64, file: &str) {
        let done = self.bytes.fetch_add(n, Ordering::Relaxed) + n;
        let mut last = self.last_emit.lock().unwrap();
        if last.elapsed() >= Duration::from_millis(80) {
            *last = std::time::Instant::now();
            emit(app, Progress { phase: "descargando", current_file: file.to_string(), bytes_done: done, bytes_total: self.total, files_done: self.files.load(Ordering::Relaxed), files_total: self.files_total });
        }
    }
}

/// Baja un archivo a `tmp` y comprueba el sha256. Devuelve los bytes contados (para descontarlos si se reintenta).
async fn download_one(client: &reqwest::Client, app: &AppHandle, f: &ManifestFile, tmp: &Path, c: &Contador) -> (u64, LauncherResult<()>) {
    let mut contados = 0u64;
    let r: LauncherResult<()> = async {
        let stall = Duration::from_secs(STALL_SECS);
        let resp = tokio::time::timeout(stall, client.get(absolute_url(&f.url)).send())
            .await
            .map_err(|_| LauncherError::Other(format!("{} no empezó a bajar en {STALL_SECS} s", f.path)))?
            .map_err(|e| net_err(&f.path, e))?
            .error_for_status()?;
        let mut out = fs::File::create(tmp).await?;
        let mut stream = resp.bytes_stream();
        loop {
            let next = tokio::time::timeout(stall, stream.next())
                .await
                .map_err(|_| LauncherError::Other(format!("la descarga de {} se detuvo", f.path)))?;
            let Some(chunk) = next else { break };
            let chunk = chunk?;
            out.write_all(&chunk).await?;
            contados += chunk.len() as u64;
            c.sumar(app, chunk.len() as u64, &f.path);
        }
        out.flush().await?;
        drop(out);
        let tmp2 = tmp.to_path_buf();
        let actual = tokio::task::spawn_blocking(move || sha256_file(tmp2))
            .await
            .map_err(|e| LauncherError::Other(e.to_string()))??;
        if actual != f.sha256 {
            return Err(LauncherError::HashMismatch { path: f.path.clone() });
        }
        Ok(())
    }
    .await;
    (contados, r)
}

async fn bajar_y_colocar(client: &reqwest::Client, app: &AppHandle, dir: &Path, f: &ManifestFile, c: &Contador) -> LauncherResult<()> {
    let dest = native(dir, &f.path);
    if let Some(parent) = dest.parent() {
        fs::create_dir_all(parent).await?;
    }
    let tmp = dest.with_file_name(format!("{}.part", dest.file_name().and_then(|n| n.to_str()).unwrap_or("archivo")));
    let mut last: Option<LauncherError> = None;
    for attempt in 1..=MAX_ATTEMPTS {
        let (contados, r) = download_one(client, app, f, &tmp, c).await;
        match r {
            Ok(()) => {
                last = None;
                break;
            }
            Err(e) => {
                log::warn!("intento {attempt}/{MAX_ATTEMPTS} de {}: {e}", f.path);
                c.bytes.fetch_sub(contados, Ordering::Relaxed);
                last = Some(e);
                let _ = fs::remove_file(&tmp).await;
                tokio::time::sleep(Duration::from_millis(600 * attempt as u64)).await;
            }
        }
    }
    if let Some(e) = last {
        return Err(e);
    }
    if dest.exists() {
        let _ = fs::remove_file(&dest).await;
    }
    fs::rename(&tmp, &dest).await.map_err(|e| {
        LauncherError::Other(format!("No se pudo reemplazar {} ({e}). Si VALDREN está abierto, ciérralo y vuelve a intentarlo.", f.path))
    })?;
    c.files.fetch_add(1, Ordering::Relaxed);
    Ok(())
}

pub async fn apply(app: &AppHandle, dir: &Path, plan: UpdatePlan) -> LauncherResult<()> {
    let client = reqwest::Client::builder()
        .connect_timeout(Duration::from_secs(15))
        .user_agent(concat!("ValdrenLauncher/", env!("CARGO_PKG_VERSION")))
        .build()
        .unwrap_or_default();
    let c = std::sync::Arc::new(Contador {
        bytes: AtomicU64::new(0),
        files: AtomicUsize::new(0),
        total: plan.total_bytes,
        files_total: plan.to_download.len(),
        last_emit: std::sync::Mutex::new(std::time::Instant::now()),
    });
    // Tareas con datos PROPIOS (clones; con referencias el futuro del comando deja de ser Send) y un semáforo
    // que deja PARALELO descargas a la vez.
    let sem = std::sync::Arc::new(tokio::sync::Semaphore::new(PARALELO));
    let tareas: Vec<_> = plan
        .to_download
        .iter()
        .cloned()
        .map(|f| {
            let (client, c, app, dir, sem) = (client.clone(), c.clone(), app.clone(), dir.to_path_buf(), sem.clone());
            tokio::spawn(async move {
                let _permiso = sem.acquire_owned().await;
                bajar_y_colocar(&client, &app, &dir, &f, &c).await
            })
        })
        .collect();
    let mut resultados = Vec::with_capacity(tareas.len());
    for (i, h) in tareas.into_iter().enumerate() {
        resultados.push((i, h.await.unwrap_or_else(|e| Err(LauncherError::Other(e.to_string())))));
    }
    let mut idx = load_index(dir);
    let mut primer_error = None;
    for (i, r) in resultados {
        let f = &plan.to_download[i];
        match r {
            Ok(()) => {
                if let Some((size, mtime)) = stat(&native(dir, &f.path)) {
                    idx.files.insert(f.path.clone(), (size, mtime, f.sha256.clone()));
                }
            }
            Err(e) => {
                primer_error.get_or_insert(e);
            }
        }
    }
    save_index(dir, &idx);
    if let Some(e) = primer_error {
        return Err(e);
    }
    let pruned = prune(dir, &plan.manifest);
    if pruned > 0 {
        log::info!("borrados {pruned} archivos que ya no están en el manifest");
    }
    let meta = dir.join(META_DIR);
    fs::create_dir_all(&meta).await?;
    fs::write(meta.join("instalado.json"), serde_json::to_vec_pretty(&plan.manifest)?).await?;
    emit(app, Progress { phase: "listo", current_file: String::new(), bytes_done: plan.total_bytes, bytes_total: plan.total_bytes, files_done: plan.to_download.len(), files_total: plan.to_download.len() });
    Ok(())
}

/// Versión instalada (la del último manifest aplicado entero).
pub fn installed_version(dir: &Path) -> Option<String> {
    let body = std::fs::read(dir.join(META_DIR).join("instalado.json")).ok()?;
    let m: ClientManifest = serde_json::from_slice(&body).ok()?;
    Some(m.client_version)
}

pub fn installed_exe(dir: &Path) -> String {
    std::fs::read(dir.join(META_DIR).join("instalado.json"))
        .ok()
        .and_then(|b| serde_json::from_slice::<ClientManifest>(&b).ok())
        .map(|m| m.exe)
        .unwrap_or_else(|| "Valdren.exe".into())
}

/// Borra lo que sobra bajo `managed_prefixes`. Rutas del manifest con '/' rehechas con el separador nativo
/// (lección del launcher de Eldervale, 10-may-2026: comparar PathBuf con '/' contra '\' lo borraba TODO).
fn prune(dir: &Path, manifest: &ClientManifest) -> usize {
    if manifest.managed_prefixes.is_empty() {
        return 0;
    }
    let expected: HashSet<PathBuf> = manifest.files.iter().map(|f| native(dir, &f.path)).collect();
    manifest
        .managed_prefixes
        .iter()
        .map(|p| native(dir, p))
        .filter(|p| p.is_dir())
        .map(|p| prune_dir(&p, &expected))
        .sum()
}

fn prune_dir(dir: &Path, expected: &HashSet<PathBuf>) -> usize {
    let Ok(rd) = std::fs::read_dir(dir) else { return 0 };
    let mut n = 0;
    for e in rd.flatten() {
        let p = e.path();
        let Ok(t) = e.file_type() else { continue };
        if t.is_symlink() {
            continue;
        }
        if t.is_dir() {
            n += prune_dir(&p, expected);
            if std::fs::read_dir(&p).map(|mut it| it.next().is_none()).unwrap_or(false) {
                let _ = std::fs::remove_dir(&p);
            }
        } else if t.is_file() && !expected.contains(&p) && std::fs::remove_file(&p).is_ok() {
            n += 1;
        }
    }
    n
}
