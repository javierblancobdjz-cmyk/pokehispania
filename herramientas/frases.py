#!/usr/bin/env python3
"""Buscar y cambiar una frase del juego en su fichero (para atender las notas «Cambiar frase» de la beta).

  python3 herramientas/frases.py buscar "<frase>"
      Dice en qué fichero y línea está la frase, con su clave, su página («página 2 de 4») y, en un mapa, su
      bloque «COSA x,y». Busca en MAPAS/*.txt, MISIONES/*.txt, los datos que se escriben a mano (datos/*.json, menos
      los que salen de MAPAS/ y MISIONES/) y el código (codigo/*.gd). Primero la frase exacta (la de una página, con o
      sin su «{inicial=…}»); si no está, la que la contiene; si tampoco, trozos sueltos (frases con números o nombres
      que pone el juego, como «Llevas 1 de 3.»). Sale con 0 si la encuentra y con 1 si no.

  python3 herramientas/frases.py aplicar <fichero> <linea> "<antigua>" "<nueva>"
      Cambia SOLO esa frase literal en esa línea de ese fichero. Falla, sin tocar nada, si la línea no tiene la
      frase antigua exacta o la tiene más de una vez, si la nueva lleva saltos de línea o si el fichero es de los que
      se rehacen solos (datos/mapas/*.json, datos/misiones.json: se cambia su .txt). Con --seco dice qué haría.
      Después hay que pasar el cambio al juego: `python3 herramientas/mapas.py aplicar` (MAPAS/) o
      `python3 herramientas/misiones.py aplicar` (MISIONES/), y publicar la beta.

Con --carpeta OTRA se trabaja en otra copia del juego (para probar). Solo biblioteca estándar.
Lo que manda la nota del juego (contexto) ya trae fichero, linea, clave, pagina y frase_fichero cuando los sabe:
entonces basta con `aplicar`. Si trae «origen: desconocido», primero `buscar`.
"""
import glob, json, os, re, sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GENERADOS = [re.compile(r'^datos/mapas/'), re.compile(r'^datos/misiones\.json$')]
CLAVE = re.compile(r'^([A-Za-z_][A-Za-z0-9_ ]*):\s?(.*)$')
ZONA = re.compile(r'^(\d+\s*,\s*\d+(?:\s*-\s*\d+\s*,\s*\d+)?(?:\s+\S+)?)\s*:\s?(.*)$')
COSA = re.compile(r'^(?:COSA|PERSONA|CARTEL)?\s*(\d+)\s*,\s*(\d+)$')


def sin_inicial(s):
    s = s.strip()
    # también las órdenes de escena de delante: {entra=…}, {sale}, {voz}
    while s.startswith(('{inicial=', '{entra=', '{sale', '{voz')):
        fin = s.find('}')
        if fin < 0:
            break
        s = s[fin + 1:].strip()
    return s


def leer(ruta):
    with open(ruta, encoding='utf-8-sig') as f:
        return f.read().split('\n')


def ficheros(raiz):
    for patron in ['MAPAS/*.txt', 'MISIONES/*.txt']:
        for r in sorted(glob.glob(os.path.join(raiz, patron))):
            yield 'txt', os.path.relpath(r, raiz)
    for r in sorted(glob.glob(os.path.join(raiz, 'datos', '*.json'))):
        rel = os.path.relpath(r, raiz)
        if not any(g.search(rel) for g in GENERADOS):
            yield 'json', rel
    for r in sorted(glob.glob(os.path.join(raiz, 'codigo', '*.gd'))):
        yield 'gd', os.path.relpath(r, raiz)


def entradas(raiz):
    """Cada frase que se puede ver: (fichero, linea, clave, pagina, paginas, cruda, donde, tipo)."""
    for tipo, rel in ficheros(raiz):
        lineas = leer(os.path.join(raiz, rel))
        if tipo == 'txt':
            cosa, en_cosas, en_mapa = '', False, False
            bloque = []          # frases del bloque COSA en curso: se sueltan al acabarlo, ya con su id
            ident = ''
            def soltar():
                for e in bloque:
                    yield e[:6] + ((e[6] + (' (id: %s)' % ident if ident else '')) if e[6] else '',) + e[7:]
            for n, l in enumerate(lineas, 1):
                s = l.strip()
                if s == 'MAPA': en_mapa = True; continue
                if s == 'FIN': en_mapa = False; continue
                if en_mapa or not s or s.startswith('//') or s.startswith('#'):
                    continue
                m = COSA.match(s) if en_cosas else None
                if s in ('COSAS', 'SALIDAS', 'MIRAR') or m:
                    yield from soltar()
                    bloque, ident = [], ''
                    en_cosas = (s == 'COSAS') or (en_cosas and bool(m))
                    cosa = 'COSA %s,%s' % (m.group(1), m.group(2)) if m else ''
                    continue
                m = CLAVE.match(s) or ZONA.match(s)   # «clave: texto», o una línea de MIRAR: «17,3-23,7: texto»
                if not m:
                    continue
                clave, valor = m.group(1).strip(), m.group(2)
                if clave == 'id':
                    ident = valor.strip()
                piezas = [p.strip() for p in valor.split('|') if p.strip()]
                for k, p in enumerate(piezas):
                    bloque.append((rel, n, clave, k + 1, len(piezas), p, cosa, tipo))
            yield from soltar()
        elif tipo == 'json':
            for n, l in enumerate(lineas, 1):
                for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', l):
                    try:
                        v = json.loads('"%s"' % m.group(1))
                    except ValueError:
                        continue
                    if len(v) >= 4 and ' ' in v:
                        k = re.match(r'^\s*"([^"]+)"\s*:', l)
                        yield rel, n, k.group(1) if k else '', 1, 1, v, '', tipo
        else:
            for n, l in enumerate(lineas, 1):
                if l.strip().startswith('#'):
                    continue
                for m in re.finditer(r'"((?:[^"\\]|\\.)*)"', l):
                    v = m.group(1).replace('\\"', '"').replace('\\n', '\n')
                    if len(v) >= 4 and ' ' in v:
                        yield rel, n, '(código)', 1, 1, v, '', tipo


def imprimir(e, como):
    rel, n, clave, k, total, cruda, cosa, tipo = e
    print('%s:%d  %s  página %d de %d%s  [%s]' % (rel, n, clave, k, total, ('  ' + cosa) if cosa else '', como))
    print('    %s' % cruda)


def molde(cruda):
    """Una frase del código con huecos («Llevas %d de %d.») como patrón que se puede comparar."""
    if '%' not in cruda or len(re.sub(r'%[-+0-9.]*[sdif]|[^\w]', '', cruda)) < 6:
        return None   # sin huecos, o casi todo huecos («%s de %s»): no dice nada
    partes = re.split(r'(%[-+0-9.]*[sdif])', cruda)
    patron = ''.join('.+?' if re.fullmatch(r'%[-+0-9.]*[sdif]', p) else re.escape(p.replace('%%', '%')) for p in partes)
    try:
        return re.compile('^' + patron + '$')
    except re.error:
        return None


def buscar(raiz, frase):
    frase = frase.strip()
    todas = list(entradas(raiz))
    exactas = [e for e in todas if e[5] == frase or sin_inicial(e[5]) == frase]
    if not exactas:
        for e in todas:
            m = molde(e[5]) if e[7] == 'gd' else None
            if m and m.match(frase):
                exactas.append(e)
    if exactas:
        for e in exactas:
            imprimir(e, 'exacta')
        if len(exactas) > 1:
            print('OJO: está %d veces. Mira el mapa, la COSA o la misión que dice la nota para saber cuál es.' % len(exactas))
        return 0
    contiene = [e for e in todas if frase in e[5]]
    if contiene:
        for e in contiene:
            imprimir(e, 'la contiene')
        return 0
    # Trozos sin números ni signos de formato (las frases que compone el juego: «Llevas %d de %d.»).
    trozos = [t.strip() for t in re.split(r'[\d%«»"]+|%[sd]', frase) if len(t.strip()) >= 12]
    vistos = []
    for e in todas:
        n = sum(1 for t in trozos if t in e[5])
        if n:
            vistos.append((n, e))
    if vistos:
        vistos.sort(key=lambda x: -x[0])
        for n, e in vistos[:10]:
            imprimir(e, 'parecida: %d trozo(s) iguales' % n)
        return 0
    print('No está en MAPAS/, MISIONES/, datos/ ni codigo/: «%s»' % frase)
    return 1


def aplicar(raiz, rel, linea, antigua, nueva, seco=False):
    rel = rel.replace('\\', '/')
    if rel.startswith('res://'):
        rel = rel[len('res://'):]
    if any(g.search(rel) for g in GENERADOS):
        print('NO: %s se rehace solo desde MAPAS/ o MISIONES/. Cambia la frase en su .txt.' % rel)
        return 2
    if '\n' in nueva or '\r' in nueva:
        print('NO: la frase nueva lleva saltos de línea. Una frase va en una sola línea (la barra | pasa de pantalla).')
        return 2
    if not nueva.strip():
        print('NO: la frase nueva está vacía.')
        return 2
    ruta = os.path.join(raiz, rel)
    if not os.path.isfile(ruta):
        print('NO: no existe el fichero %s' % rel)
        return 2
    with open(ruta, encoding='utf-8') as f:
        crudo = f.read()
    bom = crudo.startswith('﻿')
    lineas = crudo.split('\n')
    if linea < 1 or linea > len(lineas):
        print('NO: %s tiene %d líneas; la %d no existe.' % (rel, len(lineas), linea))
        return 2
    l = lineas[linea - 1]
    a, b = antigua, nueva
    if rel.endswith('.json'):
        a, b = json.dumps(antigua, ensure_ascii=False)[1:-1], json.dumps(nueva, ensure_ascii=False)[1:-1]
    elif rel.endswith('.gd'):
        a, b = antigua.replace('"', '\\"'), nueva.replace('"', '\\"')
    veces = l.count(a)
    if veces == 0:
        print('NO: la línea %d de %s no tiene la frase exacta:\n    buscada: %s\n    línea:   %s' % (linea, rel, antigua, l.strip()))
        return 1
    if veces > 1:
        print('NO: la frase sale %d veces en esa línea; no sé cuál cambiar. Hazlo a mano.' % veces)
        return 1
    if '|' in nueva and '|' not in antigua and rel.endswith('.txt'):
        print('OJO: la frase nueva lleva «|»: en el juego será una pantalla más.')
    nueva_l = l.replace(a, b, 1)
    print('%s:%d' % (rel, linea))
    print('  antes:   %s' % l.strip())
    print('  después: %s' % nueva_l.strip())
    if seco:
        print('(--seco: no se ha cambiado nada)')
        return 0
    lineas[linea - 1] = nueva_l
    texto = '\n'.join(lineas)
    with open(ruta, 'w', encoding='utf-8') as f:
        f.write(texto)
    if rel.startswith('MAPAS/'):
        print('Hecho. Ahora: python3 herramientas/mapas.py aplicar  (y publicar la beta)')
    elif rel.startswith('MISIONES/'):
        print('Hecho. Ahora: python3 herramientas/misiones.py aplicar  (y publicar la beta)')
    else:
        print('Hecho. Publica la beta para que se vea.')
    return 0


def main(args):
    raiz = RAIZ
    if '--carpeta' in args:
        i = args.index('--carpeta')
        raiz = os.path.abspath(args[i + 1])
        del args[i:i + 2]
    seco = '--seco' in args
    args = [a for a in args if a != '--seco']
    if len(args) == 2 and args[0] == 'buscar':
        return buscar(raiz, args[1])
    if len(args) == 5 and args[0] == 'aplicar' and args[2].isdigit():
        return aplicar(raiz, args[1], int(args[2]), args[3], args[4], seco)
    print(__doc__)
    return 2


if __name__ == '__main__':
    sys.exit(main(sys.argv[1:]))
