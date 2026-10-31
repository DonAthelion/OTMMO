"""Carga de XML del mundo: spawns, npcs, casas."""
import xml.etree.ElementTree as ET
from pathlib import Path
W = Path(__file__).resolve().parents[2] / 'data/referencia/xml'
NPCDIR = Path('/root/proyectos/ot-mmo/server/canary/data-otservbr-global/npc')

def spawns():
    out = []
    for sp in ET.parse(W / 'otservbr-monster.xml').getroot():
        cx, cy, cz, r = int(sp.get('centerx')), int(sp.get('centery')), int(sp.get('centerz')), int(sp.get('radius'))
        for m in sp:
            out.append((m.get('name'), cx + int(m.get('x')), cy + int(m.get('y')), cz, int(m.get('spawntime', 60))))
    return out

def npcs():
    out = []
    for sp in ET.parse(W / 'otservbr-npc.xml').getroot():
        cx, cy, cz = int(sp.get('centerx')), int(sp.get('centery')), int(sp.get('centerz'))
        for m in sp:
            out.append((m.get('name'), cx + int(m.get('x')), cy + int(m.get('y')), cz))
    return out

def houses():
    return [dict(h.attrib) for h in ET.parse(W / 'otservbr-house.xml').getroot()]

def npc_role(name):
    """Pistas de rol a partir del lua del NPC."""
    import re
    f = NPCDIR / (name.lower().replace(' ', '_').replace("'", '') + '.lua')
    if not f.exists():
        cand = list(NPCDIR.glob(name.lower().replace(' ', '_') + '*.lua'))
        if not cand: return '?'
        f = cand[0]
    s = f.read_text(errors='ignore')
    roles = []
    if 'shop' in s.lower() and re.search(r'npcConfig\.shop\s*=', s): roles.append('tienda')
    if re.search(r'bank|deposit', s, re.I): roles.append('banco')
    if re.search(r'travel|passage|sail|ship', s, re.I): roles.append('viaje')
    if re.search(r'spell|learn', s, re.I) and 'spell' in s.lower(): roles.append('hechizos')
    if re.search(r'bless', s, re.I): roles.append('bendición')
    if re.search(r'promotion|promot', s, re.I): roles.append('promoción')
    m = re.search(r'description\s*=\s*"([^"]+)"', s)
    return ','.join(roles) + (' | ' + m.group(1) if m else '')

def npc_info(name):
    import re
    base = name.lower().replace(' ', '_').replace("'", '')
    f = NPCDIR / (base + '.lua')
    if not f.exists():
        cand = sorted(NPCDIR.rglob(base + '.lua')) or sorted(NPCDIR.rglob(base + '*.lua'))
        if not cand: return {}
        f = cand[0]
    s = f.read_text(errors='ignore')
    d = {}
    if re.search(r'npcConfig\.shop\s*=', s):
        sh = s.split('npcConfig.shop', 1)[1].split('\n}', 1)[0]
        its = re.findall(r'itemName\s*=\s*"([^"]+)"', sh)
        d['tienda'] = len(its); d['muestra'] = its[:6]
    if re.search(r'Parse bank|"banker"|bankModule|BANK', s): d['banco'] = True
    if 'StdModule.travel' in s or 'addTravelKeyword' in s: d['viaje'] = True
    if re.search(r'blessing|bless', s, re.I): d['bendicion'] = True
    if re.search(r'StdModule\.learnSpell|learnSpell', s): d['hechizos'] = True
    if re.search(r'StdModule\.promotePlayer|promotion', s): d['promocion'] = True
    m = re.search(r'profession\s*=\s*"([^"]+)"', s)
    if m: d['oficio'] = m.group(1)
    return d
