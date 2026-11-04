import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { darBaja } from "@/lib/testers";
import { ErrorJuego } from "@/lib/juego";
import { registrar } from "@/lib/registro";
import { errorApi } from "@/lib/api";

export async function DELETE(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const id = (await params).id;
  try {
    await darBaja(id);
    await registrar(actorDe(u), "tester.baja", id, null);
    return NextResponse.json({ mensaje: "Tester dado de baja." });
  } catch (e) {
    await registrar(actorDe(u), "tester.baja", id, (e as Error).message, e instanceof ErrorJuego ? "rechazado" : "error");
    return errorApi(e);
  }
}
