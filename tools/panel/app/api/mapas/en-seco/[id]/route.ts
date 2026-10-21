import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { leerTrabajo } from "@/lib/mapas";

export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { res } = await exigirApi(req, "mapper");
  if (res) return res;
  const r = await leerTrabajo((await params).id);
  if (!r) return NextResponse.json({ error: "No existe ese trabajo" }, { status: 404 });
  return NextResponse.json({ trabajo: r.t, log: r.log });
}
