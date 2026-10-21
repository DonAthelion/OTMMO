import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { estadoAccion } from "@/lib/ejecutor";

export async function GET(req: Request, { params }: { params: Promise<{ id: string }> }) {
  const { res } = await exigirApi(req, "admin");
  if (res) return res;
  const a = await estadoAccion((await params).id);
  if (!a) return NextResponse.json({ error: "No existe esa acción" }, { status: 404 });
  return NextResponse.json(a);
}
