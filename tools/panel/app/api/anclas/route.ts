import { readdir, readFile, rename, writeFile } from "node:fs/promises";
import path from "node:path";
import { NextResponse } from "next/server";
import { actorDe, exigirApi } from "@/lib/guard";
import { RAIZ } from "@/lib/ejecutor";
import { registrar } from "@/lib/registro";

// Pixel Studio, paso 2: editor de anclas de sombreros.
// Lee las capas arte/<grupo>/fuente/sombreros/<V>.json ({"0N": [[dx, dy, r, g, b], ...]}, r = -1 borra) y los ajustes
// arte/anclas/<grupo>-<V>.json; guarda SOLO en arte/anclas (en el contenedor es el único trozo de arte/ con escritura).
// Rehacer el atuendo (rehacer.sh + anadir-criaturas.py) sigue siendo manual: el panel no toca cliente ni servidor.
const ARTE = path.join(RAIZ, "arte");
const ANCLAS = path.join(ARTE, "anclas");
const ID = /^[a-z0-9_-]{1,32}\/[A-Za-z0-9_-]{1,32}$/;
const CLAVE = /^[01]-z[01]-[NESO]-[0-8]$/;
const MAX = 16; // ningún ajuste razonable mueve un sombrero más de media casilla

async function capas() {
  const out: { id: string; enUso: boolean; pixeles: Record<string, number[][]>; ajustes: Record<string, [number, number]> }[] = [];
  for (const g of (await readdir(ARTE, { withFileTypes: true })).filter((d) => d.isDirectory()).map((d) => d.name).sort()) {
    const dir = path.join(ARTE, g, "fuente", "sombreros");
    let archivos: string[] = [];
    try { archivos = (await readdir(dir)).filter((f) => f.endsWith(".json")).sort(); } catch { continue; }
    // Variante en uso = la de por defecto en rehacer.sh: SOMBRERO="${SOMBRERO:-T4}"
    let enUso = "";
    try { enUso = (await readFile(path.join(ARTE, g, "fuente", "rehacer.sh"), "utf8")).match(/SOMBRERO:-([A-Za-z0-9_-]+)\}/)?.[1] || ""; } catch {}
    for (const f of archivos) {
      const id = `${g}/${f.slice(0, -5)}`;
      if (!ID.test(id)) continue;
      const pixeles = JSON.parse(await readFile(path.join(dir, f), "utf8"));
      let ajustes = {};
      try { ajustes = JSON.parse(await readFile(path.join(ANCLAS, `${id.replace("/", "-")}.json`), "utf8")).ajustes || {}; } catch {}
      out.push({ id, enUso: f.slice(0, -5) === enUso, pixeles, ajustes });
    }
  }
  return out;
}

export async function GET(req: Request) {
  const { res } = await exigirApi(req, "viewer");
  if (res) return res;
  try {
    return NextResponse.json({ capas: await capas() }, { headers: { "Cache-Control": "no-store" } });
  } catch (e) {
    return NextResponse.json({ error: (e as Error).message }, { status: 500 });
  }
}

export async function POST(req: Request) {
  const { u, res } = await exigirApi(req, "mapper");
  if (res) return res;
  const cuerpo = await req.json().catch(() => null);
  const id = cuerpo?.capa;
  const entrada = cuerpo?.ajustes;
  if (typeof id !== "string" || !ID.test(id) || !entrada || typeof entrada !== "object")
    return NextResponse.json({ error: "Petición no válida" }, { status: 400 });
  const ajustes: Record<string, [number, number]> = {};
  for (const k of Object.keys(entrada).sort()) {
    const v = entrada[k];
    if (!CLAVE.test(k) || !Array.isArray(v) || v.length !== 2 || !v.every((n) => Number.isInteger(n) && Math.abs(n) <= MAX))
      return NextResponse.json({ error: `Ajuste no válido: ${k}` }, { status: 400 });
    if (v[0] || v[1]) ajustes[k] = [v[0], v[1]];
  }
  const [g, variante] = id.split("/");
  try {
    await readFile(path.join(ARTE, g, "fuente", "sombreros", `${variante}.json`)); // la capa tiene que existir
  } catch {
    return NextResponse.json({ error: "No existe esa capa" }, { status: 404 });
  }
  const destino = path.join(ANCLAS, `${g}-${variante}.json`);
  const tmp = `${destino}.${process.pid}.tmp`;
  await writeFile(tmp, JSON.stringify({ capa: id, ajustes }, null, 1) + "\n");
  await rename(tmp, destino);
  await registrar(actorDe(u), "anclas.guardar", id, { cambios: Object.keys(ajustes).length });
  return NextResponse.json({ ok: true, cambios: Object.keys(ajustes).length });
}
