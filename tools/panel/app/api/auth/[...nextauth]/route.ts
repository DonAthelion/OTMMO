import { NextRequest } from "next/server";
import { handlers } from "@/lib/auth";

// Next entrega la ruta SIN el basePath (/api/auth/...), pero Auth.js está configurado con basePath
// /ot-admin/api/auth (para que sus enlaces y el redirect_uri lleven el prefijo). Se lo devolvemos aquí.
const BASE = process.env.PANEL_BASE_PATH || "";

function conBase(req: NextRequest): NextRequest {
  if (!BASE) return req;
  const url = new URL(req.url);
  if (url.pathname.startsWith(BASE + "/")) return req;
  url.pathname = BASE + url.pathname;
  return new NextRequest(url, req);
}

export const GET = (req: NextRequest) => handlers.GET(conBase(req));
export const POST = (req: NextRequest) => handlers.POST(conBase(req));
