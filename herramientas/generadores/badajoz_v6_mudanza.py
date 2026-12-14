#!/usr/bin/env python3
# La mudanza (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6, tercera entrega, 14-12): el Badajoz de la maqueta v6 pasa a SER «badajoz».
# - MAPAS/badajoz_v6.txt -> MAPAS/badajoz.txt, con las puertas de la historia (tu casa, laboratorio, espartería,
#   Ayuntamiento, Catedral, museo, hospital, La Alimaña Inglesa, las dos torres y las casas de los barrios del plano
#   anterior), las personas con papel (Remigio y la riada, Vicente, la Fermina de las zapatillas, la frutera, el vecino
#   que no deja salir sin alimaña) y los textos de mirar aprobados.
# - Salidas: al este las Vegas, al norte (Puente de la Autonomía) la dehesa del norte, al sur la carretera de Olivenza.
# - Se van: el Badajoz viejo, El Vivero, el Paseo Fluvial oeste, Santa Marina y Valdepasillas del plano v8, el museo
#   provisional de la v6 y las casas de relleno cuyo sitio ocupa un interior con historia.
# Retoques hechos después a mano en MAPAS/badajoz.txt: el balón de la S16 en el parque de Valdepasillas (52,126) y la
# cancela del camino del norte en el Puente de la Autonomía (84-86,1).
# La puerta de la Catedral se corrió después de 50,37 a 49,37, donde está dibujada.
# SE PASA UNA SOLA VEZ (ya está pasado): parte de MAPAS/badajoz_v6.txt, que deja de existir.
import json, os, re, sys, glob
AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.join(AQUI, '..', '..')
MP = os.path.join(RAIZ, 'MAPAS') + os.sep
J = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
J = J.get('casillas', J)
VIEJOS = ['badajoz', 'vivero', 'paseo_oeste', 'santa_marina', 'valdepasillas']
lee = lambda n: open(MP + n + '.txt', encoding='utf-8').read()

def bloques(txt):
    """Las cosas de un mapa: {(x, y): [texto del bloque, ...]}."""
    cuerpo = txt.split('\nCOSAS\n', 1)[1].split('\nMIRAR\n')[0]
    r = {}
    for b in re.split(r'\n(?=COSA \d+,\d+)', '\n' + cuerpo):
        m = re.match(r'\s*COSA (\d+),(\d+)\n', b)
        if m:
            lineas = [l for l in b.strip().split('\n')[1:] if l.strip() and not l.startswith('//')]
            r.setdefault((int(m.group(1)), int(m.group(2))), []).append('\n'.join(lineas))
    return r

viejo = {n: lee(n) for n in VIEJOS}
cosas_v = {n: bloques(t) for n, t in viejo.items()}
def llegada(interior):
    for n in VIEJOS:
        m = re.search(r'^\d+,\d+ -> %s (\d+,\d+ \w+)$' % interior, viejo[n], re.M)
        if m: return m.group(1)
    raise SystemExit('no encuentro la entrada a ' + interior)

t = lee('badajoz_v6')
cab, resto = t.split('\nMAPA\n', 1)
mapa_txt, resto = resto.split('\nFIN\n', 1)
lm = mapa_txt.split('\n')
reglas, filas = lm[:2], lm[2:]
pref = [re.match(r'^\d+ ', l).group(0) for l in filas]
G = [list(l[len(p):]) for l, p in zip(filas, pref)]
sal_txt, cosas_txt = resto.split('\nCOSAS\n', 1)
assert '\nMIRAR\n' not in cosas_txt
salidas = [l for l in sal_txt.split('\n')]
B = bloques('\nCOSAS\n' + cosas_txt)
intro_cosas = cosas_txt.split('\nCOSA ', 1)[0]

def solida(x, y): return J.get(G[y][x], {}).get('solido', False)
def puertas(): return {tuple(map(int, l.split(' ')[0].split(','))) for l in salidas if re.match(r'^\d+,\d+ -> ', l)}
def libre(x, y): return not solida(x, y) and (x, y) not in B and (x, y) not in puertas()
def poner(x, y, bloque, agua=False):
    assert (x, y) not in B or agua, 'ocupada %d,%d' % (x, y)
    assert agua or libre(x, y), 'no vale %d,%d (%s)' % (x, y, G[y][x])
    B.setdefault((x, y), []).append(bloque)

# ---- 1. salidas
fuera = []   # casas de relleno que dejan su sitio
CAMBIOS = {'v6_alcazaba_museo': 'museo', 'v6_c16': 'casa', 'v6_c29': 'laboratorio', 'v6_c28': 'tienda', 'v6_c43': 'ayuntamiento',
           'v6_c21': 'vivero_casa', 'v6_c39': 'bar_ribera', 'v6_c41': 'discoteca', 'v6_c65': 'valdepasillas_bloque',
           'v6_c68': 'pena_blanquinegra', 'v6_c73': 'cerro_casa', 'v6_c60': 'churreria'}
frente = {}  # interior -> casilla de delante de su puerta en el mapa nuevo
nuevas = []
for l in salidas:
    m = re.match(r'^(\d+),(\d+) -> (\w+) (\d+,\d+ \w+)$', l)
    if not m:
        nuevas.append(l); continue
    x, y, a = int(m.group(1)), int(m.group(2)), m.group(3)
    if a == 'badajoz':
        nuevas.append('%d,%d -> dehesa_norte %d,30 arriba' % (x, y, 21 + x - 84)); continue
    if a in CAMBIOS:
        fuera.append(a)
        nuevas.append('%d,%d -> %s %s' % (x, y, CAMBIOS[a], llegada(CAMBIOS[a])))
        frente[CAMBIOS[a]] = (x, y + 1)
        continue
    nuevas.append(l)
salidas = nuevas
GRANDES = {'catedral': (50, 37), 'hospital': (4, 51), 'alimana_inglesa': (45, 99), 'torre1_portal': (44, 76), 'torre2_portal': (50, 76)}
for a, (x, y) in GRANDES.items():
    assert solida(x, y) and not solida(x, y + 1), a
    G[y][x] = G[y + 1][x]          # la puerta: suelo como el de delante, bajo el dibujo del edificio
    B.pop((x, y + 1), None) if all('tipo: npc' not in b for b in B.get((x, y + 1), [])) else None
    assert (x, y + 1) not in B, 'hay alguien delante de %s' % a
    salidas.append('%d,%d -> %s %s' % (x, y, a, llegada(a)))
    frente[a] = (x, y + 1)
G[13][98] = G[13][97]              # la plazuela de la salida a las Vegas, despejada
for k in range(3):
    salidas.append('99,%d -> vegas 1,%d derecha' % (12 + k, 7 + k))
    salidas.append('%d,129 -> carretera_olivenza %d,1 abajo' % (60 + k, 22 + k))
    assert not solida(98, 12 + k) and not solida(99, 12 + k) and not solida(60 + k, 129) and not solida(60 + k, 128)

# ---- 2. personas y cosas con papel en la historia
def de(mapa, x, y, k=0): return cosas_v[mapa][(x, y)][k]
poner(30, 29, de('badajoz', 9, 10))                       # Remigio, junto a la Puerta de Palmas
poner(20, 33, de('badajoz', 17, 8))                       # Remigio después de la riada, con su barca
poner(19, 33, de('badajoz', 18, 8))
for (ox, oy), (nx, ny) in {(5, 9): (15, 32), (14, 10): (19, 32), (23, 9): (32, 29)}.items():
    poner(nx, ny, de('badajoz', ox, oy))                  # galápagos varados
for (ox, oy), (nx, ny) in {(4, 8): (14, 32), (5, 8): (16, 32), (12, 9): (18, 32), (13, 9): (20, 32), (17, 9): (31, 29), (18, 9): (33, 29)}.items():
    poner(nx, ny, de('badajoz', ox, oy))                  # charcos de la riada
for (ox, oy), (nx, ny) in {(8, 4): (24, 28), (8, 6): (24, 32), (12, 4): (26, 28), (12, 6): (26, 32)}.items():
    assert J.get(G[ny][nx], {}).get('solido', False)
    poner(nx, ny, de('badajoz', ox, oy), agua=True)       # camalote en los ojos del puente: se quita desde arriba
poner(24, 30, de('badajoz', 10, 5).replace('se_aparta: 10,2', 'se_aparta: 20,30'))   # Vicente, en mitad del puente
assert 'se_aparta: 20,30' in B[(24, 30)][0] and libre(20, 30)
poner(13, 32, de('badajoz', 8, 12))                       # el obrero del puente
poner(10, 33, de('badajoz', 14, 9))                       # el vecino del río
poner(40, 26, de('badajoz', 29, 20))                      # la vecina del lince, en la Plaza Alta
poner(98, 13, de('badajoz', 38, 23))                      # el vecino que no deja salir sin alimaña
for x, y in [(98, 12), (98, 14), (99, 11), (99, 15)]:
    poner(x, y, de('badajoz', 38, 24))
poner(96, 13, de('badajoz', 37, 22))
poner(45, 38, de('badajoz', 19, 22, 0)); B[(45, 38)].append(de('badajoz', 19, 22, 1))   # la frutera de San Juan
poner(47, 100, de('santa_marina', 22, 11))                # la Fermina de las zapatillas, en la plaza de la Alimaña Inglesa

# ---- 3. textos aprobados de los monumentos (los nueve del 14-12, tal cual)
mirar_v = {}
for l in viejo['badajoz'].split('\nMIRAR\n', 1)[1].split('\n'):
    m = re.match(r'^(\d+,\d+(?:-\d+,\d+)?)(?: \S+)?: (.*)$', l)
    if m: mirar_v[m.group(1)] = m.group(2)
def texto_de(x, y, clave):
    b = B[(x, y)][0]
    assert re.search(r'^texto: .*$', b, re.M)
    B[(x, y)][0] = re.sub(r'^texto: .*$', lambda _: 'texto: ' + mirar_v[clave], b, flags=re.M)
texto_de(29, 32, '8,11-12,11'); texto_de(52, 22, '25,16'); texto_de(47, 37, '9,18-15,22')
agua = G[5][40]
MIRAR = ['22,29-28,31: ' + mirar_v['9,3-11,7'], '13,34-20,34: ' + mirar_v['5,1-15,2'], '13,27-19,27: ' + mirar_v['5,1-15,2'],
         '51,22: ' + mirar_v['31,16'], '37,11-46,13: ' + mirar_v['29,10-34,12'], '29,8-55,8: ' + mirar_v['25,8-38,16'],
         '31,22-50,24: ' + mirar_v['19,17-36,18'], '22,0-99,28 %s: %s' % (agua, mirar_v['1,3-38,7'])]

# ---- 4. escribir el mapa nuevo
cab = cab.replace('Mapa «badajoz_v6»', 'Mapa «badajoz»')
partes = [cab, 'MAPA', reglas[0], reglas[1]] + [p + ''.join(g) for p, g in zip(pref, G)] + ['FIN', '\n'.join(salidas).rstrip('\n'), '', 'COSAS', intro_cosas.rstrip('\n'), '']
for (x, y) in sorted(B, key=lambda c: (c[1], c[0])):
    for b in B[(x, y)]:
        partes += ['COSA %d,%d' % (x, y), b, '']
partes += ['MIRAR', '// Lo que se dice al mirar una zona con Hablar · Ver. Los textos de los monumentos son los aprobados por Javier el 14-12.'] + MIRAR + ['']
open(MP + 'badajoz.txt', 'w', encoding='utf-8').write('\n'.join(partes))
os.remove(MP + 'badajoz_v6.txt')

# ---- 5. los demás mapas: a dónde se sale ahora
def cambia(nombre, patron, nuevo):
    s = lee(nombre); s2, n = re.subn(patron, nuevo, s, flags=re.M)
    assert n > 0, (nombre, patron)
    open(MP + nombre + '.txt', 'w', encoding='utf-8').write(s2)
for interior, (fx, fy) in frente.items():
    assert not solida(fx, fy), interior
    cambia(interior, r'-> (?:%s) \d+,\d+ \w+$' % '|'.join(VIEJOS), '-> badajoz %d,%d abajo' % (fx, fy))
for f in glob.glob(MP + 'v6_c*.txt'):
    n = os.path.basename(f)[:-4]
    if n in fuera: os.remove(f)
    else: cambia(n, r'-> badajoz_v6 ', '-> badajoz ')
os.remove(MP + 'v6_alcazaba_museo.txt')
for k in range(3):
    cambia('vegas', r'^0,%d -> badajoz \d+,\d+ izquierda$' % (7 + k), '0,%d -> badajoz 98,%d izquierda' % (7 + k, 12 + k))
    cambia('dehesa_norte', r'^%d,31 -> vivero \d+,1 abajo$' % (21 + k), '%d,31 -> badajoz %d,1 abajo' % (21 + k, 84 + k))
    cambia('carretera_olivenza', r'^%d,0 -> valdepasillas \d+,28 arriba$' % (22 + k), '%d,0 -> badajoz %d,128 arriba' % (22 + k, 60 + k))
for n in VIEJOS[1:]:
    os.remove(MP + n + '.txt')
print('Mudanza hecha. Fuera:', ', '.join(sorted(fuera + VIEJOS[1:])))
print('Puertas de la historia:', ', '.join('%s %d,%d' % (k, v[0], v[1] - 1) for k, v in sorted(frente.items())))
