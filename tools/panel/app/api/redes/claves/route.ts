import { NextResponse } from "next/server";
import { exigirApi, actorDe } from "@/lib/guard";
import { errorApi } from "@/lib/api";
import { esRed, guardarClaves } from "@/lib/redes";
import { registrar } from "@/lib/registro";

// Guarda el ID y el secreto de la app de desarrollador de una red (solo admin). El secreto nunca vuelve al navegador.
export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "admin");
  if (res) return res;
  const b = await req.json().catch(() => null);
  const red = String(b?.red || ""), id = String(b?.clientId || "").trim(), secreto = String(b?.clientSecret || "").trim();
  if (!esRed(red)) return NextResponse.json({ error: "Red desconocida" }, { status: 400 });
  if (!id || !secreto || id.length > 255 || secreto.length > 255 || /\s/.test(id + secreto))
    return NextResponse.json({ error: "Pega el ID y el secreto completos, sin espacios." }, { status: 400 });
  try {
    await guardarClaves(red, id, secreto);
    await registrar(actorDe(u), "redes.claves", red, { clientId: id });
    return NextResponse.json({ ok: true, mensaje: "Claves guardadas. Ahora pulsa Conectar." });
  } catch (e) {
    return errorApi(e);
  }
}
