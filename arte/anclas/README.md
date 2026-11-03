# Anclas de accesorios (Pixel Studio, paso 2)

Los escribe el editor de `/ot-admin/atuendos/anclas` (rol mapeador o admin). Un archivo por capa de sombrero:
`<grupo>-<variante>.json` (p. ej. `bardo-T4.json` para `arte/bardo/fuente/sombreros/T4.json`).

```json
{ "capa": "bardo/T4", "ajustes": { "0-z0-S-3": [1, -1] } }
```

Clave `<fila>-z<z>-<dir>-<cuadro>`: fila 0 hombre / 1 mujer, z 0 a pie / 1 montado, dir N E S O, cuadro 0 reposo y
1-8 caminar. Valor `[dx, dy]` que se SUMA al ancla calculada de la máscara; solo se guardan los distintos de cero.
`capa_sombrero.py` los aplica al rehacer (`arte/bardo/fuente/rehacer.sh`, `arte/gunslinger/fuente/rehacer.sh`).
