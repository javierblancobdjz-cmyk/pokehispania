# Paso 1: el mapa grande (A11) SIN sus casas, con las casas iniciales de la versión de todos tal y como eran.
import json, sys, copy
A = json.load(open(sys.argv[1]))     # badajoz grande (beta)
V = json.load(open(sys.argv[2]))     # badajoz de todos (viejo)
F = [list(r) for r in A['filas']]; H = len(F); W = len(F[0])
BUILD = set('T78123456WP«ªºIŝŜŵŴŷŶðȁȅǅǥƥƈƙƤđǰ*kµ¡')
for y in range(H):
    for x in range(W):
        c = F[y][x]
        alcazaba = 18 <= y <= 28 and 18 <= x <= 44
        if c in BUILD: F[y][x] = 'ǒ'
        elif c in '§ø' and not alcazaba and not (16 <= y <= 27 and x <= 9): F[y][x] = 'ǒ'
# --- casas iniciales, mucho más bonitas (mismo sitio y misma puerta) ---
A0 = [list(r) for r in A['filas']]
CASAS = {  # nombre: (dibujo de arriba abajo, columna de la puerta en el dibujo, puerta en el mapa)
  'tienda':      (["8TT7T8", "TTTTTT", "ºªºªºª", "ªI«Iªª"], 2, (20,45)),
  'museo':       (["8TTTT8", "TTTTTT", "ŶŷŶŷŶŷ", "ŷ6đ6ŷŷ"], 2, (31,24)),
}
puesto = {}
for n, (dib, pc, (nx, ny)) in CASAS.items():
    x0, y0 = nx - pc, ny - len(dib) + 1
    for yy, fila in enumerate(dib):
        for xx, c in enumerate(fila):
            F[y0+yy][x0+xx] = c
    puesto[n] = (x0, y0, x0+len(dib[0])-1, ny)
    if F[ny+1][nx] not in 'ǧRǎā,.ǒç': F[ny+1][nx] = 'ǒ'
# Nuestra casa y el laboratorio de la Profesora Encina, en el recinto de arriba (casas arriba, laboratorio abajo, huerto, flores y alberca)
ZONA = (44, 17, 69, 30)
for y in range(ZONA[1], ZONA[3]+1):
    for x in range(ZONA[0], ZONA[2]+1): F[y][x] = 'ǒ'
CASITAS = {  # tu casa, dos vecinos y el laboratorio, separados y con caminos
  'casa':        (["T7TTT7T", "TTTTTTT", "1515151", "6213126"], 3, (49,21)),
  'casa_tono':   (["8TTT8", "TTTTT", "ŶŷŶŷŶ", "ŷŷPŷŷ"], 2, (61,21)),
  'casa_pilar':  (["T7TTT", "TTTTT", "ŜŝŜŝŜ", "ŝŝ4ŝŝ"], 2, (48,28)),
  'laboratorio': (["T7TTTT7T", "TTTTTTTT", "TTTTTTTT", "ŴŵŴŴŵŴŵŴ", "ŵWŵŵPWŵŵ"], 4, (61,28)),
}
for x in range(44, 70): F[22][x] = ','; F[29][x] = ','
for y in range(22, 31): F[y][55] = ','
for (n, (dib, pc, (nx, ny))) in CASITAS.items():
    x0, y0 = nx - pc, ny - len(dib) + 1
    for yy, fila in enumerate(dib):
        for xx, c in enumerate(fila): F[y0+yy][x0+xx] = c
    puesto[n] = (x0, y0, x0+len(dib[0])-1, ny)
for y in (16, 31):
    for x in range(44, 70):
        if F[y][x] in 'KAR': F[y][x] = 'ǒ' if y == 31 else '.'
F[31][55] = ','
for (x, y) in [(52,25),(53,25),(52,26),(53,26),(57,18),(58,18),(57,19),(58,19)]: F[y][x] = 'f'
# Catedral y Ayuntamiento: los dibujos grandes del diseño final, en su sitio
for (xa, ya, xb, yb) in [(34,41,40,45), (27,43,30,46)]:
    for y in range(ya, yb+1):
        for x in range(xa, xb+1):
            F[y][x] = A0[y][x] if A0[y][x] in '§ǥ' else F[y][x]
            if A0[y][x] == '§': F[y][x] = '§'
puesto['catedral'] = (34,41,40,45); puesto['ayuntamiento'] = (27,43,30,46)
for y in range(20, 27):
    for x in range(27, 36):
        if F[y][x] in 'iY§' and not (puesto['museo'][0] <= x <= puesto['museo'][2] and puesto['museo'][1] <= y <= puesto['museo'][3]): F[y][x] = '.'
for x in range(31, 39): F[25][x] = ','
for y in (25, 26, 27): F[y][38] = ',' if F[y][38] not in 'H' else 'H'
# Autopista Madrid-Badajoz-Lisboa cortada por los dos lados; a Mérida, por el camino de las huertas
# Paseo con tres plazas ensanchadas: Plaza Alta -> Plaza de España (Catedral) -> plaza de abajo, unidas por calles de 3
def chaflan(xa, ya, xb, yb, c=2):
    return {(x, y) for y in range(ya, yb+1) for x in range(xa, xb+1)
            if not (min(x-xa, xb-x) + min(y-ya, yb-y) < c and min(x-xa, xb-x) < c and min(y-ya, yb-y) < c)}
PASEO = set()
PASEO |= chaflan(20, 31, 46, 37)                 # Plaza Alta
PASEO |= {(x, y) for x in range(14, 21) for y in range(34, 38)}   # entrada desde la Puerta de Palmas
PASEO |= {(x, y) for x in range(31, 34) for y in range(38, 40)}   # calle 1
PASEO |= chaflan(24, 40, 44, 48)                 # Plaza de España
PASEO |= {(x, y) for x in range(41, 44) for y in range(49, 51)} | {(x, y) for x in range(41, 47) for y in range(50, 53)}  # calle 2
PASEO |= chaflan(45, 49, 59, 58)                 # plaza de abajo
LOSA = set('ǧļĺŀķƒ')
for y in range(31, 60):
    for x in range(14, 61):
        c = F[y][x]
        if (x, y) in PASEO:
            if c in 'ǒǔűRĥ.ñǹ': F[y][x] = 'ǧ'
        elif x >= 19 and c in LOSA:
            F[y][x] = 'ǒ'
# mobiliario: fuente en cada plaza, naranjos en los chaflanes y bancos en los bordes
for (x, y, c) in [(21,32,'ļ'),(45,32,'ļ'),(21,36,'ļ'),(45,36,'ļ'),(25,41,'ļ'),(43,41,'ļ'),(25,47,'ļ'),(43,47,'ļ'),
                  (46,50,'ļ'),(58,50,'ļ'),(46,57,'ļ'),(58,57,'ļ'),(26,44,'ķ'),(42,44,'ķ'),(49,53,'ķ'),(55,53,'ķ'),(52,50,'ĺ'),(52,57,'ĺ'),(34,47,'ĺ')]:
    if F[y][x] in 'ǧ': F[y][x] = c
PLAZAS = []
# sin bancos, farolas, árboles, mesas, contenedores ni macetas en la ciudad (la ribera y el bosque de la Alcazaba se quedan)
QUITA = {'ļ':'ǧ','ĺ':'ǧ','ŀ':'ǧ','ķ':'ǧ','ǹ':'ǎ','ẽ':'ǎ','ű':'ǒ','ő':'ǒ','ǘ':'ǒ','ǚ':'ǒ','ǜ':'ǒ','ȋ':'ǒ','þ':'ǒ','ǐ':'ǒ','ǔ':'ǒ',
         'ñ':'R','k':'R','Þ':'ā','ĥ':'R','¡':'R','µ':'R','*':',','Ĉ':','}
for y in range(16, 69):
    for x in range(W):
        alcazaba = 18 <= y <= 28 and 18 <= x <= 44
        if alcazaba: continue
        c = F[y][x]
        if c in QUITA: F[y][x] = QUITA[c]
        elif c in 'iYb' and x > 2: F[y][x] = 'ǒ'
# sin rotondas: cruces de asfalto normales
for y in range(60, 69):
    for x in range(W):
        if F[y][x] == 'ǒ' and A0[y][x] in 'ǅǒ' and any(F[y][xx] in 'āēī' for xx in (x-1, x+1) if 0 <= xx < W) and any(F[yy][x] in 'āēīū' for yy in (y-1, y+1)): F[y][x] = 'ā'
# el mapa se acaba en la autovía (de momento): debajo, solo la acera y una fila de encinas
del F[70:]
F[69] = ['~' if c in '~ň' else 'E' for c in F[69]]
# y también se corta al este, en el Rivillas: la orilla de allá queda para más adelante
ANCHO = 78
F = [r[:ANCHO] for r in F]
for y in range(16, 70):
    if F[y][77] not in '~āēī': F[y][77] = 'E'
for y in (60, 61, 62): F[y][75] = 'B'; F[y][76] = ','; F[y][77] = ','
A['filas'] = [''.join(r) for r in F]
# --- salidas: solo dehesa (norte), vegas (este) y las 6 casas iniciales ---
sal = [s for s in A['salidas'] if s['a'] == 'dehesa_norte']
for i, y in enumerate((60, 61, 62)): sal.append({'x': 77, 'y': y, 'a': 'vegas', 'ax': 1, 'ay': 7 + i, 'dir': 'derecha'})
PUERTA = {n: d[2] for n, d in CASAS.items()}; PUERTA.update({n: d[2] for n, d in CASITAS.items()}); PUERTA['catedral'] = (36,45); PUERTA['ayuntamiento'] = (30,46)
for s in V['salidas']:
    if s['a'] in PUERTA:
        t = dict(s); t['x'], t['y'] = PUERTA[s['a']]; sal.append(t)
for n in ('casa_tono', 'casa_pilar'):   # interiores que ya están en la beta (Plaza de los Vecinos)
    sal.append({'x': PUERTA[n][0], 'y': PUERTA[n][1], 'a': n, 'ax': 5, 'ay': 7, 'dir': 'arriba'})
A['salidas'] = sal
# sur (bulevar a Olivenza) cerrado con valla de obra
VALLA = {'tipo':'cosa','sprite':'casillas/valla_obras','texto':['CORTADO POR OBRAS.','Por aquí irá la carretera de Olivenza. Todavía no.']}
# --- cosas: lo del paisaje se queda; casas, gente nueva y tiendas fuera ---
QUEDA = {'casillas/farola','casillas/valla_obras','casillas/barca','casillas/pato','casillas/charco','casillas/farol_puente',
  'casillas/tajamar_o','casillas/tajamar_e','casillas/camalote','alimanas/galapozo','casillas/cancela','casillas/valla',
  'casillas/cartel_arriba','casillas/cartel_derecha','casillas/arco_autonomia','casillas/puerta_palmas_grande2',
  'casillas/torre_espantaperros','casillas/catedral','casillas/ayuntamiento','casillas/cartel_catedral','casillas/mastil_real','casillas/frente_real','casillas/frente_universidad','personas/pavo_real','casillas/basura_orilla'}
viejos = {o['id']: o for o in V['objetos'] if o.get('id')}
obj = []
for o in A['objetos']:
    if o.get('tipo') == 'npc' or o.get('tipo') == 'prueba':
        if o.get('id') in viejos:
            v = copy.deepcopy(viejos.pop(o['id'])); v['x'], v['y'] = o['x'], o['y']; obj.append(v)
        continue
    if o.get('sprite') in QUEDA and o.get('tipo') != 'recoger' or o.get('sprite') in ('alimanas/galapozo','casillas/camalote'):
        obj.append(o)
# los que no tenían sitio en el mapa grande
SITIO = {'chica_plaza_alta': (30, 33), 'vicente_tortugas': (12, 9), 'pescador_paseo': (5, 30)}
for i, v in list(viejos.items()):
    if i in SITIO:
        v = copy.deepcopy(v); v['x'], v['y'] = SITIO[i]; obj.append(v)
# carteles de las casas, al lado de su puerta como antes; macetas y tinajas a los lados de las puertas
CART = {(2,16): ('casa', -2, 1), (18,16): ('tienda', 1, 1), (2,26): ('laboratorio', -2, 1)}
for o in V['objetos']:
    if o.get('tipo') == 'cartel' and (o['x'], o['y']) in CART:
        n, ox, oy = CART[(o['x'], o['y'])]; px, py = PUERTA[n]
        t = dict(o); t['x'], t['y'] = px + ox, py + oy; obj.append(t)
ADORNO = {'tienda': [(-2,'tinaja'),(3,'maceta')], 'museo': [(-2,'tinaja'),(2,'tinaja')]}
for n, lst in ADORNO.items():
    px, py = PUERTA[n]
    for ox, sp in lst:
        if any((o['x'], o['y']) == (px+ox, py+1) for o in obj): continue
        obj.append({'x': px+ox, 'y': py+1, 'tipo': 'cosa', 'sprite': 'casillas/' + sp, 'texto': ['Geranios bien regados.' if sp == 'maceta' else 'Una tinaja de barro, de las de antes.']})
# autopista y camino de Mérida
VAL = [o for o in obj if o.get('sprite') == 'casillas/valla' and o['x'] >= 84]
for o, y in zip(VAL, (60, 62)): o['x'], o['y'] = 76, y
for o in obj:
    if o.get('id') == 'vecino_salida': o['x'], o['y'] = 76, 61
    if o.get('id') == 'vecino_este': o['x'], o['y'] = 76, 57
    if o.get('sprite') == 'casillas/cartel_derecha' and o['x'] >= 80: o['texto'] = ['Autovía de Madrid. CORTADA POR OBRAS.']; o['x'], o['y'] = 76, 64
AUTO = ['La autovía de Madrid a Lisboa, la que pasa por Badajoz.', 'CORTADA POR OBRAS en los dos sentidos. A Mérida, por el camino de las Vegas, junto al Rivillas.']
for y in (65, 66, 67):
    obj.append({'x': 77, 'y': y, 'tipo': 'cosa', 'sprite': 'casillas/valla_obras', 'texto': AUTO})
obj.append({'x': 9, 'y': 68, 'tipo': 'cartel', 'sprite': 'casillas/cartel_arriba', 'texto': ['Autovía de Lisboa. CORTADA POR OBRAS.']})
obj.append({'x': 74, 'y': 59, 'tipo': 'cartel', 'sprite': 'casillas/cartel_derecha', 'texto': ['Camino de las Vegas. A Mérida.']})
obj = [o for o in obj if not (o.get('tipo') == 'cosa' and 44 <= o['x'] <= 69 and 16 <= o['y'] <= 30)]
obj = [o for o in obj if not (o.get('sprite') in ('casillas/farola', 'casillas/maceta', 'casillas/tinaja') and 19 <= o['x'] <= 60 and 31 <= o['y'] <= 59 and (o['x'], o['y']) in PASEO and A0[o['y']][o['x']] != 'ǧ' and o.get('texto', [''])[0][:8] not in ('Geranios', 'Una tina'))]
obj = [o for o in obj if o.get('sprite') not in ('casillas/farola', 'casillas/maceta', 'casillas/tinaja', 'casillas/marquesina', 'casillas/rotonda')]
obj = [o for o in obj if o['x'] < 78]
obj = [o for o in obj if o['y'] <= 68 and not (o.get('sprite') == 'casillas/valla' and o['y'] > 62)]
A['objetos'] = obj
A['mirar'] = [a for a in A['mirar'] if not a['texto'][0].startswith(('Una escalera sube','Puerta del Alpéndiz'))]
A['mirar'].append({'x1': 9, 'y1': 65, 'x2': 77, 'y2': 67, 'texto': AUTO})
for a in V['mirar']:
    if a.get('solo') == 'TW':
        x0, y0, x1, y1 = puesto['museo']; t = dict(a); t.update(x1=x0, y1=y0, x2=x1, y2=y1); t.pop('solo'); A['mirar'].append(t)
A['mirar'] = [dict(a, y2=min(a['y2'], 68), x2=min(a['x2'], 77)) for a in A['mirar'] if a['y1'] <= 68 and a['x1'] <= 77]
json.dump(A, open(sys.argv[3], 'w'), ensure_ascii=False, indent='\t')
print(puesto)
print(len(obj), 'cosas;', [(s['a'], s['x'], s['y']) for s in sal])
