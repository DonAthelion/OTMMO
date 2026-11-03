import { exigirPagina } from "@/lib/guard";
import { puede } from "@/lib/roles";
import { Cabecera } from "@/components/ui";
import { EditorAnclas } from "@/components/EditorAnclas";

export const dynamic = "force-dynamic";

export default async function Anclas() {
  const u = await exigirPagina("viewer");
  return (
    <>
      <Cabecera ceja="Pixel Studio" titulo="Anclas de sombreros" />
      <EditorAnclas puedeGuardar={puede(u.rol, "mapper")} />
    </>
  );
}
