#!/usr/bin/env python3
# Plano A11 de Badajoz (D-POKEHISPANIA-BADAJOZ-A11-SANTA-MARINA-ALIMANA, 14-12), segundo paso: de la base
# (badajoz_a11/base.txt, la escribe badajoz_a11_mapa.py) y del Badajoz que había (MAPAS/badajoz.txt, el de la maqueta v6
# ya con la historia mudada) sale el MAPAS/badajoz.txt nuevo:
# - el casco es el mismo corrido 13 casillas a la izquierda y 8 abajo: sus puertas conservan su interior;
# - las casas con historia de fuera del casco pasan a la Plaza de los Vecinos y a San Roque; el laboratorio, a la casa del
#   casco donde estaba el Ayuntamiento viejo (el Ayuntamiento tiene edificio nuevo en la Plaza de España);
# - Remigio, la riada, Vicente, la Fermina, la frutera, el vecino de la salida, el balón y las cancelas, recolocados;
# - salidas: norte por el Puente de la Autonomía (dehesa), este por la ronda (Vegas), sur por el bulevar (carretera de
#   Olivenza). Puente de Palmas, de la Universidad y Real: cortados por obras (no hay mapa al otro lado todavía).
# Retoques hechos después a mano en MAPAS/badajoz.txt: la salida sur son las tres casillas 23-25,125 (se quitó la mediana
# en las filas 124 y 125), una valla más en 86,68 para que sin alimaña no se rodee al vecino de la salida a las Vegas,
# una vecina que tapaba a la Fermina pasó de 59,94 a 63,95 y el paño de pared de encima de la puerta del museo (32,20) lleva la letra de casa del juego.
# SE PASA UNA SOLA VEZ: parte del badajoz.txt de la v6 y lo sustituye. (Copia del de antes: badajoz_a11/badajoz_v6_antes.txt)
import json, os, re, sys, glob, shutil
AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.join(AQUI, '..', '..')
MP = os.path.join(RAIZ, 'MAPAS') + os.sep
A = os.path.join(AQUI, 'badajoz_a11') + os.sep
J = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
lee = lambda n: open(MP + n + '.txt', encoding='utf-8').read()
DX, DY = -13, 8

def bloques(txt):
    cuerpo = txt.split('\nCOSAS\n', 1)[1].split('\nMIRAR\n')[0]
    r = {}
    for b in re.split(r'\n(?=COSA \d+,\d+)', '\n' + cuerpo):
        m = re.match(r'\s*COSA (\d+),(\d+)\n', b)
        if m:
            lineas = [l for l in b.strip().split('\n')[1:] if l.strip() and not l.startswith('//')]
            r.setdefault((int(m.group(1)), int(m.group(2))), []).append('\n'.join(lineas))
    return r

viejo = lee('badajoz')
assert 'Mapa «badajoz»' in viejo and 'plano A11' not in viejo, 'esto ya está pasado'
shutil.copy(MP + 'badajoz.txt', A + 'badajoz_v6_antes.txt')
BV = bloques(viejo)
sal_v = [(int(a), int(b), m) for a, b, m, _ in re.findall(r'^(\d+),(\d+) -> (\w+) (\d+,\d+ \w+)$', viejo.split('\nSALIDAS\n')[1].split('\nCOSAS\n')[0], re.M)]
LLEGA = {m: l for _, _, m, l in re.findall(r'^(\d+),(\d+) -> (\w+) (\d+,\d+ \w+)$', viejo.split('\nSALIDAS\n')[1].split('\nCOSAS\n')[0], re.M)}
LLEGA['alimana_inglesa'] = '9,10 arriba'
def llega(m): return LLEGA.get(m, '5,7 arriba')

t = open(A + 'base.txt', encoding='utf-8').read()
cab, resto = t.split('\nMAPA\n', 1)
mapa_txt, resto = resto.split('\nFIN\n', 1)
lm = mapa_txt.split('\n'); reglas, filas = lm[:2], lm[2:]
pref = [re.match(r'^\d+ ', l).group(0) for l in filas]
G = [list(l[len(p):]) for l, p in zip(filas, pref)]
B = bloques('\nCOSAS\n' + resto.split('\nCOSAS\n', 1)[1])
ANCHO, ALTO = len(G[0]), len(G)
salidas = []; frente = {}
def solida(x, y): return J.get(G[y][x], {}).get('solido', False)
def libre(x, y): return not solida(x, y) and (x, y) not in B and (x, y) not in {s[:2] for s in salidas}
def poner(x, y, bloque, agua=False):
    assert agua or libre(x, y), 'no vale %d,%d (%s)' % (x, y, G[y][x])
    B.setdefault((x, y), []).append(bloque)
def estrecho(x, y): return (solida(x - 1, y) and solida(x + 1, y)) or (solida(x, y - 1) and solida(x, y + 1))
RESERVA = set()   # casillas de delante de una puerta: ahí no se queda nadie
def quitar_adorno(x, y):
    RESERVA.add((x, y))
    if (x, y) not in B: return
    gente = [b for b in B[(x, y)] if 'tipo: npc' in b]
    del B[(x, y)]
    for b in gente:   # quien estaba delante de una puerta se aparta a la casilla libre más cercana
        q = next((x + dx, y + dy) for r in range(1, 6) for dy in range(0, r + 1) for dx in range(-r, r + 1)
                 if max(abs(dx), abs(dy)) == r and 0 <= x + dx < ANCHO and y + dy < ALTO and libre(x + dx, y + dy) and (x + dx, y + dy) not in RESERVA
                 and not J.get(G[y + dy][x + dx], {}).get('encuentro') and G[y + dy][x + dx] not in 'HS' and not estrecho(x + dx, y + dy) and not (x + dx == 76 and y + dy <= 64))
        B[q] = [b]

# ---- 1. puertas
ABRE = {'ƥ': '3', 'ƈ': '4', 'ƙ': '«', 'Ƥ': 'P'}
A_MANO = {(30, 53): 'laboratorio',
          (33, 71): 'valdepasillas_bloque', (43, 71): 'casa_campeon', (50, 71): 'casa_tono', (59, 71): 'casa_pilar', (67, 71): 'casa_anselmo',
          (36, 80): 'casa_matilde', (41, 80): 'bar_ribera', (52, 80): 'casa_gomez', (62, 80): 'casa_rocio',
          (36, 71): 'vivero_casa', (53, 71): 'pena_blanquinegra', (64, 71): 'cerro_casa', (29, 80): 'v6_c72', (46, 80): 'v6_c66', (56, 80): 'v6_c67', (66, 80): 'v6_c69',
          (77, 18): 'hospital', (77, 29): 'v6_c70', (77, 34): 'v6_c71', (77, 49): 'discoteca'}
puertas = {}
for x, y, m in sal_v:
    q = (x + DX, y + DY)
    if 0 <= q[0] < ANCHO and 0 <= q[1] < ALTO and G[q[1]][q[0]] in ABRE and m != 'ayuntamiento': puertas[q] = m
puertas.update(A_MANO)
assert len(set(puertas.values())) == len(puertas), 'un interior con dos puertas'
cerradas = [(x, y) for y in range(ALTO) for x in range(ANCHO) if G[y][x] in ABRE and (x, y) not in puertas]
assert not cerradas, cerradas
for (x, y), m in puertas.items(): RESERVA.add((x, y + 1))
G[72][59], G[72][60] = 'ǧ', 'ĺ'   # la farola que tapaba la puerta de la maestra Pilar, un paso a la derecha
assert G[72][61] == 'ǧ'
for (x, y), m in sorted(puertas.items()):
    G[y][x] = ABRE[G[y][x]]
    quitar_adorno(x, y + 1)
    assert not solida(x, y + 1), (m, x, y)
    salidas.append((x, y, '%s %s' % (m, llega(m)))); frente[m] = (x, y + 1, 'abajo')
# Edificios grandes: la puerta es suelo bajo el dibujo.
G[102][39] = G[102][42] = 'ǎ'      # los dos naranjos que tapaban los portales de las torres
for m, pts, (fx, fy, d) in [('catedral', [(36, 45)], (36, 46, 'abajo')), ('alimana_inglesa', [(57, 93), (58, 93)], (57, 94, 'abajo')),
                            ('torre1_portal', [(39, 101)], (39, 102, 'abajo')), ('torre2_portal', [(42, 101)], (42, 102, 'abajo')),
                            ('ayuntamiento', [(30, 46)], (31, 46, 'derecha'))]:   # al Ayuntamiento se entra por su costado, desde la plaza: la maqueta le deja una casa pegada por delante
    for x, y in pts:
        assert solida(x, y), (m, x, y)
        G[y][x] = G[fy][fx]; salidas.append((x, y, '%s %s' % (m, llega(m))))
    quitar_adorno(fx, fy); assert libre(fx, fy), m
    frente[m] = (fx, fy, d)
# Salidas del mapa
for k in range(3):
    salidas.append((71 + k, 0, 'dehesa_norte %d,30 arriba' % (21 + k)))
    G[65 + k][85] = G[65 + k][86] = 'ā'                                   # la ronda sigue hacia las Vegas (la maqueta la pintaba cortada)
    salidas.append((86, 65 + k, 'vegas 1,%d derecha' % (7 + k)))
for x, c in [(22, 22), (23, 23), (25, 23), (26, 24)]: salidas.append((x, 125, 'carretera_olivenza %d,1 abajo' % c))   # el bulevar sigue hacia la carretera de Olivenza (dos carriles y la mediana)
for x, y in [(71, 0), (72, 1), (73, 0), (85, 66), (22, 125), (23, 124), (25, 124), (26, 125)]: assert not solida(x, y), (x, y)

# ---- 2. personas y cosas con papel en la historia (del mapa de antes, tal cual)
def de(x, y, k=0): return BV[(x, y)][k]
poner(15, 25, de(30, 29))                       # Remigio, al pie de la Puerta de Palmas
poner(6, 24, de(20, 33)); poner(5, 24, de(19, 33))   # Remigio después de la riada, con su barca, en la explanada del río
for o, n in {(15, 32): (11, 13), (19, 32): (13, 9), (32, 29): (9, 19)}.items(): poner(*n, de(*o))          # galápagos varados
for o, n in {(14, 32): (11, 14), (16, 32): (12, 12), (18, 32): (13, 10), (20, 32): (11, 6), (31, 29): (8, 18), (33, 29): (12, 4)}.items(): poner(*n, de(*o))   # charcos
for o, n in {(24, 28): (9, 6), (24, 32): (15, 6), (26, 28): (9, 11), (26, 32): (15, 11)}.items():
    assert solida(*n); poner(*n, de(*o), agua=True)                       # camalote, en el agua a los lados del puente
poner(12, 8, de(24, 30).replace('se_aparta: 20,30', 'se_aparta: 10,8'))  # Vicente, en mitad del puente
assert 'se_aparta: 10,8' in B[(12, 8)][0] and libre(10, 8)
poner(17, 19, de(13, 32))                       # el obrero que repasa la Puerta de Palmas
poner(11, 34, de(10, 33))                       # el vecino del río, en el paseo
poner(27, 34, de(40, 26))                       # la vecina del lince, en la Plaza Alta
poner(85, 66, de(98, 13))                       # el vecino que no deja salir sin alimaña
for q in [(85, 65), (85, 67)]: poner(*q, de(98, 12))
poner(82, 68, de(96, 13))
poner(32, 46, de(45, 38, 0)); B[(32, 46)].append(de(45, 38, 1))          # la frutera de San Juan, en la Plaza de España
poner(60, 94, de(48, 100))                      # la Fermina de las zapatillas, mirando a la puerta de La Alimaña Inglesa
assert 'mira: izquierda' in B[(60, 94)][0]
bal = next((x, y) for r in range(0, 9) for x in range(50 - r, 51 + r) for y in range(110 - r, 111 + r) if libre(x, y) and not J.get(G[y][x], {}).get('encuentro'))
poner(*bal, de(52, 126))                        # el balón de la S16, en el parque de la Legión
for k in range(3): poner(71 + k, 1, de(84 + k, 1))                       # la cancela del camino del norte (misión 20)
assert 'cancela_norte' in B[(72, 1)][0]
# Puentes sin mapa al otro lado: cortados por obras.
CORTE = 'tipo: cosa\nsprite: casillas/valla_obras\ntexto: CORTADO POR OBRAS. | Al otro lado del río están arreglando el camino. De momento no se pasa.'
for q in [(10, 1), (11, 1), (12, 1), (13, 1), (14, 1), (2, 65), (2, 66), (2, 67), (2, 104), (2, 105), (2, 106)]:
    if not solida(*q): quitar_adorno(*q); poner(*q, CORTE)

# ---- 3. textos aprobados de los monumentos
def texto_de(nuevo, antes):
    src = re.search(r'^texto: .*$', BV[antes][0], re.M).group(0)
    B[nuevo][0] = re.sub(r'^texto: .*$', lambda _: src, B[nuevo][0], flags=re.M)
def cosa_con(sprite):
    r = [q for q, bs in B.items() if any(('sprite: casillas/' + sprite + '\n') in b + '\n' for b in bs)]
    assert len(r) == 1, (sprite, r); return r[0]
texto_de(cosa_con('puerta_palmas_grande2'), (29, 32)); texto_de(cosa_con('torre_espantaperros'), (52, 22)); texto_de(cosa_con('catedral'), (47, 37))
mv = {}
for l in viejo.split('\nMIRAR\n', 1)[1].split('\n'):
    m = re.match(r'^(\d+,\d+(?:-\d+,\d+)?)(?: \S+)?: (.*)$', l)
    if m: mv[m.group(1)] = m.group(2)
def corrida(z):
    n = [int(v) for v in re.findall(r'\d+', z)]
    n = [v + (DX if i % 2 == 0 else DY) for i, v in enumerate(n)]
    return '%d,%d-%d,%d' % tuple(n) if len(n) == 4 else '%d,%d' % tuple(n)
MIRAR = ['10,2-14,15: ' + mv['22,29-28,31'], corrida('51,22') + ': ' + mv['51,22'], corrida('37,11-46,13') + ': ' + mv['37,11-46,13'],
         corrida('29,8-55,8') + ': ' + mv['29,8-55,8'], corrida('31,22-50,24') + ': ' + mv['31,22-50,24'],
         '0,2-86,14 ~: ' + next(v for k, v in mv.items() if k.startswith('22,0-')),
         '31,45: Luis de Morales, el pintor. En Badajoz lo llamaron «el Divino». | Tiene la paleta en la mano y una paloma en la cabeza.']
assert G[45][31] == 'ŧ'

# ---- 4. escribir
cabecera = ['// Mapa «badajoz». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).',
 '// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.',
 '// Badajoz según el plano A11 de Javier (14-12): solo esta orilla del Guadiana. Arriba el río, con el Puente de Palmas',
 '// (columnas 10-14, largo, con tajamares y faroles) y el de la Autonomía (71-73, salida a la dehesa). La Puerta de Palmas',
 '// en su explanada, el paseo fluvial, la Alcazaba en alto sobre su cerro (se sube por la escalera de la Plaza Alta), el',
 '// casco (el mismo de la maqueta v6, corrido), Castelar, San Roque tras el Rivillas, la ronda (fila 65-67, salida a las',
 '// Vegas por el este), la Plaza de los Vecinos, Santa Marina con sus torres, La Alimaña Inglesa y su plaza, el bulevar',
 '// (salida a la carretera de Olivenza por el sur), el Parque de la Legión y las huertas. En la ciudad no pelea nadie.', '']
partes = cabecera + [cab, 'MAPA', reglas[0], reglas[1]] + [p + ''.join(g) for p, g in zip(pref, G)] + ['FIN', '', 'SALIDAS',
          '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)'] + ['%d,%d -> %s' % s for s in salidas] + ['', 'COSAS',
          '// Personas, animales, coches, farolas y edificios grandes, cada uno en la casilla del plano.', '']
for (x, y) in sorted(B, key=lambda c: (c[1], c[0])):
    for b in B[(x, y)]: partes += ['COSA %d,%d' % (x, y), b, '']
partes += ['MIRAR', '// Lo que se dice al mirar una zona con Hablar · Ver. Los textos de los monumentos son los aprobados por Javier el 14-12.'] + MIRAR + ['']
open(MP + 'badajoz.txt', 'w', encoding='utf-8').write('\n'.join(partes))

# ---- 5. los demás mapas
def cambia(nombre, patron, nuevo):
    s = lee(nombre); s2, n = re.subn(patron, nuevo, s, flags=re.M)
    assert n > 0, (nombre, patron)
    open(MP + nombre + '.txt', 'w', encoding='utf-8').write(s2)
NUEVOS = ('casa_campeon', 'casa_tono', 'casa_pilar', 'casa_anselmo', 'casa_matilde', 'casa_gomez', 'casa_rocio')
for m, (fx, fy, d) in frente.items():
    if m in NUEVOS: continue
    cambia(m, r'-> badajoz \d+,\d+ \w+$', '-> badajoz %d,%d %s' % (fx, fy, d))
usados = set(frente)
fuera = []
for f in sorted(glob.glob(MP + 'v6_c*.txt')):
    n = os.path.basename(f)[:-4]
    if n not in usados: os.remove(f); fuera.append(n)
for k in range(3):
    cambia('vegas', r'^0,%d -> badajoz \d+,\d+ izquierda$' % (7 + k), '0,%d -> badajoz 85,%d izquierda' % (7 + k, 65 + k))
    cambia('dehesa_norte', r'^%d,31 -> badajoz \d+,1 abajo$' % (21 + k), '%d,31 -> badajoz %d,1 abajo' % (21 + k, 71 + k))
    cambia('carretera_olivenza', r'^%d,0 -> badajoz \d+,\d+ arriba$' % (22 + k), '%d,0 -> badajoz %d,124 arriba' % (22 + k, (22, 23, 25)[k]))
json.dump({m: list(v) for m, v in sorted(frente.items())}, open(A + 'frentes.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
print('A11 puesto. Puertas: %d. Casas de relleno fuera: %s. Balón en %s.' % (len(frente), ', '.join(fuera), bal))
