//! Manifest del cliente de Windows (lo escribe scripts/publicar-windows.sh del repo ot-mmo).
//! Mismo formato que el launcher de Eldervale: cada archivo con su sha256, tamaño y url; `managed_prefixes` son las
//! carpetas que el launcher posee al 100 % (lo que sobre ahí se borra tras actualizar).
use serde::{Deserialize, Serialize};

/// Raíz servida por el Caddy compartido: /srv/skymp-updates/valdren → https://valdren-online.com/descargas/ (y, para launchers viejos, cacas…/skymp/valdren/)
pub const BASE_URL: &str = "https://valdren-online.com/descargas";
pub const MANIFEST_URL: &str = "https://valdren-online.com/descargas/manifest.json";
/// Web de VALDREN (MyAAC). Las noticias salen de /novedades.
pub const WEB_URL: &str = "https://valdren-online.com";

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct ManifestFile {
    pub path: String,
    pub sha256: String,
    pub size: u64,
    pub url: String,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct ClientManifest {
    pub client_version: String,
    pub released_at: String,
    /// Ejecutable a lanzar, relativo a la carpeta del cliente.
    #[serde(default = "exe_por_defecto")]
    pub exe: String,
    #[serde(default)]
    pub files: Vec<ManifestFile>,
    #[serde(default)]
    pub managed_prefixes: Vec<String>,
}

fn exe_por_defecto() -> String {
    "Valdren.exe".into()
}

pub fn short_client() -> reqwest::Client {
    reqwest::Client::builder()
        .connect_timeout(std::time::Duration::from_secs(10))
        .timeout(std::time::Duration::from_secs(30))
        .user_agent(concat!("ValdrenLauncher/", env!("CARGO_PKG_VERSION")))
        .build()
        .unwrap_or_default()
}

pub async fn fetch_manifest() -> Result<ClientManifest, reqwest::Error> {
    // ?t= evita cachés intermedias: el manifest es lo único que cambia de contenido en la misma url.
    let url = format!("{MANIFEST_URL}?t={}", std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs()).unwrap_or(0));
    short_client().get(url).send().await?.error_for_status()?.json::<ClientManifest>().await
}

pub fn absolute_url(url: &str) -> String {
    if url.starts_with("http") {
        url.to_string()
    } else {
        format!("{BASE_URL}/{}", url.trim_start_matches('/'))
    }
}
