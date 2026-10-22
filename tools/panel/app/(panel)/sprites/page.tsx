import { exigirPagina } from "@/lib/guard";
import { Cabecera } from "@/components/ui";
import { CatalogoSprites } from "@/components/CatalogoSprites";

export const dynamic = "force-dynamic";

export default async function Sprites() {
  await exigirPagina("viewer");
  return (
    <>
      <Cabecera ceja="Arte" titulo="Sprites disponibles" />
      <CatalogoSprites />
    </>
  );
}
