# Créditos

VALDREN usa arte de terceros con licencia libre. Este archivo lo genera `scripts/importar-otsp.py`; la misma lista se publica en la portada (página «Créditos»).

## OpenTibia Sprite Pack

Sprites del [OpenTibia Sprite Pack](https://github.com/peonso/opentibia_sprite_pack), de la comunidad OpenTibia, con licencia [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Los autores no respaldan este juego.
El autor de cada sprite se dedujo comparando sus píxeles con las láminas por autor del pack (`sprites_by_author`); si no aparece, se acredita a la comunidad OpenTibia (ver AUTHORS.md del pack).

### Por autor

- **BrenoNeto**: Carcelero del Pozo (criatura 2011)
- **DawTorr**: Eco de Ceniza (criatura 2014)
- **Erick Etchebeur**: arco de fresno (objeto 60002), Zarcillo (proyectil 100)
- **Galiant**: escudo de roble (objeto 60001), Brasa que se hace ceniza (efecto 400)
- **Hunter Killer**: espada de vigia (objeto 60000)
- **la comunidad OpenTibia (ver AUTHORS.md del pack)**: Saeta de fuego (proyectil 102)
- **Landera**: Sanguijuela Gigante (criatura 2015)
- **Madarada**: tunica de ceniza (objeto 60006), barril (objeto 60008), Llamarada (efecto 401), Tierra que brota (efecto 402), Remolino de escarcha (efecto 403), Estallido arcano (efecto 404), Escarabajo del Fango (criatura 2017)
- **Nu77**: yelmo de bronce (objeto 60007)
- **Peonso**: Chispas de aturdimiento (efecto 405)
- **Shiva Shadowsong**: cetro del Pozo (objeto 60005)
- **Somni**: vara de musgo (objeto 60003), vara de escarcha (objeto 60004)
- **wesleyt10**: pila de troncos (objeto 60009)
- **Worr**: Flecha de plumas rojas (proyectil 101)

### Sprites usados

| Tipo | Id en VALDREN | Id en el pack | Nombre | Autor | Modificado |
|---|---|---|---|---|---|
| Objeto | 60000 | 1703 | espada de vigia | Hunter Killer | no |
| Objeto | 60001 | 1915 | escudo de roble | Galiant | no |
| Objeto | 60002 | 1873 | arco de fresno | Erick Etchebeur | no |
| Objeto | 60003 | 1901 | vara de musgo | Somni | no |
| Objeto | 60004 | 1900 | vara de escarcha | Somni | no |
| Objeto | 60005 | 1808 | cetro del Pozo | Shiva Shadowsong | no |
| Objeto | 60006 | 2049 | tunica de ceniza | Madarada | no |
| Objeto | 60007 | 1956 | yelmo de bronce | Nu77 | no |
| Objeto | 60008 | 1110 | barril | Madarada | no |
| Objeto | 60009 | 1140 | pila de troncos | wesleyt10 | no |
| Efecto | 400 | 13 | Brasa que se hace ceniza | Galiant | no |
| Efecto | 401 | 11 | Llamarada | Madarada | no |
| Efecto | 402 | 14 | Tierra que brota | Madarada | no |
| Efecto | 403 | 15 | Remolino de escarcha | Madarada | no |
| Efecto | 404 | 2 | Estallido arcano | Madarada | no |
| Efecto | 405 | 4 | Chispas de aturdimiento | Peonso | no |
| Proyectil | 100 | 5 | Zarcillo | Erick Etchebeur | no |
| Proyectil | 101 | 3 | Flecha de plumas rojas | Worr | no |
| Proyectil | 102 | 11 | Saeta de fuego | la comunidad OpenTibia (ver AUTHORS.md del pack) | no |
| Criatura | 2011 | 3 | Carcelero del Pozo | BrenoNeto | 3 cuadros de caminar llevados a 8 |
| Criatura | 2014 | 5 | Eco de Ceniza | DawTorr | recoloreado a gris ceniza; 3 cuadros de caminar llevados a 8 |
| Criatura | 2017 | 8 | Escarabajo del Fango | Madarada | tinte suave de barro; 3 cuadros de caminar llevados a 8 |
| Criatura | 2015 | 24 | Sanguijuela Gigante | Landera | recoloreada a pardo de barro; 3 cuadros de caminar llevados a 8 |

Conversión técnica (no cambia el arte): los cuadros del formato 10.41 se recomponen en hojas de sprites del formato 15.x, con duraciones de cuadro fijas (100 ms los efectos, 500 ms los objetos). Las criaturas del pack traen 3 cuadros de caminar y el cliente usa 8: se reparten como 1, 1, 0, 0, 2, 2, 0, 0 (eso sí cuenta como modificación y se indica en su fila, junto con el recoloreado si lo hay).

## Otros

- Tipografía Geist (Vercel), licencia SIL Open Font License 1.1 (`client/otclient/data/fonts/ttf/OFL-Geist.txt`).
