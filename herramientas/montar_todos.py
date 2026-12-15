#!/usr/bin/env python3
"""Monta en este árbol la versión de todos: las funciones de la beta con los MAPAS de la versión de todos.

  python3 herramientas/montar_todos.py <ref>     ref = commit de donde salen los mapas (la última versión de todos)

Los mapas nuevos no pasan hasta que Javier lo diga («lánzalos en la final»). Por cada mapa de <ref>:
  - la forma, el nombre, las salidas y lo que se mira son SIEMPRE los de <ref>;
  - las cosas (gente, carteles, objetos) son las de la beta si el mapa no se ha rehecho, quitando las que caen en una
    casilla que aquí es otra; si el mapa está en ENTEROS, son las de <ref>.
Los demás mapas se quitan. Después hay que pasar mapas.py y misiones.py, que comprueban que todo cuadra.
"""
import glob, json, os, re, subprocess, sys
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ref = sys.argv[1]
ENTEROS = {'badajoz', 'alcantara', 'merida', 'alburquerque', 'catedral', 'casa'}
# Lo que se quita a mano, por mapa: id de la persona o «x,y» de la cosa.
QUITAR = {
    'badajoz': {'pescador_paseo', 'vicente_tortugas', 'chica_plaza_alta'},  # en pueblos no se pelea: están en las Vegas
    'alcantara': {'barquero_lucio', '15,5'},        # el barquero y sus estorbos, en los Riberos
    'riberos_tajo': {'7,18', '8,18', '9,18', 'camionero_riberos'},           # el camión viene de la Alcántara de la beta
    'siberia': {'18,2'},                                                     # al islote solo se llega por las pasaderas nuevas
}
# Cosas que hacen falta aquí y no en la beta: en los Riberos el paso es más ancho, y sin esto se rodea al barquero.
CESTO = '''COSA %d,21
tipo: cosa
sprite: casillas/cesta
si_no_bandera: vencido_barquero_lucio
texto: Un cesto de mimbre con las redes del barquero, plantado en mitad del paso.'''
PONER = {'riberos_tajo': [(CESTO % 2, 2, 21, ''), (CESTO % 6, 6, 21, '')]}
git = lambda *a: subprocess.run(['git', '-C', RAIZ, *a], capture_output=True, text=True, check=True).stdout
de_ref = lambda p: git('show', f'{ref}:{p}')
cas_b = json.load(open(f'{RAIZ}/datos/casillas.json', encoding='utf-8'))
cas_a = json.loads(de_ref('datos/casillas.json'))
viejos = [os.path.basename(p)[:-4] for p in git('ls-tree', '--name-only', ref, 'MAPAS/').split() if p.endswith('.txt')]

def partir(t):
    """cabecera, [(trozo, x, y, id)]: el trozo lleva los comentarios que van justo encima."""
    L = t.split('\n')
    k = next(i for i, l in enumerate(L) if l.strip() == 'COSAS')
    cab, resto = L[:k + 1], L[k + 1:]
    mirar = next((i for i, l in enumerate(resto) if l.strip() == 'MIRAR'), len(resto))
    cola, resto = resto[mirar:], resto[:mirar]
    while resto and (resto[0].startswith('//') and 'COSA columna' in resto[0] or not resto[0].strip()):
        cab.append(resto.pop(0))
    ini = [i for i, l in enumerate(resto) if re.match(r'COSA \d+,\d+', l)]
    cortes = []
    for i in ini:
        j = i
        while j > 0 and resto[j - 1].startswith('//'):
            j -= 1
        cortes.append(j)
    cortes.append(len(resto))
    sal = []
    for a, b, i in zip(cortes, cortes[1:], ini):
        x, y = map(int, re.match(r'COSA (\d+),(\d+)', resto[i]).groups())
        m = re.search(r'^id: (.*)$', '\n'.join(resto[a:b]), re.M)
        sal.append(('\n'.join(resto[a:b]).strip('\n'), x, y, m.group(1).strip() if m else ''))
    return cab, sal, '\n'.join(cola).strip('\n')

def fila(t):
    r = []
    for l in t.split('\nMAPA\n')[1].split('\nFIN')[0].split('\n'):
        m = re.match(r'(\d\d+) (.*)$', l)
        if m: r.append(m.group(2))
    return r

for p in glob.glob(f'{RAIZ}/MAPAS/*.txt'):
    idm = os.path.basename(p)[:-4]
    if idm not in viejos:
        os.remove(p)
        j = f'{RAIZ}/datos/mapas/{idm}.json'
        if os.path.exists(j): os.remove(j)
quedan_ids = {}
partes = {}
for idm in viejos:
    a = de_ref(f'MAPAS/{idm}.txt')
    b = open(f'{RAIZ}/MAPAS/{idm}.txt', encoding='utf-8').read()
    cab, ca, cola = partir(a)
    _, cb, _ = partir(b)
    if idm in ENTEROS:
        cosas = ca
    else:
        fa, fb, cosas = fila(a), fila(b), []
        for c in cb:
            x, y = c[1], c[2]
            la = fa[y][x] if y < len(fa) and x < len(fa[y]) else None
            lb = fb[y][x]
            sal = re.search(r'^(?:mapa|lleva): (\S+)', c[0], re.M)
            if la is None or (la != lb and cas_a.get(la, {}).get('solido')):
                print(f'{idm}: fuera {c[3] or c[0][:60]!r} en {x},{y}: aquí es «{la}» y en la beta «{lb}»')
                continue
            if la != lb: print(f'{idm}: mirar {c[3] or c[0][:70]!r} en {x},{y}: aquí «{la}», en la beta «{lb}»')
            cosas.append(c)
    q = QUITAR.get(idm, set())
    for c in [c for c in cosas if c[3] in q or f'{c[1]},{c[2]}' in q]:
        print(f'{idm}: quitada a mano {c[3]} {c[1]},{c[2]}')
        cosas.remove(c)
    cosas += PONER.get(idm, [])
    partes[idm] = (cab, cosas, ca, cola)
    for c in cosas:
        if c[3]: quedan_ids.setdefault(c[3], set()).add(idm)
for idm, (cab, cosas, ca, cola) in partes.items():
    for c in ca:
        if c[3] and c[3] not in quedan_ids:
            print(f'{idm}: en la beta no está {c[3]} ({c[1]},{c[2]})')
    txt = '\n'.join(cab) + '\n' * (1 if cab[-1].strip() else 0) + '\n\n'.join(c[0] for c in cosas) + '\n' + ('\n' + cola + '\n' if cola else '')
    open(f'{RAIZ}/MAPAS/{idm}.txt', 'w', encoding='utf-8').write(txt)
for k, v in quedan_ids.items():
    if len(v) > 1: print('repetida:', k, sorted(v))
