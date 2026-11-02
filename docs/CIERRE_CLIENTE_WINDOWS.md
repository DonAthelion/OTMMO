# Windows: cierre al iniciar el cliente — 2-nov-2026

El launcher creaba el proceso, pero Valdren.exe terminaba antes de mostrar el login. El jugador confirmó el mismo resultado al ejecutarlo directamente. Código de salida -1073740940 (0xC0000374, STATUS_HEAP_CORRUPTION); Windows registró ntdll.dll como módulo detector.

## Evidencia de la captura del jugador

ProcDump capturó la excepción 0xC0000374. El análisis local de los streams del minidump y de las tablas AMD64 de desenrollado sitúa el cierre durante la liberación de un std::string al procesar una excepción LuaJIT/Win64. En memoria se conserva el error:

```
C++ call failed: unable to open file '/data/version-cliente.txt': not found
/game_admin/game_admin.lua:996: in function 'onInit'
/modulelib/controller.lua:184: in function 'init'
/game_admin/game_admin.otmod:8:[@onLoad]:1: in main chunk
```

El archivo no estaba en el manifest publicado 2026.10.31-b13710c: lo genera build-web.sh para la web, pero Windows no lo generaba. game_admin lo leía con pcall durante la carga inicial. El pcall no impidió el fallo nativo observado. El aviso de catalog-sound.json aparece también en arranques exitosos y no es el error identificado en la captura.

## Corrección

Commit del cliente 7d0aa7be5: comprobar fileExists antes de leer el sello opcional y conservar el texto alternativo cuando falta; generar el sello en el workflow de Windows. No se recompila C++ ni se modifica el fondo.

Verificación: luac -p, git diff --check y lua tests/lua/admin_build_stamp_test.lua aprobados. La regresión ejecuta el onInit real con la construcción de UI aislada y verifica que no se llama a la lectura nativa cuando falta el archivo; también verifica el sello presente. El paquete corregido alcanza Startup done bajo Wine64, sin el sello.

La prueba Wine anterior también arrancaba con el paquete antiguo: no reproducía el comportamiento de liberación de memoria de Windows. Sigue pendiente confirmar la corrección en el PC afectado. El manejo nativo de excepciones LuaJIT/C++ requiere una investigación separada si hay más cierres; esta corrección evita el disparador observado, sin afirmar corregir todo el mecanismo nativo.

Las capturas y scripts de diagnóstico permanecen en /tmp/valdren-crash-analisis, fuera de git; contienen memoria del proceso y no se publican.

## Publicación

Publicado el cliente `2026.11.02-7d0aa7b`, run 41365608576 aprobado. Validación en seco: 9.327 archivos, únicamente tres objetos nuevos (Lua del panel, sello y VERSION.txt). Se conservaron todos los demás objetos. Manifest servido confirmado por el publicador, y hashes de los tres objetos verificados. No se reinició el mundo ni se cambió el launcher. Confirmación final pendiente en el Windows del jugador.

## Confirmación del jugador y restauración del fondo

El jugador confirmó que el cliente abrió con 2026.11.02-7d0aa7b. Quedó visible el fondo sencillo porque `faro.lua` tenía una exclusión explícita de todas las plataformas excepto browser desde el 30-oct. La escena nocturna existente se reactiva para escritorio.

Antes de reactivarla se protegió otra lectura opcional: `/reducir-movimiento.txt` solo se escribe en el navegador. Tanto el fondo de reserva como faro.lua comprueban ahora existencia antes de leer; se conserva la preferencia `login-faro-quieto`. No se alteran los assets ni los recortes: las tiras de nubes/olas tienen 1248 px y sus recortes máximos terminan en 895 px.

Pruebas: `lua tests/lua/login_background_test.lua` verifica que el módulo carga en Windows y que la ausencia de la preferencia web no llega a lectura nativa; también verifica la preferencia guardada y los valores web 0/1. La regresión de game_admin sigue aprobada.

Fondo restaurado en commit del cliente `c5588319d`. Prueba visual bajo Wine64: login con escena del faro visible y proceso vivo a los 45 segundos; captura `/tmp/valdren-diagnostico/login-fondo-restaurado.png`. Sigue pendiente confirmar el fondo en el Windows real del jugador.

Publicado el fondo: cliente `2026.11.02-c558831`, run 41366937149 aprobado. 9.327 archivos y cuatro objetos nuevos; los dos Lua publicados coinciden con el código probado y sus hashes. Sin cambios del ejecutable ni reinicio del mundo.
