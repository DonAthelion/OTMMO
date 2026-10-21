"use client";
// Fallo al renderizar una sección (normalmente la BD del juego no responde).
export default function Fallo({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  return (
    <div className="max-w-xl rounded-2xl border border-danger/40 bg-danger/10 p-6">
      <h1 className="text-lg font-semibold text-fg-strong">No se pudo cargar esta sección</h1>
      <p className="mt-2 text-sm leading-relaxed text-fg">
        Lo más probable es que la base de datos del juego o el contenedor no respondan. El detalle queda en el log del panel
        {error.digest ? <> (referencia <span className="mono">{error.digest}</span>)</> : null}.
      </p>
      <button className="boton mt-4" onClick={reset}>Reintentar</button>
    </div>
  );
}
