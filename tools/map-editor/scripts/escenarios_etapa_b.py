#!/usr/bin/env python3
"""Escenarios de la prueba B2 (Etapa B, cierre de las regiones 1-2) para tools/map-editor/probar-juego.sh.

  python3 -I escenarios_etapa_b.py CARPETA_SALIDA     → region1.json, region2.json, cripta.json

Cada misión se hace por el camino de verdad: «hola» al NPC (ventana de la misión), aceptar y entregar con el opcode
111 como el cliente web, usar los objetos de «recoger» con el paquete de usar, y pedir botín con el opcode 122.
Lo único que se acorta con «!qa» es el viaje (teletransporte junto al sitio) y el combate (matar con el jugador como
autor, que cuenta igual para las misiones); los «botín» al 50 % se cubren matando de más.
"""
import json
import sys
from pathlib import Path

NPC_Z = {}


class Esc:
    def __init__(self, jugadores):
        self.j = [{"nombre": n, "sesion": s} for n, s in jugadores]
        self.p = []

    def q(self, quien, texto):
        self.p.append([quien, "decir", "!qa " + texto])
        self.espera(0.7)

    def espera(self, s):
        self.p.append(["*", "esperar", s])

    def hola(self, quien, npc):
        self.q(quien, "junto " + npc.replace(" ", "_"))
        self.espera(1.2)  # hablar demasiado seguido hace que el NPC no conteste (antiflood del servidor)
        self.p.append([quien, "decir", "hola"])
        self.espera(1.5)

    def aceptar(self, quien, npc, mid):
        self.hola(quien, npc)
        self.p.append([quien, "op", 111, f"A|{mid}"])
        self.espera(0.8)
        self.p.append([quien, "decir", "adios"])
        self.espera(1.0)

    def entregar(self, quien, npc, mid, eleccion=None):
        self.hola(quien, npc)
        self.p.append([quien, "op", 111, f"C|{mid}" + (f"|{eleccion}" if eleccion else "")])
        self.espera(0.8)
        self.p.append([quien, "decir", "adios"])
        self.espera(1.0)

    def tablon(self, quien, pos, item, mid, accion):
        self.q(quien, "junto {} {} {}".format(*pos))
        self.p.append([quien, "usar", *pos, item])
        self.espera(1)
        self.p.append([quien, "op", 111, f"{accion}|{mid}"])

    def matar(self, quien, nombre, n):
        self.q(quien, f"matar {nombre.replace(' ', '_')} {n}")
        self.espera(1.0)

    def recoger(self, quien, pos, item):
        self.q(quien, "junto {} {} {}".format(*pos))
        self.p.append([quien, "usar", *pos, item])
        self.espera(2.8)

    def ir(self, quien, pos):
        self.q(quien, "ir {} {} {}".format(*pos))
        self.espera(2.5)  # el repaso de «llegar» es cada 2 s

    def estado(self, quien, mid):
        self.q(quien, f"estado {mid}")

    def dados(self, jugadores, hasta=40):
        # Necesidad a todo; el servidor rechaza la Necesidad de lo que no es de tu clase y entonces vale la Codicia.
        # Los ids de las tiradas son globales en el servidor: se responde a todos los de 1 a «hasta» (los que no
        # existen o ya se resolvieron se ignoran). Va sin pausa (cliente_prueba.py) para entrar en los 30 s.
        for i in range(1, hasta + 1):
            for quien in jugadores:
                self.p.append([quien, "op", 122, f"N|{i}"])
                self.p.append([quien, "op", 122, f"C|{i}"])

    def json(self, **extra):
        return {"jugadores": self.j, "pasos": self.p, "pausa": 0.3, **extra}


TABLON_ALDEA, TABLON_VIGILIA = (1395, 1389, 7), (1508, 1416, 7)


def region1():
    U = "Qa Uno"      # Guardián
    T = "Qa Tres"     # Hechicero (grupo de la Fortaleza)
    e = Esc([(U, "sesion-qa-1"), (T, "sesion-qa-3")])
    e.q(U, "donde")
    # Cadena «El Último Faro» (1-5)
    e.aceptar(U, "Hermana Lys", "faro1"); e.hola(U, "Oren"); e.hola(U, "Brann"); e.entregar(U, "Brann", "faro1")
    e.aceptar(U, "Brann", "faro2"); e.hola(U, "Maren"); e.entregar(U, "Maren", "faro2")
    e.aceptar(U, "Maren", "faro3"); e.ir(U, (1390, 1388, 7)); e.entregar(U, "Aldo", "faro3")
    e.aceptar(U, "Aldo", "faro4"); e.matar(U, "Rata", 8); e.matar(U, "Serpiente", 4); e.entregar(U, "Aldo", "faro4")
    # Tablón de Vigilia (nuevo): encargo diario de las ratas
    e.tablon(U, TABLON_VIGILIA, 19236, "vig_ratas", "A"); e.matar(U, "Rata", 8); e.tablon(U, TABLON_VIGILIA, 19236, "vig_ratas", "C")
    e.estado(U, "vig_ratas")
    # «La sombra del Tuerto» (4-10)
    e.q(U, "nivel 4")
    e.aceptar(U, "Aldo", "bosque1"); e.entregar(U, "Edda", "bosque1")
    e.aceptar(U, "Edda", "bosque2"); e.matar(U, "Lobo", 10); e.entregar(U, "Edda", "bosque2")
    # Misión memorable de la región 1: «Bruma»
    e.aceptar(U, "Nela", "pia_bruma"); e.entregar(U, "Edda", "pia_bruma")
    e.aceptar(U, "Edda", "pia_rastro")
    for p in [(1231, 1405, 7), (1230, 1410, 7), (1229, 1416, 7), (1226, 1422, 7)]:
        e.recoger(U, p, 1858)
    e.matar(U, "Cazador Furtivo", 4); e.estado(U, "pia_rastro"); e.entregar(U, "Edda", "pia_rastro")
    e.aceptar(U, "Edda", "pia_jaula"); e.recoger(U, (1217, 1438, 7), 5471); e.estado(U, "pia_jaula")
    e.q(U, "contar Bruma 3")
    # que se escape: matarla y comprobar que hay que volver a soltarla
    e.q(U, "cazar Bruma 1 3"); e.espera(1); e.estado(U, "pia_jaula")
    e.recoger(U, (1217, 1438, 7), 5471); e.q(U, "contar Bruma 3")
    # camino a la Aldea a saltos: la perra tiene que seguir (si se aleja más de 7, vuelve junto a la jugadora)
    for p in [(1232, 1405, 7), (1260, 1400, 7), (1300, 1398, 7), (1345, 1392, 7), (1392, 1392, 7)]:
        e.ir(U, p); e.q(U, "contar Bruma 8")
    e.estado(U, "pia_jaula"); e.entregar(U, "Nela", "pia_jaula"); e.q(U, "contar Bruma 8")
    e.aceptar(U, "Edda", "bosque3"); e.matar(U, "Cazador Furtivo", 5); e.matar(U, "Perro Rastreador", 3); e.entregar(U, "Edda", "bosque3")
    e.q(U, "nivel 7")
    e.aceptar(U, "Edda", "bosque4")
    # Cueva: primer piso y el segundo piso nuevo por sus dos escaleras
    e.ir(U, (1244, 1363, 7)); e.ir(U, (1244, 1358, 8)); e.q(U, "donde")
    e.ir(U, (1221, 1351, 8)); e.ir(U, (1221, 1350, 8)); e.q(U, "donde")             # escalera oeste → z9
    e.q(U, "contar Contrabandista 25"); e.q(U, "contar Saqueador 25"); e.q(U, "contar Capataz_del_Muelle 40")
    e.ir(U, (1255, 1316, 9)); e.ir(U, (1254, 1321, 9)); e.q(U, "donde")               # rampa norte → z8
    e.ir(U, (1244, 1360, 8))
    e.matar(U, "Contrabandista", 6); e.matar(U, "Saqueador", 4); e.entregar(U, "Edda", "bosque4")
    e.aceptar(U, "Edda", "edda_cartas"); e.matar(U, "Contrabandista", 14); e.estado(U, "edda_cartas"); e.entregar(U, "Edda", "edda_cartas")
    # Cadena «Nueve rayos» (8-10)
    e.q(U, "nivel 8")
    e.aceptar(U, "Edda", "faro_sello"); e.hola(U, "Brann"); e.entregar(U, "Maren", "faro_sello")
    e.aceptar(U, "Maren", "faro_cajas"); e.matar(U, "Contrabandista", 12); e.matar(U, "Saqueador", 12); e.estado(U, "faro_cajas"); e.entregar(U, "Maren", "faro_cajas")
    e.aceptar(U, "Maren", "faro_farero"); e.ir(U, (1605, 1466, 7)); e.entregar(U, "Anselmo", "faro_farero")
    # Tablón de Vigilia: fardos de los contrabandistas
    e.tablon(U, TABLON_VIGILIA, 19236, "vig_fardos", "A"); e.matar(U, "Contrabandista", 12); e.tablon(U, TABLON_VIGILIA, 19236, "vig_fardos", "C")
    # «El Tuerto»: la Fortaleza de los Bandidos con un grupo de 2 (Guardián + Hechicero) y el botín a dados
    e.q(T, "nivel 9")
    e.aceptar(U, "Edda", "bosque5")
    e.q(U, "dungeon fortaleza"); e.espera(8); e.q(U, "donde"); e.q(T, "donde")
    for _ in range(6):
        e.q(U, "limpiar 60"); e.espera(4)
    e.q(U, "contar Varg_el_Tuerto 40"); e.espera(3)
    e.dados([U, T], 12); e.espera(4)
    e.q(U, "inventario"); e.q(T, "inventario")
    e.q(U, "estado bosque5")
    e.p.append([U, "decir", "!salir"]); e.p.append([T, "decir", "!salir"]); e.espera(2)
    e.entregar(U, "Edda", "bosque5", 1)
    e.q(U, "inventario")
    return e.json(final=4)


def region2():
    D = "Qa Dos"       # Druida
    C = "Qa Cuatro"    # Cazador
    K = "Qa Cinco"     # Brujo
    e = Esc([(D, "sesion-qa-2"), (C, "sesion-qa-4"), (K, "sesion-qa-5")])
    # Personaje que ya hizo la región 1: se marcan como entregadas por SQL antes (probar-juego.sh sql); aquí, 9 → 10
    e.q(D, "nivel 10")
    e.aceptar(D, "Edda", "paso1"); e.entregar(D, "Brunna", "paso1")
    e.aceptar(D, "Brunna", "paso2"); e.matar(D, "Contrabandista", 14); e.matar(D, "Saqueador", 12); e.estado(D, "paso2"); e.entregar(D, "Brunna", "paso2")
    e.aceptar(D, "Brunna", "paso3")
    for p in [(1404, 1318, 7), (1393, 1319, 7), (1381, 1320, 7), (1377, 1324, 7), (1373, 1326, 7)]:
        e.recoger(D, p, 1856)
    e.entregar(D, "Brunna", "paso3")
    e.aceptar(D, "Brunna", "paso4"); e.ir(D, (1495, 1226, 7)); e.entregar(D, "Ilse", "paso4")
    # Los Colmillos (Ilse) + Torvald, con las recompensas nuevas de nivel 13
    e.aceptar(D, "Ilse", "ilse1"); e.matar(D, "Orco", 8); e.matar(D, "Orco Lancero", 4); e.entregar(D, "Ilse", "ilse1")
    e.q(D, "nivel 12")
    e.aceptar(D, "Torvald", "torvald1"); e.matar(D, "Orco Guerrero", 20); e.estado(D, "torvald1"); e.entregar(D, "Torvald", "torvald1", 1)
    e.aceptar(D, "Ilse", "ilse2")
    for p in [(1512, 1181, 7), (1522, 1158, 7), (1536, 1109, 7), (1529, 1135, 7)]:
        e.recoger(D, p, 6793)
    e.matar(D, "Orco Guerrero", 6); e.entregar(D, "Ilse", "ilse2")
    e.q(D, "nivel 13")
    e.aceptar(D, "Ilse", "ilse3"); e.matar(D, "Chaman Orco", 12); e.estado(D, "ilse3"); e.entregar(D, "Ilse", "ilse3")
    e.q(D, "nivel 14")
    e.aceptar(D, "Ilse", "ilse4"); e.ir(D, (1536, 1110, 7)); e.matar(D, "Orco Berserker", 6); e.entregar(D, "Ilse", "ilse4", 1)
    # Hondahierro
    e.aceptar(D, "Ilse", "dun1"); e.entregar(D, "Dunmar", "dun1")
    e.aceptar(D, "Dunmar", "dun2")
    for p in [(1623, 1224, 8), (1601, 1211, 8), (1644, 1198, 8), (1640, 1196, 8), (1658, 1180, 8), (1618, 1174, 8)]:
        e.recoger(D, p, 116)
    e.entregar(D, "Dunmar", "dun2")
    # Misión memorable de la región 2: «La galería de tiza»
    e.aceptar(D, "Dunmar", "ugra1")
    for p in [(1606, 1194, 8), (1605, 1199, 8), (1603, 1205, 8), (1603, 1210, 8), (1599, 1214, 8)]:
        e.recoger(D, p, 1855)
    e.ir(D, (1590, 1217, 8)); e.q(D, "donde"); e.estado(D, "ugra1"); e.entregar(D, "Ugra", "ugra1")
    e.q(D, "nivel 15")
    e.aceptar(D, "Ugra", "ugra2")
    for p in [(1601, 1124, 10), (1606, 1123, 10), (1603, 1129, 10)]:
        e.recoger(D, p, 5480)
    e.matar(D, "Orco Berserker", 5); e.entregar(D, "Ugra", "ugra2")
    e.aceptar(D, "Ugra", "ugra3"); e.entregar(D, "Dunmar", "ugra3")
    e.aceptar(D, "Dunmar", "dun3"); e.matar(D, "Orco Minero", 10); e.matar(D, "Escarabajo de Roca", 6); e.entregar(D, "Dunmar", "dun3")
    e.aceptar(D, "Dunmar", "dun4")
    for p in [(1626, 1188, 9), (1596, 1151, 9), (1594, 1166, 9), (1651, 1202, 9), (1623, 1144, 9), (1590, 1168, 9)]:
        e.recoger(D, p, 1847)
    e.matar(D, "Golem de Piedra", 4); e.entregar(D, "Dunmar", "dun4")
    e.q(D, "nivel 16")
    e.aceptar(D, "Dunmar", "dun5"); e.ir(D, (1640, 1130, 10)); e.matar(D, "Orco Berserker", 8); e.entregar(D, "Dunmar", "dun5", 2)
    e.q(D, "nivel 17")
    e.aceptar(D, "Dunmar", "dun6")
    # Gorruk con 3 (Druida, Cazador, Brujo): 2 piezas a dados, todas de nivel 17-20
    e.q(C, "nivel 17"); e.q(K, "nivel 17")
    e.q(D, "dungeon gorruk"); e.espera(8); e.q(D, "donde"); e.q(C, "donde"); e.q(K, "donde")
    for _ in range(7):
        e.q(D, "limpiar 60"); e.espera(3); e.dados([D, C, K], 16)
    e.espera(4)
    e.q(D, "inventario"); e.q(C, "inventario"); e.q(K, "inventario")
    e.q(D, "estado dun6")
    for x in (D, C, K):
        e.p.append([x, "decir", "!salir"])
    e.espera(2)
    e.entregar(D, "Ilse", "dun6", 2)
    e.q(D, "inventario")
    return e.json(final=4)


def cripta():
    # Botín de la Cripta con las cinco clases (grupo de 4 + uno fuera): 3 piezas, de nivel 20 y de todas las clases
    J = ["Qa Uno", "Qa Dos", "Qa Tres", "Qa Cuatro"]
    e = Esc([(n, f"sesion-qa-{i}") for i, n in zip((1, 2, 3, 4), J)])
    for n in J:
        e.q(n, "nivel 20")
    e.q(J[0], "dungeon cripta"); e.espera(10)
    for _ in range(8):
        e.q(J[0], "limpiar 60"); e.espera(3); e.dados(J, 24)
    e.espera(4)
    for n in J:
        e.q(n, "inventario")
    return e.json(final=4)


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for nombre, f in (("region1", region1), ("region2", region2), ("cripta", cripta)):
        (out / f"{nombre}.json").write_text(json.dumps(f(), ensure_ascii=False, indent=0), encoding="utf-8")
        print(out / f"{nombre}.json")


def region1b():
    """Repetición de lo que falló en la primera vuelta (nodos de «recoger» y la Fortaleza), sobre el mismo servidor."""
    U, T = "Qa Uno", "Qa Tres"
    e = Esc([(U, "sesion-qa-1"), (T, "sesion-qa-3")])
    for p in [(1231, 1405, 7), (1230, 1410, 7), (1229, 1416, 7), (1226, 1422, 7)]:
        e.recoger(U, p, 1858)
    e.estado(U, "pia_rastro"); e.entregar(U, "Edda", "pia_rastro")
    e.aceptar(U, "Edda", "pia_jaula"); e.recoger(U, (1217, 1438, 7), 5471); e.estado(U, "pia_jaula")
    e.q(U, "contar Bruma 3")
    e.q(U, "cazar Bruma 1 3"); e.espera(1); e.estado(U, "pia_jaula"); e.q(U, "contar Bruma 3")
    e.recoger(U, (1217, 1438, 7), 5471); e.q(U, "contar Bruma 3")
    for p in [(1232, 1405, 7), (1260, 1400, 7), (1300, 1398, 7), (1345, 1392, 7), (1392, 1392, 7)]:
        e.ir(U, p); e.q(U, "contar Bruma 8")
    e.estado(U, "pia_jaula"); e.entregar(U, "Nela", "pia_jaula"); e.q(U, "contar Bruma 8")
    e.q(T, "nivel 9")
    e.q(U, "dungeon fortaleza"); e.espera(8)
    for _ in range(5):
        e.q(U, "limpiar 60"); e.espera(4)
    e.espera(3)
    e.dados([U, T], 12); e.espera(4)
    e.q(U, "inventario"); e.q(T, "inventario"); e.q(U, "estado bosque5")
    e.p.append([U, "decir", "!salir"]); e.p.append([T, "decir", "!salir"]); e.espera(2)
    e.entregar(U, "Edda", "bosque5", 1); e.q(U, "inventario")
    return e.json(final=4)


if __name__ == "__main__" and len(sys.argv) > 2:
    Path(sys.argv[1], "region1b.json").write_text(json.dumps(region1b(), ensure_ascii=False), encoding="utf-8")


def region1c():
    """Bruma: que se escape (herida sin autor) y al reconectar; y «El Tuerto» con la muerte de Varg contada."""
    U, T, C = "Qa Uno", "Qa Tres", "Qa Cuatro"
    e = Esc([(U, "sesion-qa-1"), (T, "sesion-qa-3"), (C, "sesion-qa-4")])
    e.q(C, "nivel 6")
    e.aceptar(C, "Edda", "pia_jaula"); e.recoger(C, (1217, 1438, 7), 5471); e.q(C, "contar Bruma 3")
    e.q(C, "herir Bruma"); e.espera(1.5); e.estado(C, "pia_jaula"); e.q(C, "contar Bruma 3")
    e.recoger(C, (1217, 1438, 7), 5471); e.q(C, "contar Bruma 3"); e.estado(C, "pia_jaula")
    e.p.append([C, "salir"]); e.espera(3); e.p.append([C, "entrar"]); e.espera(5)
    e.estado(C, "pia_jaula"); e.q(C, "contar Bruma 3")
    e.recoger(C, (1217, 1438, 7), 5471)
    for p in [(1260, 1400, 7), (1345, 1392, 7), (1392, 1392, 7)]:
        e.ir(C, p); e.q(C, "contar Bruma 8")
    e.entregar(C, "Nela", "pia_jaula"); e.q(C, "contar Bruma 8")
    e.q(U, "dungeon fortaleza"); e.espera(8)
    for _ in range(5):
        e.q(U, "limpiar 60"); e.espera(3); e.dados([U, T], 8)
    e.espera(4)
    e.q(U, "estado bosque5")
    e.p.append([U, "decir", "!salir"]); e.p.append([T, "decir", "!salir"]); e.espera(2)
    e.entregar(U, "Edda", "bosque5", 1); e.q(U, "inventario")
    return e.json(final=4)


if __name__ == "__main__" and len(sys.argv) > 2:
    Path(sys.argv[1], "region1c.json").write_text(json.dumps(region1c(), ensure_ascii=False), encoding="utf-8")
