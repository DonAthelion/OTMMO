import { exigirPagina } from "@/lib/guard";
import { signOut } from "@/lib/auth";
import { NOMBRE_ROL } from "@/lib/roles";
import { Navegacion } from "@/components/Navegacion";

export const dynamic = "force-dynamic";

export default async function PanelLayout({ children }: { children: React.ReactNode }) {
  const u = await exigirPagina("viewer");
  async function salir() {
    "use server";
    await signOut({ redirectTo: "/login" });
  }
  const usuario = (
    <div className="min-w-0">
      <div className="truncate text-sm font-medium text-fg-strong" title={u.id}>{u.nombre || u.id}</div>
      <div className="mt-1 flex items-center gap-3 text-xs">
        <span className="text-accent-fg">{NOMBRE_ROL[u.rol]}</span>
        <form action={salir}>
          <button className="text-fg-muted underline-offset-2 hover:text-fg-strong hover:underline">Cerrar sesión</button>
        </form>
      </div>
      {u.proveedor === "local" && <div className="mt-1.5 text-[11px] leading-snug text-warn">Acceso de emergencia desde 127.0.0.1</div>}
    </div>
  );
  return (
    <div className="flex min-h-[100dvh] flex-col lg:flex-row">
      <aside className="border-b border-border bg-[var(--bg-sidebar)] lg:sticky lg:top-0 lg:flex lg:h-[100dvh] lg:w-60 lg:shrink-0 lg:flex-col lg:border-b-0 lg:border-r">
        <div className="flex items-start justify-between gap-4 px-4 pt-4 lg:block lg:px-5 lg:pt-7">
          <div className="text-[17px] font-semibold tracking-tight text-fg-strong">
            OT<span className="text-accent">·</span>MMO <span className="ml-1 font-normal text-fg-faint">admin</span>
          </div>
          <div className="text-right lg:hidden">{usuario}</div>
        </div>
        <div className="px-2 py-3 lg:mt-8 lg:flex-1 lg:px-3">
          <Navegacion rol={u.rol} />
        </div>
        <div className="hidden border-t border-border px-5 py-5 lg:block">{usuario}</div>
      </aside>
      <main className="min-w-0 flex-1 px-4 py-6 sm:px-6 lg:px-10 lg:py-9">
        <div className="mx-auto max-w-[1200px]">{children}</div>
      </main>
    </div>
  );
}
