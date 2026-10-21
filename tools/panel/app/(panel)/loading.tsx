// Esqueleto mientras el servidor consulta la BD y el protocolo de estado.
export default function Cargando() {
  return (
    <div aria-busy="true" aria-label="Cargando">
      <div className="esqueleto mb-3 h-3 w-24" />
      <div className="esqueleto mb-8 h-7 w-56" />
      <div className="esqueleto mb-10 h-24 w-full" />
      <div className="grid gap-10 lg:grid-cols-2">
        <div className="space-y-3">{[0, 1, 2, 3].map((i) => <div key={i} className="esqueleto h-9 w-full" />)}</div>
        <div className="space-y-3">{[0, 1, 2, 3].map((i) => <div key={i} className="esqueleto h-9 w-full" />)}</div>
      </div>
    </div>
  );
}
