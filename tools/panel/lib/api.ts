import { NextResponse } from "next/server";
import { ErrorJuego } from "./juego";

export function errorApi(e: unknown) {
  if (e instanceof ErrorJuego) return NextResponse.json({ error: e.message }, { status: e.status });
  console.error("[api]", e);
  return NextResponse.json({ error: "Error interno: " + ((e as Error).message || "desconocido") }, { status: 500 });
}
