#!/usr/bin/env python3
"""Los mapas de Pokehispania, dibujados con letras en ficheros de texto (carpeta MAPAS/).

  python3 herramientas/mapas.py comprobar   mira si los mapas de MAPAS/ están bien; no toca nada
  python3 herramientas/mapas.py aplicar     los comprueba y, si están todos bien, los pasa al juego (datos/mapas/*.json)
  python3 herramientas/mapas.py sacar       al revés: escribe MAPAS/*.txt a partir de lo que hay en el juego
  python3 herramientas/mapas.py leyenda     enseña qué es cada letra

Con --carpeta OTRA se usa otra carpeta en lugar de MAPAS/ (para pruebas), y con --destino OTRA se escribe ahí el resultado.
Si un mapa tiene un fallo no se aplica ninguno y se dice cuál y en qué casilla.
Las casillas se cuentan desde 0: columna (de izquierda a derecha), fila (de arriba abajo).
Solo biblioteca estándar.
"""
import csv, glob, json, os, re, subprocess, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETA = os.path.join(RAIZ, 'MAPAS')
DESTINO = os.path.join(RAIZ, 'datos', 'mapas')
DESTINO_JUEGO = DESTINO
LISTAS = ['texto', 'texto_como', 'texto_gana', 'texto_despues', 'texto_cumple', 'texto_abre', 'texto_cierre', 'texto_pierde', 'texto_escena']   # campos de varias pantallas, separadas con |
NUMEROS = ['nivel', 'perras', 'vista', 'cantidad']
DIRS = ['arriba', 'abajo', 'izquierda', 'derecha']
CABECERA = ['nombre', 'rotulo', 'interior', 'region', 'pesca', 'oscuro', 'al_perder']
TIPOS = ['npc', 'cartel', 'cosa', 'invisible', 'prueba', 'recoger', 'paso_oculto', 'objeto']
DE_RUTA = ['prueba', 'recoger', 'paso_oculto', 'objeto']  # cosas que tapan el paso hasta que se resuelven (LEEME, «Mapas con barreras»)
AL_PERDER = r'^([a-z0-9_]+) (\d+),(\d+)( (arriba|abajo|izquierda|derecha))?$'
PUERTAS = 'P'                                             # letras que son puerta: tienen que llevar a algún sitio

ORDEN_ESCENA = re.compile(r'\{\s*([a-z_]+)\s*(?:=([^}]*))?\}')


def errores_de_escena(texto, ids, nombres, ancho=None, alto=None):
    """Órdenes de escena delante de una pantalla: {entra=quién [desde col,fila|borde]}, {sale[=quién]}, {voz}.
    quién: id de una cosa de los mapas o un nombre que case con el de una persona. Devuelve la lista de pegas."""
    def palabras(s):
        s = s.lower()
        for a, b in (('á', 'a'), ('é', 'e'), ('í', 'i'), ('ó', 'o'), ('ú', 'u'), ('ü', 'u'), ('.', ' '), (',', ' ')):
            s = s.replace(a, b)
        return [p for p in s.split() if p not in ('el', 'la', 'los', 'las', 'de', 'del', 'un', 'una')]
    def todas(s):
        s = s.lower()
        for a, b in (('á', 'a'), ('é', 'e'), ('í', 'i'), ('ó', 'o'), ('ú', 'u'), ('ü', 'u'), ('.', ' '), (',', ' ')):
            s = s.replace(a, b)
        return s.split()
    def conocido(q):
        # como Escena.casa() del juego: las palabras seguidas en el nombre y no detrás de un «de»
        if q in ids:
            return True
        h = todas(q)
        while h and h[0] in ('el', 'la', 'los', 'las'):
            h.pop(0)
        for n in nombres:
            t = todas(n)
            for k in range(0, len(t) - len(h) + 1):
                if h and t[k:k + len(h)] == h and (k == 0 or t[k - 1] not in ('de', 'del')):
                    return True
        return False
    pegas = []
    for que, resto in ORDEN_ESCENA.findall(texto):
        resto = (resto or '').strip()
        if que == 'inicial':
            continue
        if que not in ('entra', 'sale', 'voz'):
            pegas.append('«{%s…}» no es ninguna orden (valen {inicial=…}, {entra=…}, {sale} y {voz})' % que)
            continue
        if que == 'voz':
            continue
        desde = ''
        if ' desde ' in resto:
            resto, desde = [t.strip() for t in resto.split(' desde ', 1)]
        if que == 'entra' and not resto:
            pegas.append('«{entra=…}» tiene que decir quién entra: {entra=Dra. Blanco} o {entra=tomasa desde 20,29}')
        elif resto and not conocido(resto):
            pegas.append('«{%s=%s}»: no hay ninguna persona con ese id o ese nombre en los mapas' % (que, resto))
        if desde and desde not in ('borde', 'puerta'):
            m = re.match(r'^(\d+)\s*,\s*(\d+)$', desde)
            if not m:
                pegas.append('«desde %s»: se escribe «desde columna,fila», «desde borde» o «desde puerta»' % desde)
            elif ancho is not None and (int(m.group(1)) >= ancho or int(m.group(2)) >= alto):
                pegas.append('«desde %s» cae fuera del mapa (mide %d por %d)' % (desde, ancho, alto))
    return pegas


def cargar_json(rel):
    with open(os.path.join(RAIZ, rel), encoding='utf-8') as f:
        return json.load(f)

def casillas():
    c = cargar_json('datos/casillas.json'); c.pop('_leeme', None); return c

# ------------------------------------------------------------------ texto -> mapa

def leer_txt(ruta):
    """Devuelve (mapa, errores). Los errores llevan el número de línea del fichero."""
    m = {'salidas': [], 'objetos': []}
    filas, errores, encuentros, al_entrar = [], [], {}, {}
    modo, cosa = '', None
    nombre = os.path.basename(ruta)
    def e(n, t): errores.append('%s, línea %d: %s' % (nombre, n, t))
    for n, cruda in enumerate(open(ruta, encoding='utf-8-sig').read().split('\n'), 1):
        l = cruda.rstrip()
        if modo == 'MAPA':
            if l.strip() == 'FIN':
                modo = ''
            elif l.strip() == '' or re.match(r'^\s+[\d\s]*$', l):
                pass                                      # regla de columnas o línea en blanco
            else:
                filas.append((n, re.sub(r'^\d+ ', '', l)))
            continue
        if not l.strip() or l.lstrip().startswith('//'):
            continue
        s = l.strip()
        if s == 'MAPA': modo = 'MAPA'; cosa = None; continue
        if s == 'SALIDAS': modo = 'SALIDAS'; cosa = None; continue
        if s == 'COSAS': modo = 'COSAS'; cosa = None; continue
        if s == 'MIRAR': modo = 'MIRAR'; cosa = None; continue
        if modo == 'MIRAR':
            # «x1,y1-x2,y2 [letras]: texto | otra pantalla» (o «x,y: texto»): lo que se dice al mirar esa zona con Hablar · Ver
            r = re.match(r'^(\d+)\s*,\s*(\d+)(?:\s*-\s*(\d+)\s*,\s*(\d+))?(?:\s+(\S+))?\s*:\s*(.+)$', s)
            if not r:
                e(n, 'no entiendo esta línea de MIRAR. Se escribe «columna,fila-columna,fila: texto» (o «columna,fila: texto»); con una letra detrás de la zona, solo vale para esa casilla: «1,1-38,6 ~: El embalse.»')
                continue
            z = {'x1': int(r.group(1)), 'y1': int(r.group(2)), 'x2': int(r.group(3) or r.group(1)), 'y2': int(r.group(4) or r.group(2))}
            if r.group(5): z['solo'] = r.group(5)
            z['texto'] = [t.strip() for t in r.group(6).split('|') if t.strip()]
            z['_linea'] = n
            m.setdefault('mirar', []).append(z)
            continue
        if modo == 'SALIDAS':
            r = re.match(r'^(\d+)\s*,\s*(\d+)\s*->\s*([a-z0-9_]+)\s+(\d+)\s*,\s*(\d+)(?:\s+(\S+))?$', s)
            if not r:
                e(n, 'no entiendo esta salida. Se escribe así: «columna,fila -> mapa columna,fila dirección», por ejemplo «0,7 -> badajoz 28,10 izquierda»')
                continue
            sal = {'x': int(r.group(1)), 'y': int(r.group(2)), 'a': r.group(3), 'ax': int(r.group(4)), 'ay': int(r.group(5))}
            if r.group(6):
                if r.group(6) not in DIRS:
                    e(n, 'la dirección «%s» no existe (hay: %s)' % (r.group(6), ', '.join(DIRS)))
                sal['dir'] = r.group(6)
            sal['_linea'] = n
            m['salidas'].append(sal)
            continue
        if modo == 'COSAS':
            r = re.match(r'^(?:COSA|PERSONA|CARTEL)?\s*(\d+)\s*,\s*(\d+)$', s) if not (':' in s and not re.match(r'^(COSA|PERSONA|CARTEL)\b', s)) else None
            if r:
                cosa = {'x': int(r.group(1)), 'y': int(r.group(2)), '_linea': n}
                m['objetos'].append(cosa)
                continue
            if ':' not in s:
                e(n, 'no entiendo esta línea. Cada cosa empieza con «COSA columna,fila» y sigue con líneas «clave: valor»')
                continue
            if cosa is None:
                e(n, 'falta la línea «COSA columna,fila» antes de esto')
                continue
            c, v = s.split(':', 1); c = c.strip(); v = v.strip()
            if c in LISTAS:
                cosa[c] = [p.strip() for p in v.split('|')]
            elif c in NUMEROS:
                if not re.match(r'^-?\d+$', v):
                    e(n, '«%s» tiene que ser un número entero (pone «%s»)' % (c, v))
                else:
                    cosa[c] = int(v)
            else:
                cosa[c] = v
            continue
        # cabecera
        if ':' not in s:
            e(n, 'no entiendo esta línea (¿falta la palabra MAPA, SALIDAS o COSAS antes?)')
            continue
        c, v = s.split(':', 1); c = c.strip(); v = v.strip()
        if c == 'interior':
            if v not in ('si', 'sí', 'no'):
                e(n, '«interior» tiene que ser si o no')
            m['interior'] = v in ('si', 'sí')
        elif c == 'oscuro':
            if v not in ('si', 'sí', 'no'):
                e(n, '«oscuro» tiene que ser si o no')
            if v in ('si', 'sí'):
                m['oscuro'] = True
        elif c.startswith('hierba '):
            letra = c[7:].strip()
            if len(letra) != 1:
                e(n, '«hierba» lleva una sola letra: «hierba j: zona»')
            encuentros[letra] = v
        elif c == 'al_entrar':
            al_entrar['texto'] = [p.strip() for p in v.split('|')]
        elif c == 'al_entrar_bandera':
            al_entrar['bandera'] = v
        elif c in CABECERA:
            m[c] = v
        else:
            e(n, 'no conozco «%s» (arriba del mapa valen: %s, hierba <letra>, al_entrar, al_entrar_bandera)' % (c, ', '.join(CABECERA)))
    if modo == 'MAPA':
        errores = ['%s: el dibujo no acaba con una línea «FIN». Ponla sola, debajo de la última fila del mapa' % nombre]
        m['_roto'] = True
        filas = []
    if encuentros: m['encuentros'] = encuentros
    if al_entrar: m['al_entrar'] = al_entrar
    m['filas'] = [f for _, f in filas]
    m['_lineas_filas'] = [n for n, _ in filas]
    return m, errores

def limpio(m):
    """El mapa tal como va al juego, sin las marcas de línea, con las claves en orden fijo."""
    r = {}
    for k in ['nombre', 'rotulo', 'interior', 'oscuro', 'region', 'pesca', 'al_perder', 'encuentros', 'al_entrar']:
        if k in m: r[k] = m[k]
    r['filas'] = m['filas']
    r['salidas'] = [{k: v for k, v in s.items() if not k.startswith('_')} for s in m['salidas']]
    r['objetos'] = [{k: v for k, v in o.items() if not k.startswith('_')} for o in m['objetos']]
    if m.get('mirar'):
        r['mirar'] = [{k: v for k, v in z.items() if not k.startswith('_')} for z in m['mirar']]
    return r

# ------------------------------------------------------------------ mapa -> texto

def escribir_txt(idm, m, ruta, cas):
    filas = m['filas']
    ancho = max(len(f) for f in filas) if filas else 0
    l = ['// Mapa «%s». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).' % idm,
         '// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.', '']
    for k in ['nombre', 'rotulo']:
        l.append('%s: %s' % (k, m.get(k, '')))
    l.append('interior: %s' % ('si' if m.get('interior') else 'no'))
    if m.get('oscuro'): l.append('oscuro: si')
    for k in ['region', 'pesca', 'al_perder']:
        if k in m: l.append('%s: %s' % (k, m[k]))
    for letra, zona in m.get('encuentros', {}).items():
        l.append('hierba %s: %s' % (letra, zona))
    if 'al_entrar' in m:
        l.append('al_entrar: %s' % ' | '.join(m['al_entrar'].get('texto', [])))
        if m['al_entrar'].get('bandera'):
            l.append('al_entrar_bandera: %s' % m['al_entrar']['bandera'])
    l += ['', 'MAPA']
    if ancho > 10:
        l.append('   ' + ''.join(str(x // 10) if x % 10 == 0 else ' ' for x in range(ancho)))
    l.append('   ' + ''.join(str(x % 10) for x in range(ancho)))
    for y, f in enumerate(filas):
        l.append('%02d %s' % (y, f))
    l += ['FIN', '', 'SALIDAS', '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)']
    for s in m.get('salidas', []):
        l.append('%d,%d -> %s %d,%d%s' % (s['x'], s['y'], s['a'], s['ax'], s['ay'], (' ' + s['dir']) if 'dir' in s else ''))
    l += ['', 'COSAS', '// Personas, carteles y animales. Cada una empieza con COSA columna,fila. En los textos, la barra | pasa de pantalla.']
    for o in m.get('objetos', []):
        l.append('')
        l.append('COSA %d,%d' % (o['x'], o['y']))
        for k, v in o.items():
            if k in ('x', 'y'): continue
            l.append('%s: %s' % (k, ' | '.join(v) if isinstance(v, list) else v))
    if m.get('mirar'):
        l += ['', 'MIRAR', '// Lo que se dice al mirar una zona con Hablar · Ver: columna,fila-columna,fila [letras]: texto | otra pantalla']
        for z in m['mirar']:
            zona = '%d,%d' % (z['x1'], z['y1']) + ('' if (z['x1'], z['y1']) == (z['x2'], z['y2']) else '-%d,%d' % (z['x2'], z['y2']))
            l.append('%s%s: %s' % (zona, (' ' + z['solo']) if z.get('solo') else '', ' | '.join(z['texto'])))
    open(ruta, 'w', encoding='utf-8').write('\n'.join(l) + '\n')

# ------------------------------------------------------------------ recorrido con barreras

def pide_de(o):
    """«pide: oveja x3» -> ('oveja', 3); None si pide una bandera (o nada)."""
    r = re.match(r'^([a-z0-9_]+) x(\d+)$', str(o.get('pide', '')).strip())
    return (r.group(1), int(r.group(2))) if r else None

def casilla_de(texto):
    r = re.match(r'^(\d+)\s*,\s*(\d+)$', str(texto).strip())
    return (int(r.group(1)), int(r.group(2))) if r else None

def clase_de(o):
    """Cómo estorba una cosa: fija (siempre), libre (va y viene con banderas de las misiones), nada (objeto escondido),
    coger (se quita al cogerla), prueba, paso (paso oculto) o aparta (entrenador que tapa el paso y se aparta al perder)."""
    t = o.get('tipo')
    if t == 'objeto' and o.get('oculto') == 'si': return 'nada'
    if t in ('recoger', 'objeto'): return 'coger'
    if t == 'prueba': return 'prueba'
    if t == 'paso_oculto': return 'paso'
    if o.get('guion') == 'combate' and o.get('se_aparta'): return 'aparta'
    if o.get('si_bandera') or o.get('si_no_bandera'): return 'libre'
    return 'fija'

SALTOS = {'abajo': (0, 1), 'izquierda': (-1, 0), 'derecha': (1, 0)}   # hacia dónde se puede saltar: nunca hacia arriba

def saltos(cas):
    """Letras que se saltan y hacia dónde: el bancal (U) hacia abajo y los muritos de lado (< y >, «salto» en casillas.json).
    Solo se cruzan en ese sentido, de la casilla de un lado a la del otro; desde los demás lados son un muro."""
    r = {}
    for k, v in cas.items():
        if v.get('bancal'): r[k] = SALTOS['abajo']
        elif v.get('salto') in SALTOS: r[k] = SALTOS[v['salto']]
    return r

def recorrido(mapas, cas, inicio, traza=None):
    """Juega el juego entero «en seco»: sale del principio y va cogiendo lo que se recoge, ganando a quien tapa el paso y
    cumpliendo las pruebas, hasta que no puede hacer nada más. Devuelve (casillas alcanzadas por mapa, errores).
    Errores: cosas a las que no se llega nunca, pruebas que no se pueden cumplir y sitios de los que no se puede volver
    (un bancal que deja encerrado)."""
    solido = {k for k, v in cas.items() if v.get('solido')}
    salta = saltos(cas)
    cosas, salidas, todas = {}, {}, []
    for idm, m in mapas.items():
        if m.get('_roto') or not m['filas']: continue
        for k, o in enumerate(m['objetos']):
            cosas.setdefault((idm, o['x'], o['y']), []).append((idm, k))
            todas.append((idm, k))
        for sal in m['salidas']:
            salidas.setdefault((idm, sal['x'], sal['y']), (sal['a'], sal['ax'], sal['ay']))
    producidas = {mapas[i]['objetos'][k].get('bandera') for i, k in todas if mapas[i]['objetos'][k].get('tipo') == 'prueba'}
    cosa = lambda c: mapas[c[0]]['objetos'][c[1]]

    def letra(idm, x, y):
        f = mapas[idm]['filas'] if idm in mapas else []
        return f[y][x] if 0 <= y < len(f) and 0 <= x < len(f[y]) else ''

    def cumple(o, est):
        pd = pide_de(o)
        if pd: return est['cuenta'].get(pd[0], 0) >= pd[1]
        b = str(o.get('pide', '')).strip()
        return b == '' or b not in producidas or b in est['banderas']

    def tapada(n, est):
        l = letra(*n)
        if l == '' or l in solido or l not in cas: return True
        if n in est['ocupadas']: return True
        for c in cosas.get(n, ()):
            cl = clase_de(cosa(c))
            if cl == 'fija': return True
            if cl in ('coger', 'prueba', 'aparta') and c not in est['hechas']: return True
            if cl == 'paso' and not cumple(cosa(c), est): return True
        return False

    def siguientes(n, est):
        idm, x, y = n
        r = []
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            t = (idm, x + dx, y + dy)
            if salta.get(letra(*t)) == (dx, dy):
                t = (idm, x + 2 * dx, y + 2 * dy)   # bancal o murito: se salta en su sentido, a la casilla del otro lado
            if tapada(t, est): continue
            if t in salidas:
                d = salidas[t]
                r.append(t)
                if d[0] in mapas: r.append(d)
            else:
                r.append(t)
        return r

    def alcance(est, origen):
        vistos, cola, arcos = {origen}, [origen], {}
        while cola:
            n = cola.pop()
            if n in salidas and n != origen: continue      # una salida no se cruza andando: lleva a otro mapa
            for t in siguientes(n, est):
                arcos.setdefault(t, []).append(n)
                if t not in vistos:
                    vistos.add(t); cola.append(t)
        # las casillas de salida llevan a su destino
        for n in list(vistos):
            if n in salidas and salidas[n][0] in mapas:
                arcos.setdefault(salidas[n], []).append(n)
        return vistos, arcos

    def avanzar(est, R):
        cambio = False
        for c in todas:
            if c in est['hechas']: continue
            o = cosa(c); cl = clase_de(o)
            if cl not in ('coger', 'prueba', 'aparta', 'nada'): continue
            idm, x, y = c[0], o['x'], o['y']
            cerca = any((idm, x + dx, y + dy) in R for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (0, 0)))
            if not cerca: continue
            if cl == 'prueba':
                if not cumple(o, est): continue
                est['banderas'].add(o.get('bandera'))
            if o.get('tipo') == 'recoger':
                k = o.get('objeto_mision', '')
                est['cuenta'][k] = est['cuenta'].get(k, 0) + 1
            if cl in ('prueba', 'aparta') and casilla_de(o.get('se_aparta', '')):
                est['ocupadas'].add((idm,) + casilla_de(o['se_aparta']))
            est['hechas'].add(c); cambio = True
        return cambio

    def copia(est):
        return {'hechas': set(est['hechas']), 'cuenta': dict(est['cuenta']), 'banderas': set(est['banderas']), 'ocupadas': set(est['ocupadas'])}

    def vuelve(n, est):
        e = copia(est)
        while True:
            R, _ = alcance(e, n)
            if inicio in R: return True
            if not avanzar(e, R): return False

    est = {'hechas': set(), 'cuenta': {}, 'banderas': set(), 'ocupadas': set()}
    total, errores, avisadas = set(), [], set()
    while True:
        R, arcos = alcance(est, inicio)
        total |= R
        if traza is not None: traza.append(frozenset(R))   # lo que se alcanza en cada etapa (para comparar dos versiones de los mapas)
        # de dónde se puede volver al principio tal como están ahora las barreras
        atras, cola = {inicio}, [inicio]
        while cola:
            for a in arcos.get(cola.pop(), ()):
                if a not in atras:
                    atras.add(a); cola.append(a)
        for n in sorted(R - atras):
            if n in avisadas: continue
            if vuelve(n, est):
                # quien llegue hasta n también sale
                cola = [n]; avisadas.add(n)
                while cola:
                    for a in arcos.get(cola.pop(), ()):
                        if a not in avisadas and a not in atras:
                            avisadas.add(a); cola.append(a)
                continue
            encerrado, _ = alcance(est, n)
            avisadas |= encerrado
            errores.append('%s.txt: quien llegue a la casilla %d,%d se queda encerrado: desde ahí no se puede volver al resto del juego (mira los bancales y las salidas de un solo sentido)' % n)
        if not avanzar(est, R): break
    for c in todas:
        o = cosa(c); cl = clase_de(o)
        donde = '%s.txt, línea %d' % (c[0], o.get('_linea', 0))
        if cl in ('coger', 'nada', 'aparta') and c not in est['hechas'] and not o.get('adorno'):   # «adorno: si» = se ve y no se toca (un toro tras la cerca)
            errores.append('%s: no se puede llegar andando hasta la cosa de %d,%d (%s)' % (donde, o['x'], o['y'], o.get('nombre', o.get('tipo', ''))))
        elif cl == 'prueba' and c not in est['hechas']:
            errores.append('%s: la prueba de %d,%d no se puede cumplir: no se llega hasta ella o no se puede reunir lo que pide («%s»)' % (donde, o['x'], o['y'], o.get('pide', '')))
        elif cl == 'paso' and not cumple(o, est):
            errores.append('%s: el paso oculto de %d,%d no se abre nunca: no se puede reunir lo que pide («%s»)' % (donde, o['x'], o['y'], o.get('pide', '')))
    por_mapa = {}
    for idm, x, y in total:
        por_mapa.setdefault(idm, set()).add((x, y))
    return por_mapa, errores

# ------------------------------------------------------------------ comprobaciones

def comprobar(carpeta):
    cas = casillas()
    solido = {k for k, v in cas.items() if v.get('solido')}
    hierba = {k for k, v in cas.items() if v.get('encuentro')}
    zonas = cargar_json('datos/encuentros.json'); zonas.pop('_leeme', None)
    pesca = cargar_json('datos/pesca.json') if os.path.exists(os.path.join(RAIZ, 'datos', 'pesca.json')) else None
    with open(os.path.join(RAIZ, 'datos', 'alimanas.csv'), encoding='utf-8-sig', newline='') as f:
        especies = {r['id'] for r in csv.DictReader(f)}
    with open(os.path.join(RAIZ, 'datos', 'ataques.csv'), encoding='utf-8-sig', newline='') as f:
        ataques_validos = {r['id'] for r in csv.DictReader(f)}
    try:
        regiones = set(cargar_json('datos/region.json').get('sitios', {}))
    except Exception:
        regiones = set()
    config = cargar_json('datos/config.json')
    inicial = str(config.get('mapa_inicial', 'casa'))
    se_dan = {'perras'} | {a['id'] for a in cargar_json('datos/tienda.json').get('articulos', [])}   # lo que puede haber en el suelo
    se_dan |= {k for k, v in cargar_json('datos/objetos.json').items() if isinstance(v, dict) and v.get('clase') == 'planta'}   # y las plantas de la región
    mapas, errores, avisos = {}, [], []
    for ruta in sorted(glob.glob(os.path.join(carpeta, '*.txt'))):
        idm = os.path.basename(ruta)[:-4]
        if not re.match(r'^[a-z0-9_]+$', idm):
            errores.append('%s: el nombre del fichero tiene que ir en minúsculas, sin tildes ni espacios (por ejemplo «valle_jerte.txt»)' % os.path.basename(ruta))
            continue
        m, errs = leer_txt(ruta)
        errores += errs
        mapas[idm] = m
    if not mapas:
        return {}, ['No hay ningún mapa (.txt) en %s' % carpeta], []
    # Para las órdenes de escena ({entra=…}): ids y nombres de todas las cosas de los mapas.
    ids_escena = {o['id'] for m in mapas.values() for o in m['objetos'] if o.get('id')}
    nombres_escena = [o['nombre'] for m in mapas.values() for o in m['objetos'] if o.get('nombre')]
    # Banderas que se ponen solas: lo recogido, el objeto del suelo y la prueba cumplida.
    recogibles = {}
    for idm, m in mapas.items():
        for o in m['objetos']:
            if o.get('tipo') in ('recoger', 'objeto') and not o.get('bandera'):
                o['bandera'] = 'cogido_%s_%d_%d' % (idm, o['x'], o['y'])
            if o.get('tipo') == 'prueba' and not o.get('bandera') and o.get('id'):
                o['bandera'] = 'hecha_' + o['id']
            if o.get('tipo') == 'recoger':
                recogibles[o.get('objeto_mision', '')] = recogibles.get(o.get('objeto_mision', ''), 0) + 1
    alcances, errores_recorrido = {}, []
    if not errores and inicial in mapas:
        try:
            alcances, errores_recorrido = recorrido(mapas, cas, (inicial, int(config.get('x_inicial', 4)), int(config.get('y_inicial', 4))))
        except Exception as ex:                               # un mapa roto se dice abajo, con su línea
            alcances, errores_recorrido = None, []

    def pisable(m, x, y):
        f = m['filas']
        return 0 <= y < len(f) and 0 <= x < len(f[y]) and f[y][x] not in solido and f[y][x] in cas

    for idm, m in mapas.items():
        F = idm + '.txt'
        filas = m['filas']
        if not m.get('nombre'):
            errores.append('%s: falta «nombre:»' % F)
        if m.get('_roto'):
            continue
        if not filas:
            errores.append('%s: no tiene dibujo (entre MAPA y FIN)' % F)
            continue
        ancho = len(filas[0])
        for y, f in enumerate(filas):
            if len(f) != ancho:
                errores.append('%s, línea %d: la fila %d tiene %d casillas y la primera tiene %d. Todas tienen que medir lo mismo' % (F, m['_lineas_filas'][y], y, len(f), ancho))
            for x, c in enumerate(f):
                if c not in cas:
                    errores.append('%s, línea %d: en la casilla %d,%d hay una «%s», que no es ninguna letra de la leyenda' % (F, m['_lineas_filas'][y], x, y, c))
        # muritos de lado (< y >): a cada lado, en el sentido del salto, una casilla que se pise
        for y, f in enumerate(filas):
            for x, c in enumerate(f):
                v = cas.get(c, {})
                if v.get('salto') is None: continue
                if v['salto'] not in SALTOS:
                    errores.append('%s: la letra «%s» de datos/casillas.json tiene «salto: %s»; solo vale abajo, izquierda o derecha (nunca se salta hacia arriba)' % (F, c, v['salto']))
                    continue
                dx, dy = SALTOS[v['salto']]
                if not pisable(m, x - dx, y - dy) or not pisable(m, x + dx, y + dy):
                    errores.append('%s, línea %d: el murito «%s» de la casilla %d,%d se salta hacia la %s: necesita una casilla que se pise a cada lado (%d,%d y %d,%d)' % (F, m['_lineas_filas'][y], c, x, y, v['salto'], x - dx, y - dy, x + dx, y + dy))
        if m.get('region') and regiones and m['region'] not in regiones:
            errores.append('%s: la región «%s» no está en el mapa de la región (hay: %s)' % (F, m['region'], ', '.join(sorted(regiones))))
        # hierba y pesca
        for letra, zona in m.get('encuentros', {}).items():
            if zona not in zonas:
                errores.append('%s: la zona de alimañas «%s» no existe (hay: %s)' % (F, zona, ', '.join(sorted(zonas))))
                continue
            for a in zonas[zona]:
                if a.get('id') not in especies:
                    errores.append('%s: en la zona «%s» sale «%s», que no es ninguna alimaña (las zonas se cambian en datos/encuentros.json)' % (F, zona, a.get('id')))
        usadas = {c for f in filas for c in f}
        for letra in sorted(usadas & hierba):
            if letra not in m.get('encuentros', {}):
                errores.append('%s: hay hierba alta «%s» pero no dice qué alimañas salen. Falta arriba una línea «hierba %s: zona» (zonas: %s)' % (F, letra, letra, ', '.join(sorted(zonas))))
        if m.get('pesca') and pesca is not None and m['pesca'] not in pesca:
            errores.append('%s: la zona de pesca «%s» no existe' % (F, m['pesca']))
        if m.get('al_perder'):
            r = re.match(AL_PERDER, m['al_perder'])
            if not r or r.group(1) not in mapas or not pisable(mapas[r.group(1)], int(r.group(2)), int(r.group(3))):
                errores.append('%s: «al_perder» tiene que ser «mapa columna,fila dirección» y caer en una casilla que se pueda pisar (pone «%s»)' % (F, m['al_perder']))
        # salidas
        en_salida, vistas_sal = set(), set()
        for s in m['salidas']:
            L = '%s, línea %d' % (F, s['_linea'])
            en_salida.add((s['x'], s['y']))
            if not (0 <= s['y'] < len(filas) and 0 <= s['x'] < ancho):
                errores.append('%s: la salida está en %d,%d, fuera del dibujo (mide %d por %d)' % (L, s['x'], s['y'], ancho, len(filas)))
            elif not pisable(m, s['x'], s['y']):
                errores.append('%s: la salida de %d,%d está sobre una casilla que no se puede pisar («%s»)' % (L, s['x'], s['y'], filas[s['y']][s['x']]))
            d = mapas.get(s['a'])
            if (s['x'], s['y']) in vistas_sal:
                errores.append('%s: hay dos salidas en la casilla %d,%d; solo valdría la primera' % (L, s['x'], s['y']))
            vistas_sal.add((s['x'], s['y']))
            if d is not None and d.get('_roto'):
                continue
            if s['a'].startswith('cerezal_'):
                continue                                      # nivel sin fin: lo hace el juego (codigo/cerezal.gd)
            if d is None:
                errores.append('%s: la salida de %d,%d lleva al mapa «%s», que no existe (hay: %s)' % (L, s['x'], s['y'], s['a'], ', '.join(sorted(mapas))))
            elif d['filas'] and not pisable(d, s['ax'], s['ay']):
                errores.append('%s: la salida de %d,%d deja al jugador en %s %d,%d, que no se puede pisar o está fuera' % (L, s['x'], s['y'], s['a'], s['ax'], s['ay']))
            elif any(o['x'] == s['ax'] and o['y'] == s['ay'] and not o.get('si_bandera') and not o.get('si_no_bandera') for o in d['objetos']):
                errores.append('%s: la salida de %d,%d deja al jugador en %s %d,%d, donde hay una persona o un cartel' % (L, s['x'], s['y'], s['a'], s['ax'], s['ay']))
            elif d['filas'] and any(t['x'] == s['ax'] and t['y'] == s['ay'] for t in d['salidas']):
                errores.append('%s: la salida de %d,%d deja al jugador en %s %d,%d, justo encima de otra salida. Ponlo una casilla más adentro' % (L, s['x'], s['y'], s['a'], s['ax'], s['ay']))
        for y, f in enumerate(filas):
            for x, c in enumerate(f):
                if c in PUERTAS and (x, y) not in en_salida:
                    errores.append('%s: la puerta de la casilla %d,%d no lleva a ningún sitio. Falta en SALIDAS una línea «%d,%d -> mapa columna,fila dirección»' % (F, x, y, x, y))
        # cosas
        fijas = set()
        for o in m['objetos']:
            L = '%s, línea %d' % (F, o['_linea'])
            if not (0 <= o['y'] < len(filas) and 0 <= o['x'] < ancho):
                errores.append('%s: la cosa de %d,%d está fuera del dibujo' % (L, o['x'], o['y']))
                continue
            if o.get('tipo') not in TIPOS:
                errores.append('%s: el tipo de la cosa de %d,%d tiene que ser uno de estos: %s (pone «%s»)' % (L, o['x'], o['y'], ', '.join(TIPOS), o.get('tipo', '')))
            for c, v in o.items():
                if str(c).startswith('texto'):
                    for pega in errores_de_escena(' | '.join(v) if isinstance(v, list) else str(v), ids_escena, nombres_escena, ancho, len(filas)):
                        errores.append('%s: %s: %s' % (L, c, pega))
            if o.get('sprite') and not os.path.exists(os.path.join(RAIZ, 'arte', o['sprite'] + '.txt')):
                errores.append('%s: el dibujo «%s» no existe en arte/' % (L, o['sprite']))
            if o.get('guion') == 'combate' and o.get('especie') not in especies:
                errores.append('%s: el combate de %d,%d es contra «%s», que no es ninguna alimaña' % (L, o['x'], o['y'], o.get('especie')))
            if o.get('al_perder'):
                r = re.match(AL_PERDER, o['al_perder'])
                if not r or r.group(1) not in mapas or not pisable(mapas[r.group(1)], int(r.group(2)), int(r.group(3))):
                    errores.append('%s: «al_perder» tiene que ser «mapa columna,fila dirección» y caer en una casilla que se pueda pisar (pone «%s»)' % (L, o['al_perder']))
            for t in [x.strip() for x in o.get('equipo', '').split('|') if x.strip()]:
                trozos = [x.strip() for x in t.split(':')]
                if len(trozos) < 2 or trozos[0] not in especies or not trozos[1].isdigit():
                    errores.append('%s: «equipo» va como «especie:nivel:Mote | especie:nivel:Mote» (pone «%s»)' % (L, t))
            if o.get('captura') and o['captura'] not in ('si', 'no'):
                errores.append('%s: «captura» tiene que ser si o no' % L)
            if o.get('hora') and o['hora'] not in ('crepusculo', 'no_crepusculo', 'amanecer', 'no_amanecer'):
                errores.append('%s: «hora» tiene que ser crepusculo, no_crepusculo, amanecer o no_amanecer (pone «%s»)' % (L, o['hora']))
            if o.get('recuerdo'):
                objs = json.load(open(os.path.join(RAIZ, 'datos', 'objetos.json'), encoding='utf-8'))
                if o['recuerdo'] not in objs or o['recuerdo'].startswith('_'):
                    errores.append('%s: el recuerdo «%s» no está en datos/objetos.json' % (L, o['recuerdo']))
                elif o.get('guion') != 'combate':
                    errores.append('%s: «recuerdo» solo vale en una cosa con «guion: combate»' % L)
            for at in [x.strip() for x in o.get('ataques', '').split('|') if x.strip()]:
                if at not in ataques_validos:
                    errores.append('%s: el ataque «%s» no existe' % (L, at))
            if (o['x'], o['y']) in en_salida and o.get('tipo') != 'paso_oculto':
                errores.append('%s: la cosa de %d,%d está encima de una salida (solo puede estarlo un «paso_oculto»)' % (L, o['x'], o['y']))
            if clase_de(o) == 'fija':
                fijas.add((o['x'], o['y']))
            # --- mecánicas de ruta
            t = o.get('tipo')
            if o.get('vista') is not None:
                if o.get('guion') not in ('combate', 'regalo'):
                    errores.append('%s: «vista» solo vale en una cosa con «guion: combate» o «guion: regalo»' % L)
                if not 1 <= o['vista'] <= 12:
                    errores.append('%s: «vista» va de 1 a 12 casillas (pone %s)' % (L, o['vista']))
                if o.get('mira') not in DIRS:
                    errores.append('%s: con «vista» hace falta «mira: %s» (pone «%s»)' % (L, ' | '.join(DIRS), o.get('mira', '')))
                if not o.get('id'):
                    errores.append('%s: un entrenador con «vista» necesita «id» (para apuntar que ya se le ha ganado)' % L)
            elif o.get('mira') and o.get('reta') != 'hablando':  # «reta: hablando»: tuvo vista y sigue mirando a su lado
                errores.append('%s: «mira» solo se usa junto con «vista»' % L)
            if o.get('bloquea') and o['bloquea'] not in ('si', 'no'):
                errores.append('%s: «bloquea» tiene que ser si o no' % L)
            if o.get('bloquea') == 'si' and o.get('guion') != 'combate' and t != 'prueba':
                errores.append('%s: «bloquea: si» solo vale en un combate o en una prueba' % L)
            if o.get('se_aparta'):
                c = casilla_de(o['se_aparta'])
                if o.get('guion') != 'combate' and t != 'prueba':
                    errores.append('%s: «se_aparta» solo vale en un combate o en una prueba' % L)
                elif not o.get('id'):
                    errores.append('%s: quien se aparta necesita «id»' % L)
                if c is None or not pisable(m, *c) or c in en_salida:
                    errores.append('%s: «se_aparta» tiene que ser «columna,fila» de una casilla que se pueda pisar y no sea una salida (pone «%s»)' % (L, o['se_aparta']))
                elif abs(c[0] - o['x']) + abs(c[1] - o['y']) == 1:
                    errores.append('%s: «se_aparta: %s» está pegada a su puesto: el jugador puede estar justo ahí al hablarle. Ponla en diagonal o más lejos' % (L, o['se_aparta']))
                elif any(q is not o and (q['x'], q['y']) == c and clase_de(q) != 'libre' for q in m['objetos']):
                    errores.append('%s: en la casilla de «se_aparta: %s» ya hay otra cosa' % (L, o['se_aparta']))
            if t in ('prueba', 'paso_oculto'):
                pd = pide_de(o)
                if not o.get('pide'):
                    errores.append('%s: a esta cosa de tipo «%s» le falta «pide: cosa xN» (cosas de misión recogidas) o «pide: bandera»' % (L, t))
                elif pd is None and not re.match(r'^[a-z0-9_]+$', o['pide']):
                    errores.append('%s: «pide» se escribe «oveja x3» o el nombre de una bandera (pone «%s»)' % (L, o['pide']))
                elif pd is not None and recogibles.get(pd[0], 0) < pd[1]:
                    errores.append('%s: pide %d de «%s», pero en los mapas solo hay %d para recoger (cosas con «tipo: recoger» y «objeto_mision: %s»)' % (L, pd[1], pd[0], recogibles.get(pd[0], 0), pd[0]))
                if t == 'prueba' and not o.get('id'):
                    errores.append('%s: una prueba necesita «id»' % L)
                if o.get('premio') and not re.match(r'^(%s):[1-9]\d{0,2}$' % '|'.join(sorted(se_dan)), o['premio'].replace(' ', '')):
                    errores.append('%s: «premio» se escribe «objeto:cantidad» (objetos: %s)' % (L, ', '.join(sorted(se_dan))))
            if t == 'recoger' and not re.match(r'^[a-z0-9_]+$', o.get('objeto_mision', '')):
                errores.append('%s: a una cosa de tipo «recoger» le falta «objeto_mision: nombre» (oveja, pana, huella…), en minúsculas y sin espacios' % L)
            if t == 'objeto':
                if o.get('objeto') not in se_dan:
                    errores.append('%s: «objeto» tiene que ser uno de estos: %s (pone «%s»)' % (L, ', '.join(sorted(se_dan)), o.get('objeto', '')))
                if o.get('oculto', 'no') not in ('si', 'no'):
                    errores.append('%s: «oculto» tiene que ser si o no' % L)
                if o.get('cantidad') is not None and not 1 <= o['cantidad'] <= 999:
                    errores.append('%s: «cantidad» va de 1 a 999' % L)
        # MIRAR: zonas dentro del mapa, con texto corto, y que toquen alguna casilla de la letra que piden
        for z in m.get('mirar', []):
            L = '%s, línea %d' % (F, z.get('_linea', 0))
            if z['x2'] < z['x1'] or z['y2'] < z['y1'] or z['y2'] >= len(filas) or z['x2'] >= ancho:
                errores.append('%s: la zona de MIRAR %d,%d-%d,%d se sale del mapa o está al revés (primero la esquina de arriba a la izquierda)' % (L, z['x1'], z['y1'], z['x2'], z['y2']))
                continue
            if not z['texto'] or len(z['texto']) > 3 or any(len(t) > 200 for t in z['texto']):
                errores.append('%s: el texto de MIRAR va en 1 a 3 pantallas de 200 letras como mucho' % L)
            if z.get('solo') and not any(filas[y][x] in z['solo'] for y in range(z['y1'], z['y2'] + 1) for x in range(z['x1'], z['x2'] + 1)):
                errores.append('%s: en la zona de MIRAR %d,%d-%d,%d no hay ninguna casilla «%s»' % (L, z['x1'], z['y1'], z['x2'], z['y2'], z['solo']))
        # zonas sin salida: desde las salidas, andando, se tiene que llegar a todo
        if not [s for s in m['salidas'] if s['a'] != idm]:
            errores.append('%s: el mapa no tiene ninguna salida a otro mapa: quien entre no puede volver' % F)
            continue
        if alcances is None or (not alcances and errores):
            continue                                          # con fallos de escritura no se puede recorrer: primero esos
        if idm not in alcances:
            continue                                          # no se llega a este mapa: se dice abajo
        # Casillas a las que se llega jugando desde el principio (recorrido(): con bancales, pruebas y pasos ocultos).
        alcanzado = alcances[idm]
        for s in m['salidas']:
            if pisable(m, s['x'], s['y']) and (s['x'], s['y']) not in alcanzado:
                errores.append('%s, línea %d: no se puede llegar andando a la salida de %d,%d: queda una zona sin salida' % (F, s['_linea'], s['x'], s['y']))
        for o in m['objetos']:
            if o.get('adorno'):
                continue                                      # adorno: no hace falta poder llegar
            if 0 <= o['y'] < len(filas) and 0 <= o['x'] < ancho:
                if not any((o['x'] + dx, o['y'] + dy) in alcanzado for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))) and (o['x'], o['y']) not in alcanzado:
                    errores.append('%s, línea %d: no se puede llegar andando hasta la cosa de %d,%d (%s)' % (F, o['_linea'], o['x'], o['y'], o.get('nombre', o.get('tipo', ''))))
        for otro, mo in mapas.items():
            for s in mo['salidas']:
                if s['a'] == idm and pisable(m, s['ax'], s['ay']) and (s['ax'], s['ay']) not in alcanzado:
                    errores.append('%s, línea %d: la salida de %d,%d deja al jugador en %s %d,%d, y desde ahí no se llega andando a ninguna salida: se quedaría encerrado' % (otro + '.txt', s['_linea'], s['x'], s['y'], idm, s['ax'], s['ay']))
        apartes = {casilla_de(o['se_aparta']) for o in m['objetos'] if o.get('se_aparta')}   # ahí acaba quien se aparta: no es una zona cerrada
        sueltas = [(x, y) for y, f in enumerate(filas) for x, c in enumerate(f) if pisable(m, x, y) and (x, y) not in alcanzado and (x, y) not in fijas and (x, y) not in apartes]
        con_hierba = [p for p in sueltas if filas[p[1]][p[0]] in hierba]
        if con_hierba:
            errores.append('%s: hay hierba alta a la que no se puede llegar andando (por ejemplo la casilla %d,%d)' % (F, con_hierba[0][0], con_hierba[0][1]))
        elif sueltas:
            avisos.append('%s: hay %d casillas pisables a las que no se llega andando (por ejemplo %d,%d). Si es adorno, no pasa nada' % (F, len(sueltas), sueltas[0][0], sueltas[0][1]))
    errores += errores_recorrido
    # mapas a los que no se llega desde el principio
    if inicial in mapas:
        vistos, cola = {inicial}, [inicial]
        while cola:
            for s in mapas[cola.pop()]['salidas']:
                if s['a'] in mapas and s['a'] not in vistos:
                    vistos.add(s['a']); cola.append(s['a'])
        for idm in sorted(set(mapas) - vistos):
            errores.append('%s.txt: a este mapa no se llega desde ningún otro. Falta una salida hacia él en el mapa de al lado' % idm)
        # y de vuelta: desde cada mapa se tiene que poder volver andando al principio
        vuelve, cambio = {inicial}, True
        while cambio:
            cambio = False
            for idm, m in mapas.items():
                if idm not in vuelve and any(s['a'] in vuelve for s in m['salidas']):
                    vuelve.add(idm); cambio = True
        for idm in sorted(set(mapas) - vuelve):
            if not mapas[idm].get('_roto'):
                errores.append('%s.txt: de este mapa no se puede volver andando al resto del juego. Le falta una salida de vuelta' % idm)
    else:
        errores.append('Falta el mapa inicial «%s.txt»' % inicial)
    return mapas, errores, avisos

def en_obras(errores):
    """Los mapas de «cerrados» (datos/config.json) siguen existiendo pero no tienen puerta en el juego de ahora: que no se
    llegue a ellos ni a lo que tienen dentro es un aviso, no un fallo. Lo demás que tengan mal sí es un fallo."""
    cerrados = set(cargar_json('datos/config.json').get('cerrados', []))
    quedan, obras = [], 0
    for e in errores:
        if re.match(r'^([a-z0-9_]+)\.txt', e) and e.split('.txt')[0] in cerrados and re.search(r'no se puede llegar andando|a este mapa no se llega|no se puede cumplir', e):
            obras += 1
        else:
            quedan.append(e)
    return quedan, obras, cerrados

def aplicar(carpeta, destino, escribir):
    mapas, errores, avisos = comprobar(carpeta)
    errores, obras, cerrados = en_obras(errores)
    if obras:
        avisos.append('%d mapas sin puerta ahora mismo («cerrados» en datos/config.json)' % len(cerrados & set(mapas)))
    if errores:
        print('NO SE APLICA NADA. Hay %d cosas que arreglar:' % len(errores))
        for e in errores:
            print('  - ' + e)
        return 1
    for a in avisos:
        print('  aviso: ' + a)
    if not escribir:
        print('%d mapas bien. No se ha tocado nada.' % len(mapas))
        return 0
    os.makedirs(destino, exist_ok=True)
    for idm, m in mapas.items():
        with open(os.path.join(destino, idm + '.json'), 'w', encoding='utf-8') as f:
            json.dump(limpio(m), f, ensure_ascii=False, indent='\t'); f.write('\n')
    sobran = [os.path.basename(j)[:-5] for j in glob.glob(os.path.join(destino, '*.json')) if os.path.basename(j)[:-5] not in mapas]
    for s in sobran:
        print('  aviso: en el juego hay un mapa «%s» que ya no está en MAPAS/. No se borra solo; si sobra, pide que se quite' % s)
    print('%d mapas bien: aplicados a %s' % (len(mapas), os.path.relpath(destino, RAIZ)))
    if destino == DESTINO_JUEGO:
        # Las personas de las misiones salen de los mapas: se rehace la lista.
        r = subprocess.run([sys.executable, os.path.join(RAIZ, 'herramientas', 'misiones.py'), 'aplicar'], capture_output=True, text=True)
        print(r.stdout.strip())
        if r.returncode != 0:
            print('OJO: los mapas se han aplicado, pero ahora hay misiones que no cuadran con ellos (arriba dice cuáles).')
            return 1
        print('Para que llegue al móvil: bash herramientas/publicar_web.sh')
    return 0

def sacar(carpeta, destino):
    cas = casillas()
    os.makedirs(carpeta, exist_ok=True)
    n = 0
    for j in sorted(glob.glob(os.path.join(destino, '*.json'))):
        idm = os.path.basename(j)[:-5]
        with open(j, encoding='utf-8') as f:
            m = json.load(f)
        escribir_txt(idm, m, os.path.join(carpeta, idm + '.txt'), cas)
        n += 1
    print('%d mapas escritos en %s' % (n, carpeta))
    return 0

def leyenda():
    c = cargar_json('datos/casillas.json')
    for k, v in c.items():
        if k == '_leeme': continue
        notas = [x for x, si in (('no se pisa', v.get('solido') and not v.get('bancal') and not v.get('salto')), ('solo se cruza bajando', v.get('bancal')), ('solo se cruza saltando hacia la %s' % v.get('salto'), v.get('salto')), ('hierba alta: saltan alimañas', v.get('encuentro')), ('agua: se pesca', v.get('agua'))) if si]
        print('  %s   %-28s %s' % (k, v.get('nombre', v.get('sprite', '').split('/')[-1]), ', '.join(notas)))
    return 0

if __name__ == '__main__':
    args = sys.argv[1:]
    for op in ('--carpeta', '--destino'):
        if op in args:
            i = args.index(op); val = os.path.abspath(args[i + 1]); del args[i:i + 2]
            if op == '--carpeta': CARPETA = val
            else: DESTINO = val
    orden = args[0] if args else ''
    if orden == 'comprobar': sys.exit(aplicar(CARPETA, DESTINO, False))
    elif orden == 'aplicar': sys.exit(aplicar(CARPETA, DESTINO, True))
    elif orden == 'sacar': sys.exit(sacar(CARPETA, DESTINO))
    elif orden == 'leyenda': sys.exit(leyenda())
    print(__doc__); sys.exit(2)
