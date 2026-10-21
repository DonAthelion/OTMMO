// Esqueleto de la sección Equipo mientras llega la tabla.
export default function CargandoEquipo() {
  return (
    <div aria-busy="true" aria-label="Cargando equipo">
      <div className="esqueleto mb-3 h-3 w-16" />
      <div className="esqueleto mb-8 h-7 w-40" />
      <div className="esqueleto mb-6 h-10 w-full" />
      <div className="space-y-2">{Array.from({ length: 8 }, (_, i) => <div key={i} className="esqueleto h-11 w-full" />)}</div>
    </div>
  );
}
