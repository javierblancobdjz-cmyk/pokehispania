#!/usr/bin/env python3
"""Fichas de las misiones: una por fichero en MISIONES/, para escribirlas a mano.

  python3 herramientas/misiones.py aplicar    MISIONES/*.txt -> datos/misiones.json, tras comprobarlas
  python3 herramientas/misiones.py comprobar  solo dice si las fichas están bien, sin tocar nada
  python3 herramientas/misiones.py lista      enseña las personas, sitios, alimañas y objetos que se pueden usar

Con --carpeta OTRA se leen las fichas de otra carpeta (para pruebas).
"""
import csv, glob, json, os, re, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CARPETA = os.path.join(RAIZ, 'MISIONES')
SALIDA = os.path.join(RAIZ, 'datos', 'misiones.json')
TIPOS = {
    'capturar': 'tener capturada una alimaña (alimana) y volver a quien dio la misión',
    'vencer': 'ganar un combate fijo del mapa (rival) y volver a quien dio la misión',
    'hablar': 'ir a hablar con alguien (persona)',
    'llevar': 'llevarle algo (objeto) a alguien (persona)',
    'llegar': 'llegar a un sitio (lugar)',
    'prueba': 'cumplir una prueba del mapa (prueba: el id de una cosa de tipo «prueba»)',
    'recoger': 'reunir o mirar cosas de misión de los mapas y volver a quien dio la misión (pide: «pista x3 | lazo x1»; o bien cosa y cuantas)',
}
CAMPOS = ['id', 'titulo', 'tipo', 'la_da', 'empieza_en', 'despues_de', 'alimana', 'rival', 'persona', 'objeto', 'lugar', 'vuelve', 'suelta', 'marca',
          'resumen', 'toca', 'texto_inicio', 'texto_pendiente', 'texto_persona', 'texto_fin', 'recompensa', 'bandera', 'bandera_inicio',
          'prueba', 'pide', 'sola', 'fundido', 'secundaria', 'necesita_bandera', 'caduca_bandera', 'segun', 'tramos', 'cosa', 'cuantas', 'apunte', 'espera_pasos', 'texto_espera']
OBLIGATORIOS = {'capturar': ['alimana'], 'vencer': ['rival'], 'hablar': ['persona'], 'llevar': ['persona', 'objeto'], 'llegar': ['lugar'],
                'prueba': ['prueba'], 'recoger': []}
SOBRAN = {'capturar': ['rival', 'persona', 'objeto', 'lugar', 'vuelve', 'prueba', 'pide'], 'vencer': ['alimana', 'persona', 'objeto', 'lugar', 'vuelve', 'prueba', 'pide'],
          'hablar': ['alimana', 'rival', 'objeto', 'lugar', 'prueba', 'pide'], 'llevar': ['alimana', 'rival', 'lugar', 'prueba', 'pide'],
          'llegar': ['alimana', 'rival', 'persona', 'objeto', 'vuelve', 'prueba', 'pide'],
          'prueba': ['alimana', 'rival', 'persona', 'objeto', 'lugar', 'vuelve', 'pide'],
          'recoger': ['alimana', 'rival', 'persona', 'objeto', 'lugar', 'vuelve', 'prueba']}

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


def mundo():
    """Lo que hay en el juego y una misión puede nombrar."""
    mapas, personas, rivales = {}, {}, set()
    pruebas, recogibles = set(), {}
    for ruta in sorted(glob.glob(os.path.join(RAIZ, 'datos', 'mapas', '*.json'))):
        idm = os.path.basename(ruta)[:-5]
        m = json.load(open(ruta, encoding='utf-8'))
        mapas[idm] = m
        for o in m.get('objetos', []):
            if o.get('id'):
                personas[o['id']] = {'nombre': o.get('nombre', o['id']), 'mapa': idm, 'x': int(o['x']), 'y': int(o['y'])}
                if o.get('guion') == 'combate':
                    rivales.add(o['id'])
                if o.get('tipo') == 'prueba':
                    pruebas.add(o['id'])
            if o.get('tipo') == 'recoger' and o.get('objeto_mision'):
                recogibles[o['objeto_mision']] = recogibles.get(o['objeto_mision'], 0) + 1
    with open(os.path.join(RAIZ, 'datos', 'alimanas.csv'), encoding='utf-8-sig', newline='') as f:
        alimanas = {a['id']: a['nombre'] for a in csv.DictReader(f)}
    objetos = {'perras': 'Perras (dinero)'}
    for a in json.load(open(os.path.join(RAIZ, 'datos', 'tienda.json'), encoding='utf-8')).get('articulos', []):
        objetos[a['id']] = a.get('nombre', a['id'])
    for k, v in json.load(open(os.path.join(RAIZ, 'datos', 'objetos.json'), encoding='utf-8')).items():
        if not k.startswith('_'):
            objetos[k] = v.get('nombre', k)
    casillas = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
    return mapas, personas, alimanas, objetos, casillas, rivales, pruebas, recogibles

def leer_fichas(carpeta):
    fichas, errores = [], []
    # Orden natural: S9 antes que S16 (por letras, «S16_» se colaba delante de «S1_»).
    natural = lambda r: [int(x) if x.isdigit() else x for x in __import__('re').split(r'(\d+)', os.path.basename(r))]
    for ruta in sorted(glob.glob(os.path.join(carpeta, '*.txt')), key=natural):
        nombre = os.path.basename(ruta)
        ficha = {}
        for k, linea in enumerate(open(ruta, encoding='utf-8-sig'), 1):
            linea = linea.strip()
            if not linea or linea.startswith('#'):
                continue
            if ':' not in linea:
                errores.append('%s, línea %d: falta «clave: valor» (pone «%s»)' % (nombre, k, linea[:40])); continue
            c, v = linea.split(':', 1)
            c = c.strip(); v = v.strip()
            if c not in CAMPOS:
                errores.append('%s, línea %d: no conozco «%s» (valen: %s)' % (nombre, k, c, ', '.join(CAMPOS))); continue
            if c in ficha:
                errores.append('%s, línea %d: «%s» está dos veces' % (nombre, k, c)); continue
            ficha[c] = v
        fichas.append((nombre, ficha))
    return fichas, errores

def leer_lugar(texto):
    """«siberia» o «siberia 12,8» -> {'mapa':..., 'x':..., 'y':...}; None si no se entiende."""
    m = re.fullmatch(r'([a-z0-9_]+)(?:\s+(\d+)\s*,\s*(\d+))?', texto.strip())
    if not m:
        return None
    lugar = {'mapa': m.group(1)}
    if m.group(2) is not None:
        lugar['x'] = int(m.group(2)); lugar['y'] = int(m.group(3))
    return lugar

def comprobar(carpeta):
    mapas, personas, alimanas, objetos, casillas, rivales, pruebas, recogibles = mundo()
    cuantas_hay = {}   # cuántas cosas de cada clase hay para recoger en los mapas (misiones de tipo recoger con «cosa»)
    for mp in mapas.values():
        for o in mp.get('objetos', []):
            if o.get('tipo') == 'recoger':
                cuantas_hay[o.get('objeto_mision', '')] = cuantas_hay.get(o.get('objeto_mision', ''), 0) + 1
    fichas, errores = leer_fichas(carpeta)
    ids = [f.get('id', '') for _, f in fichas]
    misiones = []
    for nombre, f in fichas:
        e = lambda t: errores.append('%s: %s' % (nombre, t))
        idm = f.get('id', '')
        if not re.fullmatch(r'[a-z0-9_]+', idm):
            e('«id» tiene que ir en minúsculas, sin tildes ni espacios (pone «%s»)' % idm)
        elif ids.count(idm) > 1:
            e('el id «%s» está en más de una ficha' % idm)
        if not f.get('titulo'):
            e('falta «titulo»')
        tipo = f.get('tipo', '')
        if tipo not in TIPOS:
            e('el tipo «%s» no existe (hay: %s)' % (tipo, ', '.join(TIPOS)))
            continue
        for c in OBLIGATORIOS[tipo]:
            if not f.get(c):
                e('una misión de tipo «%s» necesita «%s»' % (tipo, c))
        for c in SOBRAN[tipo]:
            if f.get(c):
                e('«%s» no se usa en una misión de tipo «%s»: déjalo vacío' % (c, tipo))
        la_da = f.get('la_da', '')
        if la_da and la_da not in personas:
            e('la_da: no hay ninguna persona «%s» (hay: %s)' % (la_da, ', '.join(sorted(personas))))
        if tipo == 'capturar' and f.get('alimana') and f['alimana'] not in alimanas:
            e('alimana: «%s» no es ninguna alimaña (mira ALIMANAS/)' % f['alimana'])
        if tipo == 'vencer' and f.get('rival') and f['rival'] not in rivales:
            e('rival: «%s» no es ningún combate fijo de los mapas (hay: %s)' % (f['rival'], ', '.join(sorted(rivales)) or 'ninguno'))
        # Pantallas solo para una inicial («{inicial=pincelin} …»): que exista esa alimaña, y que la del lince
        # (las partidas de antes del 14-12) tenga al lado su versión para la del zorro, que la sustituye.
        for c, v in f.items():
            if not c.startswith('texto'):
                continue
            iniciales = re.findall(r'\{inicial=([^}]*)\}', v)
            for ini in iniciales:
                if ini.strip() not in alimanas:
                    e('%s: «{inicial=%s}» no es ninguna alimaña' % (c, ini))
            for pega in errores_de_escena(v, set(personas), [p['nombre'] for p in personas.values()]):
                e('%s: %s' % (c, pega))
            if 'pincelin' in [i.strip() for i in iniciales] and 'raposin' not in [i.strip() for i in iniciales]:
                e('%s: hay una pantalla «{inicial=pincelin}» sin su versión «{inicial=raposin}» (el zorro es la inicial de fuego desde el 14-12)' % c)
        if tipo != 'recoger':
            for c in ('cosa', 'cuantas'):
                if f.get(c):
                    e('«%s» solo se usa en una misión de tipo «recoger»: déjalo vacío' % c)
        elif f.get('cosa') and f.get('cuantas'):
            if f.get('pide'):
                e('una misión de recoger lleva «pide» o «cosa» y «cuantas», no las dos cosas')
            if not f['cuantas'].isdigit() or int(f['cuantas']) < 1:
                e('cuantas: tiene que ser un número, de 1 en adelante (pone «%s»)' % f['cuantas'])
            elif cuantas_hay.get(f['cosa'], 0) < int(f['cuantas']):
                e('cosa: pide %s de «%s», pero en los mapas solo hay %d (cosas con «tipo: recoger» y «objeto_mision: %s»)' % (f['cuantas'], f['cosa'], cuantas_hay.get(f['cosa'], 0), f['cosa']))
        elif not f.get('pide'):
            e('una misión de recoger necesita «pide» (por ejemplo «pista x3 | lazo x1») o «cosa» y «cuantas»')
        secundaria = f.get('secundaria', '').lower()
        if secundaria not in ('', 'si', 'no'):
            e('secundaria: tiene que ser si o no (pone «%s»)' % f.get('secundaria'))
        if secundaria == 'si' and not la_da:
            e('secundaria: una misión secundaria necesita a alguien que la dé (pon «la_da»)')
        if f.get('caduca_bandera') and not re.fullmatch(r'[a-z0-9_]+', f['caduca_bandera']):
            e('caduca_bandera: en minúsculas, sin tildes ni espacios (pone «%s»)' % f['caduca_bandera'])
        if f.get('necesita_bandera') and not re.fullmatch(r'[a-z0-9_]+', f['necesita_bandera']):
            e('necesita_bandera: en minúsculas, sin tildes ni espacios (pone «%s»)' % f['necesita_bandera'])
        if tipo in ('capturar', 'vencer', 'prueba', 'recoger') and not la_da:
            e('la_da: una misión de «%s» necesita a alguien que la dé y a quien volver (pon «la_da»); si no, no se podría cumplir' % tipo)
        if tipo == 'prueba' and f.get('prueba') and f['prueba'] not in pruebas:
            e('prueba: «%s» no es ninguna prueba de los mapas (cosas con «tipo: prueba»; hay: %s)' % (f['prueba'], ', '.join(sorted(pruebas)) or 'ninguna'))
        pide = []
        if tipo == 'recoger':
            for trozo in [t.strip() for t in f.get('pide', '').split('|') if t.strip()]:
                r = re.fullmatch(r'([a-z0-9_]+) x(\d+)', trozo)
                if not r:
                    e('pide: se escribe «pista x3 | lazo x1» (pone «%s»)' % trozo)
                elif recogibles.get(r.group(1), 0) < int(r.group(2)):
                    e('pide: %s de «%s», pero en los mapas solo hay %d para recoger (cosas con «tipo: recoger» y «objeto_mision: %s»)' % (r.group(2), r.group(1), recogibles.get(r.group(1), 0), r.group(1)))
                else:
                    pide.append({'clase': r.group(1), 'cuantos': int(r.group(2))})
        sola = f.get('sola', '').lower()
        if sola not in ('', 'si', 'no'):
            e('sola: tiene que ser si o no (pone «%s»)' % f.get('sola'))
        if sola == 'si' and tipo not in ('vencer', 'prueba'):
            e('sola: solo vale en misiones de «vencer» o «prueba» (se cumplen solas al ganar o al cumplir la prueba, sin volver)')
        vuelve = f.get('vuelve', '').lower()
        if vuelve not in ('', 'si', 'no'):
            e('vuelve: tiene que ser si o no (pone «%s»)' % f.get('vuelve'))
        if vuelve == 'si' and not la_da:
            e('vuelve: si la misión empieza sola no hay a quién volver; pon «la_da» o quita «vuelve»')
        empieza = None
        if f.get('empieza_en'):
            if la_da:
                e('empieza_en: solo vale en misiones que empiezan solas (con «la_da» vacío)')
            empieza = leer_lugar(f['empieza_en'])
            if empieza is None or empieza['mapa'] not in mapas:
                e('empieza_en: se escribe «mapa» o «mapa columna,fila» y el mapa tiene que existir (pone «%s»)' % f['empieza_en'])
                empieza = None
        if tipo in ('hablar', 'llevar') and f.get('persona'):
            if f['persona'] not in personas:
                e('persona: no hay ninguna persona «%s» (hay: %s)' % (f['persona'], ', '.join(sorted(personas))))
            elif f['persona'] == la_da and (tipo == 'llevar' or f.get('vuelve', '').lower() == 'si'):
                e('persona: es la misma que da la misión; tiene que ser otra (solo vale en «hablar» sin vuelta: empieza y se cumple en la misma conversación)')
        lugar = None
        if tipo == 'llegar' and f.get('lugar'):
            lugar = leer_lugar(f['lugar'])
            if lugar is None:
                e('lugar: se escribe «mapa» o «mapa columna,fila», por ejemplo «siberia 12,8» (pone «%s»)' % f['lugar'])
            elif lugar['mapa'] not in mapas:
                e('lugar: no hay ningún mapa «%s» (hay: %s)' % (lugar['mapa'], ', '.join(sorted(mapas))))
                lugar = None
            elif 'x' in lugar:
                filas = mapas[lugar['mapa']]['filas']
                if lugar['y'] >= len(filas) or lugar['x'] >= len(filas[0]):
                    e('lugar: la casilla %d,%d cae fuera del mapa «%s» (mide %d de ancho y %d de alto)' % (lugar['x'], lugar['y'], lugar['mapa'], len(filas[0]), len(filas)))
                elif casillas.get(filas[lugar['y']][lugar['x']], {}).get('solido'):
                    e('lugar: la casilla %d,%d de «%s» no se puede pisar (es «%s»)' % (lugar['x'], lugar['y'], lugar['mapa'], filas[lugar['y']][lugar['x']]))
        if not la_da and not f.get('texto_inicio'):
            pass  # empieza sola y sin texto: vale, sale solo el aviso de misión nueva
        elif la_da and not f.get('texto_inicio'):
            e('falta «texto_inicio»: lo que dice quien da la misión')
        recompensa = []
        for trozo in [t.strip() for t in f.get('recompensa', '').split('|') if t.strip()]:
            obj, _, n = trozo.partition(':')
            obj = obj.strip(); n = n.strip()
            if obj not in objetos:
                e('recompensa: «%s» no es ningún objeto (hay: %s)' % (obj, ', '.join(objetos)))
            elif not n.isdigit() or not 1 <= int(n) <= 999:
                e('recompensa: a «%s» le falta la cantidad, de 1 a 999 (se escribe «%s:3»)' % (obj, obj))
            else:
                recompensa.append({'objeto': obj, 'cuantos': int(n)})
        # «segun: objeto» y «tramos: 12 > texto > premio || 8 > texto > premio || 0 > ...»: al cumplirse, lo que se dice y
        # lo que se paga depende de cuántos de ese objeto se llevan (la lata de perrunillas). Se queda con todos.
        tramos = []
        if f.get('tramos') or f.get('segun'):
            if f.get('segun', '') not in objetos:
                e('segun: «%s» no es ningún objeto' % f.get('segun', ''))
            for tr in [t.strip() for t in f.get('tramos', '').split('||') if t.strip()]:
                p = [x.strip() for x in tr.split('>')]
                if len(p) != 3 or not p[0].isdigit() or not p[1]:
                    e('tramos: cada tramo se escribe «desde > lo que dice > premio» (pone «%s»)' % tr[:60]); continue
                premio = []
                for trozo in [t.strip() for t in p[2].split('|') if t.strip()]:
                    obj, _, n = trozo.partition(':')
                    if obj.strip() not in objetos or not n.strip().isdigit():
                        e('tramos: el premio «%s» no vale (se escribe «caldo:2»)' % trozo)
                    else:
                        premio.append({'objeto': obj.strip(), 'cuantos': int(n)})
                tramos.append({'desde': int(p[0]), 'texto': p[1], 'premio': premio})
            tramos.sort(key=lambda t: -t['desde'])
            if not tramos or tramos[-1]['desde'] != 0:
                e('tramos: hace falta un tramo que empiece en 0, para que siempre haya algo que decir')
        antes = f.get('despues_de', '')
        if antes and antes not in ids:
            e('despues_de: no hay ninguna misión «%s»' % antes)
        elif antes and antes == idm:
            e('despues_de: una misión no puede ir después de sí misma')
        m = {'id': idm, 'titulo': f.get('titulo', ''), 'tipo': tipo, 'la_da': la_da, 'despues_de': antes,
             'resumen': f.get('resumen', ''), 'texto_inicio': f.get('texto_inicio', ''),
             'texto_pendiente': f.get('texto_pendiente', ''), 'texto_persona': f.get('texto_persona', ''),
             'texto_fin': f.get('texto_fin', ''), 'recompensa': recompensa, 'bandera': f.get('bandera', ''), 'vuelve': vuelve == 'si'}
        if f.get('toca'):
            if len(f['toca'].split('|')[0].strip()) > 38:
                e('toca: 38 letras como mucho, que es la línea «Ahora toca» de arriba del mapa (tiene %d)' % len(f['toca']))
            m['toca'] = f['toca']
        elif f.get('secundaria') != 'si':
            e('falta «toca»: qué hay que hacer, en cuatro palabras, para la línea «Ahora toca» (p. ej. «lleva la carta al tío Lucio»)')
        if tipo == 'capturar' and f.get('suelta', '') == 'si':
            m['suelta'] = True
            m['marca'] = f.get('marca', '')
        if f.get('bandera_inicio'):
            if not re.fullmatch(r'[a-z0-9_]+', f['bandera_inicio']):
                e('bandera_inicio: en minúsculas, sin tildes ni espacios (pone «%s»)' % f['bandera_inicio'])
            m['bandera_inicio'] = f['bandera_inicio']
        if empieza is not None:
            m['empieza_en'] = empieza
        if tipo == 'vencer':
            m['rival'] = f.get('rival', '')
        if tipo == 'prueba':
            m['prueba'] = f.get('prueba', '')
        if tipo == 'recoger':
            m['pide'] = pide
        if sola == 'si':
            m['sola'] = True
        if f.get('fundido'):
            m['fundido'] = f['fundido']
        if f.get('espera_pasos', '') != '':
            if not f['espera_pasos'].isdigit() or not 0 <= int(f['espera_pasos']) <= 2000:
                e('espera_pasos: un número entero de 0 a 2000 (pone «%s»)' % f['espera_pasos'])
            elif not antes:
                e('espera_pasos: solo vale en una misión con «despues_de» (se espera desde que se cumple la anterior)')
            else:
                m['espera_pasos'] = int(f['espera_pasos'])
        if f.get('texto_espera'):
            if not antes:
                e('texto_espera: solo vale en una misión con «despues_de»')
            m['texto_espera'] = f['texto_espera']
        if tipo == 'capturar':
            m['alimana'] = f.get('alimana', '')
        if tipo in ('hablar', 'llevar'):
            m['persona'] = f.get('persona', '')
        if tipo == 'llevar':
            m['objeto'] = f.get('objeto', '')
        if lugar is not None:
            m['lugar'] = lugar
        if tipo == 'recoger':
            m['cosa'] = f.get('cosa', '')
            m['cuantas'] = int(f['cuantas']) if f.get('cuantas', '').isdigit() else 0
        # Secundarias: aparte de la historia (no cuentan en Misiones.lista() ni mueven el aviso de misión).
        if secundaria == 'si':
            m['secundaria'] = True
        if f.get('necesita_bandera'):
            m['necesita_bandera'] = f['necesita_bandera']
        if f.get('caduca_bandera'):
            m['caduca_bandera'] = f['caduca_bandera']
        if tramos:
            m['segun'] = f['segun']
            m['tramos'] = tramos
        if f.get('apunte'):
            m['apunte'] = f['apunte']
        misiones.append((nombre, m))
    # Cadenas de «despues_de» que se muerden la cola: ninguna de esas misiones llegaría a salir.
    antes_de = {m['id']: m['despues_de'] for _, m in misiones}
    for nombre, m in misiones:
        visto, k = set(), m['id']
        while antes_de.get(k):
            if k in visto:
                errores.append('%s: «despues_de» da vueltas en círculo (%s)' % (nombre, ' → '.join(sorted(visto))))
                break
            visto.add(k); k = antes_de[k]
    # La historia no puede depender de una secundaria: se hacen cuando se quiera y no abren nada del camino.
    secundarias = {m['id'] for _, m in misiones if m.get('secundaria')}
    for nombre, m in misiones:
        if m['despues_de'] in secundarias and not m.get('secundaria'):
            errores.append('%s: «despues_de» apunta a una misión secundaria (%s); la historia no puede depender de ella' % (nombre, m['despues_de']))
    return [m for _, m in misiones], personas, errores

def aplicar(carpeta, escribir=True):
    misiones, personas, errores = comprobar(carpeta)
    # «misiones_cerradas» (datos/config.json): las que no se pueden hacer mientras su sitio no tenga puerta. Siguen en el
    # juego, para no perder las partidas que las llevan, pero que les falte su gente o sus cosas no es un fallo.
    with open(os.path.join(RAIZ, 'datos', 'config.json'), encoding='utf-8') as f:
        paradas = json.load(f).get('misiones_cerradas', [])
    errores = [e for e in errores if not (any(re.match(r'^[A-Z0-9]+_%s\.txt: (la_da: no hay ninguna persona|cosa: pide)' % re.escape(m), e) for m in paradas))]
    if errores:
        print('NO SE APLICA. Hay %d cosas que arreglar:' % len(errores))
        for e in errores:
            print('  - ' + e)
        return 1
    if escribir:
        datos = {'_leeme': 'No tocar a mano: sale de las fichas de MISIONES/ con herramientas/misiones.py aplicar.',
                 'misiones': misiones, 'personas': personas}
        with open(SALIDA, 'w', encoding='utf-8') as f:
            json.dump(datos, f, ensure_ascii=False, indent='\t')
            f.write('\n')
    n_sec = len([m for m in misiones if m.get('secundaria')])
    print('%d misiones bien%s%s' % (len(misiones) - n_sec, (' y %d secundarias' % n_sec) if n_sec else '', ': aplicadas a datos/misiones.json' if escribir else ''))
    return 0

def lista():
    mapas, personas, alimanas, objetos, _, rivales, pruebas, recogibles = mundo()
    print('PERSONAS (para la_da y persona):')
    for k, p in sorted(personas.items()):
        print('  %-16s %s · mapa %s, casilla %d,%d' % (k, p['nombre'], p['mapa'], p['x'], p['y']))
    print('MAPAS (para lugar):')
    for k, m in sorted(mapas.items()):
        print('  %-16s %s · %d de ancho, %d de alto' % (k, m.get('nombre', k), len(m['filas'][0]), len(m['filas'])))
    print('COMBATES FIJOS (para rival):')
    print('  ' + (', '.join(sorted(rivales)) or 'ninguno'))
    print('PRUEBAS DEL MAPA (para prueba):')
    print('  ' + (', '.join(sorted(pruebas)) or 'ninguna'))
    print('COSAS QUE SE RECOGEN (para pide):')
    print('  ' + (', '.join('%s (hay %d)' % kv for kv in sorted(recogibles.items())) or 'ninguna'))
    print('ALIMAÑAS (para alimana):')
    print('  ' + ', '.join(sorted(alimanas)))
    print('OBJETOS (para recompensa):')
    print('  ' + ', '.join(objetos))
    return 0

if __name__ == '__main__':
    args = sys.argv[1:]
    carpeta = CARPETA
    if '--carpeta' in args:
        i = args.index('--carpeta'); carpeta = os.path.abspath(args[i + 1]); del args[i:i + 2]
    orden = args[0] if args else ''
    if orden == 'aplicar':
        sys.exit(aplicar(carpeta))
    if orden == 'comprobar':
        sys.exit(aplicar(carpeta, escribir=False))
    if orden == 'lista':
        sys.exit(lista())
    print(__doc__); sys.exit(2)
