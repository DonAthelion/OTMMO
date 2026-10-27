import { useCallback, useEffect, useRef, useState } from "react";
import fondo from "./arte/faro-escalera.png";
import icono from "./arte/icono-32.png";
import { abrirWeb, bytes, enTauri, invoke, onProgreso, type Estado, type Plan, type Portada, type Progreso } from "./lib/api";
import { autoActualizar, type EstadoLauncher } from "./lib/autoupdate";

const WEB = "https://cacas.duckhosting.com.mx";

type Fase =
  | { k: "comprobando"; reparar: boolean }
  | { k: "descargando"; reparar: boolean; plan: Plan }
  | { k: "listo"; version: string }
  | { k: "abriendo" }
  | { k: "error"; msg: string };

export default function App() {
  const [estado, setEstado] = useState<Estado | null>(null);
  const [portada, setPortada] = useState<Portada | null | "error">(null);
  const [fase, setFase] = useState<Fase>({ k: "comprobando", reparar: false });
  const [prog, setProg] = useState<Progreso | null>(null);
  const [launcher, setLauncher] = useState<EstadoLauncher>({ k: "nada" });
  const vel = useVelocidad(prog);
  const ocupado = useRef(false);

  const sincronizar = useCallback(async (reparar: boolean) => {
    if (ocupado.current) return;
    ocupado.current = true;
    setProg(null);
    setFase({ k: "comprobando", reparar });
    try {
      const plan = await invoke<Plan>("comprobar", { reparar });
      if (plan.to_download.length > 0) {
        setFase({ k: "descargando", reparar, plan });
        setProg(null);
        await invoke("aplicar", { plan });
      }
      setFase({ k: "listo", version: plan.manifest.client_version });
      invoke<Estado>("estado").then(setEstado).catch(() => {});
    } catch (e) {
      setFase({ k: "error", msg: String(e) });
    } finally {
      ocupado.current = false;
    }
  }, []);

  useEffect(() => {
    let quitar: (() => void) | undefined;
    onProgreso(setProg).then((f) => (quitar = f));
    invoke<Estado>("estado").then(setEstado).catch(() => {});
    invoke<Portada>("portada").then(setPortada).catch(() => setPortada("error"));
    autoActualizar(setLauncher);
    sincronizar(false);
    return () => quitar?.();
  }, [sincronizar]);

  async function jugar() {
    if (fase.k !== "listo") return;
    const antes = fase;
    setFase({ k: "abriendo" });
    try {
      await invoke("jugar");
      if (enTauri) {
        const { getCurrentWindow } = await import("@tauri-apps/api/window");
        setTimeout(() => getCurrentWindow().minimize(), 900);
      }
      setTimeout(() => setFase(antes), 2400);
    } catch (e) {
      setFase({ k: "error", msg: String(e) });
    }
  }

  // Sin conexión con las actualizaciones pero con el cliente instalado: se puede abrir la versión que hay.
  async function jugarIgual() {
    try {
      await invoke("jugar");
    } catch (e) {
      setFase({ k: "error", msg: String(e) });
    }
  }

  return (
    <div className="marco">
      <Escena />
      <Barra launcher={estado?.launcher} />

      <main className="contenido">
        <header className="cabecera">
          <p className="antetitulo entra" style={{ ["--i" as string]: 0 }}>
            El Último Faro de Vigilia
          </p>
          <h1 className="titulo entra" style={{ ["--i" as string]: 1 }}>
            Valdren
          </h1>
          <p className="lema entra" style={{ ["--i" as string]: 2 }}>
            Los demás faros de la costa se apagaron. Este sigue encendido. Por ahora.
          </p>
        </header>

        <Novedades portada={portada} />
      </main>

      <AvisoLauncher e={launcher} />

      <footer className="pie entra" style={{ ["--i" as string]: 4 }}>
        <Mundo portada={portada} />
        <Progreso fase={fase} prog={prog} vel={vel} instalada={estado?.version_instalada ?? null} onJugarIgual={jugarIgual} />
        <div className="acciones">
          <div className="secundarias">
            <button className="icono-btn" onClick={() => sincronizar(true)} disabled={fase.k === "comprobando" || fase.k === "descargando"} title="Reparar archivos: vuelve a comprobar todo el cliente y baja lo que esté dañado">
              <IcoReparar />
              <span>Reparar</span>
            </button>
            <button className="icono-btn" onClick={() => invoke("abrir_carpeta")} title={estado?.carpeta ?? "Carpeta del cliente"}>
              <IcoCarpeta />
              <span>Carpeta</span>
            </button>
          </div>
          <BotonJugar fase={fase} prog={prog} onJugar={jugar} onReintentar={() => sincronizar(false)} />
        </div>
      </footer>
    </div>
  );
}

/* --- Escena: arte de PixelLab + el faro vivo (halo, llama, haz), ceniza y un paralaje mínimo con el ratón ------ */
function Escena() {
  const ref = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const el = ref.current;
    if (!el || matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    let raf = 0;
    const mover = (ev: PointerEvent) => {
      cancelAnimationFrame(raf);
      raf = requestAnimationFrame(() => {
        const x = ev.clientX / innerWidth - 0.5;
        const y = ev.clientY / innerHeight - 0.5;
        el.style.setProperty("--px", `${(-x * 10).toFixed(2)}px`);
        el.style.setProperty("--py", `${(-y * 6).toFixed(2)}px`);
      });
    };
    addEventListener("pointermove", mover);
    return () => {
      removeEventListener("pointermove", mover);
      cancelAnimationFrame(raf);
    };
  }, []);
  return (
    <div className="escena" aria-hidden="true">
      <div className="lienzo" ref={ref}>
        <img className="arte" src={fondo} alt="" draggable={false} />
        <span className="faro-halo" />
        <span className="faro-haz" />
        <span className="faro-llama" />
      </div>
      <div className="velo" />
      <div className="ceniza">
        {CENIZA.map((c, i) => (
          <span key={i} style={{ ["--x" as string]: `${c[0]}%`, ["--s" as string]: c[1], ["--d" as string]: `${c[2]}s`, ["--r" as string]: `${c[3]}s`, ["--o" as string]: c[4] }} />
        ))}
      </div>
    </div>
  );
}
// x %, tamaño, duración, retraso, opacidad: fijos, para que la ceniza no cambie entre arranques.
const CENIZA: [number, number, number, number, number][] = [
  [8, 1, 19, -3, 0.5], [17, 1, 23, -11, 0.35], [26, 2, 27, -6, 0.3], [34, 1, 21, -15, 0.45], [43, 1, 25, -2, 0.3],
  [52, 2, 29, -19, 0.25], [61, 1, 22, -8, 0.4], [69, 1, 26, -13, 0.35], [77, 2, 24, -4, 0.3], [86, 1, 20, -17, 0.45],
  [93, 1, 28, -9, 0.3], [12, 1, 30, -22, 0.25], [48, 1, 18, -12, 0.4], [73, 1, 31, -25, 0.25],
];

function Barra({ launcher }: { launcher?: string }) {
  async function ventana(accion: "minimize" | "close") {
    if (!enTauri) return;
    const { getCurrentWindow } = await import("@tauri-apps/api/window");
    getCurrentWindow()[accion]();
  }
  return (
    <div className="barra" data-tauri-drag-region>
      <div className="barra-marca" data-tauri-drag-region>
        <img src={icono} alt="" width={16} height={16} className="pixel" data-tauri-drag-region />
        <span data-tauri-drag-region>ValdrenLauncher</span>
        {launcher && <span className="cifra tenue" data-tauri-drag-region>v{launcher}</span>}
      </div>
      <nav className="barra-enlaces">
        <button onClick={() => abrirWeb(WEB)}>Web</button>
        <button onClick={() => abrirWeb(`${WEB}/novedades`)}>Novedades</button>
        <button onClick={() => abrirWeb(`${WEB}/account/create`)}>Crear cuenta</button>
      </nav>
      <div className="barra-ventana">
        <button aria-label="Minimizar" onClick={() => ventana("minimize")}>
          <svg width="10" height="10" viewBox="0 0 10 10"><path d="M1 5.5h8" stroke="currentColor" strokeWidth="1.2" /></svg>
        </button>
        <button aria-label="Cerrar" className="cerrar" onClick={() => ventana("close")}>
          <svg width="10" height="10" viewBox="0 0 10 10"><path d="M1.5 1.5l7 7M8.5 1.5l-7 7" stroke="currentColor" strokeWidth="1.2" /></svg>
        </button>
      </div>
    </div>
  );
}

function Novedades({ portada }: { portada: Portada | null | "error" }) {
  return (
    <section className="novedades entra" style={{ ["--i" as string]: 3 }} aria-labelledby="t-novedades">
      <div className="novedades-cab">
        <h2 id="t-novedades">Novedades</h2>
        <button className="enlace" onClick={() => abrirWeb(`${WEB}/novedades`)}>
          Todas <IcoFlecha />
        </button>
      </div>
      {portada === null && (
        <ol className="lista">
          {[0, 1, 2].map((i) => (
            <li key={i} className="esqueleto">
              <span className="e-fecha" />
              <span className="e-titulo" />
              <span className="e-linea" />
              <span className="e-linea corta" />
            </li>
          ))}
        </ol>
      )}
      {portada === "error" && <p className="vacio">No se pudieron cargar las novedades. El juego funciona igual; puedes leerlas en la web.</p>}
      {portada && portada !== "error" && portada.noticias.length === 0 && <p className="vacio">Todavía no hay novedades publicadas.</p>}
      {portada && portada !== "error" && portada.noticias.length > 0 && (
        <ol className="lista">
          {portada.noticias.slice(0, 3).map((n, i) => (
            <li key={n.url} className="noticia" style={{ ["--j" as string]: i }}>
              <button onClick={() => abrirWeb(n.url)}>
                <time className="cifra" dateTime={n.fecha}>{n.fecha_txt}</time>
                <span className="noticia-titulo">{n.titulo}</span>
                <span className="noticia-resumen">{n.resumen}</span>
              </button>
            </li>
          ))}
        </ol>
      )}
    </section>
  );
}

function Mundo({ portada }: { portada: Portada | null | "error" }) {
  const p = portada && portada !== "error" ? portada : null;
  const arriba = p?.en_linea === true;
  const texto = p == null ? "Consultando el mundo" : p.en_linea === null ? "Estado desconocido" : arriba ? "Mundo en línea" : "Mundo cerrado";
  return (
    <div className="mundo">
      <span className={`luz ${arriba ? "arriba" : p?.en_linea === false ? "abajo" : ""}`} aria-hidden="true" />
      <div>
        <p className="mundo-estado">{texto}</p>
        <p className="mundo-sub">
          {p?.jugadores != null ? (
            <>
              <span className="cifra">{p.jugadores}</span> {p.jugadores === 1 ? "jugador" : "jugadores"} ahora
            </>
          ) : (
            "Valdren · México"
          )}
        </p>
      </div>
    </div>
  );
}

function Progreso({ fase, prog, vel, instalada, onJugarIgual }: { fase: Fase; prog: Progreso | null; vel: number; instalada: string | null; onJugarIgual: () => void }) {
  let titulo = "";
  let detalle: React.ReactNode = null;
  let frac = 0;
  let tono = "";
  if (fase.k === "comprobando") {
    titulo = fase.reparar ? "Reparando: comprobando cada archivo" : "Comprobando el cliente";
    frac = prog && prog.phase === "comprobando" && prog.files_total ? prog.files_done / prog.files_total : 0;
    detalle = prog?.files_total ? (
      <>
        <span className="cifra">{prog.files_done.toLocaleString("es-MX")}</span> de <span className="cifra">{prog.files_total.toLocaleString("es-MX")}</span> archivos
      </>
    ) : (
      "Pidiendo el manifest al servidor"
    );
  } else if (fase.k === "descargando") {
    const instalando = !instalada;
    titulo = instalando ? "Instalando VALDREN" : fase.reparar ? "Reparando archivos" : "Actualizando";
    const total = fase.plan.total_bytes;
    const hecho = prog?.phase === "descargando" ? prog.bytes_done : 0;
    frac = total ? hecho / total : 0;
    const resta = vel > 0 ? (total - hecho) / vel : 0;
    detalle = (
      <>
        <span className="cifra">{bytes(hecho)}</span> de <span className="cifra">{bytes(total)}</span>
        {vel > 0 && (
          <>
            <span className="punto" />
            <span className="cifra">{bytes(vel)}/s</span>
            {resta > 1 && (
              <>
                <span className="punto" />
                <span className="cifra">{tiempo(resta)}</span>
              </>
            )}
          </>
        )}
      </>
    );
  } else if (fase.k === "listo" || fase.k === "abriendo") {
    titulo = "Listo para jugar";
    frac = 1;
    tono = "ok";
    detalle = (
      <>
        Cliente <span className="cifra">{fase.k === "listo" ? fase.version : instalada}</span> al día
      </>
    );
  } else {
    titulo = "No se pudo actualizar";
    tono = "error";
    detalle = (
      <>
        <span className="error-msg" title={fase.msg}>{fase.msg}</span>
        {instalada && <button className="enlace" onClick={onJugarIgual}>Jugar sin actualizar</button>}
      </>
    );
  }
  const archivo = (fase.k === "descargando" || fase.k === "comprobando") && prog?.current_file ? prog.current_file : "";
  return (
    <div className={`progreso ${tono}`} aria-live="polite">
      <div className="progreso-linea">
        <p className="progreso-titulo">{titulo}</p>
        {(fase.k === "descargando" || fase.k === "comprobando") && <p className="cifra progreso-pct">{Math.floor(frac * 100)}%</p>}
      </div>
      <div className="pista" role="progressbar" aria-valuemin={0} aria-valuemax={100} aria-valuenow={Math.round(frac * 100)}>
        <span className={`relleno ${fase.k === "comprobando" && !prog ? "indeterminado" : ""}`} style={{ transform: `scaleX(${frac})` }} />
      </div>
      <p className="progreso-detalle">{detalle}</p>
      <p className="progreso-archivo cifra" title={archivo}>{archivo || " "}</p>
    </div>
  );
}

function BotonJugar({ fase, prog, onJugar, onReintentar }: { fase: Fase; prog: Progreso | null; onJugar: () => void; onReintentar: () => void }) {
  if (fase.k === "error") {
    return (
      <button className="jugar secundario" onClick={onReintentar}>
        Reintentar
      </button>
    );
  }
  const listo = fase.k === "listo";
  let txt = "Jugar";
  let f = 0;
  if (fase.k === "comprobando") txt = fase.reparar ? "Reparando" : "Comprobando";
  if (fase.k === "descargando") {
    f = prog?.phase === "descargando" && fase.plan.total_bytes ? prog.bytes_done / fase.plan.total_bytes : 0;
    txt = fase.reparar ? "Reparando" : "Actualizando";
  }
  if (fase.k === "abriendo") txt = "Abriendo";
  // Mientras baja, el botón se llena desde la izquierda: el porcentaje exacto está en la barra de progreso.
  return (
    <button className={`jugar ${listo ? "es-listo" : ""}`} onClick={onJugar} disabled={!listo} aria-label={listo ? "Jugar a VALDREN" : txt}>
      {fase.k === "descargando" && <span className="jugar-carga" style={{ transform: `scaleX(${f})` }} />}
      <span className="jugar-txt">{txt}</span>
    </button>
  );
}

function AvisoLauncher({ e }: { e: EstadoLauncher }) {
  // Un fallo de la autoactualización no impide jugar: se avisa unos segundos y se quita.
  const [oculto, setOculto] = useState(false);
  useEffect(() => {
    if (e.k !== "error") return;
    const t = setTimeout(() => setOculto(true), 7000);
    return () => clearTimeout(t);
  }, [e.k]);
  if (e.k === "nada" || (e.k === "error" && oculto)) return null;
  return (
    <div className={`aviso ${e.k === "error" ? "es-error" : ""}`} role="status">
      {e.k === "bajando" && (
        <>
          Actualizando el launcher a <span className="cifra">{e.version}</span>
          <span className="cifra tenue">{Math.round(e.p * 100)}%</span>
        </>
      )}
      {e.k === "reiniciando" && <>Reiniciando con el launcher {e.version}</>}
      {e.k === "error" && <>No se pudo actualizar el launcher; sigue funcionando la versión actual.</>}
    </div>
  );
}

function useVelocidad(prog: Progreso | null): number {
  const muestras = useRef<[number, number][]>([]);
  const [v, setV] = useState(0);
  useEffect(() => {
    if (!prog || prog.phase !== "descargando") {
      muestras.current = [];
      setV(0);
      return;
    }
    const ahora = performance.now();
    muestras.current.push([ahora, prog.bytes_done]);
    muestras.current = muestras.current.filter(([t]) => ahora - t < 4000);
    const [t0, b0] = muestras.current[0];
    if (ahora - t0 > 600) setV(((prog.bytes_done - b0) * 1000) / (ahora - t0));
  }, [prog]);
  return v;
}

function tiempo(s: number) {
  if (s < 60) return `${Math.ceil(s)} s`;
  const m = Math.floor(s / 60);
  return `${m} min ${Math.round(s % 60)} s`;
}

const IcoReparar = () => (
  <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinecap="round" strokeLinejoin="round">
    <path d="M10.2 2.4a3.6 3.6 0 0 0-4 4.9L2 11.5 4.5 14l4.2-4.2a3.6 3.6 0 0 0 4.9-4l-2.2 2.2-2-.4-.4-2 2.2-2.2Z" />
  </svg>
);
const IcoCarpeta = () => (
  <svg width="16" height="16" viewBox="0 0 16 16" fill="none" stroke="currentColor" strokeWidth="1.4" strokeLinejoin="round">
    <path d="M1.8 4.2c0-.6.5-1 1-1h3.4l1.4 1.6h5.6c.6 0 1 .4 1 1v6.9c0 .6-.4 1-1 1H2.8c-.5 0-1-.4-1-1V4.2Z" />
  </svg>
);
const IcoFlecha = () => (
  <svg width="12" height="12" viewBox="0 0 12 12" fill="none" stroke="currentColor" strokeWidth="1.3" strokeLinecap="round">
    <path d="M3.5 8.5l5-5M4.5 3.5h4v4" />
  </svg>
);
