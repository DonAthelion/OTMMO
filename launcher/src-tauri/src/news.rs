//! Noticias y estado del mundo leídos de la web de VALDREN (/novedades, MyAAC).
//! La web no tiene un JSON público: se lee el HTML de la lista (`li.novedad`) y la caja «Mundo» del lateral.
//! Si la estructura cambia, el launcher enseña «sin noticias» y sigue funcionando.
use regex::Regex;
use serde::Serialize;

use crate::manifest::{short_client, WEB_URL};

#[derive(Debug, Clone, Serialize)]
pub struct Noticia {
    pub fecha: String,     // 2026-10-22
    pub fecha_txt: String, // 22 oct 2026
    pub titulo: String,
    pub resumen: String,
    pub url: String,
}

#[derive(Debug, Clone, Serialize)]
pub struct Portada {
    pub noticias: Vec<Noticia>,
    /// None = no se pudo saber.
    pub en_linea: Option<bool>,
    pub jugadores: Option<u32>,
}

fn texto(html: &str) -> String {
    let sin_tags = Regex::new(r"<[^>]+>").unwrap().replace_all(html, "");
    sin_tags
        .replace("&amp;", "&")
        .replace("&quot;", "\"")
        .replace("&#039;", "'")
        .replace("&lt;", "<")
        .replace("&gt;", ">")
        .replace("&nbsp;", " ")
        .split_whitespace()
        .collect::<Vec<_>>()
        .join(" ")
}

pub fn parse(html: &str) -> Portada {
    let item = Regex::new(r#"(?s)<li class="novedad">(.*?)</li>"#).unwrap();
    let fecha = Regex::new(r#"(?s)<time[^>]*datetime="([^"]+)"[^>]*>(.*?)</time>"#).unwrap();
    let titulo = Regex::new(r#"(?s)class="novedad-titulo">\s*<a href="([^"]+)">(.*?)</a>"#).unwrap();
    let prosa = Regex::new(r#"(?s)class="prosa">\s*(?:<p>)?(.*?)</p>"#).unwrap();
    let noticias = item
        .captures_iter(html)
        .filter_map(|c| {
            let b = c.get(1)?.as_str();
            let f = fecha.captures(b);
            let t = titulo.captures(b)?;
            Some(Noticia {
                fecha: f.as_ref().map(|f| f[1].to_string()).unwrap_or_default(),
                fecha_txt: f.as_ref().map(|f| texto(&f[2])).unwrap_or_default(),
                url: t[1].to_string(),
                titulo: texto(&t[2]),
                resumen: prosa.captures(b).map(|p| texto(&p[1])).unwrap_or_default(),
            })
        })
        .take(6)
        .collect();
    let estado = Regex::new(r#"class="estado-mundo( es-arriba)?""#).unwrap();
    let en_linea = estado.captures(html).map(|c| c.get(1).is_some());
    let jug = Regex::new(r#"(?s)<dt>Jugadores ahora</dt>\s*<dd[^>]*>\s*(\d+)"#).unwrap();
    let jugadores = jug.captures(html).and_then(|c| c[1].parse().ok());
    Portada { noticias, en_linea, jugadores }
}

pub async fn fetch() -> Result<Portada, String> {
    let html = short_client()
        .get(format!("{WEB_URL}/novedades"))
        .send()
        .await
        .and_then(|r| r.error_for_status())
        .map_err(|e| e.to_string())?
        .text()
        .await
        .map_err(|e| e.to_string())?;
    Ok(parse(&html))
}
