#!/usr/bin/env python3
"""Fichas de las alimañas: una por fichero en ALIMANAS/, para leerlas y cambiarlas a mano.

  python3 herramientas/alimanas.py sacar     datos/alimanas.csv -> ALIMANAS/NN_id.txt (pisa las fichas)
  python3 herramientas/alimanas.py aplicar   ALIMANAS/*.txt -> datos/alimanas.csv, tras comprobarlas
  python3 herramientas/alimanas.py comprobar solo dice si las fichas están bien, sin tocar nada
"""
import csv, glob, json, os, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CSV = os.path.join(RAIZ, 'datos', 'alimanas.csv')
CARPETA = os.path.join(RAIZ, 'ALIMANAS')
AVISOS = []   # cosas que no impiden aplicar, pero conviene saber
NUMEROS = ['nivel_evolucion', 'vida', 'ataque', 'defensa', 'velocidad']
AYUDA = {
    'tipo': 'uno de datos/tipos.json',
    'rareza': 'comun, muy_rara, rara',
    'etapa': 'adulto, cría, joven',
    'evoluciona_a': 'id de la alimaña en la que se convierte; vacío si no cambia',
    'nivel_evolucion': 'nivel al que cambia; 0 si no cambia',
    'ataques': 'ataque:nivel al que lo aprende, separados por |',
    'capturable': 'si o no',
    'salvaje': 'si = sale por el campo; no = solo la da la Profesora o por crecimiento',
}

def leer_csv():
    with open(CSV, encoding='utf-8-sig', newline='') as f:
        r = csv.DictReader(f)
        return r.fieldnames, list(r)

def donde_sale():
    enc = json.load(open(os.path.join(RAIZ, 'datos', 'encuentros.json'), encoding='utf-8'))
    sale = {}
    for zona, lista in enc.items():
        if isinstance(lista, list):
            for e in lista:
                sale.setdefault(e['id'], []).append('%s (niveles %s a %s%s)' % (zona, e.get('nivel_min'), e.get('nivel_max'), ', solo de noche' if e.get('solo_noche') else ''))
    return sale

def sacar():
    campos, filas = leer_csv()
    os.makedirs(CARPETA, exist_ok=True)
    sale = donde_sale()
    for viejo in glob.glob(os.path.join(CARPETA, '[0-9][0-9]_*.txt')):
        os.remove(viejo)
    for n, fila in enumerate(filas, 1):
        l = ['# %s · %s' % (fila['nombre'], fila['nombre_comun']),
             '# Dibujo: dibujos/%s.png (se pinta en arte/alimanas/%s.txt)' % (fila['id'], fila['id']),
             '# Sale en: %s' % ('; '.join(sale.get(fila['id'], [])) or 'ninguna zona (datos/encuentros.json)'),
             '# Las líneas que empiezan por # son notas: el juego no las lee.', '']
        for c in campos:
            if c in AYUDA:
                l.append('# %s: %s' % (c, AYUDA[c]))
            valor = fila[c].replace('|', ' | ') if c == 'ataques' else fila[c]
            l.append('%s: %s' % (c, valor))
            if c in ('nombre_latin', 'nivel_evolucion', 'velocidad', 'salvaje'):
                l.append('')
        open(os.path.join(CARPETA, '%02d_%s.txt' % (n, fila['id'])), 'w', encoding='utf-8').write('\n'.join(l).rstrip() + '\n')
    print('%d fichas en %s' % (len(filas), CARPETA))

def leer_fichas():
    campos, _ = leer_csv()
    filas, errores = [], []
    for ruta in sorted(glob.glob(os.path.join(CARPETA, '[0-9][0-9]_*.txt'))):
        nombre = os.path.basename(ruta)
        fila = {}
        for k, linea in enumerate(open(ruta, encoding='utf-8-sig'), 1):
            linea = linea.strip()
            if not linea or linea.startswith('#'):
                continue
            if ':' not in linea:
                errores.append('%s, línea %d: falta «clave: valor»' % (nombre, k)); continue
            c, v = linea.split(':', 1)
            c = c.strip(); v = v.strip()
            if c not in campos:
                errores.append('%s, línea %d: no conozco la característica «%s»' % (nombre, k, c)); continue
            fila[c] = '|'.join(p.strip() for p in v.split('|')) if c == 'ataques' else v
        for c in campos:
            if c not in fila:
                errores.append('%s: falta «%s»' % (nombre, c))
        filas.append((nombre, fila))
    return campos, filas, errores

def comprobar():
    campos, filas, errores = leer_fichas()
    tipos = json.load(open(os.path.join(RAIZ, 'datos', 'tipos.json'), encoding='utf-8'))['nombres']
    with open(os.path.join(RAIZ, 'datos', 'ataques.csv'), encoding='utf-8-sig', newline='') as f:
        ataques = {a['id'] for a in csv.DictReader(f)}
    ids = [f.get('id', '') for _, f in filas]
    for nombre, f in filas:
        if not f.get('id') or ids.count(f.get('id')) > 1:
            errores.append('%s: id vacío o repetido' % nombre)
        for c in NUMEROS:
            if c in f and not f[c].isdigit():
                errores.append('%s: «%s» tiene que ser un número entero (pone «%s»)' % (nombre, c, f[c]))
        if 'tipo' in f and f['tipo'] not in tipos:
            errores.append('%s: el tipo «%s» no existe (hay: %s)' % (nombre, f['tipo'], ', '.join(k for k in tipos)))
        if f.get('evoluciona_a') and f['evoluciona_a'] not in ids:
            errores.append('%s: evoluciona_a «%s» no es ninguna alimaña' % (nombre, f['evoluciona_a']))
        for c in ('capturable', 'salvaje'):
            if c in f and f[c] not in ('si', 'no'):
                errores.append('%s: «%s» tiene que ser si o no' % (nombre, c))
        niveles = []
        for par in [p for p in f.get('ataques', '').split('|') if p]:
            a, _, niv = par.partition(':')
            if a not in ataques:
                errores.append('%s: el ataque «%s» no está en datos/ataques.csv' % (nombre, a))
            if not niv.isdigit():
                errores.append('%s: al ataque «%s» le falta el nivel (ataque:nivel)' % (nombre, a))
            else:
                niveles.append(int(niv))
        if 1 not in niveles:
            errores.append('%s: tiene que saber algún ataque desde el nivel 1' % nombre)
        if not os.path.exists(os.path.join(RAIZ, 'arte', 'alimanas', f.get('id', '') + '.txt')):
            AVISOS.append('%s: no tiene dibujo en arte/alimanas/%s.txt; en el juego saldrá la silueta genérica' % (nombre, f.get('id', '')))
    return campos, filas, errores

def aplicar(escribir=True):
    campos, filas, errores = comprobar()
    if errores:
        print('NO SE APLICA. Hay %d cosas que arreglar:' % len(errores))
        for e in errores:
            print('  - ' + e)
        return 1
    if escribir:
        with open(CSV, 'w', encoding='utf-8', newline='') as f:
            w = csv.DictWriter(f, fieldnames=campos, lineterminator='\n')
            w.writeheader()
            for _, fila in filas:
                w.writerow(fila)
    print('%d fichas bien%s' % (len(filas), ': aplicadas a datos/alimanas.csv' if escribir else ''))
    for a in AVISOS:
        print('  aviso: ' + a)
    return 0

if __name__ == '__main__':
    orden = sys.argv[1] if len(sys.argv) > 1 else ''
    if orden == 'sacar': sacar()
    elif orden == 'aplicar': sys.exit(aplicar(True))
    elif orden == 'comprobar': sys.exit(aplicar(False))
    else: print(__doc__)
