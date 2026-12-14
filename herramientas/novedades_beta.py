#!/usr/bin/env python3
# Comprueba que una subida a la beta lleva sus líneas en datos/novedades_beta.json (D-POKEHISPANIA-NOVEDADES-BETA).
# Uso: python3 herramientas/novedades_beta.py comprobar 0.6.3 [fichero.json] [carpeta de mapas]
# Lo llama herramientas/publicar_web.sh antes de publicar: sin esas líneas no se publica.
import json, os, re, sys
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
LARGO = {'que': 34, 'donde': 100, 'mirar': 100}   # lo que cabe en la hoja sin cortarse (título, y dos renglones de ayuda)
JERGA = ['D-POKEHISPANIA', 'pkh_', 'Supabase', '.gd', 'commit', 'sello']

def pegas(numero, fichero=None, mapas=None):
    fichero = fichero or os.path.join(RAIZ, 'datos', 'novedades_beta.json')
    mapas = mapas or os.path.join(RAIZ, 'datos', 'mapas')
    try:
        d = json.load(open(fichero, encoding='utf-8'))
    except (OSError, ValueError) as e:
        return ['no se puede leer %s (%s)' % (fichero, e)]
    l = d.get(numero)
    if not isinstance(l, list) or not l:
        return ['faltan las líneas de la v%s: «%s»: [{"que": …, "donde": …, "mirar": …, "mapa": "id columna,fila" (si tiene sitio)}]' % (numero, numero)]
    r = []
    for i, p in enumerate(l, 1):
        if not isinstance(p, dict):
            r.append('punto %d: tiene que ser {que, donde, mirar}' % i); continue
        for c in ('que', 'donde', 'mirar'):
            v = p.get(c)
            if not isinstance(v, str) or not v.strip():
                r.append('punto %d: falta «%s»' % (i, c))
            elif len(v) > LARGO[c]:
                r.append('punto %d: «%s» tiene %d letras y caben %d' % (i, c, len(v), LARGO[c]))
            elif any(j in v for j in JERGA):
                r.append('punto %d: «%s» lleva jerga (%s)' % (i, c, ', '.join(j for j in JERGA if j in v)))
        m = p.get('mapa', '')
        if m:
            g = re.match(r'^([a-z0-9_]+) (\d+),(\d+)$', str(m))
            if not g or not os.path.exists(os.path.join(mapas, g.group(1) + '.json')):
                r.append('punto %d: «mapa» va como «id columna,fila» de un mapa que exista (pone «%s»)' % (i, m))
    return r

if __name__ == '__main__':
    if len(sys.argv) < 3 or sys.argv[1] != 'comprobar':
        print(__doc__ or 'Uso: novedades_beta.py comprobar <número> [fichero] [mapas]'); sys.exit(2)
    mal = pegas(*sys.argv[2:5])
    if mal:
        print('Novedades de la beta v%s: NO VALE. ' % sys.argv[2] + ' · '.join(mal)); sys.exit(1)
    print('Novedades de la beta v%s: bien.' % sys.argv[2])
