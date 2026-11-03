#!/usr/bin/env python3
"""Genera server/xml/items.xml a partir del de Canary, adaptado a OT-MMO, y la semilla del equipo por clase.

- Equipo (todo objeto con evento de equipar): se le quitan la vocación, el nivel y los bonus de Tibia (nivel mágico,
  habilidades, velocidad). Quién puede usar cada pieza y qué bonus da lo decide la tabla otmmo_equipo, que se edita en
  el panel (server/scripts/equipo/equipo.lua). Los valores de Tibia pasan a la semilla
  server/scripts/equipo/semilla.lua, con la que se llena la tabla la primera vez.
- Reparto por tipo de armadura, como en WoW (decisión del 21-oct): tela = Hechicero y Druida (y Brujo), cuero = Cazador (y Bardo y Gunslinger),
  placas = Guardián; cada clase con sus armas; anillos y amuletos para todos.

Volver a correrlo cada vez que se actualice el submódulo de Canary.
"""
import json
import re
import xml.etree.ElementTree as ET
from pathlib import Path
from xml.sax.saxutils import quoteattr

RAIZ = Path(__file__).resolve().parent.parent
ORIGEN = RAIZ / "server/canary/data/items/items.xml"
DESTINO = RAIZ / "server/xml/items.xml"
SEMILLA = RAIZ / "server/scripts/equipo/semilla.lua"
OTSP = RAIZ / "arte/otsp/seleccion.json"  # objetos nuevos con arte del OpenTibia Sprite Pack (scripts/importar-otsp.py)
ARMAS_GUNSLINGER = RAIZ / "arte/gunslinger/armas.json"  # armas del Gunslinger (arte propio, scripts/arte_propio.py)
INSTRUMENTOS = RAIZ / "arte/bardo/instrumentos.json"  # instrumentos del Bardo (arte propio, scripts/anadir-criaturas.py)

ESTACIONES = [3458, 27665, 2319, 8995, 2743, 24414, 2535]  # Refugio (yunque, alquimia, carpintero) y talleres de Vigilia

# Materiales de crafteo (server/scripts/crafteo/crafteo.lua) más livianos: con los pesos de Tibia
# (hueso 9,5 oz, carne 13 oz) unas pocas recolecciones llenaban la capacidad de un personaje nuevo.
# Peso en centésimas de oz.
# Objetos propios sobre un id de Tibia: el <item> entero se sustituye.
PROPIOS = {
    8827: """<item id="8827" article="una" name="piedra de hogar" plural="piedras de hogar">
		<attribute key="primarytype" value="magical items"/>
		<attribute key="description" value="Te devuelve a tu hogar en 10 segundos; moverte o recibir golpes la interrumpe. Se recarga en 15 minutos."/>
		<attribute key="weight" value="210"/>
	</item>""",  # era «charged ghost charm» (antes del 22-oct se usaba la «blank rune» 3147); server/scripts/hogar.lua
    # Tiendas de mercader (server/scripts/tiendas/tiendas.lua): lo vende Oren, el banquero de Vigilia; se gasta al montar
    # la tienda en un puesto de la plaza del mercado. Sin tildes en el nombre (llega al cliente sin convertir).
    6498: """<item id="6498" article="un" name="puesto de mercader" plural="puestos de mercader">
		<attribute key="primarytype" value="documents and papers"/>
		<attribute key="description" value="Licencia de la Liga del Puerto para montar una tienda en un puesto de la plaza del mercado de Vigilia. Se gasta al abrirla."/>
		<attribute key="weight" value="150"/>
	</item>""",  # era «certificate» (Nightmare Knights)
    # Trofeos de monturas raras (server/scripts/monturas/monturas.lua): caen con 1 % de los jefes y enseñan la montura
    # al usarlos desde nivel 30. Sin tildes: el nombre de items.xml llega al cliente (cp1252) sin convertir.
    12308: """<item id="12308" article="unas" name="riendas de guerra" plural="riendas de guerra">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Sirven para domar un caballo de guerra (nivel 30). Usalas."/>
		<attribute key="weight" value="200"/>
	</item>""",  # era «reins»
    12307: """<item id="12307" article="una" name="cincha de lobo de cristal" plural="cinchas de lobo de cristal">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Sirve para domar un lobo de cristal (nivel 30). Usala."/>
		<attribute key="weight" value="200"/>
	</item>""",  # era «harness»
    12040: """<item id="12040" article="una" name="zarpa de pantera" plural="zarpas de pantera">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Sirve para domar una pantera de medianoche (nivel 30). Usala."/>
		<attribute key="weight" value="150"/>
	</item>""",  # era «panther paw»
    12309: """<item id="12309" article="unas" name="escamas de draptor" plural="escamas de draptor">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Sirven para domar un draptor (nivel 30). Usalas."/>
		<attribute key="weight" value="200"/>
	</item>""",  # era «draptor scales»
    16153: """<item id="16153" article="un" name="elitro de vidrio verde" plural="elitros de vidrio verde">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Lo guardaba Maese Urd. Sirve para domar un escarabajo de vidrio (nivel 30). Usalo."/>
		<attribute key="weight" value="150"/>
	</item>""",  # era «iron loadstone»; trofeo de Maese Urd (Fundición del Sol Roto) → montura 49 «Jade Pincer»
    7397: """<item id="7397" article="un" name="asta del principe del bosque" plural="astas del principe del bosque">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="La solto el Guardian de Corteza. Sirve para domar un principe del bosque (nivel 30). Usala."/>
		<attribute key="weight" value="300"/>
	</item>""",  # era «deer trophy»; trofeo del Guardián de Corteza (Santuario de los Juramentos) → montura 54 «Woodland Prince»
    36972: """<item id="36972" article="un" name="caparazon cubierto de moho" plural="caparazones cubiertos de moho">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Lo llevaba el Tasador. Sirve para domar un caparazon de moho (nivel 30). Usalo."/>
		<attribute key="weight" value="400"/>
	</item>""",  # era «old girtablilu carapace»; trofeo del Tasador (Archivo de los Nombres) → montura 96 «Mould Shell»
    22721: """<item id="22721" article="un" name="pagare" plural="pagares">
		<attribute key="primarytype" value="valuables"/>
		<attribute key="description" value="Una deuda con el sello de una balanza. No es moneda: se cambia en Candela Baja, con Gresh. Usalo junto a alguien Tasado para absolverlo."/>
		<attribute key="weight" value="1"/>
	</item>""",  # era «gold token»; el Pagaré de las Bóvedas de Micelio (server/scripts/micelio/recargo.lua)
    19369: """<item id="19369" article="un" name="ojo de la tempestad" plural="ojos de la tempestad">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Lo llevaba el Mariscal Lorre en el pecho. Sirve para domar un caballo de tormenta (nivel 30). Usalo."/>
		<attribute key="weight" value="150"/>
	</item>""",  # era «eye of the storm»; trofeo del Mariscal Lorre (Batería del Cielo) → montura 51 «Tempest»
    22722: """<item id="22722" article="una" name="chispa de tormenta" plural="chispas de tormenta">
		<attribute key="primarytype" value="valuables"/>
		<attribute key="description" value="Lo que el cobre de un pararrayos guarda de un rayo. No es moneda: se cambia en Rocavento, con Casimiro."/>
		<attribute key="weight" value="1"/>
	</item>""",  # era «copper token»; la Chispa de las Mesetas del Viento Roto (server/scripts/mesetas/tormenta.lua)
    10297: """<item id="10297" name="astas del ciervo emperador" plural="astas del ciervo emperador">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Las llevaba el Regente de los Ecos sobre el trono. Sirven para domar un ciervo emperador (nivel 30). Usalas."/>
		<attribute key="weight" value="150"/>
	</item>""",  # era «antlers»; trofeo del Regente de los Ecos (Palacio de las Voces) → montura 74 «Emperor Deer»
    22723: """<item id="22723" article="un" name="sello de cera" plural="sellos de cera">
		<attribute key="primarytype" value="valuables"/>
		<attribute key="description" value="Cera con la corona partida: la Voz premia al que obedece. No es moneda: se cambia en Puerta Vieja, con Fabian."/>
		<attribute key="weight" value="1"/>
	</item>""",  # era «platinum token»; el sello de las Ruinas de Ardamar (server/scripts/ardamar/decretos.lua)
    12314: """<item id="12314" article="una" name="pezuna de cascoceniza" plural="pezunas de cascoceniza">
		<attribute key="primarytype" value="taming items"/>
		<attribute key="description" value="Humea todavia. El Portaascuas la llevaba colgada del brasero. Sirve para domar un cascoceniza (nivel 30). Usala."/>
		<attribute key="weight" value="180"/>
	</item>""",  # era «hollow stampor hoof»; trofeo del Portaascuas (Cámara del Noveno Sello) → montura 90 «Cinderhoof»
    22724: """<item id="22724" article="una" name="ascua contenida" plural="ascuas contenidas">
		<attribute key="primarytype" value="valuables"/>
		<attribute key="description" value="Brasa de la Grieta, quieta en un frasco de basalto. No es moneda: se cambia en la Guardia de la Grieta, con Ezequiel."/>
		<attribute key="weight" value="1"/>
	</item>""",  # era «titanium token»; la ascua del Umbral de Brasa (server/scripts/umbral/brasa.lua)
    22516: """<item id="22516" article="un" name="emblema del Faro" plural="emblemas del Faro">
		<attribute key="primarytype" value="valuables"/>
		<attribute key="description" value="Emblema de la primera version de las heroicas. Usalo (o entra al juego) y pasa a tu saldo de emblemas del Faro."/>
		<attribute key="weight" value="1"/>
	</item>""",  # era «silver token»; emblema de las dungeons heroicas (server/scripts/heroicas/heroicas.lua)
    # Crafteo 90-100 y 110 (27-oct; server/scripts/crafteo/crafteo.lua, vault OT-MMO/equipo/crafteo-110.md): materiales
    # refinados de la región 10 (los hace una profesión, los gasta otra) y el cristal de las heroicas.
    5889: """<item id="5889" article="un" name="lingote de basalto" plural="lingotes de basalto">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Hierro fundido con grumo de magma del Umbral. Lo hace la Herreria; sirve para el equipo de indice 110."/>
		<attribute key="weight" value="100"/>
	</item>""",  # era «piece of draconian steel»
    5911: """<item id="5911" article="una" name="tela ignifuga" plural="telas ignifugas">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Tela empapada en baba de sabueso: no prende. La hace la Sastreria; sirve para el equipo de indice 110."/>
		<attribute key="weight" value="50"/>
	</item>""",  # era «red piece of cloth»
    5948: """<item id="5948" article="un" name="cuero templado" plural="cueros templados">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Cuero curtido sobre magma. Lo hace la Sastreria; sirve para el equipo de indice 110."/>
		<attribute key="weight" value="60"/>
	</item>""",  # era «red dragon leather»
    11982: """<item id="11982" article="una" name="madera ahumada" plural="maderas ahumadas">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Madera curada al humo de la Grieta: ni se dobla ni arde. La hace la Carpinteria; sirve para el equipo de indice 110."/>
		<attribute key="weight" value="100"/>
	</item>""",  # era «dry piece of wood»
    44744: """<item id="44744" article="una" name="esencia de brasa" plural="esencias de brasa">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Hongo de ceniza destilado. La hace la Alquimia; todo el equipo de indice 110 la lleva."/>
		<attribute key="weight" value="50"/>
	</item>""",  # era «molten dragon essence»
    24962: """<item id="24962" article="un" name="cristal del Faro" plural="cristales del Faro">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Astilla de la lente de un faro. La sueltan los jefes de las dungeons heroicas; sirve para el equipo de indice 110."/>
		<attribute key="weight" value="10"/>
	</item>""",  # era «prismatic quartz»; server/scripts/heroicas/heroicas.lua (muerte de un jefe heroico)
    5922: """<item id="5922" article="un" name="petalo de orquidea" plural="petalos de orquidea">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo sueltan las driadas de la Raiz Antigua."/>
		<attribute key="weight" value="20"/>
	</item>""",  # era «holy orchid»; sustituye al «frog leaf» 3693 (planta del suelo, no se podía recoger) en monstruos/raiz.lua
    # Crafteo de los tramos 20-90 (27-oct; vault OT-MMO/equipo/crafteo-tramos.md): un refinado por oficio y región, con los
    # materiales que sueltan sus monstruos (server/scripts/crafteo/crafteo.lua, TRAMOS).
    5892: """<item id="5892" article="un" name="hierro del norte" plural="hierros del norte">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Tierras Altas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    10295: """<item id="10295" article="un" name="cuero de lobo" plural="cueros de lobo">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Tierras Altas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    11680: """<item id="11680" article="un" name="unto de oso" plural="untos de oso">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Tierras Altas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    16135: """<item id="16135" article="un" name="hierro de turbera" plural="hierros de turbera">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Marismas de Cenagal. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    10279: """<item id="10279" article="una" name="piel de caiman curtida" plural="pieles de caiman curtidas">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Marismas de Cenagal. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    11466: """<item id="11466" article="un" name="extracto de sanguijuela" plural="extractos de sanguijuela">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Marismas de Cenagal. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    10404: """<item id="10404" article="una" name="placa de caparazon" plural="placas de caparazon">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Costa de las Campanas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    21800: """<item id="21800" article="una" name="escama curtida" plural="escamas curtidas">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Costa de las Campanas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    11512: """<item id="11512" article="un" name="aceite de glandula" plural="aceites de glandula">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Costa de las Campanas. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    16133: """<item id="16133" article="un" name="lingote de hollin" plural="lingotes de hollin">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Cicatriz de Vidrio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    5912: """<item id="5912" article="una" name="seda de vidrio" plural="sedas de vidrio">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Cicatriz de Vidrio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    14054: """<item id="14054" article="una" name="tintura de esquirla" plural="tinturas de esquirla">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Cicatriz de Vidrio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    32725: """<item id="32725" article="una" name="plata de raiz" plural="platas de raiz">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Isla de la Raiz Antigua. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    5910: """<item id="5910" article="una" name="tela de hoja de plata" plural="telas de hoja de plata">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Isla de la Raiz Antigua. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    31335: """<item id="31335" article="una" name="savia de musgo" plural="savias de musgo">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Isla de la Raiz Antigua. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    39375: """<item id="39375" article="una" name="placa de chitina" plural="placas de chitina">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Bovedas de Micelio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    5913: """<item id="5913" article="un" name="fieltro de micelio" plural="fieltros de micelio">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Bovedas de Micelio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    35596: """<item id="35596" article="un" name="polvo de espora" plural="polvos de espora">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Bovedas de Micelio. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    10298: """<item id="10298" article="un" name="acero de cuerno" plural="aceros de cuerno">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Mesetas del Viento Roto. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    11684: """<item id="11684" article="un" name="plumon de grifo" plural="plumones de grifo">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Mesetas del Viento Roto. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    9654: """<item id="9654" article="un" name="cristal molido" plural="cristales molidos">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Mesetas del Viento Roto. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    9058: """<item id="9058" article="un" name="lingote de la Puerta" plural="lingotes de la Puerta">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Herreria con materiales de Ruinas de Ardamar. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    22007: """<item id="22007" article="una" name="piel de lobo sombrio" plural="pieles de lobo sombrio">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Sastreria con materiales de Ruinas de Ardamar. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
    39376: """<item id="39376" article="una" name="ceniza de hueso" plural="cenizas de hueso">
		<attribute key="primarytype" value="creature products"/>
		<attribute key="description" value="Lo hace la Alquimia con materiales de Ruinas de Ardamar. Sirve para el equipo crafteado de ese tramo."/>
		<attribute key="weight" value="50"/>
	</item>""",
}
PESOS = {"5880": 50, "5901": 100, "3115": 100, "3577": 100, "5909": 50}  # mineral de hierro, madera, hueso, carne, tela

# Vocaciones de Tibia -> id de clase de OT-MMO (server/xml/vocations.xml). El Monje no existe en el juego.
CLASE = {"sorcerer": 1, "druid": 2, "paladin": 3, "knight": 4}
TIPO_CLASES = {"tela": "1,2,11", "cuero": "3,12,13", "placas": "4", "libro": "1,2,11", "escudo": "4", "accesorio": ""}  # 11 = Brujo (tela, como los magos); 12 = Bardo y 13 = Gunslinger (cuero, como el Cazador)
RANURA = {"head": "cabeza", "armor": "cuerpo", "body": "cuerpo", "legs": "piernas", "feet": "pies", "necklace": "collar",
          "ring": "anillo", "hand": "mano", "shield": "mano", "right-hand": "mano", "two-handed": "mano",
          "dualwielding": "mano", "ammo": "municion"}
# Bonus de Tibia que pasan a la tabla (columna de otmmo_equipo).
BONUS_TIBIA = {"magiclevelpoints": "nivel_magico", "skilldist": "distancia", "skillsword": "cuerpo", "skillaxe": "cuerpo",
               "skillclub": "cuerpo", "skillshield": "escudo", "speed": "velocidad"}
COLUMNAS = ["nivel_magico", "distancia", "cuerpo", "escudo", "vida", "mana", "velocidad", "armadura", "defensa", "ataque"]

# Palabras del nombre (en orden: la primera que coincide manda).
TELA = r"\b(robe|mage|magician|wizard|mystic|witch|batwing|hat|hood|turban|cap|tiara|cowl|cape|coat|jacket|tunic|dress|gown|shirt|mantle|kilt|skirt|sandals|slippers|shoes|monocle|headband|wreath|shroud|spectacles)\b"
CUERO = r"\b(leather|studded|ranger|hunter|bandana|pirate|fur|crocodile|native|lederhosen|zaoan|boots|knee)\b"
PLACAS = r"\b(plate|brass|steel|iron|chain|scale|mail|knight|crown|golden|warrior|dwarven|legion|soldier|viking|demon|dragon|helmet|helm|greaves|cuirass|spats|alloy|metal|horseman|devil|amazon|bonelord|crusader|noble|royal|paladin armor)\b"

# Ajustes a mano sobre la clasificación automática. nivel = nivel para equipar; el resto, bonus de OT-MMO.
AJUSTES = {
    # kit inicial (nivel 1)
    3074: {"nivel": 1}, 3066: {"nivel": 1},                                   # wand of vortex, snakebite rod
    3560: {"tipo": "tela"}, 3551: {"tipo": "tela"}, 3552: {"tipo": "cuero"},  # bast skirt, sandals, leather boots
    3079: {"tipo": "accesorio"},                                              # boots of haste: para todos
    # Fortaleza de los Bandidos (dungeon de nivel 8-12, server/scripts/fortaleza)
    3316: {"nivel": 8, "cuerpo": 1}, 3409: {"nivel": 8, "escudo": 1}, 3359: {"nivel": 8, "vida": 20},
    3351: {"nivel": 8, "vida": 10}, 3372: {"nivel": 8, "vida": 10},
    3070: {"nivel": 8, "nivel_magico": 1}, 3075: {"nivel": 8, "nivel_magico": 1},
    7991: {"nivel": 8, "mana": 25}, 7992: {"nivel": 8, "nivel_magico": 1}, 3401: {"tipo": "tela", "nivel": 8, "mana": 15},
    7438: {"nivel": 8, "distancia": 1}, 3571: {"tipo": "cuero", "nivel": 8, "vida": 15},
    3575: {"tipo": "cuero", "nivel": 8}, 8095: {"tipo": "cuero", "nivel": 8, "vida": 10},
}

# Etapa B, cierre de las regiones 1-2 (23-oct; vault OT-MMO/lore/etapa-b-cierre.md): equipo de nivel 13 (misiones de las
# Tierras Altas), 17 (Gorruk y misiones del final del tramo) y 20 (Cripta del Rey Hueco) en tela, cuero y placas.
# «armadura» corrige la de Tibia para que suba en escalera: tela 3-4-5 / 6-8-9 / 5-6-7, cuero 3-4-5 / 8-9-10 / 5-6-7,
# placas 7-8-9 / 10-11-12 / 7-8-9 (cabeza / cuerpo / piernas, niveles 13-17-20). Como la tabla ya existe en la base,
# equipo.lua aplica estos valores UNA vez a las filas que el panel no ha tocado (migración «etapa-b-cierre»).
AJUSTES_ETAPA_B = {
    # nivel 13 · Tierras Altas (misiones de Torvald e Ilse)
    7458: {"tipo": "tela", "nivel": 13, "nivel_magico": 1},                        # fur cap → gorro de piel
    8042: {"tipo": "tela", "nivel": 13, "mana": 40, "armadura": -2},               # spirit cloak → manto de los pinos
    19366: {"tipo": "tela", "nivel": 13, "mana": 25, "armadura": -3},              # icy culottes → calzas de escarcha
    3376: {"tipo": "cuero", "nivel": 13, "distancia": 1, "armadura": 1},           # studded helmet → casco tachonado
    3402: {"tipo": "cuero", "nivel": 13, "vida": 30, "armadura": 1},               # native armor → coraza de trampero
    3362: {"tipo": "cuero", "nivel": 13, "vida": 20, "armadura": 3},               # studded legs → pantalones tachonados
    3396: {"tipo": "placas", "nivel": 13, "vida": 20, "armadura": 1},              # dwarven helmet → yelmo enano
    3377: {"tipo": "placas", "nivel": 13, "vida": 40, "armadura": 1},              # scale armor → armadura de escamas
    3398: {"tipo": "placas", "nivel": 13, "vida": 25},                             # dwarven legs → grebas enanas
    # nivel 17 · El salón de Gorruk y el final de las Tierras Altas
    829: {"tipo": "tela", "nivel": 17, "nivel_magico": 1, "mana": 20, "armadura": -1},   # glacier mask → máscara glaciar
    8043: {"tipo": "tela", "nivel": 17, "nivel_magico": 1, "mana": 60, "armadura": -1},  # focus cape → manto del chamán
    823: {"tipo": "tela", "nivel": 17, "mana": 40, "armadura": -2},                # glacier kilt → faldón glaciar
    22129: {"tipo": "cuero", "nivel": 17, "distancia": 1, "vida": 10, "armadura": -5},   # enchanted werewolf helmet → capucha de lobo
    7463: {"tipo": "cuero", "nivel": 17, "vida": 45, "armadura": -1},              # mammoth fur cape → capa de mamut
    7464: {"tipo": "cuero", "nivel": 17, "vida": 30, "armadura": 6},               # mammoth fur shorts → calzones de mamut
    7457: {"tipo": "cuero", "nivel": 17, "velocidad": 10, "armadura": 1},          # fur boots → botas de piel
    7462: {"tipo": "placas", "nivel": 17, "vida": 30, "armadura": 2},              # ragnir helmet → yelmo del norte
    3357: {"tipo": "placas", "nivel": 17, "vida": 60, "escudo": 1, "armadura": 1}, # plate armor → armadura de placas
    3371: {"tipo": "placas", "nivel": 17, "vida": 40},                             # knight legs → grebas de caballero
    7460: {"nivel": 17, "escudo": 1, "defensa": -4},                               # norse shield → escudo del norte
    # nivel 20 · La Cripta del Rey Hueco (las cinco clases)
    22757: {"tipo": "tela", "nivel": 20, "nivel_magico": 2, "armadura": -2},       # shroud of despair → sudario del osario
    8037: {"tipo": "tela", "nivel": 20, "mana": 80, "vida": 20, "armadura": -2},   # dark lord's cape → manto de la corte caída
    32618: {"tipo": "tela", "nivel": 20, "nivel_magico": 1, "mana": 50, "armadura": -1},  # soulful legs → calzas del juramento
    8093: {"nivel": 20, "nivel_magico": 1},                                        # wand of draconia → varita del eco
    8083: {"nivel": 20, "nivel_magico": 1},                                        # northwind rod → vara del viento norte
    51260: {"tipo": "cuero", "nivel": 20, "distancia": 2, "armadura": -4},         # norcferatu skullguard → máscara de calavera
    17846: {"tipo": "cuero", "nivel": 20, "vida": 60, "distancia": 1, "armadura": 1},    # leather harness → arnés del osario
    10387: {"tipo": "cuero", "nivel": 20, "vida": 40, "armadura": -1},             # Zaoan legs → pantalones de la guardia hueca
    7378: {"nivel": 20, "distancia": 1},                                           # royal spear → lanza real
    5741: {"tipo": "placas", "nivel": 20, "vida": 40},                             # skull helmet → yelmo de calavera
    3381: {"tipo": "placas", "nivel": 20, "vida": 80, "escudo": 1, "armadura": -1},  # crown armor → armadura de la corona
    3382: {"tipo": "placas", "nivel": 20, "vida": 50, "armadura": 1},              # crown legs → grebas de la corona
    3441: {"nivel": 20, "escudo": 2, "defensa": 8},                                # bone shield → escudo de hueso
    3324: {"nivel": 20, "cuerpo": 2},                                              # skull staff → bastón de calavera
}
AJUSTES.update(AJUSTES_ETAPA_B)

# Marismas de Cenagal, región 3 (24-oct; vault OT-MMO/mapas/marismas-cenagal): faltaban piezas de nivel 22-30. Nivel 24
# (misiones de Juncobruma, calidad rara) y 28 (Abadía Sumergida y «La Madre Sorda», calidad épica). Armadura en escalera
# sobre las de nivel 20 (tela 4-6 / cuero 5-9 / placas 8-13 aprox.). Migración propia: «cenagal-20-30».
AJUSTES_CENAGAL = {
    # nivel 24
    830: {"tipo": "tela", "nivel": 24, "nivel_magico": 2},                                  # terra hood → capucha del junco
    8064: {"tipo": "tela", "nivel": 24, "mana": 90, "vida": 30, "armadura": -1},            # ethno coat → abrigo de juncos
    10385: {"tipo": "cuero", "nivel": 24, "distancia": 2, "armadura": -2},                  # Zaoan helmet → casco de la turbera
    8044: {"tipo": "cuero", "nivel": 24, "vida": 70, "distancia": 1, "armadura": -1},       # belted cape → capa del anguilero
    32097: {"tipo": "cuero", "nivel": 24, "vida": 50, "armadura": 7},                       # lederhosen → calzas de piel de caimán
    3390: {"tipo": "placas", "nivel": 24, "vida": 50},                                      # horned helmet → yelmo del peaje
    3370: {"tipo": "placas", "nivel": 24, "vida": 90, "escudo": 1},                         # knight armor → coraza del peaje
    3557: {"tipo": "placas", "nivel": 24, "vida": 60, "armadura": 1},                       # plate legs → grebas de la calzada
    7449: {"nivel": 24, "cuerpo": 2},                                                       # crystal sword → espada de vidrio de turba
    9378: {"nivel": 24, "distancia": 2},                                                    # musician's bow → arco de mangle
    3065: {"nivel": 24, "nivel_magico": 2},                                                 # terra rod → vara del lodazal
    3073: {"nivel": 24, "nivel_magico": 2},                                                 # wand of cosmic energy → varita del eco
    # nivel 28
    828: {"tipo": "tela", "nivel": 28, "nivel_magico": 3, "armadura": -1},                  # lightning headband → toca de la abadía
    3567: {"tipo": "tela", "nivel": 28, "mana": 140, "vida": 40, "armadura": -5},           # blue robe → hábito de completas
    5917: {"tipo": "cuero", "nivel": 28, "distancia": 3, "armadura": 4},                    # bandana → capucha del campanero
    8063: {"tipo": "cuero", "nivel": 28, "vida": 100, "distancia": 2, "armadura": -3},      # paladin armor → coraza del campanero
    3368: {"tipo": "placas", "nivel": 28, "vida": 70, "armadura": 1},                       # winged helmet → yelmo de la Vigilia del Junco
    21166: {"tipo": "placas", "nivel": 28, "vida": 130, "escudo": 2},                       # mooh'tah plate → peto del claustro
    3364: {"tipo": "placas", "nivel": 28, "vida": 80, "armadura": 1},                       # golden legs → grebas del claustro
    7387: {"nivel": 28, "cuerpo": 3},                                                       # diamond sceptre → cetro de la abadesa
    19362: {"nivel": 28, "distancia": 3},                                                   # icicle bow → arco de la cera
}
AJUSTES.update(AJUSTES_CENAGAL)
# Costa de las Campanas (región 4, 30-40; vault OT-MMO/mapas/costa-campanas/plano.md §9): misiones y Bastión
AJUSTES_COSTA = {
    # nivel 34 (rara: misiones de la cadena y secundarias)
    3574: {"tipo": "tela", "nivel": 34, "nivel_magico": 3},                                  # mystic turban → turbante del salinero
    10439: {"tipo": "tela", "nivel": 34, "mana": 160, "vida": 50},                          # Zaoan robe → túnica de la Casa de las Cartas
    11689: {"tipo": "cuero", "nivel": 34, "distancia": 3},                                  # elite draken helmet → casco de la Cornisa
    8041: {"tipo": "cuero", "nivel": 34, "vida": 120, "distancia": 2},                      # greenwood coat → chaquetón del raquero
    9014: {"tipo": "cuero", "nivel": 34, "vida": 70},                                       # leaf legs → calzas de las dunas
    3369: {"tipo": "placas", "nivel": 34, "vida": 80},                                      # warrior helmet → yelmo de la Escollera
    3386: {"tipo": "placas", "nivel": 34, "vida": 140, "escudo": 2},                        # dragon scale mail → cota de escamas de serpiente
    3295: {"nivel": 34, "cuerpo": 3},                                                       # bright sword → espada de la Lengua de Sal
    3349: {"nivel": 34, "distancia": 3},                                                    # crossbow → ballesta de los raqueros
    3067: {"nivel": 34, "nivel_magico": 3},                                                 # hailstorm rod → vara de la niebla
    3071: {"nivel": 34, "nivel_magico": 3},                                                 # wand of inferno → varita del farol
    # nivel 38 (épica: «El Capitán Neral» y el Bastión del Campanario Hundido)
    9103: {"tipo": "tela", "nivel": 38, "nivel_magico": 4},                                  # batwing hat → sombrero del Archivero
    10438: {"tipo": "tela", "nivel": 38, "mana": 200, "vida": 60},                          # spellweaver's robe → manto de las nueve cadencias
    10384: {"tipo": "cuero", "nivel": 38, "vida": 150, "distancia": 3},                     # Zaoan armor → coraza de la Rompiente
    3391: {"tipo": "placas", "nivel": 38, "vida": 100, "armadura": 1},                      # crusader helmet → yelmo del Bastión
    8050: {"tipo": "placas", "nivel": 38, "vida": 180, "escudo": 3},                        # crystalline armor → peto del Campanario
    7402: {"nivel": 38, "cuerpo": 4},                                                       # dragon slayer → mandoble de Neral
    8027: {"nivel": 38, "distancia": 4},                                                    # composite hornbow → arco de la Liga
    8084: {"nivel": 38, "nivel_magico": 4},                                                 # springsprout rod → vara de la Rompiente
    8092: {"nivel": 38, "nivel_magico": 4},                                                 # wand of starstorm → varita de la cadencia
}
AJUSTES.update(AJUSTES_COSTA)
# Cicatriz de Vidrio (región 5, 40-50; vault OT-MMO/mapas/cicatriz/plano.md §10): misiones y Fundición del Sol Roto
AJUSTES_CICATRIZ = {
    # nivel 44 (rara: misiones de la cadena y secundarias)
    10451: {"tipo": "tela", "nivel": 44, "nivel_magico": 5},                                 # jade hat → sombrero del vidriero
    826: {"tipo": "tela", "nivel": 44, "mana": 240, "vida": 80},                            # magma coat → abrigo del fundidor
    7993: {"tipo": "cuero", "nivel": 44, "vida": 160, "distancia": 4},                      # witchhunter's coat → casaca de la Ceniza Gris
    812: {"tipo": "cuero", "nivel": 44, "vida": 90},                                        # terra legs → calzas de ceniza
    8051: {"tipo": "placas", "nivel": 44, "vida": 200, "escudo": 3},                        # voltage armor → peto de Hollín Alto
    21168: {"tipo": "placas", "nivel": 44, "vida": 110},                                    # alloy legs → grebas de lingote negro
    3320: {"nivel": 44, "cuerpo": 5},                                                       # fire axe → hacha de brasa
    16163: {"nivel": 44, "distancia": 5},                                                   # crystal crossbow → ballesta de vidrio
    8082: {"nivel": 44, "nivel_magico": 5},                                                 # underworld rod → vara de la ceniza
    12741: {"nivel": 44, "nivel_magico": 5},                                                # shimmer wand → varita del destello
    # nivel 48 (épica: «Maese Urd» y la Fundición del Sol Roto)
    811: {"tipo": "tela", "nivel": 48, "mana": 280, "vida": 90},                            # terra mantle → manto del Sol Roto
    8052: {"tipo": "cuero", "nivel": 48, "vida": 200, "distancia": 5},                      # swamplair armor → coraza de vidrio verde
    8049: {"tipo": "placas", "nivel": 48, "vida": 240, "escudo": 4},                        # lavos armor → peto de la Lente Madre
    821: {"tipo": "placas", "nivel": 48, "vida": 130, "armadura": 2},                       # magma legs → grebas del fundidor
    661: {"nivel": 48, "cuerpo": 6},                                                        # fiery relic sword → espada del Sol Roto
    47371: {"nivel": 48, "distancia": 6},                                                   # amber bow → arco de ámbar
    12732: {"nivel": 48, "nivel_magico": 6},                                                # shimmer rod → vara de cadencia
    8094: {"nivel": 48, "nivel_magico": 6},                                                 # wand of voodoo → varita de Urd
}
AJUSTES.update(AJUSTES_CICATRIZ)
# Isla de la Raíz Antigua (región 6, 50-60; vault OT-MMO/mapas/region-6/plano.md §10): misiones y Santuario de los Juramentos
AJUSTES_RAIZ = {
    # nivel 54 (rara: misiones de la cadena y secundarias)
    825: {"tipo": "tela", "nivel": 54, "mana": 300, "vida": 100},                           # lightning robe → túnica de hoja de plata
    22085: {"tipo": "cuero", "nivel": 54, "vida": 220, "distancia": 5},                     # fur armor → jubón de corteza
    3399: {"tipo": "placas", "nivel": 54, "vida": 260, "escudo": 4},                        # elven mail → malla de la Raíz
    9382: {"tipo": "placas", "nivel": 54, "vida": 120},                                     # helmet of nature → yelmo de la hiedra
    7391: {"nivel": 54, "cuerpo": 6},                                                       # thaian sword → espada del guardabosques
    25735: {"nivel": 54, "distancia": 6},                                                   # leaf star → estrella de hoja
    16117: {"nivel": 54, "nivel_magico": 6},                                                # muck rod → vara de musgo
    16096: {"nivel": 54, "nivel_magico": 6},                                                # wand of defiance → varita del juramento
    # nivel 58 (épica: «Guardián de Corteza» y el Santuario de los Juramentos)
    824: {"tipo": "tela", "nivel": 58, "mana": 340, "vida": 110},                           # glacier robe → manto de la Raíz
    3394: {"tipo": "cuero", "nivel": 58, "vida": 260, "distancia": 6},                      # amazon armor → coraza de los Guardabosques
    3360: {"tipo": "placas", "nivel": 58, "vida": 300, "escudo": 5},                        # golden armor → peto del Esqueje
    26187: {"tipo": "placas", "nivel": 58, "vida": 140},                                    # leaf crown → corona de hojas
    3363: {"tipo": "placas", "nivel": 58, "vida": 160, "armadura": 2},                      # dragon scale legs → grebas de corteza
    11657: {"nivel": 58, "cuerpo": 7},                                                      # twiceslicer → hoja del Podador
    8028: {"nivel": 58, "distancia": 7},                                                    # Yol's bow → arco de los juramentos
    16118: {"nivel": 58, "nivel_magico": 7},                                                # glacial rod → vara del Esqueje
    16115: {"nivel": 58, "nivel_magico": 7},                                                # wand of everblazing → varita de savia
}
AJUSTES.update(AJUSTES_RAIZ)
# Bóvedas de Micelio (región 7, 60-70; vault OT-MMO/mapas/region-7/plano.md §10): misiones y Archivo de los Nombres
AJUSTES_MICELIO = {
    # nivel 62 (rara: misiones de la cadena y secundarias)
    8040: {"tipo": "tela", "nivel": 62, "mana": 360, "vida": 120},                          # velvet mantle → manto de esporas
    3404: {"tipo": "cuero", "nivel": 62, "vida": 260, "distancia": 6},                      # leopard armor → capa de cazador libre (30-oct: era 3571, el de la Fortaleza)
    8862: {"tipo": "placas", "nivel": 62, "vida": 300, "escudo": 5},                        # yalahari armor → coraza de chitina
    3408: {"tipo": "placas", "nivel": 62, "vida": 140},                                     # bonelord helmet → yelmo de hueso de Candela
    16162: {"nivel": 62, "cuerpo": 7},                                                      # mycological mace → maza micológica
    7367: {"nivel": 62, "distancia": 7},                                                    # enchanted spear → lanza de hueso
    47372: {"tipo": "arma", "clases": "2", "nivel": 62, "nivel_magico": 7},                 # amber wand → vara de micelio (30-oct: era 3069, la de Gorruk)
    25760: {"nivel": 62, "nivel_magico": 7},                                                # wand of darkness → varita de candela
    # nivel 68 (épica: «El Tasador» y el Archivo de los Nombres)
    8039: {"tipo": "tela", "nivel": 68, "mana": 400, "vida": 130},                          # dragon robe → túnica del Archivo
    8060: {"tipo": "cuero", "nivel": 68, "vida": 300, "distancia": 7},                      # master archer's armor → jubón del Tasador
    8061: {"tipo": "placas", "nivel": 68, "vida": 340, "escudo": 6},                        # skullcracker armor → peto de hueso pálido
    3229: {"tipo": "placas", "nivel": 68, "vida": 160},                                     # helmet of the ancients → yelmo del Fiel
    3389: {"tipo": "placas", "nivel": 68, "vida": 180, "armadura": 2},                      # demon legs → grebas de chitina
    7428: {"nivel": 68, "cuerpo": 8},                                                       # bonebreaker → quebrantahuesos
    16164: {"nivel": 68, "distancia": 8},                                                   # mycological bow → arco micológico
    28717: {"tipo": "arma", "clases": "2", "nivel": 68, "nivel_magico": 8},                 # falcon wand → vara de la Archivera (30-oct: era 3066, la del kit)
    12603: {"nivel": 68, "nivel_magico": 8},                                                # wand of dimensions → varita del Recibo
}
AJUSTES.update(AJUSTES_MICELIO)
# Mesetas del Viento Roto (región 8, 70-80; vault OT-MMO/mapas/region-8/plano.md §10): misiones y Batería del Cielo
AJUSTES_MESETAS = {
    # nivel 72 (rara: misiones de la cadena y secundarias)
    11687: {"tipo": "tela", "nivel": 72, "mana": 430, "vida": 140},                         # royal scale robe → túnica de la Guarnición
    16105: {"tipo": "cuero", "nivel": 72, "vida": 320, "distancia": 8},                     # gill coat → chaqueta de cazador de grifos
    11651: {"tipo": "placas", "nivel": 72, "vida": 360, "escudo": 6},                       # elite draken mail → cota de la Guarnición
    3392: {"tipo": "placas", "nivel": 72, "vida": 170},                                     # royal helmet → yelmo de Rocavento
    3319: {"nivel": 72, "cuerpo": 8},                                                       # stonecutter axe → hacha del cantero del viento
    8023: {"nivel": 72, "distancia": 8},                                                    # royal crossbow → ballesta de la muralla
    30400: {"nivel": 72, "nivel_magico": 8},                                                # cobra rod → vara del Cañón
    30399: {"nivel": 72, "nivel_magico": 8},                                                # cobra wand → varita del rayo
    # nivel 78 (épica: «El Mariscal» y la Batería del Cielo)
    44623: {"tipo": "tela", "nivel": 78, "mana": 480, "vida": 160},                         # arcane dragon robe → túnica del Puesto de Mando
    44622: {"tipo": "cuero", "nivel": 78, "vida": 360, "distancia": 9},                     # unerring dragon scale armor → jubón del artillero
    22526: {"tipo": "placas", "nivel": 78, "vida": 400, "escudo": 7},                       # thunderheart platemail → coraza del trueno
    16109: {"tipo": "placas", "nivel": 78, "vida": 190},                                    # prismatic helmet → yelmo de la Batería
    32617: {"tipo": "placas", "nivel": 78, "vida": 210, "armadura": 2},                     # fabulous legs → grebas del Mariscal
    3309: {"nivel": 78, "cuerpo": 9},                                                       # thunder hammer → martillo del trueno
    8026: {"nivel": 78, "distancia": 9},                                                    # warsinger bow → arco del Viento Roto
    34151: {"nivel": 78, "nivel_magico": 9},                                                # lion rod → vara de la Batería
    34152: {"nivel": 78, "nivel_magico": 9},                                                # lion wand → varita del Mariscal
}
AJUSTES.update(AJUSTES_MESETAS)
# Ruinas de Ardamar (región 9, 80-90; vault OT-MMO/mapas/region-9/plano.md §10): misiones y Palacio de las Voces
AJUSTES_ARDAMAR = {
    # nivel 82 (rara: misiones de la cadena y secundarias)
    8062: {"tipo": "tela", "nivel": 82, "mana": 470, "vida": 150},                          # robe of the underworld → túnica de la Cancillería
    22532: {"tipo": "cuero", "nivel": 82, "vida": 340, "distancia": 8},                     # thundersoul tabard → jubón del Coto Real
    11686: {"tipo": "placas", "nivel": 82, "vida": 380, "escudo": 6},                       # royal draken mail → cota de la Guardia de la Puerta
    22062: {"tipo": "placas", "nivel": 82, "vida": 180},                                    # werewolf helmet → yelmo de Puerta Vieja
    3296: {"nivel": 82, "cuerpo": 8},                                                       # warlord sword → espada del Camino Real
    20086: {"nivel": 82, "distancia": 8},                                                   # umbral crossbow → ballesta de la Puerta
    35521: {"nivel": 82, "nivel_magico": 8},                                                # jungle rod → vara de los Viñedos
    35522: {"nivel": 82, "nivel_magico": 8},                                                # jungle wand → varita del Ocaso
    # nivel 88 (épica: «El Regente de los Ecos» y el Palacio de las Voces)
    29423: {"tipo": "tela", "nivel": 88, "mana": 520, "vida": 175},                         # dream shroud → manto del Regente
    13994: {"tipo": "cuero", "nivel": 88, "vida": 390, "distancia": 10},                    # depth lorica → loriga de los Ecos
    13993: {"tipo": "placas", "nivel": 88, "vida": 440, "escudo": 8},                       # ornate chestplate → coraza de la Corona
    31577: {"tipo": "placas", "nivel": 88, "vida": 210},                                    # terra helmet → yelmo del Palacio
    35516: {"tipo": "placas", "nivel": 88, "vida": 230, "armadura": 2},                     # exotic legs → grebas del Jurado
    7450: {"nivel": 88, "cuerpo": 10},                                                      # hammer of prophecy → martillo de la Proclama
    20083: {"nivel": 88, "distancia": 10},                                                  # umbral bow → arco del Heraldo
    27458: {"nivel": 88, "nivel_magico": 10},                                               # rod of destruction → vara de la Corona
    27457: {"nivel": 88, "nivel_magico": 10},                                               # wand of destruction → varita del Regente
}
AJUSTES.update(AJUSTES_ARDAMAR)
# Umbral de Brasa (región 10, 90-100; vault OT-MMO/mapas/region-10/plano.md §10): misiones y Cámara del Noveno Sello
AJUSTES_UMBRAL = {
    # nivel 92 (rara: misiones de la cadena y secundarias)
    22534: {"tipo": "tela", "nivel": 92, "mana": 500, "vida": 160},                          # firemind raiment → túnica de la Vigía
    22530: {"tipo": "cuero", "nivel": 92, "vida": 360, "distancia": 9},                     # firesoul tabard → tabardo de la Guardia de la Grieta
    22518: {"tipo": "placas", "nivel": 92, "vida": 410, "escudo": 7},                       # fireheart cuirass → coraza de la Grieta
    3387: {"tipo": "placas", "nivel": 92, "vida": 195},                                     # demon helmet → yelmo de basalto
    8096: {"nivel": 92, "cuerpo": 9},                                                       # hellforged axe → hacha de la Guardia
    49520: {"nivel": 92, "distancia": 9},                                                   # inferniarch bow → arco de los Llanos
    49529: {"nivel": 92, "nivel_magico": 9},                                                # inferniarch rod → vara de la Contención
    49528: {"nivel": 92, "nivel_magico": 9},                                                # inferniarch wand → varita de la Escoria
    # nivel 98 (épica: «El Portaascuas» y la Cámara del Noveno Sello)
    39164: {"tipo": "tela", "nivel": 98, "mana": 560, "vida": 190},                         # dawnfire sherwani → manto del Noveno Sello
    39166: {"tipo": "tela", "nivel": 98, "mana": 300, "vida": 120},                         # dawnfire pantaloons → calzas de la Lectora
    8058: {"tipo": "cuero", "nivel": 98, "vida": 420, "distancia": 11},                     # molten plate → coraza de colada
    49532: {"tipo": "cuero", "nivel": 98, "vida": 220, "distancia": 4},                     # hellstalker visor → visera del Carcelero
    8053: {"tipo": "placas", "nivel": 98, "vida": 480, "escudo": 9},                        # fireborn giant armor → armadura del Umbral
    3400: {"tipo": "placas", "nivel": 98, "vida": 230},                                     # dragon scale helmet → yelmo de los Ocho Fuegos
    37607: {"tipo": "placas", "nivel": 98, "vida": 250, "armadura": 2},                     # green demon legs → grebas del Portaascuas
    49530: {"nivel": 98, "cuerpo": 11},                                                     # inferniarch slayer → espada del Portaascuas
    49522: {"nivel": 98, "distancia": 11},                                                  # inferniarch arbalest → ballesta del Faro
    49885: {"nivel": 98, "nivel_magico": 11},                                               # rending inferniarch rod → vara de las Cadencias
    49882: {"nivel": 98, "nivel_magico": 11},                                               # rending inferniarch wand → varita de las Ascuas
}
AJUSTES.update(AJUSTES_UMBRAL)
# Dungeons HEROICAS (26-oct; vault OT-MMO/dungeons/heroicas.md, plan de raids §13.5-8): equipo de ÍNDICE 110, nivel para
# equipar 100 (el máximo). Lo sueltan los jefes heroicos y lo vende Aurelia en Vigilia por emblemas del Faro
# (server/scripts/heroicas). Bonus ≈ ×1,2 sobre las piezas épicas de nivel 98 de la Cámara del Noveno Sello.
AJUSTES_HEROICA = {
    # tela (Hechicero, Druida, Brujo)
    39151: {"tipo": "tela", "nivel": 100, "nivel_magico": 2, "mana": 300, "vida": 130},             # arcanomancer regalia → diadema del Faro
    34096: {"tipo": "tela", "nivel": 100, "nivel_magico": 1, "mana": 670, "vida": 230},             # soulshroud → manto del Faro
    34093: {"tipo": "tela", "nivel": 100, "mana": 360, "vida": 145},                                # soulstrider → calzas del Faro
    43887: {"tipo": "tela", "nivel": 100, "mana": 160, "vida": 90, "velocidad": 10},                # sanguine galoshes → sandalias del Faro
    # cuero (Cazador)
    39149: {"tipo": "cuero", "nivel": 100, "vida": 265, "distancia": 5},                            # alicorn headguard → capucha del Faro
    34094: {"tipo": "cuero", "nivel": 100, "vida": 500, "distancia": 13},                           # soulshell → jubón del Faro
    43881: {"tipo": "cuero", "nivel": 100, "vida": 300, "distancia": 6},                            # sanguine greaves → perneras del Faro
    34098: {"tipo": "cuero", "nivel": 100, "vida": 170, "distancia": 3, "velocidad": 10},           # pair of soulstalkers → botas de rastreo del Faro
    # placas (Guardián)
    39148: {"tipo": "placas", "nivel": 100, "vida": 275, "escudo": 2},                              # spiritthorn helmet → yelmo del Faro
    39147: {"tipo": "placas", "nivel": 100, "vida": 580, "escudo": 11},                             # spiritthorn armor → coraza del Faro
    43876: {"tipo": "placas", "nivel": 100, "vida": 300, "armadura": 3},                            # sanguine legs → grebas del Faro
    34097: {"tipo": "placas", "nivel": 100, "vida": 190, "escudo": 2, "velocidad": 10},             # pair of soulwalkers → escarpes del Faro
    # armas y escudo
    43882: {"nivel": 100, "nivel_magico": 13},                                                      # sanguine coil → varita del Faro
    43885: {"nivel": 100, "nivel_magico": 13},                                                      # sanguine rod → vara del Faro
    43877: {"nivel": 100, "distancia": 13},                                                         # sanguine bow → arco del Faro
    43864: {"nivel": 100, "cuerpo": 13},                                                            # sanguine blade → espada del Faro (una mano)
    34099: {"nivel": 100, "escudo": 4, "vida": 200},                                                # soulbastion → escudo del Faro
    # accesorios (todas las clases)
    31621: {"nivel": 100, "vida": 120, "mana": 120},                                                # blister ring → anillo del Faro
    31631: {"nivel": 100, "vida": 150, "mana": 150},                                                # cobra amulet → amuleto del Faro
}
AJUSTES.update(AJUSTES_HEROICA)
# R1 El Primer Farero (28-oct; vault OT-MMO/raids/r1-primer-farero.md, plan de raids §13.6): equipo de ÍNDICE 120, nivel para
# equipar 100. Lo sueltan los jefes de la raid a dados (server/scripts/raid/farero.lua). Bonus ≈ ×1,15-1,2 sobre su pareja
# heroica de 110 y el total de armadura/defensa/ataque ×1,1 del de la pareja (igualar_raid). Bardo y Gunslinger llevan el cuero;
# sus armas de 120 quedan pendientes de arte propio.
AJUSTES_RAID = {
    # tela (Hechicero, Druida, Brujo)
    28714: {"tipo": "tela", "nivel": 100, "nivel_magico": 2, "mana": 350, "vida": 155},             # falcon circlet → diadema del Primer Farero
    39165: {"tipo": "tela", "nivel": 100, "nivel_magico": 2, "mana": 780, "vida": 270},             # midnight tunic → túnica del Primer Farero
    39167: {"tipo": "tela", "nivel": 100, "nivel_magico": 1, "mana": 420, "vida": 170},             # midnight sarong → calzas del Primer Farero
    43884: {"tipo": "tela", "nivel": 100, "mana": 190, "vida": 105, "velocidad": 12},               # sanguine boots → sandalias del Primer Farero
    # cuero (Cazador, Bardo, Gunslinger)
    36670: {"tipo": "cuero", "nivel": 100, "vida": 310, "distancia": 6},                            # eldritch cowl → capucha del Primer Farero
    51263: {"tipo": "cuero", "nivel": 100, "vida": 590, "distancia": 15},                           # norcferatu bloodhide → jubón del Primer Farero
    51265: {"tipo": "cuero", "nivel": 100, "vida": 350, "distancia": 7},                            # norcferatu thornwraps → perneras del Primer Farero
    31617: {"tipo": "cuero", "nivel": 100, "vida": 200, "distancia": 4, "velocidad": 12},           # winged boots → botas del Primer Farero
    # placas (Guardián)
    40588: {"tipo": "placas", "nivel": 100, "vida": 320, "escudo": 3},                              # antler-horn helmet → yelmo del Primer Farero
    28719: {"tipo": "placas", "nivel": 100, "vida": 680, "escudo": 13},                             # falcon plate → coraza del Primer Farero
    13999: {"tipo": "placas", "nivel": 100, "vida": 350, "armadura": 4},                            # ornate legs → grebas del Primer Farero
    39158: {"tipo": "placas", "nivel": 100, "vida": 220, "escudo": 3, "velocidad": 12},             # frostflower boots → escarpes del Primer Farero
    # armas y escudo
    36668: {"tipo": "arma", "clases": "1,11", "nivel": 100, "nivel_magico": 15},                    # eldritch wand → varita del Primer Farero
    36669: {"tipo": "arma", "clases": "2", "nivel": 100, "nivel_magico": 15},                       # gilded eldritch wand → vara del Primer Farero
    36664: {"tipo": "arma", "clases": "3", "nivel": 100, "distancia": 15},                          # eldritch bow → arco del Primer Farero
    30398: {"tipo": "arma", "clases": "4", "nivel": 100, "cuerpo": 15, "ataque": 7},                # cobra sword → espada del Primer Farero (una mano;
                                                                                                    # 52 + 7 ≈ (8 + 46 de fuego de la heroica) × 1,1)
    36656: {"tipo": "escudo", "nivel": 100, "escudo": 5, "vida": 240},                              # eldritch shield → escudo del Primer Farero
    # accesorios (todas las clases)
    32636: {"tipo": "accesorio", "clases": "", "nivel": 100, "vida": 140, "mana": 140},             # ring of souls → anillo del Primer Farero
    34158: {"tipo": "accesorio", "clases": "", "nivel": 100, "vida": 175, "mana": 175},             # lion amulet → amuleto del Primer Farero
}
AJUSTES.update(AJUSTES_RAID)
# pieza de raid -> pareja heroica de 110 de la misma ranura (para igualar armadura/defensa/ataque ×1,1)
PAREJAS_RAID = {28714: 39151, 39165: 34096, 39167: 34093, 43884: 43887, 36670: 39149, 51263: 34094, 51265: 43881, 31617: 34098,
                40588: 39148, 28719: 39147, 13999: 43876, 39158: 34097, 36668: 43882, 36669: 43885, 36664: 43877, 30398: 43864,
                36656: 34099, 32636: 31621, 34158: 31631}
FACTOR_RAID = 1.1
# Daño de las varitas: el de su pareja heroica ×1,1 (va en items.xml).
DANIO_RAID = {36668: {"fromDamage": 124, "toDamage": 138}, 36669: {"fromDamage": 110, "toDamage": 136}}
ALCANCE_RAID = {36668: 6, 36669: 6}  # las varitas eldritch de Tibia no traen «range» (se añade)
# Arcos y ballestas del Cazador (31-oct, vault OT-MMO/clases/cazador.md): +1 casilla de alcance sobre el de Tibia. El
# Cazador es la clase de la distancia (las pistolas llegan a 5, la metralleta a 4); el rifle del Gunslinger no es arco.
ALCANCE_ARCO_EXTRA = 1
# Crafteo de índice 110 (27-oct; vault OT-MMO/equipo/crafteo-110.md): la tercera vía hacia la raid, junto a las heroicas y
# Aurelia. Cada pieza crafteada vale lo MISMO que su pareja heroica (mismos bonus; armadura/defensa/ataque corregidos para
# que el total sea igual aunque la base de Tibia cambie): pieza crafteada -> pieza heroica. Las recetas están en
# server/scripts/crafteo/crafteo.lua. El Bardo craftea sus tres instrumentos del Faro (60112, 60125, 60138: sin arte nuevo).
PAREJAS_CRAFTEO = {
    # tela (Hechicero, Druida, Brujo) · Sastrería
    44637: 39151,   # stoic iks headpiece → diadema del Crisol
    44619: 34096,   # stoic iks cuirass → túnica del Crisol
    44643: 34093,   # stoic iks faulds → calzas del Crisol
    44649: 43887,   # stoic iks sandals → sandalias del Crisol
    # cuero (Cazador, Bardo) · Sastrería
    34156: 39149,   # lion spangenhelm → casco del Crisol
    31579: 34094,   # embrace of nature → jubón del Crisol
    36667: 43881,   # eldritch breeches → perneras del Crisol
    39161: 34098,   # feverbloom boots → botas del Crisol
    # placas (Guardián) · Herrería
    49531: 39148,   # maliceforged helmet → yelmo del Crisol
    44621: 39147,   # dauntless dragon scale armor → coraza del Crisol
    28720: 43876,   # falcon greaves → grebas del Crisol
    30394: 34097,   # cobra boots → escarpes del Crisol
    # armas · Carpintería (varita, vara, arco) y Herrería (espada, escudo)
    39162: 43882,   # naga wand → varita del Crisol (Hechicero, Brujo)
    39163: 43885,   # naga rod → vara del Crisol (Druida)
    28718: 43877,   # falcon bow → arco del Crisol (Cazador)
    34155: 43864,   # lion longsword → espada del Crisol (Guardián, una mano)
    28721: 34099,   # falcon shield → escudo del Crisol (Guardián)
}
# Daño de las varitas igual que el de su pareja heroica (va en items.xml, no en la tabla).
DANIO_CRAFTEO = {39162: {"fromDamage": 113, "toDamage": 125, "range": 6}, 39163: {"fromDamage": 100, "toDamage": 124, "range": 6}}
for _c, _h in PAREJAS_CRAFTEO.items():
    AJUSTES[_c] = {"tipo": AJUSTES_HEROICA[_h].get("tipo", ""), "nivel": 100}
    if _c in (39162, 39163, 28718, 34155):
        AJUSTES[_c]["tipo"] = "arma"
        AJUSTES[_c]["clases"] = {39162: "1,11", 39163: "2", 28718: "3", 34155: "4"}[_c]
    elif _c == 28721:
        AJUSTES[_c]["tipo"] = "escudo"
# Crafteo de los tramos 20-90 (27-oct; vault OT-MMO/equipo/crafteo-tramos.md): pieza crafteada -> (pieza de misión «rara» de su
# región, tipo, clases, nivel). Compite sin superarla: bonus al FACTOR_TRAMOS de los de su pareja y el mismo total de armadura,
# defensa y ataque (el ataque del arco solo si la pareja también es arco o ballesta); las varitas, el daño de la pareja al factor.
FACTOR_TRAMOS = 0.9
NIVEL_ARMAS_TA = 17  # en las Tierras Altas no hay armas de misión: pareja = las de la Cripta (20), a nivel 17
PAREJAS_TRAMOS = {
    # Tierras Altas (oficio 9, personaje 13)
    3562: (8042, "tela", None, None),   # Túnica del Norte
    6095: (3402, "cuero", None, None),   # Jubón del Norte
    3397: (3377, "placas", None, None),   # Coraza del Norte
    7385: (3324, "arma", '4', NIVEL_ARMAS_TA),   # Espada del Norte
    8029: (7378, "arma", '3', NIVEL_ARMAS_TA),   # Arco del Norte
    17111: (8083, "arma", '2', NIVEL_ARMAS_TA),   # Vara del Norte
    21348: (8093, "arma", '1,11', NIVEL_ARMAS_TA),   # Varita del Norte
    # Marismas de Cenagal (oficio 10, personaje 20)
    21164: (8064, "tela", None, None),   # Túnica de Turbera
    8059: (8044, "cuero", None, None),   # Jubón de Turbera
    3380: (3370, "placas", None, None),   # Coraza de Turbera
    3318: (7449, "arma", '4', None),   # Hacha de Turbera
    12733: (9378, "arma", '3', None),   # Arco de Turbera
    36674: (3065, "arma", '2', None),   # Vara de Turbera
    21350: (3073, "arma", '1,11', None),   # Varita de Turbera
    # Costa de las Campanas (oficio 10, personaje 30)
    8038: (10439, "tela", None, None),   # Túnica de Salmuera
    8057: (8041, "cuero", None, None),   # Jubón de Salmuera
    19358: (3386, "placas", None, None),   # Coraza de Salmuera
    3333: (3295, "arma", '4', None),   # Maza de Salmuera
    8021: (3349, "arma", '3', None),   # Ballesta de Salmuera
    28716: (3067, "arma", '2', None),   # Vara de Salmuera
    22183: (3071, "arma", '1,11', None),   # Varita de Salmuera
    # Cicatriz de Vidrio (oficio 11, personaje 40)
    14086: (826, "tela", None, None),   # Túnica de Hollín
    22531: (7993, "cuero", None, None),   # Jubón de Hollín
    8054: (8051, "placas", None, None),   # Coraza de Hollín
    3334: (3320, "arma", '4', None),   # Espada de Hollín
    14247: (16163, "arma", '3', None),   # Ballesta de Hollín
    36675: (8082, "arma", '2', None),   # Vara de Hollín
    22765: (12741, "arma", '1,11', None),   # Varita de Hollín
    # Isla de la Raíz Antigua (oficio 12, personaje 50)
    19391: (825, "tela", None, None),   # Túnica de Savia
    22533: (22085, "cuero", None, None),   # Jubón de Savia
    8055: (3399, "placas", None, None),   # Coraza de Savia
    7389: (7391, "arma", '4', None),   # Hacha de Savia
    8030: (25735, "arma", '3', None),   # Arco de Savia
    49886: (16117, "arma", '2', None),   # Vara de Savia
    25700: (16096, "arma", '1,11', None),   # Varita de Savia
    # Bóvedas de Micelio (oficio 12, personaje 60)
    29418: (8040, "tela", None, None),   # Túnica de Chitina
    27648: (3404, "cuero", None, None),   # Jubón de Chitina
    8056: (8862, "placas", None, None),   # Coraza de Chitina
    7422: (16162, "arma", '4', None),   # Martillo de Chitina
    14246: (7367, "arma", '3', None),   # Arco de Chitina
    49887: (47372, "arma", '2', None),   # Vara de Chitina
    28825: (25760, "arma", '1,11', None),   # Varita de Chitina
    # Mesetas del Viento Roto (oficio 13, personaje 70)
    22535: (11687, "tela", None, None),   # Túnica del Vendaval
    32628: (16105, "cuero", None, None),   # Jubón del Vendaval
    3388: (11651, "placas", None, None),   # Coraza del Vendaval
    3288: (3319, "arma", '4', None),   # Espada del Vendaval
    22866: (8023, "arma", '3', None),   # Arco del Vendaval
    47373: (30400, "arma", '2', None),   # Vara del Vendaval
    29425: (30399, "arma", '1,11', None),   # Varita del Vendaval
    # Ruinas de Ardamar (oficio 14, personaje 80)
    22537: (8062, "tela", None, None),   # Túnica de la Puerta
    40591: (22532, "cuero", None, None),   # Jubón de la Puerta
    22520: (11686, "placas", None, None),   # Coraza de la Puerta
    7455: (3296, "arma", '4', None),   # Hacha de la Puerta
    22867: (20086, "arma", '3', None),   # Ballesta de la Puerta
    43886: (35521, "arma", '2', None),   # Vara de la Puerta
    28826: (35522, "arma", '1,11', None),   # Varita de la Puerta
    # Umbral de Brasa (oficio 15, personaje 90; 30-oct, auditoría del botín: el tramo 90-100 no tenía equipo de crafteo)
    22536: (22534, "tela", None, None),   # Túnica de Brasa (thundermind raiment)
    16110: (22530, "cuero", None, None),   # Jubón de Brasa (prismatic armor)
    22519: (22518, "placas", None, None),   # Coraza de Brasa (fireheart hauberk)
    8097: (8096, "arma", '4', None),   # Hacha de Brasa (solar axe)
    27456: (49520, "arma", '3', None),   # Ballesta de Brasa (crossbow of destruction)
    49884: (49529, "arma", '2', None),   # Vara de Brasa (siphoning inferniarch wand)
    49883: (49528, "arma", '1,11', None),   # Varita de Brasa (draining inferniarch wand)
}
for _c, (_p, _t, _cl, _n) in PAREJAS_TRAMOS.items():
    AJUSTES[_c] = {"tipo": _t, "nivel": _n or AJUSTES[_p]["nivel"]}
    if _cl:
        AJUSTES[_c]["clases"] = _cl
# ── Botín por tramos (30-oct; vault OT-MMO/equipo/auditoria-botin.md, scripts/generar-botin.py) ─────────────────────
# Escalera de cada tramo: monstruos < misiones ≈ crafteo < DUNGEON (fuente principal) < heroica 110 < raid 120.
# 1) Un id = un nivel: 3571 (capa de la Fortaleza, 8), 3069 (vara de Gorruk, 19) y 3066 (vara del kit del Druida, 1) se
#    usaban también en el Micelio y el Archivo con nivel 62/68 y quedaban sin poder equiparse donde se dan primero. Vuelven a
#    su nivel; el Micelio y el Archivo usan piezas propias (AJUSTES_MICELIO: 3404, 47372, 28717).
AJUSTES_BOTIN = {3571: dict(AJUSTES[3571]), 3066: dict(AJUSTES[3066]), 3069: {"nivel": 19}}
# Daño de varitas y varas (va en items.xml): las de las dungeons suben con el tramo, como los instrumentos de Disonancia del
# mismo nivel (arte/bardo/instrumentos.json). Las varas nuevas del Micelio y el Archivo (antes 3069, 23-37, y 3066, 8-18) y
# las de Tibia que rompían la escalera: Cripta 23-37 (por debajo de las de misión de su región, 37-53), Fundición igual que
# el Bastión, Archivo 44-62 (por debajo del Santuario) y Palacio por debajo de la Batería.
DANIO_BOTIN = {47372: {"fromDamage": 80, "toDamage": 100}, 28717: {"fromDamage": 80, "toDamage": 100},
               12603: {"fromDamage": 80, "toDamage": 100}, 8093: {"fromDamage": 40, "toDamage": 56}, 8083: {"fromDamage": 40, "toDamage": 56},
               8094: {"fromDamage": 60, "toDamage": 80}, 12732: {"fromDamage": 60, "toDamage": 80},
               27457: {"fromDamage": 88, "toDamage": 110}, 27458: {"fromDamage": 88, "toDamage": 110}}
# 2) La Cripta del Rey Hueco (dungeon 22-26) soltaba piezas de nivel 20, por debajo de las de misión de su región (24):
#    pasan a 24 (el centro de su rango, como el resto de dungeons) con vida y maná ×1,2.
CRIPTA = [22757, 8037, 32618, 8093, 8083, 51260, 17846, 10387, 7378, 5741, 3381, 3382, 3441, 3324]


def _r5(x):
    return int(5 * round(x / 5)) if x > 0 else 0


for _i in CRIPTA:
    _a = dict(AJUSTES[_i])
    _a["nivel"] = 24
    for _k in ("vida", "mana"):
        if _a.get(_k, 0) > 0:
            _a[_k] = _r5(_a[_k] * 1.2)
    AJUSTES_BOTIN[_i] = _a
# 3) Cada dungeon da TODAS las ranuras a las 7 clases (Bardo y Gunslinger: el cuero del Cazador y su arma en lugar del
#    arco, botin_dados.lua). Piezas nuevas por dungeon: (id, ranura, tipo). Pies, collar y anillo son para todas las clases
#    (tipo «accesorio»): no hay botas de Tibia sin usar para dar unas por tipo de armadura en los 11 tramos. Los nombres en
#    español van en el BOTIN de cada dungeon (server/scripts/<dungeon>/<dungeon>.lua).
#    Bonus = proporción de los de la pieza de cuerpo de su tipo en ese mismo botín (ref: tela, cuero, placas).
DUNGEON_NUEVAS = {
    "fortaleza": (8, (7991, 3571, 3359), [(3556, "pies", "accesorio"), (3009, "collar", "accesorio"), (3063, "anillo", "accesorio")]),
    "gorruk": (17, (8043, 7463, 3357), [(5461, "pies", "accesorio"), (3015, "collar", "accesorio"), (30279, "anillo", "accesorio")]),
    "cripta": (24, (8037, 17846, 3381), [(19374, "pies", "accesorio"), (3018, "collar", "accesorio"), (18935, "anillo", "accesorio")]),
    "abadia": (28, (3567, 8063, 21166), [(9383, "piernas", "tela"), (5918, "piernas", "cuero"), (3425, "escudo", "escudo"),
                                         (32098, "pies", "accesorio"), (3016, "collar", "accesorio"), (21955, "anillo", "accesorio")]),
    "bastion": (38, (10438, 10384, 8050), [(822, "piernas", "tela"), (6096, "cabeza", "cuero"), (24404, "piernas", "cuero"),
                                           (645, "piernas", "placas"), (6131, "escudo", "escudo"), (3554, "pies", "accesorio"),
                                           (3014, "collar", "accesorio"), (3006, "anillo", "accesorio")]),
    "fundicion": (48, (811, 8052, 8049), [(3407, "cabeza", "tela"), (16106, "piernas", "tela"), (3395, "cabeza", "cuero"),
                                          (14087, "piernas", "cuero"), (3384, "cabeza", "placas"), (3445, "escudo", "escudo"),
                                          (4033, "pies", "accesorio"), (3013, "collar", "accesorio"), (3007, "anillo", "accesorio")]),
    "santuario": (58, (824, 3394, 3360), [(9013, "cabeza", "tela"), (13996, "piernas", "tela"), (3406, "cabeza", "cuero"),
                                          (35517, "piernas", "cuero"), (3432, "escudo", "escudo"), (22086, "pies", "accesorio"),
                                          (3021, "collar", "accesorio"), (22170, "anillo", "accesorio")]),
    "archivo": (68, (8039, 8060, 8061), [(12599, "cabeza", "tela"), (40595, "piernas", "tela"), (32630, "cabeza", "cuero"),
                                         (40590, "piernas", "cuero"), (3418, "escudo", "escudo"), (21981, "pies", "accesorio"),
                                         (3019, "collar", "accesorio"), (31306, "anillo", "accesorio")]),
    "bateria": (78, (44623, 44622, 22526), [(21165, "cabeza", "tela"), (51266, "piernas", "tela"), (32100, "cabeza", "cuero"),
                                            (16111, "piernas", "cuero"), (3433, "escudo", "escudo"), (10200, "pies", "accesorio"),
                                            (21170, "collar", "accesorio"), (34080, "anillo", "accesorio")]),
    "palacio": (88, (29423, 13994, 13993), [(8864, "cabeza", "tela"), (34092, "piernas", "tela"), (29427, "cabeza", "cuero"),
                                            (8863, "piernas", "cuero"), (3419, "escudo", "escudo"), (3555, "pies", "accesorio"),
                                            (3055, "collar", "accesorio"), (3245, "anillo", "accesorio")]),
    "camara": (98, (39164, 8058, 8053), [(49533, "cabeza", "tela"), (22087, "piernas", "cuero"), (3439, "escudo", "escudo"),
                                         (10201, "pies", "accesorio"), (22767, "collar", "accesorio"), (20182, "anillo", "accesorio")]),
}


def _bonus_nueva(nivel, ranura, tipo, ref):
    """Bonus de una pieza nueva de dungeon a partir de las piezas de cuerpo de su botín (PROVISIONAL: medir con jugadores)."""
    t, c, p = (AJUSTES_BOTIN.get(i) or AJUSTES[i] for i in ref)
    b = {}
    if tipo == "tela":
        if ranura == "cabeza":
            b = {"nivel_magico": max(1, round(nivel / 10)), "mana": _r5(t.get("mana", 0) * 0.2)}
        else:  # piernas
            b = {"mana": _r5(t.get("mana", 0) * 0.55), "vida": _r5(t.get("vida", 0) * 0.6)}
    elif tipo == "cuero":
        if ranura == "cabeza":
            b = {"vida": _r5(c.get("vida", 0) * 0.5), "distancia": max(1, round(c.get("distancia", 0) * 0.4))}
        else:
            b = {"vida": _r5(c.get("vida", 0) * 0.55), "distancia": round(c.get("distancia", 0) * 0.25)}
    elif tipo == "placas":
        if ranura == "cabeza":
            b = {"vida": _r5(p.get("vida", 0) * 0.48)}
        else:
            b = {"vida": _r5(p.get("vida", 0) * 0.52), "armadura": 2 if nivel >= 38 else 1}
    elif tipo == "escudo":
        b = {"escudo": max(1, round(p.get("escudo", 0) * 0.6)), "vida": _r5(p.get("vida", 0) * 0.25)}
    elif ranura == "pies":
        b = {"vida": max(5, _r5(c.get("vida", 0) * 0.2)), "mana": _r5(t.get("mana", 0) * 0.2), "velocidad": 2 + nivel // 25}
    elif ranura == "collar":
        b = {"vida": max(5, _r5(c.get("vida", 0) * 0.25)), "mana": max(5, _r5(t.get("mana", 0) * 0.25))}
    elif ranura == "anillo":
        b = {"vida": max(5, _r5(c.get("vida", 0) * 0.15)), "mana": max(5, _r5(t.get("mana", 0) * 0.15))}
    return {k: v for k, v in b.items() if v}


for _d, (_niv, _ref, _piezas) in DUNGEON_NUEVAS.items():
    for _i, _ran, _tipo in _piezas:
        assert _i not in AJUSTES, (_d, _i)
        AJUSTES_BOTIN[_i] = {"tipo": _tipo, "clases": TIPO_CLASES[_tipo], "nivel": _niv, **_bonus_nueva(_niv, _ran, _tipo, _ref)}
AJUSTES.update(AJUSTES_BOTIN)
# 4) Índice de objeto para la puntuación (Equipo.puntuacion): heroicas y crafteo del Crisol 110, raid 120; el resto, su nivel.
INDICE_OBJETO = {**dict.fromkeys(AJUSTES_HEROICA, 110), **dict.fromkeys(PAREJAS_CRAFTEO, 110), **dict.fromkeys(AJUSTES_RAID, 120)}
# 5) Instrumentos del Bardo y armas del Gunslinger: su escalera (arte/bardo/instrumentos.json, arte/gunslinger/armas.json,
#    Bardo.TRAMOS y Gunslinger.TRAMOS) pasa a los niveles de las piezas de dungeon (1, 8, 13, 17, 28, 38 … 88, 98, 100):
#    antes el dungeon de nivel 36 les daba un arma de 30, por debajo del arco del Cazador (38) del mismo botín.

MIGRACION = "congruencia-3nov"  # 3-nov: piezas que daban habilidades de otra clase (congruencia())  # antes «botin-tramos» 30-oct: auditoría del botín por tramos (antes «raid-farero-120»)  # 28-oct: añade las piezas de índice 120 de la raid (antes «crafteo-tramos»)
# semilla.lua tiene UNA sola EquipoMigracion: lleva las piezas de la Costa, la Cicatriz, la Raíz, el Micelio, las Mesetas y
# Ardamar además de las del Umbral, para que una base que aún no aplicó «costa-30-40», «cicatriz-40-50», «raiz-50-60»,
# «micelio-60-70», «mesetas-70-80» o «ardamar-80-90» las reciba igual (equipo.lua solo toca las filas que nadie ha editado:
# en una base que ya las aplicó, esas filas tienen actualizado_por y no se repiten)
# (desde «heroicas-110» también las del Umbral, «umbral-90-100», por la misma razón; desde «crafteo-110», las heroicas)
MIGRACION_FILAS = {**AJUSTES_COSTA, **AJUSTES_CICATRIZ, **AJUSTES_RAIZ, **AJUSTES_MICELIO, **AJUSTES_MESETAS, **AJUSTES_ARDAMAR, **AJUSTES_UMBRAL,
                   **AJUSTES_HEROICA, **dict.fromkeys(PAREJAS_CRAFTEO), **dict.fromkeys(PAREJAS_TRAMOS), **AJUSTES_RAID,
                   **AJUSTES_BOTIN}
CONGRUENTES = set()  # las rellena congruencia() al leer la semilla
# (desde «botin-tramos» también los instrumentos y armas de clase, que cambian de nivel: se añaden en escribir_semilla)


def clases_de(voc):
    return sorted({CLASE[v] for v in re.findall(r"(\w+);true", voc.lower()) if v in CLASE})


def clasificar(nombre, ranura, arma, clases_tibia):
    """(tipo, clases) por defecto; clases = ids separados por coma, '' = todas."""
    n = nombre.lower()
    if "quiver" in n:
        return "arma", "3"
    if arma == "wand":
        return "arma", "2" if "rod" in n else "1,11"  # varitas: Hechicero y Brujo
    if arma in ("distance", "ammunition", "ammo", "missile"):
        return "arma", "3"
    if arma in ("sword", "axe", "club"):
        return "arma", "4"
    if arma == "shield":
        return "escudo", "4"
    if arma == "spellbook":
        return "libro", "1,2,11"
    if ranura in ("collar", "anillo"):
        return "accesorio", ""
    if clases_tibia and set(clases_tibia) <= {1, 2}:
        return "tela", "1,2,11"
    if clases_tibia == [3]:
        return "cuero", TIPO_CLASES["cuero"]
    if clases_tibia == [4]:
        return "placas", "4"
    for tipo, patron in (("tela", TELA), ("cuero", CUERO), ("placas", PLACAS)):
        if re.search(patron, n):
            return tipo, TIPO_CLASES[tipo]
    return "", ""


def semilla():
    """Lee el items.xml de Canary y devuelve las filas de otmmo_equipo y los ids de equipo."""
    filas, equipo = [], set()
    for it in ET.parse(ORIGEN).getroot():
        if it.get("id") is None:
            continue
        at = {a.get("key"): a for a in it.findall("attribute")}
        script = at.get("script")
        if script is None or "moveevent" not in (script.get("value") or ""):
            continue
        sub = {a.get("key"): a.get("value") for a in script.findall("attribute")}
        arma = (at["weaponType"].get("value") if "weaponType" in at else sub.get("weaponType")) or ""
        ranura = RANURA.get(sub.get("slot") or (at["slotType"].get("value") if "slotType" in at else ""), "")
        if not ranura and arma and arma != "fist":
            ranura = "municion" if arma in ("ammunition", "ammo") else "mano"
        voc = sub.get("vocation", "")
        if not ranura or ("monk;true" in voc.lower() and not clases_de(voc)):
            continue  # mochilas y equipo del Monje
        item_id = int(it.get("id"))
        equipo.add(item_id)
        nombre = it.get("name") or ""
        tipo, clases = clasificar(nombre, ranura, arma, clases_de(voc))
        b = dict.fromkeys(COLUMNAS, 0)
        for clave, col in BONUS_TIBIA.items():
            if clave in at:
                b[col] = max(b[col], int(at[clave].get("value")))
        fila = {"id": item_id, "nombre": nombre, "ranura": ranura, "tipo": tipo, "clases": clases,
                "nivel": int(sub.get("level", 0) or 0), **b,
                "base_armadura": int(at["armor"].get("value")) if "armor" in at else 0,
                "base_ataque": int(at["attack"].get("value")) if "attack" in at else 0,
                "base_defensa": int(at["defense"].get("value")) if "defense" in at else 0}
        ajuste = AJUSTES.get(item_id, {})
        if "tipo" in ajuste and "clases" not in ajuste:
            fila["clases"] = TIPO_CLASES.get(ajuste["tipo"], "")
        fila.update(ajuste)
        filas.append(fila)
    igualar_crafteo(filas)
    igualar_raid(filas)
    CONGRUENTES.update(congruencia(filas))
    return filas, equipo


# Congruencia (3-nov, vault OT-MMO/equipo/plan-estadisticas-gemas-almas.md §1): una pieza solo da las habilidades que usan
# TODAS las clases que pueden llevarla. Magos (1,2,11) nivel mágico; Cazador y Gunslinger (3,13) distancia; Guardián (4)
# cuerpo a cuerpo y escudo; Bardo (12) nivel mágico y cuerpo a cuerpo (instrumentos de Guerra = maza). Un escudo de Tibia solo para magos es un libro. Un
# accesorio para todos con habilidad pasa a ser de las clases de su habilidad más alta. Lo que no cuadra se mueve a la habilidad
# principal de la pieza (si está a 0) o se quita.
HAB_CLASE = {"1": {"nivel_magico"}, "2": {"nivel_magico"}, "11": {"nivel_magico"}, "3": {"distancia"},
             "13": {"distancia"}, "12": {"nivel_magico", "cuerpo"}, "4": {"cuerpo", "escudo"}}
CLASES_HAB = {"nivel_magico": "1,2,11,12", "distancia": "3,13", "cuerpo": "4", "escudo": "4"}
HABILIDADES = ("nivel_magico", "distancia", "cuerpo", "escudo")
# Por tipo de armadura manda el tipo, no la suma de clases: el cuero da distancia (el Bardo, que lo comparte, saca nivel
# mágico y cuerpo a cuerpo del instrumento, los accesorios y las gemas). Armas y accesorios: lo que usan sus clases.
TIPO_HAB = {"tela": {"nivel_magico"}, "libro": {"nivel_magico"}, "cuero": {"distancia"}, "placas": {"cuerpo", "escudo"},
            "escudo": {"escudo", "cuerpo"}}


def congruencia(filas):
    """Arregla las piezas incongruentes; devuelve sus ids (van a la migración)."""
    cambiadas = set()
    for f in filas:
        antes = (f["tipo"], f["clases"], *(f[h] for h in HABILIDADES))
        usa = [h for h in HABILIDADES if f[h] > 0]
        if f["tipo"] == "escudo" and f["nivel_magico"] > 0 and not f["cuerpo"] and not f["escudo"]:
            f["tipo"], f["clases"] = "libro", TIPO_CLASES["libro"]  # escudo de mago de Tibia (spellbooks nuevos)
        if not f["clases"] and usa:  # para todos con habilidad: se queda la más alta (cuerpo y escudo van juntos)
            mayor = max(usa, key=lambda h: f[h])
            for h in usa:
                if h != mayor and not {h, mayor} <= {"cuerpo", "escudo"}:
                    f[h] = 0
            f["clases"] = CLASES_HAB[mayor]
        if f["clases"]:
            ok = TIPO_HAB.get(f["tipo"]) or set.intersection(*(HAB_CLASE.get(c, set()) for c in f["clases"].split(",")))
            principal = next((h for h in HABILIDADES if h in ok), None)
            for h in usa:
                if h not in ok:
                    if principal and f[principal] == 0:
                        f[principal] = f[h]
                    f[h] = 0
        if antes != (f["tipo"], f["clases"], *(f[h] for h in HABILIDADES)):
            cambiadas.add(f["id"])
    return cambiadas


def igualar_crafteo(filas):
    """Pieza crafteada de índice 110 = su pareja heroica: mismos bonus y el mismo total de armadura/defensa/ataque."""
    por_id = {f["id"]: f for f in filas}
    for c, h in PAREJAS_CRAFTEO.items():
        fc, fh = por_id[c], por_id[h]
        for col in COLUMNAS:
            fc[col] = fh[col]
        for col in ("armadura", "defensa", "ataque"):
            fc[col] = fh[col] + fh["base_" + col] - fc["base_" + col]
    for c, (h, _t, _cl, _n) in PAREJAS_TRAMOS.items():
        fc, fh = por_id[c], por_id[h]
        for col in COLUMNAS:
            if col not in ("armadura", "defensa", "ataque"):
                fc[col] = int(fh[col] * FACTOR_TRAMOS + 0.5) if fh[col] > 0 else fh[col]
        for col in ("armadura", "defensa", "ataque"):
            if col == "ataque" and _t == "arma" and _cl == "3" and not re.search(r"bow", fh["nombre"]):
                fc[col] = 0  # pareja lanza o estrella: el arco se queda con su ataque de Tibia
                continue
            fc[col] = fh[col] + fh["base_" + col] - fc["base_" + col]


def igualar_raid(filas):
    """Pieza de raid de índice 120: armadura/defensa/ataque totales = los de su pareja heroica ×FACTOR_RAID."""
    por_id = {f["id"]: f for f in filas}
    for r, h in PAREJAS_RAID.items():
        fr, fh = por_id[r], por_id[h]
        for col in ("armadura", "defensa", "ataque"):
            if col == "ataque" and "ataque" in AJUSTES_RAID[r]:
                continue  # la pareja pega con elemento (no está en la tabla): el ataque se fijó a mano
            total = fh[col] + fh["base_" + col]
            if total > 0:
                fr[col] = int(round(total * FACTOR_RAID)) - fr["base_" + col]


def escribir_semilla(filas):
    orden = ["id", "nombre", "ranura", "tipo", "clases", "nivel", *COLUMNAS, "base_armadura", "base_ataque", "base_defensa"]
    lineas = ["-- GENERADO por scripts/generar-items.py: no editar a mano. Valores iniciales de otmmo_equipo; después manda el panel.",
              "-- Orden: " + ", ".join(orden), "EquipoSemilla = {"]
    for f in filas:
        lineas.append("\t{ " + ", ".join(f'"{f[c]}"' if isinstance(f[c], str) else str(f[c]) for c in orden) + " },")
    lineas.append("}")
    # Filas que ya existían en la base cuando se decidieron: equipo.lua las aplica una vez (EquipoMigracion).
    cols = ["tipo", "clases", "nivel", *COLUMNAS]
    lineas.append(f'EquipoMigracion = {{ nombre = "{MIGRACION}", filas = {{')
    por_id = {f["id"]: f for f in filas}
    clase = {f["id"] for f in filas if 60100 <= f["id"] <= 60199}  # instrumentos y armas del Gunslinger (botin-tramos)
    for item_id in sorted(set(MIGRACION_FILAS) | clase | CONGRUENTES):   # las de la Etapa B y Cenagal («cenagal-20-30») ya se aplicaron
        f = por_id[item_id]
        lineas.append("\t{ " + ", ".join([str(item_id)] + [f'"{f[c]}"' if isinstance(f[c], str) else str(f[c]) for c in cols]) + " },")
    lineas.append("} }")
    lineas.append("-- Orden de EquipoMigracion.filas: id, " + ", ".join(cols))
    # Índice de objeto (Equipo.puntuacion): solo las piezas cuyo índice no es su nivel para equipar.
    lineas.append("EquipoIndice = { " + ", ".join(f"[{i}] = {n}" for i, n in sorted(INDICE_OBJETO.items())) + " }")
    SEMILLA.parent.mkdir(parents=True, exist_ok=True)
    SEMILLA.write_text("\n".join(lineas) + "\n", encoding="utf-8")


def otsp():
    """Objetos propios con arte del OpenTibia Sprite Pack (ids 60000+, sus appearances los escribe importar-otsp.py):
    el <item> de cada uno y, si se equipa, su fila de otmmo_equipo. Datos en arte/otsp/seleccion.json, campo «item»."""
    if not OTSP.exists():
        return "", []
    xml, filas = [], []
    for o in json.loads(OTSP.read_text(encoding="utf-8")).get("objetos", []):
        it = o["item"]
        xml.append(f'\t<item id="{o["id"]}" article={quoteattr(it["articulo"])} name={quoteattr(it["nombre"])} plural={quoteattr(it["plural"])}>')
        for k, v in it.get("atributos", {}).items():
            xml.append(f'\t\t<attribute key="{k}" value={quoteattr(str(v))}/>')
        if "script" in it:
            valor, sub = it["script"]
            xml.append(f'\t\t<attribute key="script" value={quoteattr(valor)}>')
            xml += [f'\t\t\t<attribute key="{k}" value={quoteattr(str(v))}/>' for k, v in sub.items()]
            xml.append("\t\t</attribute>")
        xml.append("\t</item>")
        if it.get("ranura"):
            at = it.get("atributos", {})
            filas.append({"id": o["id"], "nombre": it["nombre"], "ranura": it["ranura"], "tipo": it.get("tipo", ""),
                          "clases": it.get("clases", ""), "nivel": it.get("nivel", 0), **dict.fromkeys(COLUMNAS, 0),
                          "base_armadura": int(at.get("armor", 0)), "base_ataque": int(at.get("attack", 0)),
                          "base_defensa": int(at.get("defense", 0))})
    return "\t<!-- OT-MMO: arte del OpenTibia Sprite Pack (CC-BY 4.0), ver CREDITOS.md -->\n" + "\n".join(xml) + "\n", filas


def instrumentos():
    """Instrumentos del Bardo (ids 60100-60138, arte/bardo/instrumentos.json): <item> de items.xml y filas de la semilla.
    Guerra = maza (cuerpo a cuerpo); Disonancia = varita de energía; Himno = varita sagrada (cura más que pega)."""
    if not INSTRUMENTOS.exists():
        return "", []
    xml, filas = [], []
    for e in json.loads(INSTRUMENTOS.read_text(encoding="utf-8"))["instrumentos"]:
        xml.append(f'\t<item id="{e["id"]}" article={quoteattr(e["articulo"])} name={quoteattr(e["nombre"])} plural={quoteattr(e["plural"])}>')
        xml.append(f'\t\t<attribute key="description" value={quoteattr(e["descripcion"])}/>')
        if e["familia"] == "guerra":
            xml += ['\t\t<attribute key="primarytype" value="club weapons"/>', '\t\t<attribute key="weaponType" value="club"/>',
                    f'\t\t<attribute key="attack" value="{e["ataque"]}"/>', f'\t\t<attribute key="defense" value="{e["defensa"]}"/>',
                    '\t\t<attribute key="weight" value="2600"/>', '\t\t<attribute key="script" value="moveevent;weapon">',
                    '\t\t\t<attribute key="weaponType" value="club"/>', '\t\t\t<attribute key="slot" value="hand"/>', '\t\t</attribute>']
        else:
            # sin shootType (27-oct): la nota que vuela la pone clases/bardo.lua (BardoGolpeNotas), no el rayo del motor
            elem = "energy" if e["familia"] == "disonancia" else "holy"
            xml += ['\t\t<attribute key="primarytype" value="wands"/>', '\t\t<attribute key="weaponType" value="wand"/>',
                    f'\t\t<attribute key="range" value="{e["alcance"]}"/>',
                    '\t\t<attribute key="weight" value="1900"/>', '\t\t<attribute key="script" value="moveevent;weapon">',
                    f'\t\t\t<attribute key="mana" value="{e["mana"]}"/>', f'\t\t\t<attribute key="fromDamage" value="{e["danio"][0]}"/>',
                    f'\t\t\t<attribute key="toDamage" value="{e["danio"][1]}"/>', '\t\t\t<attribute key="weaponType" value="wand"/>',
                    f'\t\t\t<attribute key="wandType" value="{elem}"/>', '\t\t\t<attribute key="slot" value="hand"/>', '\t\t</attribute>']
        xml.append("\t</item>")
        fila = {"id": e["id"], "nombre": e["nombre"], "ranura": "mano", "tipo": "arma", "clases": "12", "nivel": e["nivel"],
                **dict.fromkeys(COLUMNAS, 0), "base_armadura": 0, "base_ataque": e.get("ataque", 0), "base_defensa": e.get("defensa", 0)}
        fila.update(e.get("bonus", {}))
        filas.append(fila)
    return "\t<!-- OT-MMO: instrumentos del Bardo (arte/bardo/instrumentos.json) -->\n" + "\n".join(xml) + "\n", filas


GEMAS_LUA = RAIZ / "server/scripts/equipo/gemas.lua"
GEMA_PRIMERA = 60200
RAREZAS_GEMA = ["poco comun", "rara", "epica", "legendaria"]


def tipos_gema():
    """(nombre, prismática) de cada tipo de gema, en el orden de G.TIPOS de server/scripts/equipo/gemas.lua (la fuente)."""
    bloque = GEMAS_LUA.read_text(encoding="utf-8").split("G.TIPOS = {", 1)[1].split("\n}", 1)[0]
    return [(m.group(1), "prisma = true" in m.group(0)) for m in re.finditer(r'nombre = "([^"]+)".*', bloque)]


def sin_acentos(t):
    import unicodedata
    return "".join(c for c in unicodedata.normalize("NFD", t) if unicodedata.category(c) != "Mn")


def gemas():
    """Gemas (3-nov, ids 60200-60251: 13 tipos × 4 rarezas): <item> de items.xml. Sin acentos (items.xml es ASCII):
    el nombre bueno se lo pone el servidor al crearlas (Gemas.crear) y la rareza y el efecto salen al mirarlas."""
    xml = []
    for n, (nombre, _prisma) in enumerate(tipos_gema()):
        art = "un" if nombre.split()[0] in ("ámbar", "rubí", "zafiro", "topacio", "diamante", "cristal") else "una"
        for r, rareza in enumerate(RAREZAS_GEMA):
            gid = GEMA_PRIMERA + n * 4 + r
            nom = sin_acentos(f"{nombre} ({rareza})")
            xml += [f'\t<item id="{gid}" article="{art}" name={quoteattr(nom)}>', '\t\t<attribute key="weight" value="20"/>', "\t</item>"]
    return "\t<!-- OT-MMO: gemas (server/scripts/equipo/gemas.lua, arte/gemas) -->\n" + "\n".join(xml) + "\n"


def armas_gunslinger():
    """Armas del Gunslinger (ids 60140-60178, arte/gunslinger/armas.json): <item> de items.xml y filas de la semilla.
    Son «varitas» sin script de items.xml: el disparo lo hace server/scripts/clases/gunslinger.lua (Weapon con script),
    que lee el ataque y el alcance de aquí. A dos manos: el Gunslinger no lleva escudo."""
    if not ARMAS_GUNSLINGER.exists():
        return "", []
    xml, filas = [], []
    for e in json.loads(ARMAS_GUNSLINGER.read_text(encoding="utf-8"))["armas"]:
        peso = {"pistolas": 2400, "rifle": 4200, "metralleta": 3600}[e["familia"]]
        xml.append(f'\t<item id="{e["id"]}" article={quoteattr(e["articulo"])} name={quoteattr(e["nombre"])} plural={quoteattr(e["plural"])}>')
        xml += [f'\t\t<attribute key="description" value={quoteattr(e["descripcion"])}/>',
                '\t\t<attribute key="primarytype" value="distance weapons"/>', '\t\t<attribute key="weaponType" value="wand"/>',
                '\t\t<attribute key="slotType" value="two-handed"/>',
                f'\t\t<attribute key="attack" value="{e["ataque"]}"/>', f'\t\t<attribute key="range" value="{e["alcance"]}"/>',
                f'\t\t<attribute key="weight" value="{peso}"/>', "\t</item>"]
        fila = {"id": e["id"], "nombre": e["nombre"], "ranura": "mano", "tipo": "arma", "clases": "13", "nivel": e["nivel"],
                **dict.fromkeys(COLUMNAS, 0), "base_armadura": 0, "base_ataque": e["ataque"], "base_defensa": 0}
        fila.update(e.get("bonus", {}))
        filas.append(fila)
    return "\t<!-- OT-MMO: armas del Gunslinger (arte/gunslinger/armas.json) -->\n" + "\n".join(xml) + "\n", filas


QUITAR_EQUIPO = re.compile(r'\s*<attribute key="(vocation|level|' + "|".join(BONUS_TIBIA) + r')" value="[^"]*"\s*/>')


def main():
    filas, equipo = semilla()
    xml = ORIGEN.read_text(encoding="utf-8")

    n_equipo = 0

    def limpiar(m):
        nonlocal n_equipo
        if int(m.group(1)) not in equipo:
            return m.group(0)
        n_equipo += 1
        return QUITAR_EQUIPO.sub("", m.group(0))

    # (?<!/)> evita que un <item .../> sin cuerpo se trague el siguiente
    xml = re.sub(r'<item id="(\d+)"[^>]*(?<!/)>.*?</item>', limpiar, xml, flags=re.S)

    # Estaciones de crafteo (server/scripts/crafteo/crafteo.lua): sin «Rotar» ni «Envolver» de mueble.
    def fija(m):
        return re.sub(r'\s*<attribute key="(wrapableto|rotateto)" value="\d+"/>', "", m.group(0))

    n_est = 0
    for item_id in ESTACIONES:
        xml, n = re.subn(rf'<item id="{item_id}"[^>]*(?<!/)>.*?</item>', fija, xml, count=1, flags=re.S)
        n_est += n
    n_peso = 0
    for item_id, peso in PESOS.items():
        xml, n = re.subn(rf'(<item id="{item_id}"[^>]*(?<!/)>.*?<attribute key="weight" value=")\d+(")', rf"\g<1>{peso}\2", xml, count=1, flags=re.S)
        n_peso += n
    danio_tramos = {}
    for c, (h, _t, _cl, _n) in PAREJAS_TRAMOS.items():
        m = re.search(rf'<item id="{h}"[^>]*(?<!/)>.*?</item>', xml, flags=re.S)
        d = dict(re.findall(r'key="(fromDamage|toDamage)" value="(\d+)"', m.group(0))) if m else {}
        if h not in CRIPTA:  # la Cripta es pareja de las armas de nivel 17 de las Tierras Altas: su daño nuevo no se les pasa
            d = {**d, **DANIO_BOTIN.get(h, {})}
        if len(d) == 2:
            danio_tramos[c] = {k: max(1, int(int(v) * FACTOR_TRAMOS + 0.5)) for k, v in d.items()}
    for item_id, attrs in {**DANIO_CRAFTEO, **danio_tramos, **DANIO_RAID, **DANIO_BOTIN}.items():
        def danio(m, attrs=attrs):
            s = m.group(0)
            for k, v in attrs.items():
                s, n = re.subn(rf'(<attribute key="{k}" value=")[^"]*(")', rf"\g<1>{v}\2", s, count=1)
                assert n == 1, (item_id, k)
            return s
        xml, n = re.subn(rf'<item id="{item_id}"[^>]*(?<!/)>.*?</item>', danio, xml, count=1, flags=re.S)
        assert n == 1, item_id
    for item_id, alcance in ALCANCE_RAID.items():
        xml, n = re.subn(rf'(<item id="{item_id}"[^>]*(?<!/)>\s*<attribute key="primarytype" value="[^"]*"/>)',
                         rf'\g<1>\n\t\t<attribute key="range" value="{alcance}"/>', xml, count=1, flags=re.S)
        assert n == 1, item_id
    for item_id, nuevo in PROPIOS.items():
        xml, n = re.subn(rf'<item id="{item_id}"[^>]*(?<!/)>.*?</item>', lambda m: nuevo, xml, count=1, flags=re.S)
        assert n == 1, item_id


    xml_otsp, filas_otsp = otsp()
    if xml_otsp:
        corte = xml.rindex("</items>")
        xml = xml[:corte] + xml_otsp + xml[corte:]
        filas += filas_otsp
    xml_bardo, filas_bardo = instrumentos()
    if xml_bardo:
        corte = xml.rindex("</items>")
        xml = xml[:corte] + xml_bardo + xml[corte:]
        filas += filas_bardo
    corte = xml.rindex("</items>")
    xml = xml[:corte] + gemas() + xml[corte:]
    xml_gs, filas_gs = armas_gunslinger()
    if xml_gs:
        corte = xml.rindex("</items>")
        xml = xml[:corte] + xml_gs + xml[corte:]
        filas += filas_gs
    def arco(m):  # arma de distancia que dispara flechas o virotes
        s = m.group(0)
        if not re.search(r'key="weaponType" value="distance"', s) or not re.search(r'key="ammo[tT]ype" value="(arrow|bolt)"', s):
            return s
        return re.sub(r'(<attribute key="range" value=")(\d+)(")', lambda r: f"{r.group(1)}{int(r.group(2)) + ALCANCE_ARCO_EXTRA}{r.group(3)}", s, count=1)

    antes = xml
    xml = re.sub(r'<item id="\d+"[^>]*(?<!/)>.*?</item>', arco, xml, flags=re.S)
    n_arcos = sum(1 for a, b in zip(re.findall(r'key="range" value="(\d+)"', antes), re.findall(r'key="range" value="(\d+)"', xml)) if a != b)
    DESTINO.write_text(xml, encoding="utf-8")
    escribir_semilla(filas)
    tipos = {}
    for f in filas:
        tipos[f["tipo"] or "sin tipo"] = tipos.get(f["tipo"] or "sin tipo", 0) + 1
    print(f"{DESTINO}: {n_equipo} piezas de equipo sin vocación/nivel/bonus de Tibia, {n_est} estaciones fijas, {n_peso} pesos")
    print(f"Arcos y ballestas: {n_arcos} con +{ALCANCE_ARCO_EXTRA} de alcance")
    print(f"OTSP: {len(filas_otsp)} piezas de equipo, {xml_otsp.count('<item ')} objetos en total")
    print(f"Bardo: {len(filas_bardo)} instrumentos")
    print(f"Gunslinger: {len(filas_gs)} armas")
    print(f"{SEMILLA}: {len(filas)} piezas — " + ", ".join(f"{k} {v}" for k, v in sorted(tipos.items())))


if __name__ == "__main__":
    main()
