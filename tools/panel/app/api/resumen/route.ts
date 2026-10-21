import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { estadoJuego, contenedores } from "@/lib/estado";
import { resumenDb } from "@/lib/juego";
import { errorApi } from "@/lib/api";

export const dynamic = "force-dynamic";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    const [estado, db, docker] = await Promise.all([estadoJuego(), resumenDb(), contenedores()]);
    return NextResponse.json({ estado, db, contenedores: docker });
  } catch (e) {
    return errorApi(e);
  }
}
