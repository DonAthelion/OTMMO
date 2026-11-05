import { exigirPagina } from "@/lib/guard";
import { Cabecera, Aviso, Vacio, fecha } from "@/components/ui";
import { RedesConexion } from "@/components/RedesConexion";
import { cola, estados, ETIQUETA_EXTRA, ETIQUETA_ID, ETIQUETA_SECRETO, NOMBRE, PORTAL, urlVuelta, type Red } from "@/lib/redes";

export const dynamic = "force-dynamic";

// Qué pasa hoy en cada red sin la revisión de su plataforma (lo que se sabe en nov-2026; se confirma al conectar).
const NOTA: Record<Red, string> = {
  youtube: "Sube los clips por la API de YouTube. Hasta que Google apruebe la auditoría del proyecto, los vídeos quedan privados y se hacen públicos con un clic en YouTube Studio.",
  instagram: "Publica Reels en la cuenta profesional de Instagram que conectes (API de Instagram con inicio de sesión unificado). Las claves están en la app de Meta: Configuración de la app → Básica; el identificador de configuración, en el caso de uso de Instagram.",
  tiktok: "Publica por la Content Posting API. Hasta que TikTok revise la app, los vídeos salen como privados («solo yo»).",
};

const ESTADO_CLIP: Record<string, { t: string; c: string }> = {
  pendiente: { t: "Por aprobar", c: "chip chip-oro" },
  aprobado: { t: "Aprobado", c: "chip chip-ok" },
  publicado: { t: "Publicado", c: "chip chip-ok" },
  rechazado: { t: "Rechazado", c: "chip" },
  error: { t: "Error", c: "chip chip-aviso" },
};

export default async function Redes({ searchParams }: { searchParams: Promise<{ ok?: string; error?: string }> }) {
  await exigirPagina("admin");
  const q = await searchParams;
  const [lista, clips] = await Promise.all([estados(), cola()]);
  return (
    <>
      <Cabecera ceja="Comunidad" titulo="Redes" />
      {q.ok && <Aviso tono="ok">{q.ok}</Aviso>}
      {q.error && <Aviso tono="mal">{q.error}</Aviso>}
      <section className="seccion mt-6">
        <h2 className="seccion-titulo mb-2">Conexiones</h2>
        <p className="mb-6 max-w-[72ch] text-sm text-fg-muted">
          YouTube publica solo. Instagram y TikTok se suben a mano: cada clip de la cola trae el vídeo para descargar y el texto para copiar.
          Las claves y los tokens se quedan en el servidor; el secreto no vuelve a mostrarse.
        </p>
        <div className="divide-y divide-border">
          {/* ponytail: decisión del 5-nov, solo YouTube automático; Instagram y TikTok se suben a mano desde la cola.
              El código de sus conexiones queda en lib/redes.ts por si se retoman. */}
          {lista.filter((e) => e.red === "youtube").map((e) => (
            <RedesConexion key={e.red} f={{
              red: e.red, nombre: NOMBRE[e.red], portal: PORTAL[e.red], etiquetaId: ETIQUETA_ID[e.red], etiquetaSecreto: ETIQUETA_SECRETO[e.red], etiquetaExtra: ETIQUETA_EXTRA[e.red], extra: e.extra,
              vuelta: urlVuelta(e.red), tieneClaves: e.tieneClaves, clientId: e.clientId, conectado: e.conectado, cuenta: e.cuenta, nota: NOTA[e.red],
            }} />
          ))}
        </div>
      </section>
      <section className="seccion">
        <h2 className="seccion-titulo mb-4">Cola de publicación <span className="text-fg-faint">({clips.length})</span></h2>
        {clips.length === 0 ? (
          <Vacio titulo="Todavía no hay clips">
            Ulric genera cada clip con gameplay grabado para él. Cuando haya uno, aparece aquí para verlo, editar el texto, elegir redes y hora, y aprobarlo. Nada se publica sin aprobación.
          </Vacio>
        ) : (
          <div className="desplazable">
            <table className="tabla">
              <thead><tr><th>Creado</th><th>Clip</th><th>Redes</th><th>Cuándo</th><th>Estado</th></tr></thead>
              <tbody>
                {clips.map((c) => {
                  const e = ESTADO_CLIP[c.estado] || { t: c.estado, c: "chip" };
                  return (
                    <tr key={c.id}>
                      <td className="whitespace-nowrap tabular-nums">{fecha(c.creado)}</td>
                      <td><div className="font-medium text-fg-strong">{c.titulo}</div><div className="max-w-[56ch] truncate text-xs text-fg-muted">{c.texto}</div></td>
                      <td>{c.redes.split(",").filter(Boolean).map((r) => NOMBRE[r as Red] || r).join(", ") || "—"}</td>
                      <td className="tabular-nums">{c.programado ? fecha(c.programado) : "—"}</td>
                      <td><span className={e.c}>{e.t}</span></td>
                    </tr>
                  );
                })}
              </tbody>
            </table>
          </div>
        )}
      </section>
    </>
  );
}
