#!/usr/bin/env python3
# Hace los niveles 1 a 4 del Laberinto de los cerezos (MAPAS/laberinto_cerezos_1..4.txt) con el generador v2 de la maqueta
# (Drive, laberinto_niveles_v2_2026-12-16.tgz; encargo D-POKEHISPANIA-LABERINTO-NIVELES). Ya están hechos y se retocan a mano:
# volver a lanzarlo los pisa. Los niveles del 6 en adelante los hace el juego (codigo/cerezal.gd), con estas mismas cuentas.
# Uso: python3 herramientas/cerezal_niveles.py --escribir
import sys, os
import random, json
CER, COPA, PET, HIER, CAM = 'Ć', 'ć', 'č', '.', ','
def params(n):
    return dict(
        nc=min(8 + n, 18), nr=min(4 + (n+1)//2, 11),         # tamaño en celdas
        ancho=2,                                              # siempre pasillos de 2 con tramos de 1 (la mezcla que gustó)
        estrecha=min(0.6, 0.2 + 0.05*n),          # tramos estrechados por un cerezo suelto
        bucles=max(0.0, 0.1 - 0.03*n),                       # atajos sueltos: al principio, varios caminos
        copa=min(0.5, 0.2 + 0.04*n),                        # parte del camino bajo el techo de copas
        entrenadores=min(12, 2 + n//2), nivel_alim=min(70, 12 + n*2 if n > 5 else 10 + n*2),
        descanso=(n >= 10 and n % 5 == 0))
def genera(n):
    # de 8 semillas fijas del nivel, la de camino más largo: así cada nivel cuesta más que el anterior
    return max((genera_s(n, 1000 + n*10 + k) for k in range(8)), key=lambda d: d['sol'])
def genera_s(n, semilla):
    P = params(n); rnd = random.Random(semilla)
    a = P['ancho']; paso = a + 1
    NC, NR = P['nc'], P['nr']
    W, H = 2 + NC*paso + 1, 2 + NR*paso + 1
    g = [[CER]*W for _ in range(H)]
    cx = lambda c: 2 + c*paso; cy = lambda r: 2 + r*paso
    def casillas(c, r): return [(cx(c)+i, cy(r)+j) for j in range(a) for i in range(a)]
    claro = set()
    if P['descanso']:
        mc, mr = NC//2, NR//2
        claro = {(c, r) for c in (mc-1, mc, mc+1) for r in (mr-1, mr, mr+1)}
    celdas = [(c, r) for c in range(NC) for r in range(NR)]
    ini = (0, NR//2); vis = {ini}; pila = [ini]; aristas = set()
    while pila:
        cur = pila[-1]
        vs = [(cur[0]+dc, cur[1]+dr) for dc, dr in ((1,0),(-1,0),(0,1),(0,-1))]
        vs = [v for v in vs if 0 <= v[0] < NC and 0 <= v[1] < NR and v not in vis]
        if not vs: pila.pop(); continue
        v = rnd.choice(vs); vis.add(v); pila.append(v); aristas.add(frozenset((cur, v)))
    for c in celdas:
        for v in ((c[0]+1, c[1]), (c[0], c[1]+1)):
            if v[0] < NC and v[1] < NR and frozenset((c, v)) not in aristas and rnd.random() < P['bucles']:
                aristas.add(frozenset((c, v)))
    for c in claro:
        for v in claro:
            if abs(c[0]-v[0]) + abs(c[1]-v[1]) == 1: aristas.add(frozenset((c, v)))
    for c in celdas:
        for x, y in casillas(*c): g[y][x] = HIER
    for e in aristas:
        p, q = sorted(e)
        if p[0] != q[0]:
            x = cx(p[0]) + a
            for j in range(a): g[cy(p[1])+j][x] = HIER
        else:
            y = cy(p[1]) + a
            for i in range(a): g[y][cx(p[0])+i] = HIER
    # camino de la solución (para colocar entrenadores en él)
    G = {c: [] for c in celdas}
    for e in aristas:
        p, q = tuple(e); G[p].append(q); G[q].append(p)
    fin = (NC-1, NR//2)
    prev = {ini: None}; cola = [ini]
    while cola:
        c = cola.pop(0)
        for v in G[c]:
            if v not in prev: prev[v] = c; cola.append(v)
    sol = []; c = fin
    while c: sol.append(c); c = prev[c]
    sol.reverse()
    # tramos estrechados
    if a == 2:
        for c in celdas:
            if c not in claro and c not in (ini, fin) and rnd.random() < P['estrecha']:
                x, y = rnd.choice(casillas(*c)); g[y][x] = CER
    # hierba con pétalos en callejones
    for c in celdas:
        if len(G[c]) == 1 and c not in (ini, fin):
            for x, y in casillas(*c):
                if g[y][x] == HIER and rnd.random() < 0.7: g[y][x] = PET
    # techo de copas: tramos del camino bueno y alrededor
    tapadas = set()
    for c in sol[1:-1]:
        if c not in claro and rnd.random() < P['copa']: tapadas.add(c)
    for c in celdas:
        if c not in claro and c not in sol and rnd.random() < P['copa']*0.6: tapadas.add(c)
    for c in tapadas:
        for x, y in casillas(*c):
            if g[y][x] in (HIER, PET): g[y][x] = COPA
        for v in G[c]:
            if v in tapadas:
                p, q = sorted((c, v))
                if p[0] != q[0]:
                    for j in range(a): g[cy(p[1])+j][cx(p[0])+a] = COPA
                else:
                    for i in range(a): g[cy(p[1])+a][cx(p[0])+i] = COPA
    # claro de descanso
    cosas = []
    if claro:
        xs = [x for c in claro for x, y in casillas(*c)]; ys = [y for c in claro for x, y in casillas(*c)]
        for y in range(min(ys), max(ys)+1):
            for x in range(min(xs), max(xs)+1): g[y][x] = HIER
        mx, my = (min(xs)+max(xs))//2, (min(ys)+max(ys))//2
        cosas.append(dict(x=mx, y=my-1, tipo='npc', sprite='personas/abuelo', id='cereceno', nombre='el tío Cereceño'))
        cosas.append(dict(x=mx+2, y=my-1, tipo='cosa', sprite='casillas/colmena_corcho', id='fuente'))
    # bordes, entrada y salida de 3
    for x in range(W):
        for y in (0, H-1): g[y][x] = '0' if rnd.random() < 0.25 else '9'
    for y in range(H):
        for x in (0, W-1): g[y][x] = '0' if rnd.random() < 0.25 else '9'
    ye, ys_ = cy(ini[1]), cy(fin[1])
    for d in (-1, 0, 1):
        for x in range(0, 3): g[ye+d][x] = CAM
        for x in range(W-3, W): g[ys_+d][x] = CAM
    # entrenadores escondidos en el camino bueno, debajo de la copa si la hay
    sitios = [c for c in sol[2:-1] if c not in claro]
    rnd.shuffle(sitios)
    for i, c in enumerate(sorted(sitios[:P['entrenadores']], key=sol.index)):
        x, y = casillas(*c)[-1]
        cosas.append(dict(x=x, y=y, tipo='npc', sprite=rnd.choice(['personas/mozo', 'personas/corchero', 'personas/pastora', 'personas/nino', 'personas/hortelano']), id=f'n{n}_e{i}', guion='combate'))
    if n <= 4:
        dist = {ini: 0}; cola = [ini]
        while cola:
            c = cola.pop(0)
            for v in G[c]:
                if v not in dist: dist[v] = dist[c] + 1; cola.append(v)
        calle = max([c for c in celdas if c not in (ini, fin)], key=lambda c: (len(G[c]) == 1, dist[c]))
        x, y = casillas(*calle)[0]; cosas.append(dict(x=x, y=y, tipo='recoger', sprite='casillas/colmena_corcho', id='panal'))
    cosas.append(dict(x=3, y=ye-2, tipo='cartel', sprite='casillas/cartel', texto=f'NIVEL {n}'))
    return dict(g=[''.join(r) for r in g], cosas=cosas, P=P, sol=len(sol), W=W, H=H)

PANALES = {1: 'cogido_laberinto_cerezos_24_2', 2: 'cogido_laberinto_cerezos_33_11', 3: 'cogido_laberinto_cerezos_32_27', 4: 'cogido_laberinto_cerezos_21_26'}
TEXTO_PANAL = {1: 'Una colmena de corcho, de las de antes. Dentro zumba todo. Te llevas un panal de miel.',
               2: 'Otra colmena de corcho. Las abejas ni te miran: están ocupadas con la flor. Te llevas el panal.',
               3: 'Una colmena de corcho escondida bajo las ramas. Huele a miel de cerezo. Te llevas el panal.',
               4: 'Otra colmena. Sin abejas no habría cerezas: son ellas las que llevan el polen de flor en flor. Te llevas el panal.'}
# PROVISIONALES: sprite, id, nombre, especie, mote, texto, texto_gana
GENTE = {1: [('mozo', 'Mozo', 'el mozo novato', 'gazapin', 'Blanquito', 'Es mi primer día y ya me he perdío tres veces. ¡Combate, a ver si me centro!', 'Nada. Sigo perdío, y ahora encima he perdío.'),
             ('pastora', 'Pastora', 'la pastora de la linde', 'patirroja', 'Amapola', '¿Has visto una cabra blanca? Entre tanta flor no la distingo. Vamos a pelear mientras sale.', 'Era un cerezo. Llevo media hora llamando a un cerezo.')],
         2: [('hortelano', 'Hortelano', 'el hortelano del cesto', 'crotora', 'Zancuda', 'Las cerezas, en mayo. Ahora flores. Y combates, todo el año.', 'En mayo vuelves y te doy un puñao.'),
             ('nino', 'Niño', 'el niño de la gorra', 'gazapin', 'Turbo', '¡Alto! Contraseña. ¿No la sabes? Pues combate.', 'La contraseña era «picota». Pero ya da igual.'),
             ('corchero', 'Corchero', 'el corchero de paso', 'hozon', 'Corcho', 'Yo venía a por corcho. Aquí no hay ni un alcornoque. Estoy de un humor...', 'Pues me vuelvo a la dehesa, que allí por lo menos hay sombra buena.')],
         3: [('pastora', 'Pastora', 'la pastora callada', 'perdigon', 'Pintado', 'Chsss. Escucha. ¿Oyes las abejas? Pues cuando paren, peleamos. Ya.', 'Han vuelto a empezar. Pasa, pasa.'),
             ('mozo', 'Mozo', 'el mozo de la escalera', 'jaralagarto', 'Peldaño', 'Me quitaron la escalera y aquí me quedé. Anda, entretenme un rato.', 'Si ves una escalera, es mía.'),
             ('hortelano', 'Hortelano', 'el hortelano del sombrero', 'patirroja', 'Sombrilla', 'Debajo de esta copa no da el sol ni a las doce. Ni te vi venir... ni tú a mí.', 'Más adentro hay gente más seria. Avisao quedas.')],
         4: [('corchero', 'Corchero', 'el corchero de la siesta', 'hozon', 'Ronquío', 'Estaba en lo mejor de la siesta. Esto lo arreglamos peleando.', 'Pues me vuelvo a dormir. No hagas ruido.'),
             ('nino', 'Niño', 'la niña de las trenzas', 'crotora', 'Trenza', 'Mi abuela es la Remedios. ¿Tú le llevas los panales? A ver si eres de fiar.', 'Vale, eres de fiar. Está en el nivel que viene, a la puerta del claro.'),
             ('pastora', 'Pastora', 'la pastora del cayado', 'jaralagarto', 'Cayado', 'Las ovejas, fuera. Las alimañas, dentro. Y tú, por en medio.', 'Anda, tira. Que se te hace de noche.'),
             ('mozo', 'Mozo', 'el mozo veterano', 'perdigon', 'Veterano', 'Después de mí viene el claro de Farolona. Si no me ganas a mí, ni lo intentes.', 'Bien. Cura a las tuyas antes de entrar. Hazme caso.')]}
NIVEL_NPC = {1: 12, 2: 14, 3: 16, 4: 18}

def tapable(g, x, y, ocup):
    aro = [(0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0), (-1, -1)]
    libre = [g[y+b][x+a] in (HIER, PET, COPA, CAM) and (x+a, y+b) not in ocup for a, b in aro]
    grupos = sum(1 for i in (0, 2, 4, 6) if libre[i] and not (libre[(i+7) % 8] and libre[(i+6) % 8]))
    return any(libre[i] for i in (0, 2, 4, 6)) and grupos <= 1

def txt(n):
    d = genera(n); g = [list(f) for f in d['g']]; W, H = d['W'], d['H']
    fila = 2 + (d['P']['nr']//2)*3
    ocup = set(); cosas = []
    g[fila-1][3] = HIER; ocup.add((3, fila-1))
    cosas.append(['COSA 3,%d' % (fila-1), 'tipo: cartel', 'sprite: casillas/cartel', 'texto: NIVEL %d. LABERINTO DE LOS CEREZOS.%s' % (n, ' Quien llegue al Cerezo Abuelo, que no arranque flor ninguna.' if n == 1 else ' Vas bien. O no.')])
    gente = iter(GENTE[n]); k = 0
    for o in d['cosas']:
        if o.get('tipo') == 'cartel': continue
        cx0, cy0 = 2 + (o['x']-2)//3*3, 2 + (o['y']-2)//3*3
        cel = [(cx0+1, cy0+1), (cx0, cy0+1), (cx0+1, cy0), (cx0, cy0)]
        if o['tipo'] == 'recoger': cel.reverse()
        sitio = next(((x, y) for x, y in cel if g[y][x] != CER and tapable(g, x, y, ocup)), None)
        if sitio is None:                    # la celda está estrechada justo ahí: se le quita el cerezo suelto
            for x, y in cel:
                if g[y][x] == CER: g[y][x] = HIER
            sitio = next((x, y) for x, y in cel if tapable(g, x, y, ocup))
        x, y = sitio; ocup.add(sitio)
        if o['tipo'] == 'recoger':
            cosas.append(['COSA %d,%d' % sitio, 'tipo: recoger', 'sprite: casillas/colmena_corcho', 'objeto_mision: panal', 'bandera: ' + PANALES[n], 'texto: ' + TEXTO_PANAL[n]])
            continue
        for a, b in cel:
            if g[b][a] != CER: g[b][a] = COPA
        k += 1
        s, voz, nombre, esp, mote, t, tg = next(gente)
        libres = [dd for dd, (a, b) in {'izquierda': (-1, 0), 'arriba': (0, -1), 'derecha': (1, 0), 'abajo': (0, 1)}.items() if g[y+b][x+a] != CER and (x+a, y+b) not in ocup]
        cosas.append(['COSA %d,%d' % sitio, 'tipo: npc', 'sprite: personas/' + s, 'id: cerezal_n%d_%d' % (n, k), 'nombre: ' + nombre, 'guion: combate', 'vista: 2' if not (n == 4 and k == 1) else 'reta: hablando', 'mira: ' + libres[0],
                      'especie: ' + esp, 'nivel: %d' % NIVEL_NPC[n], 'mote: ' + mote, 'perras: %d' % (60 + 20*n), 'texto: %s: %s' % (voz, t), 'texto_gana: %s: %s' % (voz, tg)])
    if n == 1:                               # el que se sabe los atajos, cuando ya se ha abierto la vereda sin fin
        g[fila+2][3] = HIER
        cosas.append(['COSA 3,%d' % (fila+2), 'tipo: npc', 'sprite: personas/abuelo', 'id: cereceno_entrada', 'nombre: el tío Cereceño', 'si_bandera: vereda_sin_fin', 'guion: cereceno'])
    l = ['// Laberinto de los cerezos, NIVEL %d de 5 (D-POKEHISPANIA-LABERINTO-NIVELES, Javier 16-12). Hecho con herramientas/cerezal_niveles.py; se retoca a mano.' % n,
         '// Textos PROVISIONALES. Un panal de la tía Remedios en el callejón más lejano (su bandera es la de los que antes estaban en el nivel 5: quien ya los cogió no los repite).',
         'nombre: Laberinto de los cerezos, nivel %d' % n, 'rotulo: CEREZOS, NIVEL %d' % n, 'interior: no', 'region: jerte', 'al_perder: cabezuela 14,15 abajo', 'hierba č: cerezal_bajo_%d' % n]
    if n == 1:
        l += ['al_entrar: El cerezal se cierra a tu alrededor. Huele a flor y a miel, y entre las ramas no se ve el final.', 'al_entrar_bandera: visto_laberinto_cerezos']
    l += ['', 'MAPA', '   ' + ''.join(str(x//10) if x % 10 == 0 else ' ' for x in range(W)), '   ' + ''.join(str(x % 10) for x in range(W))]
    l += ['%02d %s' % (y, ''.join(f)) for y, f in enumerate(g)] + ['FIN', '', 'SALIDAS']
    for dd in (-1, 0, 1):
        if n == 1: l.append('0,%d -> cabezuela 30,%d izquierda' % (fila+dd, 15+dd))
        else:
            q = params(n-1); l.append('0,%d -> laberinto_cerezos_%d %d,%d izquierda' % (fila+dd, n-1, 2+q['nc']*3-1, 2+(q['nr']//2)*3+dd))
    for dd in (-1, 0, 1):
        if n == 4: l.append('%d,%d -> laberinto_cerezos 1,%d derecha' % (W-1, fila+dd, 15+dd))
        else: l.append('%d,%d -> laberinto_cerezos_%d 1,%d derecha' % (W-1, fila+dd, n+1, 2+(params(n+1)['nr']//2)*3+dd))
    l += ['', 'COSAS']
    for c in cosas: l += c + ['']
    return '\n'.join(l)

if __name__ == '__main__':
    raiz = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'MAPAS')
    for n in (1, 2, 3, 4):
        t = txt(n)
        if '--escribir' in sys.argv: open(os.path.join(raiz, 'laberinto_cerezos_%d.txt' % n), 'w', encoding='utf-8').write(t)
        print(n, 'camino', genera(n)['sol'], 'celdas')
