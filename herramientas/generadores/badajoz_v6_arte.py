# Maqueta v6 de Badajoz (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6, 14-12): mete en el juego los dibujos y las letras nuevas.
# Uso: python3 herramientas/generadores/badajoz_v6_arte.py <dibujos.txt> [<letras.json>]  (el A11 del 14-12 se metió con sus dos ficheros de badajoz_a11/)
# Los dibujos van a arte/ (uno por bloque «=== arte/... ===»); las letras, a datos/casillas.json (las que no existan).
import json, os, re, sys
RAIZ = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
def ruta(*p): return os.path.join(RAIZ, *p)

paleta = {}
for l in open(ruta('arte', 'paleta.txt'), encoding='utf-8'):
    m = re.match(r'^(\S) ([0-9a-fA-F]{6})\s*$', l.rstrip('\n'))
    if m: paleta[m.group(1)] = m.group(2)

bloques = re.split(r'^=== (.+?) ===\s*$', open(sys.argv[1], encoding='utf-8').read(), flags=re.M)
nuevos, cambiados, raros = 0, [], set()
for i in range(1, len(bloques), 2):
    nombre = bloques[i].strip()
    cuerpo = bloques[i + 1].strip('\n') + '\n'
    for l in cuerpo.split('\n'):
        if l and not l.startswith('//'):
            raros |= {c for c in l if c != '.' and c not in paleta}
    destino = ruta(*nombre.split('/'))
    if os.path.exists(destino):
        if open(destino, encoding='utf-8').read() != cuerpo: cambiados.append(nombre)
    else:
        nuevos += 1
    open(destino, 'w', encoding='utf-8').write(cuerpo)
print('dibujos: %d bloques, %d nuevos, cambiados: %s' % ((len(bloques) - 1) // 2, nuevos, cambiados or 'ninguno'))
if raros: print('OJO: caracteres que no están en la paleta:', ''.join(sorted(raros)))

def color_de(sprite):
    try:
        filas = [l for l in open(ruta('arte', *(sprite + '.txt').split('/')), encoding='utf-8').read().split('\n') if l and not l.startswith('//')]
    except OSError:
        return None
    r = g = b = n = 0
    for f in filas:
        for c in f:
            if c in paleta:
                h = paleta[c]; r += int(h[0:2], 16); g += int(h[2:4], 16); b += int(h[4:6], 16); n += 1
    return '%02x%02x%02x' % (r // n, g // n, b // n) if n else None

casillas = json.load(open(ruta('datos', 'casillas.json'), encoding='utf-8'))
letras = json.load(open(sys.argv[2], encoding='utf-8')) if len(sys.argv) > 2 else json.load(open(ruta('herramientas', 'generadores', 'badajoz_v6', 'badajoz_v6_letras.json'), encoding='utf-8'))
NOMBRES = {'nada': 'hueco de un edificio grande (no se pisa)', 'hierba': 'hierba que no se pisa (debajo de algo)'}
puestas, saltadas = [], []
for letra, d in letras.items():
    if letra in casillas:
        if casillas[letra].get('sprite') != d.get('sprite'): saltadas.append(letra)
        continue
    d = dict(d)
    d['color'] = color_de(d['sprite']) or casillas.get(d.get('base', ''), {}).get('color', '74c365')
    base = d['sprite'].split('/')[-1]
    d['nombre'] = NOMBRES.get(base, base.replace('_', ' ')) + (' (sobre %s)' % casillas.get(d['base'], letras.get(d['base'], {})).get('sprite', '').split('/')[-1] if d.get('base') else '')
    casillas[letra] = d; puestas.append(letra)
json.dump(casillas, open(ruta('datos', 'casillas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent='\t')
print('letras: %d puestas (%s); ya estaban con otro dibujo y no se tocan: %s' % (len(puestas), ''.join(puestas), ''.join(saltadas) or 'ninguna'))
