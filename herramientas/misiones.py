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
}
CAMPOS = ['id', 'titulo', 'tipo', 'la_da', 'empieza_en', 'despues_de', 'alimana', 'rival', 'persona', 'objeto', 'lugar', 'vuelve', 'suelta', 'marca',
          'resumen', 'texto_inicio', 'texto_pendiente', 'texto_persona', 'texto_fin', 'recompensa', 'bandera', 'bandera_inicio']
OBLIGATORIOS = {'capturar': ['alimana'], 'vencer': ['rival'], 'hablar': ['persona'], 'llevar': ['persona', 'objeto'], 'llegar': ['lugar']}
SOBRAN = {'capturar': ['rival', 'persona', 'objeto', 'lugar', 'vuelve'], 'vencer': ['alimana', 'persona', 'objeto', 'lugar', 'vuelve'],
          'hablar': ['alimana', 'rival', 'objeto', 'lugar'], 'llevar': ['alimana', 'rival', 'lugar'],
          'llegar': ['alimana', 'rival', 'persona', 'objeto', 'vuelve']}

def mundo():
    """Lo que hay en el juego y una misión puede nombrar."""
    mapas, personas, rivales = {}, {}, set()
    for ruta in sorted(glob.glob(os.path.join(RAIZ, 'datos', 'mapas', '*.json'))):
        idm = os.path.basename(ruta)[:-5]
        m = json.load(open(ruta, encoding='utf-8'))
        mapas[idm] = m
        for o in m.get('objetos', []):
            if o.get('id'):
                personas[o['id']] = {'nombre': o.get('nombre', o['id']), 'mapa': idm, 'x': int(o['x']), 'y': int(o['y'])}
                if o.get('guion') == 'combate':
                    rivales.add(o['id'])
    with open(os.path.join(RAIZ, 'datos', 'alimanas.csv'), encoding='utf-8-sig', newline='') as f:
        alimanas = {a['id']: a['nombre'] for a in csv.DictReader(f)}
    objetos = {'perras': 'Perras (dinero)'}
    for a in json.load(open(os.path.join(RAIZ, 'datos', 'tienda.json'), encoding='utf-8')).get('articulos', []):
        objetos[a['id']] = a.get('nombre', a['id'])
    for k, v in json.load(open(os.path.join(RAIZ, 'datos', 'objetos.json'), encoding='utf-8')).items():
        if not k.startswith('_'):
            objetos[k] = v.get('nombre', k)
    casillas = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
    return mapas, personas, alimanas, objetos, casillas, rivales

def leer_fichas(carpeta):
    fichas, errores = [], []
    for ruta in sorted(glob.glob(os.path.join(carpeta, '*.txt'))):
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
    mapas, personas, alimanas, objetos, casillas, rivales = mundo()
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
        if tipo in ('capturar', 'vencer') and not la_da:
            e('la_da: una misión de «%s» necesita a alguien que la dé y a quien volver (pon «la_da»); si no, no se podría cumplir' % tipo)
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
            elif f['persona'] == la_da:
                e('persona: es la misma que da la misión; tiene que ser otra')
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
        antes = f.get('despues_de', '')
        if antes and antes not in ids:
            e('despues_de: no hay ninguna misión «%s»' % antes)
        elif antes and antes == idm:
            e('despues_de: una misión no puede ir después de sí misma')
        m = {'id': idm, 'titulo': f.get('titulo', ''), 'tipo': tipo, 'la_da': la_da, 'despues_de': antes,
             'resumen': f.get('resumen', ''), 'texto_inicio': f.get('texto_inicio', ''),
             'texto_pendiente': f.get('texto_pendiente', ''), 'texto_persona': f.get('texto_persona', ''),
             'texto_fin': f.get('texto_fin', ''), 'recompensa': recompensa, 'bandera': f.get('bandera', ''), 'vuelve': vuelve == 'si'}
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
        if tipo == 'capturar':
            m['alimana'] = f.get('alimana', '')
        if tipo in ('hablar', 'llevar'):
            m['persona'] = f.get('persona', '')
        if tipo == 'llevar':
            m['objeto'] = f.get('objeto', '')
        if lugar is not None:
            m['lugar'] = lugar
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
    return [m for _, m in misiones], personas, errores

def aplicar(carpeta, escribir=True):
    misiones, personas, errores = comprobar(carpeta)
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
    print('%d misiones bien%s' % (len(misiones), ': aplicadas a datos/misiones.json' if escribir else ''))
    return 0

def lista():
    mapas, personas, alimanas, objetos, _, rivales = mundo()
    print('PERSONAS (para la_da y persona):')
    for k, p in sorted(personas.items()):
        print('  %-16s %s · mapa %s, casilla %d,%d' % (k, p['nombre'], p['mapa'], p['x'], p['y']))
    print('MAPAS (para lugar):')
    for k, m in sorted(mapas.items()):
        print('  %-16s %s · %d de ancho, %d de alto' % (k, m.get('nombre', k), len(m['filas'][0]), len(m['filas'])))
    print('COMBATES FIJOS (para rival):')
    print('  ' + (', '.join(sorted(rivales)) or 'ninguno'))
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
