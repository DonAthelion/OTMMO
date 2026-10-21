import { NextResponse } from "next/server";
import { exigirApi } from "@/lib/guard";
import { ultimasAcciones } from "@/lib/registro";

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "admin");
  if (res) return res;
  return NextResponse.json({ acciones: await ultimasAcciones(200) });
}
