use serde::Serialize;
use thiserror::Error;

#[derive(Debug, Error)]
pub enum LauncherError {
    #[error("{0}")]
    Io(#[from] std::io::Error),
    #[error("{0}")]
    Http(#[from] reqwest::Error),
    #[error("{0}")]
    Json(#[from] serde_json::Error),
    #[error("{path} llegó dañado (sha256 distinto); se reintentará")]
    HashMismatch { path: String },
    #[error("{0}")]
    Other(String),
}

// La UI muestra el texto tal cual.
impl Serialize for LauncherError {
    fn serialize<S: serde::Serializer>(&self, ser: S) -> Result<S::Ok, S::Error> {
        ser.serialize_str(&self.to_string())
    }
}

pub type LauncherResult<T> = Result<T, LauncherError>;
