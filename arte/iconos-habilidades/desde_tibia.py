"""Íconos de habilidad a partir del arte REAL de Tibia que ya trae el cliente (pedido del usuario:
«que parezcan más Tibia»). Toma de spell-icons-32x32.png / spell-icons-20x20.png el ícono de Tibia que mejor
encaja con cada habilidad y arma las tiras otmmo-32x32 / otmmo-20x20 (orden = clientId en spells.lua).
build.py (arte propio) queda como alternativa. Elección: ELEGIDOS (clientId de Tibia)."""
from pathlib import Path
from PIL import Image

AQUI = Path(__file__).resolve().parent
SP = AQUI.parent.parent / "client/otclient/data/images/game/spells"
ELEGIDOS = [  # (nuestra habilidad, hechizo de Tibia, clientId de Tibia)
    ("Golpe Aturdidor", "Brutal Strike", 22),
    ("Provocación", "Challenge", 96),
    ("Muro de Escudos", "Protector", 121),
    ("Curación Directa", "Heal Friend", 7),
    ("Regeneración", "Intense Recovery", 15),
    ("Raíces", "Wrath of Nature", 47),
    ("Proyectil Arcano", "Energy Strike", 28),
    ("Nova de Hielo", "Eternal Winter", 49),
    ("Escudo Arcano", "Magic Shield", 123),
    ("Disparo Certero", "Conjure Arrow", 105),
    ("Lluvia de Flechas", "Conjure Explosive Arrow", 108),
    ("Llamar al Lobo", "Summon Creature", 117),
    # habilidades propias de las ramas de talentos (clientId 12-21 = hechizos 201-210; tools/talentos/*.json «icono»)
    ("Golpe de Escudo", "firma de Protector", 125),
    ("Tajo Sangriento", "firma de Verdugo", 17),
    ("Orden de Caza", "firma de Bestias", 175),
    ("Tiro Tensado", "firma de Puntería", 120),
    ("Floración", "firma de Sanación", 57),
    ("Corteza Protectora", "firma de Amparo", 104),
    ("Furia del Cielo", "firma de Tormenta", 51),
    ("Bola de Fuego", "firma de Fuego", 27),
    ("Lanza de Escarcha", "firma de Hielo", 159),
    ("Descarga Arcana", "firma de Arcano", 40),
    ("Crear Flechas", "Conjure Poisoned Arrow", 103),  # clientId 22
]

# Íconos propios (no hay equivalente en Tibia), detrás de los de ELEGIDOS: (habilidad, archivo con {tam})
PROPIOS = [
    ("Montar", AQUI.parent / "icono-montar" / "montar-{tam}.png"),  # clientId 23
]

# Detrás de los propios (para no mover los clientId de arriba): el Brujo (22-oct), clientId 24-32.
BRUJO = [
    ("Saeta de Ceniza", "Death Strike", 36),        # 24
    ("Marca de Ceniza", "maldición", 29),           # 25
    ("Beber Aliento", "Life Drain", 56),            # 26
    ("Tributo Gris", "sangre por maná", 54),        # 27
    ("Llamar al Tizón", "invocar fuego", 26),       # 28
    ("Visión del Pozo", "miedo", 147),              # 29
    ("Peste Gris", "firma de Marchitez", 46),       # 30
    ("Llamar al Carcelero", "firma de Vínculo", 149),  # 31
    ("Erupción del Pozo", "firma de Brasa", 50),    # 32
]

# Detrás del Brujo: tanda del 23-oct (Guardián, Cazador, Centinela, Trampero), clientId 33-58. Las de rama usan el
# mismo ícono que su cuadro en tools/talentos/*.json.
NUEVOS = [
    ("Grito de Guerra", "grito", 20),                 # 33
    ("Embestida", "carga", 101),                      # 34
    ("Interponerse", "escudo al aliado", 106),        # 35
    ("Gran Golpe Aturdidor", "golpe", 23),            # 36
    ("Cadena", "arrastre", 18),                       # 37
    ("Pisotón", "suelo", 24),                         # 38
    ("Desafío", "desafío", 111),                      # 39
    ("Remolino de Cadenas", "remolino", 19),          # 40
    ("Último Bastión", "escudo", 122),                # 41
    ("Salto Atrás", "carrera", 100),                  # 42
    ("Marca del Cazador", "marca", 146),              # 43
    ("Disparo Conmocionante", "flecha", 137),         # 44
    ("Gran Disparo Certero", "flecha brillante", 139),  # 45
    ("Disparo Múltiple", "flechas", 141),             # 46
    ("Flecha Envenenada", "flecha verde", 99),        # 47
    ("Ojo de Halcón", "ojo", 113),                    # 48
    ("Andanada", "ráfaga", 104),                      # 49
    ("Flecha del Último Faro", "linterna", 114),      # 50
    ("Escudo Lanzado", "firma de Centinela", 157),    # 51
    ("Trampa de Cepo", "firma de Trampero", 153),     # 52
    ("Muro de Contención", "Centinela fila 4", 110),  # 53
    ("Grilletes", "Centinela fila 5", 154),           # 54
    ("Zona Prohibida", "Centinela fila 7", 169),      # 55
    ("Trampa Explosiva", "Trampero fila 4", 126),     # 56
    ("Red", "Trampero fila 5", 167),                  # 57
    ("Campo de Trampas", "Trampero fila 7", 183),     # 58
]

# Tanda 2 del 23-oct (Druida, Brujo, Hechicero, Prisa, ramas mágicas, Salva Implacable), clientId 59-130. Las de rama
# usan el ícono de su cuadro en tools/talentos/*.json.
TANDA2 = [
    ('Alimento Silvestre', 98),  # 59
    ('Semilla de Vida', 164),  # 60
    ('Círculo de Sanación', 184),  # 61 (Mass Spirit Mend: el 8 ya es Rocío, del árbol)
    ('Purificar', 9),  # 62
    ('Gran Curación', 1),  # 63
    ('Enlace Vital', 162),  # 64
    ('Brote', 161),  # 65
    ('Revivir', 59),  # 66
    ('Arboleda', 149),  # 67
    ('Escudo de Savia', 133),  # 68
    ('Renacer', 107),  # 69
    ('Bendición del Bosque', 125),  # 70
    ('Maldición de Debilidad', 110),  # 71
    ('Miedo', 178),  # 72
    ('Ceniza Contagiosa', 57),  # 73
    ('Gran Saeta de Ceniza', 157),  # 74
    ('Pacto de Sangre', 95),  # 75
    ('Maldición de Lentitud', 109),  # 76
    ('Puerta del Pozo', 124),  # 77
    ('Alma Encadenada', 176),  # 78
    ('Lluvia de Ceniza', 63),  # 79
    ('Drenaje Total', 53),  # 80
    ('Despertar del Pozo', 148),  # 81
    ('Luz Arcana', 115),  # 82
    ('Chispa', 129),  # 83
    ('Muro de Fuego', 79),  # 84
    ('Parpadeo', 97),  # 85
    ('Ralentizar', 70),  # 86
    ('Esfera Inestable', 85),  # 87
    ('Cadena de Rayos', 50),  # 88
    ('Gran Proyectil Arcano', 29),  # 89
    ('Silencio', 138),  # 90
    ('Meteoro', 77),  # 91
    ('Polimorfia', 90),  # 92
    ('Barrera de Maná', 122),  # 93
    ('Gran Nova de Hielo', 45),  # 94
    ('Espejo', 99),  # 95
    ('Tormenta Elemental', 62),  # 96
    ('Robo de Maná', 41),  # 97
    ('Cataclismo', 102),  # 98
    ('Prisa', 100),  # 99
    ('Paso del Ciervo', 118),  # 100
    ('Zancada del Pozo', 101),  # 101
    ('Prisa Arcana', 101),  # 102
    ('Rocío', 8),  # 103
    ('Sauce Llorón', 165),  # 104
    ('Primavera', 149),  # 105
    ('Espinas', 166),  # 106
    ('Piel de Roble', 158),  # 107
    ('Muralla Verde', 155),  # 108
    ('Rayo', 110),  # 109
    ('Granizo', 36),  # 110
    ('Huracán', 153),  # 111
    ('Agonía', 147),  # 112
    ('Plaga', 150),  # 113
    ('Podredumbre', 148),  # 114
    ('Sacrificio del Siervo', 29),  # 115
    ('Segundo Siervo', 151),  # 116
    ('Furia del Siervo', 167),  # 117
    ('Lengua de Brasa', 52),  # 118
    ('Suelo Ardiente', 176),  # 119
    ('Estallido de Brasa', 178),  # 120
    ('Inflamar', 48),  # 121
    ('Combustión', 20),  # 122
    ('Lluvia de Fuego', 38),  # 123
    ('Prisión de Hielo', 106),  # 124
    ('Ventisca', 121),  # 125
    ('Cometa de Hielo', 58),  # 126
    ('Onda Arcana', 170),  # 127
    ('Distorsión', 142),  # 128
    ('Singularidad', 94),  # 129
    ('Salva Implacable', 168),  # 130
]
# Detrás de la tanda 2: las activas raciales (25-oct, server/scripts/razas/razas.lua), clientId 131-134.
RAZAS = [
    ('Voluntad de Vigilia', 185),  # 131 humano
    ('Furia de Hondahierro', 163),  # 132 orco
    ('Don de la Raíz', 10),  # 133 elfo
    ('Forma de Piedra', 136),  # 134 enano
]
# Detrás de las raciales: el Bardo (27-oct, server/scripts/clases/bardo.lua), clientId 135-166, por id de hechizo (350-381).
BARDO = [
    ('Acorde Hiriente', 42),  # 135
    ('Tonada de Ánimo', 165),  # 136
    ('Marcha Ligera', 100),  # 137
    ('Canción de Cuna', 15),  # 138
    ('Redoble', 17),  # 139
    ('Nota Quebrada', 41),  # 140
    ('Himno de Alivio', 184),  # 141
    ('Nota de Luz', 116),  # 142
    ('Pulla', 21),  # 143
    ('Coro de Guerra', 163),  # 144
    ('Grito Agudo', 20),  # 145
    ('Balada de Valor', 123),  # 146
    ('Paso de Danza', 101),  # 147
    ('Estruendo', 40),  # 148
    ('Gran Acorde Hiriente', 48),  # 149
    ('Contrapunto', 138),  # 150
    ('Réquiem', 147),  # 151
    ('Canon', 170),  # 152
    ('Oda a los Caídos', 7),  # 153
    ('Fermata', 106),  # 154
    ('Sinfonía de Batalla', 164),  # 155
    ('Lamento', 53),  # 156
    ('Gran Final', 102),  # 157
    ('Tambor de Guerra', 96),  # 158
    ('Golpe de Platillo', 125),  # 159
    ('Carga Épica', 177),  # 160
    ('Chirrido', 51),  # 161
    ('Grito Aturdidor', 22),  # 162
    ('Crescendo', 154),  # 163
    ('Nana Sanadora', 11),  # 164
    ('Coral', 104),  # 165
    ('Aria de Renacer', 185),  # 166
]
# Detrás del Bardo: las activas del árbol que faltaban (27-oct; Protector, Verdugo, Bestias, Puntería), clientId 167-173,
# con el ícono de su cuadro en tools/talentos/*.json.
RAMAS3 = [
    ('Muralla Viva', 122),  # 167
    ('Bastión Inquebrantable', 114),  # 168
    ('Torbellino de Acero', 18),  # 169
    ('Golpe de Gracia', 181),  # 170
    ('Llamada del Oso', 148),  # 171
    ('Estampida', 173),  # 172
    ('Disparo Perforante', 58),  # 173
]
# Detrás de RAMAS3: el Gunslinger (27-oct, server/scripts/clases/gunslinger.lua), clientId 174-205, por id de hechizo (382-413).
GUNSLINGER = [
    ('Disparo Rápido', 140),  # 174
    ('Granada de Ceniza', 26),  # 175
    ('Culatazo', 22),  # 176
    ('Recargar', 106),  # 177
    ('Doble Tiro', 141),  # 178
    ('Disparo de Precisión', 137),  # 179
    ('Barrido', 108),  # 180
    ('Bengala', 116),  # 181
    ('Tiro al Pie', 118),  # 182
    ('Recarga Veloz', 101),  # 183
    ('Voltereta', 100),  # 184
    ('Cartucho Incendiario', 25),  # 185
    ('Carrera del Forajido', 105),  # 186
    ('Abanico', 107),  # 187
    ('Gran Disparo Rápido', 139),  # 188
    ('Fuego de Supresión', 179),  # 189
    ('Bomba de Humo', 147),  # 190
    ('Bala de Ceniza', 27),  # 191
    ('Dinamita', 133),  # 192
    ('Lluvia de Plomo', 24),  # 193
    ('Ojo de la Fundición', 146),  # 194
    ('Vaciar el Cargador', 119),  # 195
    ('Último Cartucho', 102),  # 196
    ('Danza de Balas', 18),  # 197
    ('Gatillo Rápido', 104),  # 198
    ('Duelo al Sol', 114),  # 199
    ('Tiro a la Rodilla', 99),  # 200
    ('Posición de Tirador', 121),  # 201
    ('Bala del Faro', 178),  # 202
    ('Granada de Fragmentación', 50),  # 203
    ('Cortina de Plomo', 173),  # 204
    ('Tormenta de Plomo', 177),  # 205
]
# Detrás del Gunslinger: el Cazador del 31-oct (server/scripts/clases/cazador.lua), clientId 206-208, ids 414-416.
CAZADOR31 = [
    ('Trampa de Lazo', 154),  # 206
    ('Trampa de Veneno', 109),  # 207
    ('Paso del Rastreador', 118),  # 208
]
if __name__ == "__main__":
    for tam in (32, 20):
        hoja = Image.open(SP / f"spell-icons-{tam}x{tam}.png").convert("RGBA")
        tira = Image.new("RGBA", (tam * (len(ELEGIDOS) + len(PROPIOS) + len(BRUJO) + len(NUEVOS) + len(TANDA2) + len(RAZAS) + len(BARDO) + len(RAMAS3) + len(GUNSLINGER) + len(CAZADOR31)), tam))
        for i, (_, _, c) in enumerate(ELEGIDOS):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), (i * tam, 0))
        for j, (_, ruta) in enumerate(PROPIOS):
            tira.paste(Image.open(str(ruta).format(tam=tam)).convert("RGBA"), ((len(ELEGIDOS) + j) * tam, 0))
        for k, (_, _, c) in enumerate(BRUJO):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((len(ELEGIDOS) + len(PROPIOS) + k) * tam, 0))
        for k, (_, _, c) in enumerate(NUEVOS):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((len(ELEGIDOS) + len(PROPIOS) + len(BRUJO) + k) * tam, 0))
        base = len(ELEGIDOS) + len(PROPIOS) + len(BRUJO) + len(NUEVOS)
        for k, (_, c) in enumerate(TANDA2):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        base += len(TANDA2)
        for k, (_, c) in enumerate(RAZAS):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        base += len(RAZAS)
        for k, (_, c) in enumerate(BARDO):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        base += len(BARDO)
        for k, (_, c) in enumerate(RAMAS3):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        base += len(RAMAS3)
        for k, (_, c) in enumerate(GUNSLINGER):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        base += len(GUNSLINGER)
        for k, (_, c) in enumerate(CAZADOR31):
            tira.paste(hoja.crop((c * tam, 0, c * tam + tam, tam)), ((base + k) * tam, 0))
        tira.save(SP / f"otmmo-{tam}x{tam}.png")
    t = Image.open(SP / "otmmo-32x32.png")
    t.resize((t.width * 4, 128), Image.NEAREST).save(AQUI / "preview-tibia.png")
    print("ok")
