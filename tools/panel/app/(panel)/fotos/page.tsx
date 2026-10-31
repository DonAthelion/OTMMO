import Link from "next/link";
import { redirect } from "next/navigation";
import { exigirPagina } from "@/lib/guard";
import { puedeModerar } from "@/lib/roles";
import { cuentas, hayFotos, listar, ESTADOS, MOTIVOS, type Estado, type Foto } from "@/lib/fotos";
import { Cabecera, Vacio, fecha, bytes } from "@/components/ui";
import { ModerarFoto } from "@/components/ModerarFoto";

export const dynamic = "force-dynamic";

const BASE = process.env.NEXT_PUBLIC_BASE_PATH || "";
const VISTAS: { clave: string; estado: Estado; texto: string }[] = [
  { clave: "pendientes", estado: 0, texto: "Pendientes" },
  { clave: "aprobadas", estado: 1, texto: "Aprobadas" },
  { clave: "rechazadas", estado: 2, texto: "Rechazadas" },
  { clave: "borradas", estado: 3, texto: "Borradas" },
];

function Autor({ f }: { f: Foto }) {
  return (
    <span className="text-fg-muted">
      <Link href={`/personajes/${f.player_id}`} className="font-medium text-fg-strong hover:text-accent-fg hover:underline">
        {f.autor || `#${f.player_id}`}
      </Link>{" "}
      · cuenta{" "}
      <Link href={`/cuentas/${f.account_id}`} className="hover:text-accent-fg hover:underline">
        {f.cuenta || `#${f.account_id}`}
      </Link>
    </span>
  );
}

export default async function Fotos({ searchParams }: { searchParams: Promise<{ ver?: string }> }) {
  const u = await exigirPagina("viewer");
  if (!puedeModerar(u.rol)) redirect("/?sinPermiso=moderador");
  if (!(await hayFotos())) {
    return (
      <>
        <Cabecera ceja="Moderación" titulo="Fotos" />
        <Vacio titulo="Todavía no hay fotos">
          La tabla otmmo_fotos aparece cuando arranca el servicio de fotos (server/fotos) o el juego con Fotos.ACTIVAS. Los jugadores hacen la foto en el juego y llega aquí para revisarla.
        </Vacio>
      </>
    );
  }
  const { ver } = await searchParams;
  const vista = VISTAS.find((v) => v.clave === ver) || VISTAS[0];
  const [n, fotos] = await Promise.all([cuentas(), listar(vista.estado)]);
  return (
    <>
      <Cabecera ceja="Moderación" titulo="Fotos" />
      <p className="-mt-3 mb-6 max-w-[72ch] text-sm leading-relaxed text-fg-muted">
        Fotos que los jugadores hacen en el juego. Las aprobadas salen en la galería de la web y el bot las publica en #capturas; las
        pendientes ya se pueden colgar en los marcos de las casas. Al rechazar, el autor recibe una carta con el motivo y la foto deja de
        verse en su marco.
      </p>
      <nav aria-label="Estado" className="mb-6 flex flex-wrap gap-1 border-b border-border">
        {VISTAS.map((v) => (
          <Link
            key={v.clave}
            href={`/fotos?ver=${v.clave}`}
            aria-current={v.clave === vista.clave ? "page" : undefined}
            className={`-mb-px border-b-2 px-3 py-2 text-sm transition-colors ${
              v.clave === vista.clave ? "border-accent font-medium text-fg-strong" : "border-transparent text-fg-muted hover:text-fg-strong"
            }`}
          >
            {v.texto} <span className="num text-fg-faint">{n[v.estado]}</span>
          </Link>
        ))}
      </nav>

      {fotos.length === 0 ? (
        <Vacio titulo={vista.estado === 0 ? "No hay fotos esperando" : `No hay fotos ${vista.texto.toLowerCase()}`}>
          {vista.estado === 0 ? "Cuando un jugador guarde una foto en el juego aparecerá aquí, la más antigua primero." : null}
        </Vacio>
      ) : vista.estado === 0 ? (
        <ul className="grid gap-5 md:grid-cols-2 xl:grid-cols-3">
          {fotos.map((f) => (
            <li key={f.id} className="tarjeta flex flex-col gap-4 p-0">
              <a href={`${BASE}/api/fotos/imagen/${f.clave}`} target="_blank" rel="noopener" className="block overflow-hidden rounded-t-[inherit] bg-[var(--bg-inset)]" title="Abrir a tamaño completo">
                {/* eslint-disable-next-line @next/next/no-img-element */}
                <img src={`${BASE}/api/fotos/imagen/${f.clave}?v=t`} alt={f.titulo || "Foto sin título"} width={480} height={270} className="aspect-video w-full object-cover" loading="lazy" />
              </a>
              <div className="flex flex-1 flex-col gap-3 px-5 pb-5">
                <div>
                  <div className="text-[15px] font-semibold text-fg-strong">{f.titulo || <span className="font-normal italic text-fg-muted">Sin título</span>}</div>
                  <div className="mt-1 text-sm"><Autor f={f} /></div>
                  <div className="mt-1 text-xs text-fg-faint">
                    {fecha(f.creado)} · <span className="num">{f.ancho}×{f.alto}</span> · {bytes(f.bytes)} · <span className="num">{f.vivas_autor}</span> fotos del autor
                    {f.rechazadas_autor > 0 && <span className="chip chip-aviso ml-2">{f.rechazadas_autor} rechazadas</span>}
                  </div>
                </div>
                <div className="mt-auto">
                  <ModerarFoto id={f.id} estado={f.estado} titulo={f.titulo} motivos={MOTIVOS} />
                </div>
              </div>
            </li>
          ))}
        </ul>
      ) : (
        <div className="desplazable">
          <table className="tabla">
            <thead>
              <tr><th></th><th>Foto</th><th>Autor</th><th>{ESTADOS[vista.estado]}</th><th>Votos</th><th></th></tr>
            </thead>
            <tbody>
              {fotos.map((f) => (
                <tr key={f.id}>
                  <td className="w-[112px]">
                    {f.estado !== 3 ? (
                      <a href={`${BASE}/api/fotos/imagen/${f.clave}`} target="_blank" rel="noopener">
                        {/* eslint-disable-next-line @next/next/no-img-element */}
                        <img src={`${BASE}/api/fotos/imagen/${f.clave}?v=t`} alt="" width={96} height={54} className="aspect-video w-24 rounded object-cover" loading="lazy" />
                      </a>
                    ) : (
                      <span className="text-xs text-fg-faint">sin archivo</span>
                    )}
                  </td>
                  <td>
                    <div className="font-medium text-fg-strong">{f.titulo || <span className="font-normal italic text-fg-muted">Sin título</span>}</div>
                    <div className="text-xs text-fg-faint">subida {fecha(f.creado)}</div>
                  </td>
                  <td className="text-sm"><Autor f={f} /></td>
                  <td className="text-sm">
                    <div>{fecha(f.moderado)} · {f.moderador || "—"}</div>
                    {f.motivo && <div className="mt-0.5 max-w-[40ch] text-xs text-fg-muted">{f.motivo}</div>}
                  </td>
                  <td className="num">{f.votos}</td>
                  <td className="w-[260px]">{f.estado !== 3 && <ModerarFoto id={f.id} estado={f.estado} titulo={f.titulo} motivos={MOTIVOS} />}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
    </>
  );
}
