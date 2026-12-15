# Paso 1 v12, sobre la v11: casas de arriba (tu casa, tienda, laboratorio que da a Castelar), Castelar parque,
# sin Ayuntamiento, casas de colores pegadas alrededor de las tres plazas, calles empedradas y carreteras mejores.
import json, sys, random
A0 = json.load(open(sys.argv[1]))      # badajoz grande (beta) original
M = json.load(open(sys.argv[2]))       # paso 1 v11
F = [list(r) for r in M['filas']]; H = len(F); W = len(F[0])
O = [list(r) for r in A0['filas']]
rnd = random.Random(7)
obj = M['objetos']; sal = M['salidas']

def pinta(dib, x0, y0):
    for yy, fila in enumerate(dib):
        for xx, c in enumerate(fila): F[y0+yy][x0+xx] = c

# ---------- 1. zona de arriba, un poco más arriba y a la derecha ----------
for y in range(16, 32):
    for x in range(44, 70): F[y][x] = 'ǒ'
for x in range(44, 70): F[21][x] = ','; F[28][x] = ','      # calles de la zona
for y in range(16, 32): F[y][57] = ','                        # calle que baja
CASA = ["T7TTT7T", "TTTTTTT", "1515151", "1213121"]           # tu casa: blanca, puerta verde, chimeneas
for y in range(16, 21):                                       # tu casa: dibujo propio de 7 x 6 (arte/casillas/tu_casa.txt), distinta a todas
    for x in range(48, 55): F[y][x] = '§'
F[20][51] = ','
obj.append({'x': 48, 'y': 20, 'tipo': 'cosa', 'sprite': 'casillas/tu_casa', 'ancla': 'esquina',
            'texto': ['Tu casa. Huele a guiso desde la parra.', 'En el buzón pone tu nombre, escrito por mamá.']})
# jardín de tu casa: valla fina, flores y un huerto pequeño
for y in range(17, 21): F[y][46] = 'Ċ'; F[y][55] = 'Ċ'
for (x, y) in [(47, 18), (47, 19), (47, 20)]: F[y][x] = 'f'
for (x, y) in [(49, 21), (50, 21), (52, 21), (53, 21)]: F[y][x] = 'f'
for (x, y, c) in [(44, 17, 'ṫ'), (45, 17, 'ṫ'), (44, 18, 'ḷ'), (45, 18, 'ḷ'), (44, 19, 'ṫ'), (45, 19, 'ḷ')]: F[y][x] = c
TONO = ["8TTT8", "TTTTT", "ŶŷŶŷŶ", "ŷŷPŷŷ"]                   # la casa del vecino Tono, ocre
pinta(TONO, 61, 17)                                           # puerta 63,20
for (x, y) in [(61, 21), (62, 21), (64, 21), (65, 21)]: F[y][x] = 'f'
TIENDA = ["8TTTTT8", "TTTTTTT", "ºªºªºªº", "IIª«ªII"]          # la tienda, colorada y con soportales
# v17: donde estaba la tienda, un estanque (Javier 21:07)
for y in range(24, 28):
    for x in range(47, 54):
        F[y][x] = 'ǒ' if (x in (47, 53) and y in (24, 27)) else '~'
for (x, y) in [(48, 25), (52, 26), (50, 24)]: F[y][x] = 'ň'
LAB = ["T7TTTT7T", "TTTTTTTT", "TTTTTTTT", "ŴŵŴŴŵŴŵŴ", "ŵWŵŵPŵWŵ"]
for y in range(23, 28):                                       # laboratorio: dibujo propio (arte/casillas/laboratorio_encina.txt)
    for x in range(60, 68): F[y][x] = '§'
F[27][64] = ','
obj.append({'x': 60, 'y': 27, 'tipo': 'cosa', 'sprite': 'casillas/laboratorio_encina', 'ancla': 'esquina',
            'texto': ['El laboratorio de la Profesora Encina. Bajo la cúpula de cristal crecen plantas de toda Extremadura.']})
for y in range(28, 32): F[y][64] = ','
for (x, y) in [(60, 29), (61, 29), (62, 29), (66, 29), (67, 29), (68, 29), (60, 30), (68, 30)]: F[y][x] = 'f'
for (x, y) in [(66, 18), (67, 18), (66, 19), (67, 19), (45, 25), (45, 26), (54, 25), (54, 26)]: F[y][x] = 'f'
PUERTA = {'casa': (51, 20), 'casa_tono': (63, 20), 'laboratorio': (64, 27)}

# ---------- 2. Castelar vuelve a ser parque ----------
PARQUE = set()
for y in range(31, 62):
    for x in range(59, 70):
        c = O[y][x]
        PARQUE.add((x, y))
        if c in 'TRAK78': c = 'ǒ'
        F[y][x] = c
for y in range(31, 33):
    for x in range(59, 70):
        if F[y][x] in '.KR': F[y][x] = 'ǐ'
F[31][64] = ','; F[32][64] = ','
for (x, y) in [(63, 33), (65, 33), (61, 41), (67, 41), (62, 57), (66, 57), (60, 36), (68, 36)]:
    if F[y][x] in 'ǒ': F[y][x] = 'f'
for y in range(50, 58): F[y][59] = 'ǧ'       # la plaza de abajo se abre al parque
CASTELAR = [('casillas/teatro', 60, 34, 'El templete de la música de Castelar. Los domingos tocaba aquí la banda.'),
            ('casillas/quiosco', 63, 39, 'El quiosco del parque. Pipas, regaliz y gaseosa.'),
            ]
for o in A0['objetos']:
    if (o.get('sprite'), o['x'], o['y']) in [(s, x, y) for s, x, y, _ in CASTELAR]:
        t = dict(o)
        for s, x, y, tx in CASTELAR:
            if (s, x, y) == (o['sprite'], o['x'], o['y']) and tx and not t.get('texto'): t['texto'] = [tx]
        obj.append(t)
    if o.get('sprite') in ('casillas/pato',) and 59 <= o['x'] <= 69 and 31 <= o['y'] <= 61 and not any(p['x'] == o['x'] and p['y'] == o['y'] for p in obj): obj.append(o)
obj.append({'x': 63, 'y': 31, 'tipo': 'cartel', 'texto': ['Parque de Castelar. Césped sin segar: los pavos reales mandan aquí, no les tires de la cola.']})
obj.append({'x': 63, 'y': 28, 'tipo': 'cartel', 'texto': ['Laboratorio de la Profesora Encina. La puerta da al parque de Castelar.']})

# ---------- 3. sin Ayuntamiento ----------
obj[:] = [o for o in obj if o.get('sprite') != 'casillas/ayuntamiento']
sal[:] = [s for s in sal if s['a'] not in ('ayuntamiento', 'casa_pilar')]
for y in range(43, 47):
    for x in range(27, 31):
        if F[y][x] in '§ǥ': F[y][x] = 'ǧ'

# ---------- 4. calles: empedradas, con su acera ----------
CALLE = set()
for x in range(47, 59):
    for y in (33, 34, 35): CALLE.add((x, y))                 # de la Plaza Alta al barrio de arriba y a Castelar
for y in range(29, 63):
    for x in (57, 58): CALLE.add((x, y))                     # junto a Castelar, de arriba a abajo
for x in range(18, 70): CALLE.add((x, 62))                   # la de abajo, hasta el camino de Mérida
for x in range(14, 19):
    for y in (59, 60, 61): CALLE.add((x, y))
for (x, y) in CALLE:
    if F[y][x] not in '~ňBH': F[y][x] = 'ç'

# ---------- 5. casas de colores, pegadas, alrededor de las tres plazas ----------
PALETAS = [('1', '5', '2', 'ƥ'), ('ª', 'º', 'W', 'ƙ'), ('ŵ', 'Ŵ', 'W', 'Ƥ'), ('ŝ', 'Ŝ', 'W', 'ƈ'), ('ŷ', 'Ŷ', 'W', 'ƥ'), ('1', '5', '2', 'ƈ')]
ALTA = [('ª', 'º', 'W', 'ƙ'), ('ª', 'º', 'W', 'ƙ')]   # Plaza Alta: casas coloradas, blancas y ocres con soportales
def fachada(w, h, pal, techo, estilo):
    pared, balcon, ventana, puerta = pal
    filas = []
    nt = max(1, h - 2) if estilo != 'alta' or h >= 4 else 1
    for yy in range(nt):
        f = [techo] * w
        if yy == 0 and w >= 4 and techo == 'T': f[1] = '7'
        if yy == 0 and w >= 6 and techo == 'T': f[w-2] = '7'
        filas.append(f)
    if h - nt >= 2:
        f = [pared] * w
        for xx in range(w):
            d = min(xx, w - 1 - xx)
            if d % 2 == 1 or (w == 3 and xx == 1): f[xx] = balcon
        filas.append(f)
    if estilo == 'alta':
        f = ['I'] * w
        f[0] = f[-1] = pared
        if w <= 3: f = [pared, 'I', pared]
    else:
        f = [pared] * w
        for xx in range(w):
            d = min(xx, w - 1 - xx)
            if d % 2 == 1: f[xx] = ventana
        f[w // 2] = puerta
    filas.append(f)
    return filas[:h]
def manzana(x0, y0, x1, y1, estilo='normal'):
    """Casas de colores en fila, cada una con su fachada; callejones de empedrado entre ellas (puertas cerradas)."""
    y = y0
    while y <= y1:
        h = min(4, y1 - y + 1)
        if y1 - (y + h) + 1 in (1, 2) and h == 4: h = 3 if y1 - y + 1 >= 5 else h
        x = x0; ult = None
        while x <= x1:
            w = min(rnd.choice((4, 5, 5, 6)), x1 - x + 1)
            if 0 < x1 - (x + w) + 1 < 4: w = x1 - x + 1
            pal = ALTA[0] if estilo == 'alta' else rnd.choice([p for p in PALETAS if p != ult]); ult = pal
            techo = rnd.choice('TTT8')
            dib = fachada(w, h, pal, techo, estilo)
            for yy in range(h):
                for xx in range(w):
                    cx, cy = x + xx, y + yy
                    if (cx, cy) in PASEO_OK or F[cy][cx] in '~ňH§ǥƬưƮƯ': continue
                    F[cy][cx] = dib[yy][xx]
            x += w
            if x <= x1 and estilo != 'alta':              # callejón
                for yy in range(h):
                    if (x, y + yy) not in PASEO_OK and F[y+yy][x] not in '~ňH§ǥƬưƮƯ': F[y+yy][x] = 'ç'
                x += 1
        y += h
        if y <= y1:                                       # callejón a lo largo
            for xx in range(x0, x1 + 1):
                if (xx, y) not in PASEO_OK and F[y][xx] not in '~ňH§ǥƬưƮƯ': F[y][xx] = 'ç'
            y += 1
# v14: la Plaza Alta baja y queda cerrada por soportales rojos; la Plaza de España y la de abajo, una sola plaza grande
def chaflan(xa, ya, xb, yb, c=2):
    return {(x, y) for y in range(ya, yb+1) for x in range(xa, xb+1)
            if not (min(x-xa, xb-x) + min(y-ya, yb-y) < c and min(x-xa, xb-x) < c and min(y-ya, yb-y) < c)}
BAJA = 4                                                                   # la Catedral baja 5 filas para que la Plaza Alta crezca
huella = [(x, y, F[y][x]) for y in range(38, 48) for x in range(24, 45) if F[y][x] in '§ǥŧ']
for y in range(31, 62):
    for x in range(18, 57): F[y][x] = 'ǎ'
DER = 3                                                                    # y 3 columnas a la derecha, para dejar sitio al Ayuntamiento
for (x, y, c) in huella:
    if c != 'ŧ': F[y + BAJA][x + DER] = c
for o in obj:
    if o.get('sprite') in ('casillas/catedral', 'casillas/cartel_catedral'): o['y'] += BAJA; o['x'] += DER
for s_ in sal:
    if s_['a'] == 'catedral': s_['y'] += BAJA; s_['x'] += DER
# el Ayuntamiento vuelve, al lado de la Catedral, más grande (dibujo nuevo de 7 x 6 casillas)
for y in range(45, 50):
    for x in range(27, 34): F[y][x] = 'ǥ'
for o in A0['objetos']:
    if o.get('sprite') == 'casillas/ayuntamiento':
        t = dict(o); t['x'], t['y'] = 27, 49; t['sprite'] = 'casillas/ayuntamiento_grande'
        t['texto'] = ['El Ayuntamiento de Badajoz, en la Plaza de España, con su torre del reloj y sus balcones.', 'Dentro está la ventanilla de las instancias.']
        obj.append(t)
sal.append({'x': 30, 'y': 49, 'a': 'ayuntamiento', 'ax': 5, 'ay': 7, 'dir': 'arriba'})
F[52][30] = 'ŧ'                                                             # el pintor Luis de Morales, justo delante del Ayuntamiento
for a in M['mirar']:
    if 'Luis de Morales' in a['texto'][0]: a.update(x1=30, y1=52, x2=30, y2=52); a['texto'] = a['texto'][:2]
PLAZA = {(x, y) for x in range(20, 47) for y in range(34, 40)}            # Plaza Alta, más grande
PLAZA |= {(x, y) for x in range(14, 20) for y in range(34, 38)}            # entrada desde la Puerta de Palmas
PLAZA |= {(x, y) for x in range(37, 40) for y in range(31, 34)}            # subida a la Alcazaba
PLAZA |= {(x, y) for x in range(31, 42) for y in range(40, 44)}            # bajada a la Catedral
PLAZA |= chaflan(26, 43, 46, 55)                                           # Plaza de España y la de abajo, juntas
for (x, y) in PLAZA:
    if F[y][x] not in '§ǥŧ~': F[y][x] = 'ǧ'
F[49][30] = 'ǧ'
# v17: sin fuentes en las plazas (Javier 21:07)
PASEO_OK = PLAZA | CALLE
MANZANAS = [
    (20, 31, 36, 33, 'alta'), (40, 31, 46, 33, 'alta'),       # soportales rojos al norte de la Plaza Alta
    (20, 40, 30, 42, 'alta'), (42, 40, 46, 42, 'alta'),       # y al sur (por el medio se baja a la Catedral)
    (47, 29, 56, 32), (47, 36, 56, 39),                       # casas del centro detrás de la Plaza Alta, a los dos lados de la calle
    (47, 41, 56, 58),                                         # al este de la plaza grande
    (18, 45, 25, 61),                                         # al oeste de la Plaza de España
    (26, 56, 46, 61), (47, 59, 56, 61),                       # al sur
]
for m in MANZANAS: manzana(*m)
# huecos que quedan entre manzanas y calles: acera
for y in range(29, 62):
    for x in range(18, 59):
        if F[y][x] in 'R.ǒ,' and (x, y) not in PARQUE: F[y][x] = 'ǎ'

# ---------- 6. carreteras: avenida con pasos de cebra y autovía sin cebras ----------
for y in range(64, 68):
    for x in range(W):
        if F[y][x] == 'ō': F[y][x] = 'ē' if y == 66 else 'ā'
for x in range(18, 70):
    if F[64][x] in 'KAR': F[64][x] = 'ǎ'
for y in (61,):
    for x in (71, 72, 73):
        if F[y][x] in 'āīē': F[y][x] = 'ō'
for x in range(66, 71):   # del parque a la avenida y al puentecillo de Mérida
    for y in (60, 61, 62):
        if F[y][x] not in 'ǎāīē': F[y][x] = 'ç'
for y in (60, 61, 62): F[y][74] = 'ç' if F[y][74] not in '~' else F[y][74]
for (x, y) in [(70, 33), (70, 34), (70, 35), (70, 21), (69, 21), (69, 33), (69, 34), (69, 35)]:
    if F[y][x] not in 'āīē': F[y][x] = 'ç' if x == 69 else 'ǎ'

for x in (15, 16, 17): F[62][x] = 'ç'
for x in range(18, 70):
    if F[64][x] == 'ǒ': F[64][x] = 'ǎ'
# suelo de calles y callejones: gris clarito
for y in range(16, 64):
    for x in range(14, 71):
        if F[y][x] == 'ç': F[y][x] = 'R'
# ---------- 7. Alcazaba: muralla con adarve por el que se pasea; baja hasta la Plaza Alta ----------
X0, X1, Y0, Y1 = 19, 41, 18, 28
for y in range(Y0, Y1 + 1):
    for x in range(X0, X1 + 1):
        borde = min(x - X0, X1 - x, y - Y0, Y1 - y)
        if borde == 0:
            esq = (x in (X0, X1) and y in (Y0, Y1))
            F[y][x] = 'K' if esq or ((x - X0) % 5 == 0 and y in (Y0, Y1)) or ((y - Y0) % 4 == 0 and x in (X0, X1)) else 'A'
        elif borde == 1: F[y][x] = 'R'           # adarve
        elif borde == 2: F[y][x] = 'm'           # muro de dentro
        elif F[y][x] in 'ƬHƯƮ': F[y][x] = 'ǒ'
F[Y0][31] = 'H'; F[Y1][38] = 'H'                                   # puertas: al río y a la Plaza Alta
for (x, y) in [(31, 20), (21, 23), (39, 23), (38, 26), (26, 26)]: F[y][x] = 'H'
for y in (29, 30):                                                  # la Alcazaba vuelve a estar en su cerro
    for x in range(18, 44):
        if F[y][x] not in '§': F[y][x] = O[y][x] if O[y][x] in 'ƬƮƯH' else 'Ƭ'
F[29][38] = 'H'; F[30][38] = 'H'
for y in (31, 32, 33):                                              # Arco del Peso: se pasa por debajo, de la Plaza Alta a la Alcazaba
    F[y][37] = '§'; F[y][39] = '§'; F[y][38] = 'ǧ'
for y in range(36, 40): F[y][46] = '§'                              # la Plaza Alta se cierra al este con un arco fino
F[34][46] = 'ǧ'; F[35][46] = 'ǧ'
obj.append({'x': 46, 'y': 39, 'tipo': 'cosa', 'sprite': 'casillas/arco_plaza_alta', 'ancla': 'esquina', 'adorno': 'si',
            'texto': ['Un arco colorado cierra la Plaza Alta. Por debajo se sale a la calle que va a Castelar.']})
obj.append({'x': 37, 'y': 33, 'tipo': 'cosa', 'sprite': 'casillas/arco_peso', 'ancla': 'esquina', 'adorno': 'si',
            'texto': ['El Arco del Peso, colorado como las Casas Coloradas. Por debajo se sube de la Plaza Alta a la Alcazaba.', 'Cuentan que aquí estaba el peso de la ciudad, donde se pesaba el grano antes de venderlo.']})   # escaleras para subir al adarve
F[25][38] = ','
for (x, y) in [(42, 28), (43, 28), (42, 29), (43, 29), (42, 30), (43, 30)]: F[y][x] = '§'   # Espantaperros, albarrana, por fuera
for o in obj:
    if o.get('sprite') == 'casillas/torre_espantaperros': o['x'], o['y'] = 42, 30
M['mirar'] = [a for a in M['mirar'] if not (a['x1'] == 38 and a['y1'] in (28, 30))]
M['mirar'].append({'x1': 38, 'y1': 28, 'x2': 38, 'y2': 28, 'texto': ['Puerta del Capitel, almohade, del siglo XII. Mira encima del arco: tiene incrustado un capitel romano.']})
M['mirar'].append({'x1': 20, 'y1': 19, 'x2': 40, 'y2': 27, 'texto': ['El adarve: el camino de ronda por lo alto de la muralla.', 'Desde aquí arriba se ve el Guadiana entero, el Puente de Palmas y medio Portugal.']})
# sin la muralla del centro histórico (la de la Alcazaba se queda)
for y in range(31, 65):
    for x in range(14, 20):
        if F[y][x] in 'AKm' or (38 <= y <= 40 and 15 <= x <= 17): F[y][x] = 'ǎ'
for x in range(14, 71):
    if F[63][x] in 'AKHmR': F[63][x] = 'ǎ'
# Puerta de Palmas: arranca donde acaba el puente; las torres no se pisan y solo se pasa por el arco
for y in range(16, 26):
    for x in range(7, 18):
        if F[y][x] in '§ǒ': F[y][x] = 'ǧ'
for y in range(16, 20):
    for x in list(range(7, 11)) + list(range(14, 18)): F[y][x] = '§'
for o in obj:
    if o.get('sprite') == 'casillas/puerta_palmas_grande2': o['y'] = 19
    elif (o['x'], o['y']) == (8, 18): o['y'] = 21
    elif (o['x'], o['y']) == (9, 19): o['y'] = 22
    elif o.get('id') == 'obrero_puente': o['x'], o['y'] = 16, 21
# plaza de la Puerta de Palmas, centrada con la puerta, y un paseo ancho hasta la Plaza Alta
for y in range(20, 26):
    for x in range(5, 18): F[y][x] = 'ǧ'
for (x, y) in [(5, 25), (17, 25)]: F[y][x] = 'ǒ'
for y in range(26, 34):
    for x in range(9, 18): F[y][x] = 'ǧ'
for y in range(26, 34): F[y][18] = 'ǒ' if F[y][18] in 'ǎǒ' else F[y][18]
for y in range(31, 45):
    for x in range(14, 20):
        if F[y][x] in 'ǎR': F[y][x] = 'ǧ'
# ---------- v17: Ibn Marwán en medio del paseo y Castelar salvaje ----------
obj.append({'x': 17, 'y': 37, 'tipo': 'cosa', 'sprite': 'casillas/estatua_marwan',
            'texto': ['Ibn Marwán, al que llamaban «el hijo del Gallego». Fundó Badajoz en el año 875, en este cerro junto al Guadiana.', 'La estatua es del escultor Estanislao García.']})
sal[:] = [s_ for s_ in sal if s_['a'] != 'tienda']
for o in obj:
    if o.get('rotulo') == 'Espartería': o['borrar'] = 1
import random
rnd = random.Random(17)
for y in range(33, 61):
    for x in range(60, 69):
        if F[y][x] not in 'ǒfǘ': continue
        cerca = any(F[y+b][x+a] == ',' for a, b in [(1,0),(-1,0),(0,1),(0,-1)])
        if F[y][x] == 'ǘ' or not cerca or rnd.random() < 0.25: F[y][x] = 'y'
M['encuentros']['y'] = 'castelar'
# v17: Catedral con dibujo nuevo (7 x 7 casillas) y sin el cartel
for o in obj:
    if o.get('sprite') == 'casillas/cartel_catedral': o['borrar'] = 1
    if o.get('sprite') == 'casillas/catedral': o['sprite'] = 'casillas/catedral_grande'; o['x'], o['y'] = 37, 49
for y in range(44, 50):
    for x in range(37, 44): F[y][x] = 'ǥ'
F[49][39] = 'ǧ'
# v17: la autovía de abajo pasa a ser un camino de tierra con hierba a los lados
for y in (65, 66, 67):
    for x in range(9, 77):
        if F[y][x] in 'āēǒ': F[y][x] = ','
for y in (64, 68):
    for x in range(16, 71):
        if F[y][x] in 'ǎā': F[y][x] = 'ǒ'
# v17: la avenida del este (del puente a abajo) también es camino de tierra
for y in range(15, 69):
    for x in (71, 72, 73):
        if F[y][x] in 'āēīō': F[y][x] = ','
    for x in (70, 74):
        if F[y][x] == 'ǎ' and not 60 <= y <= 62: F[y][x] = 'ǒ'
# v17b: tu casa y el estanque, simples y elegantes (Javier 21:16): césped limpio, dos caminos rectos y un estanque centrado con tu casa
for y in range(16, 28):
    for x in range(44, 70):
        if F[y][x] in 'ṫḷĊf,~ň': F[y][x] = 'ǒ'
for x in range(45, 70): F[21][x] = ','
F[20][51] = ','; F[20][63] = 'P' if F[20][63] == 'P' else F[20][63]
for y in range(21, 28): F[y][57] = ','
for y in range(23, 27):
    for x in range(48, 55):
        if not (x in (48, 54) and y in (23, 26)): F[y][x] = '~'
F[27][64] = ','
# v17c: el Guadiana con islas grandes y agua lisa, y patos que nadan por todo el río (Javier 21:17)
for y in range(2, 15):
    for x in range(2, 78):
        if F[y][x] in '~ň&' and not (10 <= x <= 14) and not (71 <= x <= 73): F[y][x] = 'ẅ'
for y in range(2, 16):
    for x in range(2, 78):
        if F[y][x] == '~': F[y][x] = 'ẅ'
ISLAS = [(27, 8, 7.5, 2.6), (49, 7, 8.5, 2.8), (63, 10, 4.5, 1.8)]
rnd2 = random.Random(5)
for (cx, cy, rx, ry) in ISLAS:
    for y in range(2, 15):
        for x in range(16, 70):
            d = ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2
            if d <= 1: F[y][x] = '&' if d > 0.55 else ('^' if rnd2.random() < 0.35 else '.')
obj[:] = [o for o in obj if not (o.get('sprite') == 'casillas/pato' and o['y'] < 16)]
for (x, y) in [(6, 4), (19, 12), (36, 3), (40, 13), (58, 3), (66, 6), (76, 12), (33, 12)]:
    if F[y][x] == 'ẅ' and not any((p['x'], p['y']) == (x, y) for p in obj):
        obj.append({'x': x, 'y': y, 'tipo': 'cosa', 'sprite': 'casillas/pato', 'nada': True,
                    'texto': ['Un pato azulón río abajo. Va a lo suyo.']})
# v17e: caminos de tierra naturales, que serpentean (Javier 21:26: «muy rígidos y rectos»)
for y in range(21, 29):
    for x in range(44, 70):
        if F[y][x] in ',ǧ': F[y][x] = 'ǒ'
SENDA = [(51,21),(52,21),(52,22),(53,22),(54,22),(55,22),(56,22),(56,23),(57,23),(57,24),(57,25),(58,25),(58,26),(58,27),(59,27),(59,28),(60,28),(61,28),(62,28),(63,28),(64,28),
         (57,22),(58,22),(59,21),(60,21),(61,21),(62,21),(63,21),(64,21),(65,21),(66,22),(67,22),(68,22),(69,21),
         (58,21),(56,21),
         (57,28),(58,28),(56,27),(55,28),(54,28),(53,27),(52,27),(51,28),(50,28),(49,27),(48,27),(47,28),(46,28),(45,28),(44,28),
         (64,29),(64,30),(64,31),(64,32)]
for (x, y) in SENDA:
    if F[y][x] not in '§~ǥ': F[y][x] = ','
# v17f: Espantaperros con su mismo dibujo, más grande (43x96), y la Puerta de Palmas con el suyo, más pequeña (128x96):
# así una torre de cada una es más o menos igual (Javier 21:27-21:28: «me gustan ambos dibujos, no me los cambies demasiado»)
for o in obj:
    if o.get('sprite') == 'casillas/torre_espantaperros': o['sprite'] = 'casillas/torre_espantaperros_grande'; o['x'], o['y'] = 42, 30
    if o.get('sprite') == 'casillas/puerta_palmas_grande2': o['sprite'] = 'casillas/puerta_palmas_media'; o['x'], o['y'] = 8, 16
for y in range(26, 31):
    for x in range(42, 45): F[y][x] = '§'
for y in range(16, 20):                       # la puerta sube a la orilla y se centra con el puente (dibujo con 8 px de margen)
    for x in range(7, 18):
        F[y][x] = '§' if (y == 16 and x in (8, 9, 10, 14, 15, 16)) else 'ǧ'
F[16][17] = ','
# v17i: paseo junto al río por todo el norte de la Alcazaba, de la Puerta de Palmas a tu casa (Javier 21:31)
for x in range(17, 44):
    if F[16][x] in 'ưǒ': F[16][x] = ','
# v17j: tu casa un pelín más chica (dibujo de 5 x 4 casillas, puerta en 51,20)
for o in obj:
    if o.get('sprite') == 'casillas/tu_casa': o['x'], o['y'] = 49, 20
for y in range(16, 21):
    for x in range(48, 55):
        if F[y][x] == '§': F[y][x] = '§' if (49 <= x <= 53 and y >= 17) else 'ǒ'
F[20][51] = ','
# ---------- objetos: carteles y puertas a su sitio; nadie dentro de una pared ----------
for o in obj:
    if o.get('tipo') == 'cartel' and o.get('texto', [''])[0].startswith('Tu casa'): o['x'], o['y'] = 50, 21
    if o.get('tipo') == 'cartel' and o.get('texto', [''])[0].startswith('Espartería'): o['x'], o['y'] = 52, 28
    if o.get('tipo') == 'cartel' and o.get('texto', [''])[0].startswith('Laboratorio de la Profesora Encina. Estudio'): o['borrar'] = 1
obj[:] = [o for o in obj if not o.get('borrar')]
for s in sal:
    if s['a'] in PUERTA: s['x'], s['y'] = PUERTA[s['a']]
CAS = json.load(open(sys.argv[4]))
def solido(c): return CAS.get(c, {}).get('solido', False)
LIBRE = lambda x, y: not solido(F[y][x]) and F[y][x] not in '~ň' and not any(p is not o and (p['x'], p['y']) == (x, y) for p in obj)
for o in obj:
    if o.get('tipo') == 'npc' and solido(F[o['y']][o['x']]):
        for r in range(1, 8):
            hueco = [(o['x']+dx, o['y']+dy) for dx in range(-r, r+1) for dy in range(-r, r+1) if 0 <= o['x']+dx < W and 0 <= o['y']+dy < H and LIBRE(o['x']+dx, o['y']+dy)]
            if hueco: o['x'], o['y'] = hueco[0]; break
obj.append({'x': 62, 'y': 21, 'tipo': 'cartel', 'texto': ['Casa de Tono, el vecino.']})
M['filas'] = [''.join(r) for r in F]
M['mirar'] = [a for a in M['mirar'] if 'Ayuntamiento' not in a['texto'][0]]
json.dump(M, open(sys.argv[3], 'w'), ensure_ascii=False, indent='\t')
print([(s['a'], s['x'], s['y']) for s in sal])
