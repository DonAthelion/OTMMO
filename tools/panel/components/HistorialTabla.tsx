import Link from "next/link";
import { fecha } from "@/components/ui";

export function HistorialTabla({ filas }: { filas: { id: number; cuenta: string; account_id: number; reason: string; banned_at: number; expired_at: number; baneado_por: string | null }[] }) {
  if (!filas.length) return <p className="text-sm text-fg-muted">Sin baneos anteriores. Aquí aparecen los baneos levantados y los caducados.</p>;
  return (
    <div className="desplazable">
      <table className="tabla">
        <thead><tr><th>Cuenta</th><th>Motivo</th><th>Desde</th><th>Terminó</th><th>Autor</th></tr></thead>
        <tbody>
          {filas.map((h) => (
            <tr key={h.id}>
              <td><Link href={`/cuentas/${h.account_id}`}>{h.cuenta}</Link></td>
              <td>{h.reason}</td>
              <td>{fecha(h.banned_at)}</td>
              <td>{fecha(h.expired_at)}</td>
              <td className="text-fg-muted">{h.baneado_por || "desconocido"}</td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );
}
