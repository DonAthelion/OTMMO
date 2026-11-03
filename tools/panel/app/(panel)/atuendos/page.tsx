import { exigirPagina } from "@/lib/guard";
import { Cabecera } from "@/components/ui";
import { VisorAtuendos } from "@/components/VisorAtuendos";

export const dynamic = "force-dynamic";

export default async function Atuendos() {
  await exigirPagina("viewer");
  return (
    <>
      <Cabecera ceja="Pixel Studio" titulo="Atuendos" />
      <VisorAtuendos />
    </>
  );
}
