# Estado del desarrollo

Última actualización: 19-oct-2026 — **Fase 0 validada en local.**

## Fase 0 — validación técnica

| Meta | Estado | Evidencia |
|---|---|---|
| Servidor ejecutándose | ✅ | log `OT-MMO Dev server online!` (Canary 3.6.1, protocolo 15.25) |
| Base de datos | ✅ | MariaDB 11.4.13 `healthy`, esquema de Canary + migraciones de `data-canary` |
| Cliente web cargando | ✅ | OTClient WASM32 en Chrome 131 (WebGL2 por SwiftShader), `Startup done` |
| Login | ✅ | `POST /login.php` → sesión + lista de personajes; contraseña mala → errorCode 3 |
| Selección de personaje | ✅ | ventana «Select Character» con «Prueba Uno», nivel 8, mundo OT-MMO Dev |
| Creación de cuenta y personaje | ✅ | botón «Crear cuenta» del login → `server/cuentas` → entra solo al juego (probado con «Rowena Ceniza», 20-oct) |
| Entrada al mundo | ✅ | servidor: `Prueba Uno has logged in. (Protocol: 1525, Profile: current)` |
| Movimiento | ✅ | flechas del teclado; el mapa y el personaje se desplazan |
| Dos jugadores visibles | ✅ | dos pestañas (dev1 y dev2): cada uno ve al otro y su lista de batalla lo muestra |
| Movimiento sincronizado | ✅ | Uno camina 3 casillas en su pestaña y en la de Dos aparece 3 casillas a la derecha |
| Persistencia | ✅ | tras desconectar: `posx/posy/posz = 5006/5002/7` en BD (templo: 5010/4998/7); al volver a entrar aparece ahí |
| Acceso desde internet (HTTPS/WSS público) | ✅ | https://cacas.duckhosting.com.mx/ot/otclient.html → login y entrada al mundo (`Prueba Dos has logged in`) |
| Cliente descargable Windows | ⏳ | mismo código; falta compilarlo |


## Problemas encontrados y cómo se resolvieron

1. **El submódulo no compilaba en Docker** (`fatal: not a git repository`): `.git` del submódulo apunta fuera de la carpeta montada → se monta el repo completo.
2. **Canary se cae al arrancar** con datapack de solo lectura: crea `data-canary/world/custom/` → `data-canary` se monta con escritura.
3. **«Assets not installed»** con los sprites presentes: faltaba `assets.json.sha256` (está en la raíz del paquete, no en `assets/`).
4. **El reempaquetado no ocurría**: ninja no vigila los archivos de `--preload-file` → `build-web.sh` borra `bin/otclient.*` antes de enlazar.
5. **El WebSocket devolvía la página HTML**: en Caddy los `handle` corren antes que un `reverse_proxy` suelto → el WebSocket va en su propio `handle`.
6. **ERROR 73 al ingresar**: con Puerto = 7171 el cliente usa el login TCP antiguo y abre `wss://https//localhost…:7171` → usar otro puerto (7443).

## Identidad y cuentas (20-oct)
- Pantalla de carga propia, arranque automático, login y «Crear cuenta» en español, sin textos de Tibia/reCAPTCHA.
- Sin barra de Discord/YouTube, sin panel Boosted/Event Schedule, fondo oscuro provisional (falta el nombre y el arte definitivos).
- Servicio `server/cuentas`: valida email, contraseña (8-64, mayúscula, minúscula, número) y nombre (A-Z, sin acentos), crea cuenta+personaje en una transacción; máx. 3 cuentas creadas por IP y hora.
- Pendiente cosmético: botón «Sugerir» recortado; la lista de personajes aún muestra «Get Premium» y beneficios premium de Tibia.

## Pendiente antes de la Fase 1

- ✅ Ruta pública, servidores precargados y módulo de bot eliminado (19-oct).
- ✅ Login simplificado (solo email y contraseña), español por defecto y lo pegado ya no se ve en pantalla (20-oct).
- **D-SEC-1** (SHA1 en login-server) y **D-SEC-2** (cuenta `god`): ver `DECISIONS.md`.
- Revisar por qué el log dice `RETRO-PVP` con `worldType = "pvp"`.
- Apagar sistemas de Tibia real que no usaremos (fiendish/influenced, boosted creature, etc.).
- Las builds de vcpkg compilan debug + release: fijar `VCPKG_BUILD_TYPE=release` en el triplete para reducir el tiempo a la mitad.

## Rendimiento observado (prueba local, sin GPU)
Dos clientes WASM en Chrome headless con SwiftShader ocupan ~6 núcleos (proceso GPU al 600 %). Es por el render por software del servidor de pruebas; en un PC con GPU real es irrelevante. Para pruebas automáticas en esta máquina: un solo cliente a la vez.
