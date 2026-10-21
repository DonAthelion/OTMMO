import { NextResponse } from "next/server";
import { estadoJuego } from "./estado";

/**
 * Las acciones que reinician el juego exigen: (1) escribir la palabra de confirmación y (2) que la lista de conectados
 * que vio la persona sea la lista REAL de este momento (consulta fresca al protocolo de estado). Si alguien entró o
 * salió entretanto, se rechaza con la lista nueva para que vuelva a confirmar.
 */
export async function comprobarConfirmacion(
  cuerpo: { confirmacion?: string; conectadosVistos?: string[] },
  palabra: string,
): Promise<{ res?: NextResponse; conectados: string[] }> {
  if ((cuerpo.confirmacion || "").trim().toUpperCase() !== palabra)
    return { res: NextResponse.json({ error: `Escribe ${palabra} para confirmar` }, { status: 400 }), conectados: [] };
  const e = await estadoJuego({ fresco: true });
  if (!e.ok)
    return { res: NextResponse.json({ error: "El servidor no responde al protocolo de estado: no se puede confirmar quién está conectado" }, { status: 503 }), conectados: [] };
  const reales = e.jugadores.map((j) => j.nombre).sort();
  const vistos = [...(cuerpo.conectadosVistos || [])].map(String).sort();
  if (reales.join("\n") !== vistos.join("\n"))
    return {
      res: NextResponse.json({ error: "La lista de conectados cambió desde que la viste. Revísala y confirma otra vez.", conectados: reales }, { status: 409 }),
      conectados: reales,
    };
  return { conectados: reales };
}
