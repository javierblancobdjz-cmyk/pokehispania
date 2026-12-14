#!/usr/bin/env python3
"""Fichas de las alimañas: una por fichero en ALIMANAS/, para leerlas y cambiarlas a mano.

  python3 herramientas/alimanas.py sacar     datos/alimanas.csv -> ALIMANAS/NN_id.txt (pisa las fichas)
  python3 herramientas/alimanas.py aplicar   ALIMANAS/*.txt -> datos/alimanas.csv, tras comprobarlas
  python3 herramientas/alimanas.py comprobar solo dice si las fichas están bien, sin tocar nada
"""
import csv, glob, json, os, re, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CSV = os.path.join(RAIZ, 'datos', 'alimanas.csv')
CARPETA = os.path.join(RAIZ, 'ALIMANAS')
AVISOS = []   # cosas que no impiden aplicar, pero conviene saber
RAREZAS = ['comun', 'rara', 'muy_rara']
ETAPAS = ['cría', 'joven', 'adulto']
NUMEROS = ['nivel_evolucion', 'vida', 'ataque', 'defensa', 'velocidad']
# Efectos de los ataques (columna «efecto» de datos/ataques.csv); los entiende codigo/alimana.gd
EFECTOS_SOLOS = ['baja_ataque', 'baja_defensa', 'baja_precision', 'sube_ataque', 'sube_defensa']
EFECTOS = EFECTOS_SOLOS + ['primero', 'cura_mitad', 'aturde']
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
                errores.append('%s, línea %d: no entiendo «%s». Cada línea es «característica: valor»; si es una nota, tiene que empezar por #' % (nombre, k, linea[:40])); continue
            c, v = linea.split(':', 1)
            c = c.strip(); v = v.strip()
            if c in fila:
                errores.append('%s: la característica «%s» está dos veces' % (nombre, c)); continue
            if c not in campos:
                errores.append('%s, línea %d: no conozco la característica «%s» (en la línea «%s»)' % (nombre, k, c, linea[:40])); continue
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
        tabla_ataques = list(csv.DictReader(f))
    ataques = {a['id'] for a in tabla_ataques}
    # La tabla de ataques también se mira: efecto conocido, y los de fuerza 0 con un efecto que suba o baje algo.
    for a in tabla_ataques:
        efecto = (a.get('efecto') or '').strip()
        if efecto and efecto not in EFECTOS:
            errores.append('datos/ataques.csv: el ataque «%s» tiene el efecto «%s», que no existe (hay: %s)' % (a['id'], efecto, ', '.join(EFECTOS)))
        if (a.get('potencia') or '').strip() == '0' and efecto not in EFECTOS_SOLOS:
            errores.append('datos/ataques.csv: el ataque «%s» tiene fuerza 0 y no hace nada: ponle uno de estos efectos: %s' % (a['id'], ', '.join(EFECTOS_SOLOS)))
    ids = [f.get('id', '') for _, f in filas]
    for nombre, f in filas:
        if not f.get('id'):
            errores.append('%s: el «id» está vacío' % nombre)
        elif not re.match(r'^[a-z][a-z0-9_]*$', f['id']):
            errores.append('%s: el id «%s» tiene que ir en minúsculas, sin tildes, eñes ni espacios (por ejemplo «zorrillo»)' % (nombre, f['id']))
        elif ids.count(f['id']) > 1:
            errores.append('%s: el id «%s» está repetido en: %s' % (nombre, f['id'], ', '.join(n for n, g in filas if g.get('id') == f['id'])))
        if 'nombre' in f and not f['nombre']:
            errores.append('%s: el «nombre» está vacío' % nombre)
        if 'rareza' in f and f['rareza'] not in RAREZAS:
            errores.append('%s: la rareza «%s» no existe (hay: %s)' % (nombre, f['rareza'], ', '.join(RAREZAS)))
        if 'etapa' in f and f['etapa'] not in ETAPAS:
            errores.append('%s: la etapa «%s» no existe (hay: %s)' % (nombre, f['etapa'], ', '.join(ETAPAS)))
        for c in ('vida', 'ataque', 'defensa', 'velocidad'):
            if f.get(c, '').isdigit() and not 1 <= int(f[c]) <= 200:
                errores.append('%s: «%s» tiene que estar entre 1 y 200 (pone %s)' % (nombre, c, f[c]))
        if f.get('evoluciona_a') and f['evoluciona_a'] == f.get('id'):
            errores.append('%s: evoluciona_a no puede ser ella misma' % nombre)
        if f.get('evoluciona_a') and f.get('nivel_evolucion', '') in ('', '0'):
            errores.append('%s: tiene evoluciona_a «%s» pero nivel_evolucion es 0: no cambiaría nunca. Pon el nivel' % (nombre, f['evoluciona_a']))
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
            a = a.strip(); niv = niv.strip()
            if ',' in par:
                errores.append('%s: en «ataques» los ataques se separan con la barra |, no con comas: «embestida:1 | hojarasca:4»' % nombre)
                continue
            if a not in ataques:
                errores.append('%s: el ataque «%s» no existe (la lista de ataques está en el LEEME)' % (nombre, a))
            if not niv.isdigit():
                errores.append('%s: el ataque «%s» se escribe «%s:nivel», con el nivel en número (pone «%s»)' % (nombre, a, a, par))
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
        print('NO SE APLICA. Cosas que arreglar: %d' % len(errores))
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
    if orden in ('sacar', 'aplicar'):
        print('OJO: las fichas que mandan son las de Drive. Lo normal es «python3 herramientas/alimanas_drive.py traer»; lo que se cambie solo aquí se pierde en la siguiente traída.')
    if orden == 'sacar': sacar()
    elif orden == 'aplicar': sys.exit(aplicar(True))
    elif orden == 'comprobar': sys.exit(aplicar(False))
    else: print(__doc__)
