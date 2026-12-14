#!/usr/bin/env python3
"""Aplica una nota «mapa» del editor de mapas de la beta (codigo/editor_mapas.gd) a su fichero MAPAS/<mapa>.txt.

  python3 herramientas/nota_mapa.py ver <nota.json>                 enseña qué pide la nota, casilla a casilla
  python3 herramientas/nota_mapa.py aplicar <nota.json> [--seco]    la aplica al fichero del mapa

<nota.json> es la fila de pkh_notas tal cual (o lo que se mandó con pkh_nota_enviar: p_datos o {"p_datos": …}):
{"tipo": "mapa", "mapa": "badajoz", "cambios": [{"x", "y", "antes", "despues", "que", "texto"?, "nombre"?, "sprite"?, "quitar"?}], …}

Qué hace «aplicar», por este orden; si algo falla NO TOCA NADA y dice qué y dónde:
  1. Lee MAPAS/<mapa>.txt y mira, casilla a casilla, que la letra de ahora es la de «antes» (si el mapa ha cambiado
     desde que se hizo la nota, falla) y que «despues» es una letra que existe.
  2. Cartel y Persona: añade su COSA al final del fichero (tipo cartel con su texto; tipo npc con sprite, nombre y
     texto). Falla si en esa casilla ya hay otra COSA escrita que no se quita en la misma nota.
     «quitar»: borra la COSA de esa casilla (tiene que haber una sola de ese tipo; si no, falla).
  3. Pasa el verificador de mapas.py (comprobar) sobre una copia de toda la carpeta con el mapa ya cambiado. Si dice
     algo, no se escribe.
  4. Escribe el fichero (con --seco, solo enseña cómo quedaría). Después: `python3 herramientas/mapas.py aplicar`
     para pasarlo al juego y publicar la beta.

Con --carpeta OTRA se usa otra carpeta en lugar de MAPAS/ (para pruebas: sobre una copia). Solo biblioteca estándar.
"""
import json, os, re, shutil, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import mapas  # noqa: E402  (leer_txt, comprobar, casillas)

COSAS_NUEVAS = {'cartel', 'persona'}


def leer_nota(ruta):
    with open(ruta, encoding='utf-8') as f:
        n = json.load(f)
    if isinstance(n, dict) and isinstance(n.get('p_datos'), dict):
        n = dict(n['p_datos'], tipo=n.get('p_tipo', 'mapa'))
    if not isinstance(n, dict):
        raise ValueError('la nota no es un objeto JSON')
    if n.get('tipo', 'mapa') != 'mapa':
        raise ValueError('la nota es de tipo «%s», no «mapa»' % n.get('tipo'))
    if not re.match(r'^[a-z0-9_]+$', str(n.get('mapa', ''))):
        raise ValueError('la nota no dice de qué mapa es («mapa»)')
    if not isinstance(n.get('cambios'), list) or not n['cambios']:
        raise ValueError('la nota no trae cambios')
    return n


def una_linea(s):
    return ' '.join(str(s).replace('\r', ' ').replace('\n', ' ').split())


def bloques_cosas(lineas):
    """[(x, y, primera, ultima_exclusiva, {clave: valor})] de cada COSA del fichero (índices de línea desde 0)."""
    r, en_cosas, actual = [], False, None
    for i, cruda in enumerate(lineas):
        s = cruda.strip()
        if s in ('MAPA', 'SALIDAS', 'MIRAR'):
            if en_cosas and actual:
                actual[3] = i          # la última COSA acaba donde empieza el bloque siguiente (MIRAR)
                while actual[3] > actual[2] + 1 and lineas[actual[3] - 1].strip() == '':
                    actual[3] -= 1
            en_cosas = False
        if s == 'COSAS':
            en_cosas = True
            continue
        if not en_cosas:
            continue
        m = re.match(r'^(?:COSA|PERSONA|CARTEL)?\s*(\d+)\s*,\s*(\d+)$', s) if not (':' in s and not re.match(r'^(COSA|PERSONA|CARTEL)\b', s)) else None
        if m:
            if actual:
                r.append(actual)
            actual = [int(m.group(1)), int(m.group(2)), i, len(lineas), {}]
            continue
        if actual and ':' in s and not s.startswith('//'):
            c, v = s.split(':', 1)
            actual[4][c.strip()] = v.strip()
    if actual:
        r.append(actual)
    # Cada bloque acaba donde empieza el siguiente (las líneas en blanco de en medio van con el de arriba).
    for k in range(len(r) - 1):
        r[k][3] = r[k + 1][2]
    return [tuple(b) for b in r]


def preparar(nota, carpeta):
    """Devuelve (texto_nuevo, errores, resumen)."""
    idm = nota['mapa']
    ruta = os.path.join(carpeta, idm + '.txt')
    if not os.path.exists(ruta):
        return None, ['No existe %s' % ruta], []
    texto = open(ruta, encoding='utf-8-sig').read()
    lineas = texto.split('\n')
    m, errs = mapas.leer_txt(ruta)
    if errs:
        return None, ['El mapa ya tiene fallos antes de tocarlo:'] + errs, []
    cas = mapas.casillas()
    filas = m['filas']
    lineas_filas = m['_lineas_filas']   # número de línea (desde 1) de cada fila del dibujo
    cosas = bloques_cosas(lineas)
    errores, hecho, nuevas, quitar = [], [], [], set()
    vistas = set()
    for n, c in enumerate(nota['cambios'], 1):
        donde = 'cambio %d' % n
        try:
            x, y = int(c['x']), int(c['y'])
            antes, despues = str(c['antes']), str(c['despues'])
        except (KeyError, TypeError, ValueError):
            errores.append('%s: le falta x, y, antes o despues: %s' % (donde, json.dumps(c, ensure_ascii=False)))
            continue
        donde = 'cambio %d (casilla %d,%d)' % (n, x, y)
        if (x, y) in vistas:
            errores.append('%s: la casilla sale dos veces en la nota' % donde)
            continue
        vistas.add((x, y))
        if not (0 <= y < len(filas)) or not (0 <= x < len(filas[y])):
            errores.append('%s: está fuera del mapa (mide %d x %d)' % (donde, len(filas[0]) if filas else 0, len(filas)))
            continue
        ahora = filas[y][x]
        if ahora != antes:
            errores.append('%s: la nota dice que antes había «%s» y en el fichero hay «%s» (línea %d). El mapa ha cambiado desde la nota' % (donde, antes, ahora, lineas_filas[y]))
            continue
        if len(despues) != 1 or despues not in cas:
            errores.append('%s: «%s» no es una letra de datos/casillas.json' % (donde, despues))
            continue
        que = str(c.get('que', ''))
        if despues != antes:
            hecho.append('%d,%d: %s -> %s (%s)' % (x, y, antes, despues, que or 'letra'))
        aqui = [b for b in cosas if b[0] == x and b[1] == y]
        q = c.get('quitar')
        if isinstance(q, dict):
            tipo = str(q.get('tipo', ''))
            iguales = [b for b in aqui if b[4].get('tipo', '') == tipo and not any(k in b[4] for k in ('id', 'guion', 'si_bandera', 'si_no_bandera'))]
            if q.get('texto'):
                con_texto = [b for b in iguales if re.split(r'\s*\|\s*', una_linea(b[4].get('texto', '')))[0].strip() == una_linea(q['texto'])]
                if con_texto:
                    iguales = con_texto
            if len(iguales) != 1:
                errores.append('%s: para quitar «%s» tiene que haber una sola COSA así en esa casilla y hay %d' % (donde, tipo, len(iguales)))
                continue
            quitar.add(iguales[0][2])
            hecho.append('%d,%d: se quita la COSA %s (línea %d)' % (x, y, tipo, iguales[0][2] + 1))
            aqui = [b for b in aqui if b[2] != iguales[0][2]]
        if que in COSAS_NUEVAS:
            if aqui:
                errores.append('%s: ya hay una COSA escrita en esa casilla (línea %d); el editor no la veía, quizá por una bandera' % (donde, aqui[0][2] + 1))
                continue
            if cas.get(despues, {}).get('solido'):
                errores.append('%s: un %s no puede ir sobre «%s», que no se pisa' % (donde, que, despues))
                continue
            t = una_linea(c.get('texto', ''))
            if not t:
                errores.append('%s: el %s viene sin texto' % (donde, que))
                continue
            b = ['', '// Del editor de mapas de la beta (nota %s)' % nota.get('id', 'sin número'), 'COSA %d,%d' % (x, y)]
            if que == 'cartel':
                b += ['tipo: cartel', 'texto: %s' % t]
            else:
                nombre = una_linea(c.get('nombre', '')) or 'Vecino'
                b += ['tipo: npc', 'sprite: %s' % una_linea(c.get('sprite', '') or 'personas/vecino'), 'nombre: %s' % nombre, 'texto: %s' % t]
            nuevas.append(b)
            hecho.append('%d,%d: nueva COSA %s «%s»' % (x, y, 'cartel' if que == 'cartel' else 'npc', t))
        # La letra, en su sitio de la línea (el número de fila de delante se respeta).
        li = lineas_filas[y] - 1
        l = lineas[li].rstrip('\r')
        pref = re.match(r'^\d+ ', l)
        off = len(pref.group(0)) if pref else 0
        lineas[li] = l[:off + x] + despues + l[off + x + 1:]
    if errores:
        return None, errores, hecho
    # Quitar COSAS (de abajo arriba para no mover las de antes) y añadir las nuevas al final.
    for b in sorted([b for b in cosas if b[2] in quitar], key=lambda b: -b[2]):
        del lineas[b[2]:b[3]]
    # El bloque MIRAR (lo que se dice al mirar una zona) va al final del fichero: las COSAS nuevas se escriben antes.
    cola = []
    for k, l in enumerate(lineas):
        if l.strip() == 'MIRAR':
            cola = lineas[k:]
            lineas = lineas[:k]
            break
    while lineas and lineas[-1].strip() == '':
        lineas.pop()
    while cola and cola[-1].strip() == '':
        cola.pop()
    if nuevas and not any(l.strip() == 'COSAS' for l in lineas):
        lineas += ['', 'COSAS']
    for b in nuevas:
        lineas += b
    if cola:
        lineas += [''] + cola
    return '\n'.join(lineas) + '\n', [], hecho


def aplicar(ruta_nota, carpeta, seco):
    try:
        nota = leer_nota(ruta_nota)
    except (OSError, ValueError) as ex:
        print('NO SE APLICA NADA: %s' % ex)
        return 1
    nuevo, errores, hecho = preparar(nota, carpeta)
    if errores:
        print('NO SE APLICA NADA. Hay %d cosas que no cuadran:' % len(errores))
        for e in errores:
            print('  - ' + e)
        return 1
    # El verificador, sobre una copia de toda la carpeta con este mapa ya cambiado.
    tmp = tempfile.mkdtemp(prefix='nota_mapa_')
    try:
        for f in os.listdir(carpeta):
            if f.endswith('.txt'):
                shutil.copy(os.path.join(carpeta, f), tmp)
        with open(os.path.join(tmp, nota['mapa'] + '.txt'), 'w', encoding='utf-8') as f:
            f.write(nuevo)
        _, errs, avisos = mapas.comprobar(tmp)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if errs:
        print('NO SE APLICA NADA: con estos cambios el verificador de mapas dice %d cosas:' % len(errs))
        for e in errs:
            print('  - ' + e)
        return 1
    for a in avisos:
        print('  aviso: ' + a)
    print('Nota %s · %s · %d cambios:' % (nota.get('id', 'sin número'), nota['mapa'], len(nota['cambios'])))
    for h in hecho:
        print('  ' + h)
    ruta = os.path.join(carpeta, nota['mapa'] + '.txt')
    if seco:
        print('--seco: el verificador lo da por bueno; no se ha escrito nada en %s' % ruta)
        return 0
    tmpf = ruta + '.nuevo'
    with open(tmpf, 'w', encoding='utf-8') as f:
        f.write(nuevo)
    os.replace(tmpf, ruta)
    print('Escrito %s. El verificador lo da por bueno.' % ruta)
    print('Ahora: python3 herramientas/mapas.py aplicar  (y publicar la beta). Luego, la nota a «en_beta».')
    return 0


def ver(ruta_nota):
    try:
        nota = leer_nota(ruta_nota)
    except (OSError, ValueError) as ex:
        print('No se puede leer: %s' % ex)
        return 1
    print('Nota %s · mapa %s · %d cambios · %s' % (nota.get('id', 'sin número'), nota['mapa'], len(nota['cambios']), una_linea(nota.get('texto', ''))))
    for c in nota['cambios']:
        extra = ''
        if c.get('texto'):
            extra += ' «%s»' % c['texto']
        if c.get('nombre'):
            extra += ' (%s)' % c['nombre']
        if isinstance(c.get('quitar'), dict):
            extra += ' quita %s' % c['quitar'].get('tipo', '?')
        print('  %s,%s: %s -> %s %s%s' % (c.get('x'), c.get('y'), c.get('antes'), c.get('despues'), c.get('que', ''), extra))
    return 0


if __name__ == '__main__':
    args = sys.argv[1:]
    carpeta = mapas.CARPETA
    if '--carpeta' in args:
        i = args.index('--carpeta'); carpeta = os.path.abspath(args[i + 1]); del args[i:i + 2]
    seco = '--seco' in args
    args = [a for a in args if a != '--seco']
    if len(args) == 2 and args[0] == 'aplicar':
        sys.exit(aplicar(args[1], carpeta, seco))
    if len(args) == 2 and args[0] == 'ver':
        sys.exit(ver(args[1]))
    print(__doc__)
    sys.exit(2)
