"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";

type Rol = "viewer" | "moderador" | "mapper" | "admin";
// min «moderar»: solo administradores y moderadores (no es un nivel: un mapeador no modera)
type Item = { href: string; texto: string; min: Rol | "moderar" };
const ITEMS: Item[] = [
  { href: "/", texto: "Resumen", min: "viewer" },
  { href: "/personajes", texto: "Personajes", min: "viewer" },
  { href: "/cuentas", texto: "Cuentas", min: "viewer" },
  { href: "/baneos", texto: "Baneos", min: "viewer" },
  { href: "/testers", texto: "Testers", min: "viewer" },
  { href: "/fotos", texto: "Fotos", min: "moderar" },
  { href: "/tocadiscos", texto: "Tocadiscos", min: "moderar" },
  { href: "/equipo", texto: "Equipo", min: "viewer" },
  { href: "/botin", texto: "Botín", min: "viewer" },
  { href: "/mapas", texto: "Mapas", min: "viewer" },
  { href: "/mapas/publicar", texto: "Publicar mapa", min: "mapper" },
  { href: "/sprites", texto: "Sprites", min: "viewer" },
  { href: "/atuendos", texto: "Atuendos", min: "viewer" },
  { href: "/atuendos/anclas", texto: "Anclas", min: "viewer" },
  { href: "/dungeons", texto: "Dungeons", min: "viewer" },
  { href: "/reinicios", texto: "Reinicios", min: "viewer" },
  { href: "/anuncios", texto: "Anuncios", min: "admin" },
  { href: "/redes", texto: "Redes", min: "admin" },
  { href: "/registro", texto: "Registro", min: "admin" },
];
const NIVEL: Record<Rol, number> = { viewer: 1, moderador: 1, mapper: 2, admin: 3 };
const ve = (rol: Rol, min: Item["min"]) => (min === "moderar" ? rol === "admin" || rol === "moderador" : NIVEL[rol] >= NIVEL[min]);

export function Navegacion({ rol }: { rol: Rol }) {
  const ruta = usePathname() || "/";
  const activo = (h: string) =>
    h === "/" ? ruta === "/" : h === "/mapas" || h === "/atuendos" ? ruta === h : ruta === h || ruta.startsWith(h + "/");
  return (
    <nav aria-label="Secciones" className="flex gap-1 overflow-x-auto lg:flex-col lg:gap-0.5 lg:overflow-visible">
      {ITEMS.filter((i) => ve(rol, i.min)).map((i) => (
        <Link
          key={i.href}
          href={i.href}
          aria-current={activo(i.href) ? "page" : undefined}
          className={`whitespace-nowrap rounded-lg px-3 py-2 text-sm transition-colors duration-150 ${
            activo(i.href) ? "bg-accent-soft font-medium text-accent-fg" : "text-fg-muted hover:bg-surface-2 hover:text-fg-strong"
          }`}
        >
          {i.texto}
        </Link>
      ))}
    </nav>
  );
}
