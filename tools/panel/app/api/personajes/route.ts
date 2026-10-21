import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { buscarPersonajes } from "@/lib/juego";
import { errorApi } from "@/lib/api";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    const q = (new URL(req.url).searchParams.get("q") || "").slice(0, 60);
    return NextResponse.json({ personajes: await buscarPersonajes(q) });
  } catch (e) {
    return errorApi(e);
  }
}
