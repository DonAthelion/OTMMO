// OT-MMO: prefijo bajo el que se sirve el editor (base de Vite: «/» en local, «/ot-admin/editor/» detrás del panel).
// Todas las rutas absolutas que pide el navegador (sprites, /data, /api, appearances) pasan por aquí.
export const B: string = ((import.meta as unknown as { env?: { BASE_URL?: string } }).env?.BASE_URL) || '/'
