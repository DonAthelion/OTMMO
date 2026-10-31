#!/usr/bin/env python3
"""Lleva las coordenadas de Vigilia por barrios (anclas.json de generar_vigilia_barrios.mts) a los scripts del servidor.

  python3 -I tools/map-editor/scripts/aplicar_anclas_vigilia.py ANCLAS.json RAIZ_DESTINO [--seco]

RAIZ_DESTINO es la raíz de un árbol del repo (la rama vigilia-barrios, NUNCA el checkout montado en vivo: server/scripts
se monta en producción). Cada cambio es una sustitución EXACTA que tiene que aparecer una sola vez: si el código cambió
por debajo, se detiene sin tocar nada. --seco: solo dice qué cambiaría.
Toca: dungeon.lua, pvp/arena.lua, mapa.lua (templo, tablón, talleres + coliseo nuevo), npcs/vigilia.lua (Lys, Corvo,
Gaspar, Telmo, Brunna + maestro del coliseo nuevo), heroicas/vendedor.lua, crafteo/crafteo.lua (5 estaciones),
mercado/mercado.lua y tiendas/tiendas.lua (tablón del mercado), correo/correo.lua (C.EN_MAPA: todos los buzones),
zonas.lua (Vigilia, templo, plaza, talleres → oficios, mercado, coliseo, Arrabal del Molino), viaje.lua (llegada a
Vigilia) y casas/casas.lua (C.LISTA de Vigilia regenerada; la 26 igual).
NO toca los agentes de Juncobruma y Salmuera (cenagal/plano.lua, costa/plano.lua): se quedan en la costa sur.
"""
import json, re, sys
from pathlib import Path

A = json.loads(Path(sys.argv[1]).read_text())
RAIZ = Path(sys.argv[2]).resolve()
SECO = '--seco' in sys.argv
if not (RAIZ / 'server/scripts').exists():
    sys.exit(f'{RAIZ}: no parece el repo')
if str(RAIZ) == '/root/proyectos/ot-mmo' and not SECO:
    sys.exit('Este árbol es el checkout montado EN VIVO: aplica en la rama vigilia-barrios y fusiona al publicar.')

an = A['anclas']
uno = lambda k: an[k][0]
T = A['templo']
P = lambda p: f'Position({p[0]}, {p[1]}, {p[2]})'
L = lambda p: f'{{ {p[0]}, {p[1]}, {p[2]} }}'
cambios = []


def sub(rel, viejo, nuevo, n=1):
    cambios.append((rel, viejo, nuevo, n))


# ── templo y sus NPC ─────────────────────────────────────────────────────────────────────────────────────────────
sub('server/scripts/dungeon.lua', 'Position(1512, 1397, 7)', P(T))
sub('server/scripts/pvp/arena.lua', 'Position(1512, 1397, 7)', P(T))
sub('server/scripts/mapa.lua', '{ 1512, 1397, 7, "templo"', f'{{ {T[0]}, {T[1]}, {T[2]}, "templo"')
sub('server/scripts/npcs/vigilia.lua', 'pos = Position(1512, 1389, 7)', 'pos = ' + P(uno('npc:Hermana Lys')))
sub('server/scripts/npcs/vigilia.lua', 'pos = Position(1506, 1390, 7)', 'pos = ' + P(uno('npc:Corvo')))
sub('server/scripts/heroicas/vendedor.lua', 'local POS = Position(1520, 1400, 7) -- templo de Vigilia, pared este',
    f'local POS = {P(uno("npc:vendedor_heroicas"))} -- templo de Vigilia, nave este')
# ── oficios ──────────────────────────────────────────────────────────────────────────────────────────────────────
for of, viejo in [('herreria', (1468, 1347)), ('alquimia', (1470, 1358)), ('carpinteria', (1474, 1347)), ('sastreria', (1480, 1347)), ('cocina', (1480, 1358))]:
    p = uno(f'taller_{of}:estacion:{of}')
    sub('server/scripts/crafteo/crafteo.lua', f'pos = Position({viejo[0]}, {viejo[1]}, 7)', 'pos = ' + P(p))
sub('server/scripts/npcs/vigilia.lua', 'pos = Position(1477, 1350, 7)', 'pos = ' + P(uno('npc:Telmo')))
sub('server/scripts/npcs/vigilia.lua', 'pos = Position(1486, 1352, 7)', 'pos = ' + P(uno('npc:Brunna')))
sub('server/scripts/npcs/vigilia.lua', '"Brunna, la zapadora de los Talleres"', '"Brunna, la zapadora del Barrio de los Oficios"')
sub('server/scripts/npcs/vigilia.lua', '"Telmo, el maestro de oficios de los Talleres"', '"Telmo, el maestro de oficios del Barrio de los Oficios"')
pt = uno('npc:Telmo')
sub('server/scripts/mapa.lua', '{ 1475, 1353, 7, "taller", "Talleres", "Las cinco estaciones de crafteo; Brunna, la zapadora, al lado", "Brunna" }',
    f'{{ {pt[0]}, {pt[1]}, 7, "taller", "Barrio de los Oficios", "Un taller por oficio alrededor del Patio de los Oficios; Telmo y Brunna en el patio", "Telmo" }}')
# ── establo ──────────────────────────────────────────────────────────────────────────────────────────────────────
sub('server/scripts/npcs/vigilia.lua', 'pos = Position(1452, 1406, 7)', 'pos = ' + P(uno('npc:Gaspar')))
sub('server/scripts/npcs/vigilia.lua', '-- Establo, fuera de la Puerta Oeste junto al camino', '-- Establo, a la entrada del Arrabal del Molino junto al camino')
# ── mercado ──────────────────────────────────────────────────────────────────────────────────────────────────────
tm = A['tablon_mercado']
sub('server/scripts/mercado/mercado.lua', 'local POS = Position(1504, 1417, 7) -- tablón del mercado en la Plaza del Faro',
    f'local POS = {P(tm)} -- tablón del mercado en la Plaza del Mercado')
sub('server/scripts/tiendas/tiendas.lua', 'T.CENTRO = Position(1504, 1417, 7) -- tablón del mercado de la Plaza del Faro',
    f'T.CENTRO = {P(tm)} -- tablón del mercado de la Plaza del Mercado')
sub('server/scripts/mapa.lua', '{ 1504, 1417, 7, "tablon", "Tablón del mercado"', f'{{ {tm[0]}, {tm[1]}, {tm[2]}, "tablon", "Tablón del mercado"')
# ── coliseo: marcador en el mapa y NPC nuevo (abre la ventana de la cola PvP: pvp/cola.lua) ────────────────────────
pc = uno('npc:maestro_coliseo')
sub('server/scripts/mapa.lua', '{ 1490, 1386, 7, "cueva", "Cloaca de Vigilia"',
    f'{{ {pc[0]}, {pc[1]}, 7, "portal", "Coliseo de Vigilia", "Arenas 2v2, 3v3 y 4v4: Dagna te apunta a la cola", "Dagna" }},\n\t{{ 1490, 1386, 7, "cueva", "Cloaca de Vigilia"')
NPC_COLISEO = f'''	-- Coliseo de Vigilia (Campo de Armas, al oeste del arroyo; generar_vigilia_barrios.mts): la maestra de armas abre la
	-- ventana de la cola PvP (pvp/cola.lua, opcode 133). Las partidas siguen siendo instancias (pvp/arena.lua).
	crear({{
		nombre = "Dagna", descripcion = "Dagna, la maestra del Coliseo", pos = {P(pc)},
		outfit = {{ lookType = 139, lookHead = 95, lookBody = 113, lookLegs = 95, lookFeet = 113, lookAddons = 0 }},
		voz = "¡Arena limpia y gradas llenas! Quien quiera sangre, que se apunte.",
		saludo = "Bienvenido al Coliseo, |PLAYERNAME|. ¿Quieres entrar en la {{cola}} de las {{arenas}}?",
		adios = "Que la ceniza no te ahogue.",
		responder = function(npc, player, msg, h)
			if msg:find("cola") or msg:find("arena") or msg:find("pvp") or msg:find("apunt") then
				if Pvp and Pvp.enviarEstado then
					Pvp.enviarEstado(player)
					return decir(npc, player, h, "Ahí tienes la ventana: elige modo y te aviso cuando haya rivales.")
				end
				return decir(npc, player, h, "Hoy no hay arenas abiertas.")
			end
			return false
		end,
	}}),
'''
sub('server/scripts/npcs/vigilia.lua', '	-- Tierras Altas: se crean solo si su casilla existe', NPC_COLISEO + '	-- Tierras Altas: se crean solo si su casilla existe')
# ── buzones de la Liga del Puerto (todos los del mapa) ───────────────────────────────────────────────────────────
bz = ', '.join(L(b) for b in A['buzones'])
sub('server/scripts/correo/correo.lua', 'C.EN_MAPA = { { 1528, 1414, 7 } } -- buzones que ya están en el mapa publicado',
    f'C.EN_MAPA = {{ {bz} }} -- buzones que ya están en el mapa publicado (generar_vigilia_barrios.mts)')
# ── zonas (cartel junto al minimapa) ─────────────────────────────────────────────────────────────────────────────
tr = A['templo_rect'] if 'templo_rect' in A else None
sub('server/scripts/zonas.lua', '{ 1452, 1292, 1616, 1481, 4, 7, 1, "Vigilia", "Ciudad del Último Faro", 1 },',
    '{ 1370, 1292, 1645, 1495, 4, 7, 1, "Vigilia", "Ciudad del Último Faro", 1 },')
sub('server/scripts/zonas.lua', '{ 1503, 1388, 1521, 1404, 7, 7, 3, "Templo del Último Faro", "Vigilia", 1 },',
    '{ 1500, 1380, 1524, 1401, 7, 7, 3, "Templo del Último Faro", "Vigilia", 1 },')
sub('server/scripts/zonas.lua', '{ 1501, 1405, 1525, 1419, 7, 7, 3, "Plaza del Faro", "Vigilia", 1 },',
    '{ 1500, 1402, 1524, 1421, 7, 7, 3, "Plaza del Faro", "Vigilia", 1 },\n'
    '\t{ 1515, 1426, 1537, 1452, 7, 7, 3, "Mercado", "Vigilia · tablón del mercado", 1 },\n'
    '\t{ 1372, 1318, 1414, 1356, 6, 7, 3, "Coliseo de Vigilia", "Campo de Armas · arenas PvP", 1 },')
sub('server/scripts/zonas.lua', '{ 1466, 1344, 1484, 1362, 7, 7, 3, "Talleres", "Vigilia · estaciones de crafteo", 1 },',
    '{ 1427, 1336, 1500, 1365, 7, 7, 2, "Barrio de los Oficios", "Vigilia · un taller por oficio", 1 },')
sub('server/scripts/zonas.lua', '{ 1355, 1370, 1445, 1420, 7, 7, 2, "Aldea del Molino", "Pueblo del Camino del Molino", 1 },',
    '{ 1355, 1370, 1445, 1420, 7, 7, 2, "Arrabal del Molino", "Vigilia · Camino del Molino", 1 },\n'
    '\t{ 1378, 1402, 1414, 1480, 7, 7, 2, "Arrabal del Molino", "Vigilia", 1 },')
sub('server/scripts/viaje.lua', 'area = { 1452, 1292, 1622, 1481, 4, 7 }', 'area = { 1370, 1292, 1645, 1495, 4, 7 }')

# ── casas que se alquilan (C.LISTA): las de Vigilia se regeneran; 26 (Popo), 33 y 37 (La Orilla) y los pueblos igual ─
nuevas = A['casas_nuevas']
def barrio(c):
    x, y, z = c['entrada']
    if z == 6: return 'Ciudad Alta'
    if x < 1414: return 'Arrabal del Molino'
    if y < 1366: return 'Barrio de los Oficios'
    if y >= 1440: return 'La Ribera'
    if x < 1466: return 'Poniente'
    return 'Centro'
r5 = lambda v: int(5 * round(v / 5))
abiertas = [c for c in nuevas if c['noble']]
por = {}
for c in nuevas:
    if not c['noble']: por.setdefault(barrio(c), []).append(c)
for b, l in sorted(por.items()):
    l.sort(key=lambda c: -c['tamano']); abiertas += l[:2]       # las 2 mayores de cada barrio
lineas = []
for c in abiertas:
    noble = c['noble']
    alq = r5(c['tamano'] * 4 * (1.5 if noble else 1))
    lineas.append(f'\t{{ id = {c["id"]}, ciudad = "Vigilia", barrio = "{barrio(c)}", tamano = {c["tamano"]}, alquiler = {alq}{", portador = true" if noble or c["tamano"] >= 70 else ""} }},')
casas = (RAIZ / 'server/scripts/casas/casas.lua').read_text()
m = re.search(r'C\.LISTA = \{\n(.*?)\n\}', casas, re.S)
viejas = m.group(1).split('\n')
quedan = [l for l in viejas if re.search(r'id = (26|33|37|5[6-9]|6[0-4]),', l)]
# la Aldea del Molino pasa a ser barrio de Vigilia (decisión 9 del usuario)
quedan = [re.sub(r'ciudad = "Aldea del Molino", barrio = "[^"]*"', 'ciudad = "Vigilia", barrio = "Arrabal del Molino"', l) for l in quedan]
nueva_lista = 'C.LISTA = {\n' + '\n'.join(lineas + quedan) + '\n}'
sub('server/scripts/casas/casas.lua', m.group(0), nueva_lista)

# ── aplicar (todo o nada) ────────────────────────────────────────────────────────────────────────────────────────
textos = {}
for rel, viejo, nuevo, n in cambios:
    t = textos.get(rel) or (RAIZ / rel).read_text()
    c = t.count(viejo)
    if c != n:
        sys.exit(f'{rel}: «{viejo[:70]}» aparece {c} veces (esperado {n}); no se toca nada')
    textos[rel] = t.replace(viejo, nuevo)
for rel, t in textos.items():
    print(('[seco] ' if SECO else '') + f'{rel}: {sum(1 for c in cambios if c[0] == rel)} cambios')
    if not SECO:
        (RAIZ / rel).write_text(t)
print(f'{len(cambios)} sustituciones en {len(textos)} archivos; casas abiertas en Vigilia: {len(lineas)} nuevas + {len(quedan)} que se conservan')
