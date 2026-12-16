#!/usr/bin/env python3
"""Dibuja los tres momentos del aleteo (alas arriba, a media altura, abajo) del ave que lleva al jugador al Volar.
Deja arte/vuelo/<ave>_1.txt, _2.txt y _3.txt (48 x 32 puntos, mirando a la derecha) para: ciguena (Crotora),
ciguena_negra (Zancanegra) y buho (Granduque). Uso: python3 herramientas/dibujos_vuelo.py"""
import os
W, H = 48, 32

def lienzo():
    return [['.'] * W for _ in range(H)]

def pon(g, x, y, c):
    x, y = int(round(x)), int(round(y))
    if 0 <= x < W and 0 <= y < H:
        g[y][x] = c

def elipse(g, cx, cy, rx, ry, c, solo=None):
    for y in range(H):
        for x in range(W):
            if ((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2 <= 1.0 and (solo is None or solo(x, y)):
                g[y][x] = c

def linea(g, x0, y0, x1, y1, c, grueso=1):
    n = int(max(abs(x1 - x0), abs(y1 - y0))) * 2 + 1
    for i in range(n + 1):
        t = i / n
        x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t
        for dy in range(grueso):
            pon(g, x, y + dy, c)

def dentro(p, pol):
    x, y = p; r = False
    for i in range(len(pol)):
        x0, y0 = pol[i]; x1, y1 = pol[(i + 1) % len(pol)]
        if (y0 > y) != (y1 > y) and x < (x1 - x0) * (y - y0) / (y1 - y0) + x0:
            r = not r
    return r

def ala(g, pol, punta, base, c_dentro, c_punta):
    """Polígono del ala; lo que queda más cerca de la punta que de la base va del color de las plumas largas."""
    largo = ((punta[0] - base[0]) ** 2 + (punta[1] - base[1]) ** 2) ** 0.5
    for y in range(H):
        for x in range(W):
            if dentro((x + 0.5, y + 0.5), pol):
                d = ((x - base[0]) ** 2 + (y - base[1]) ** 2) ** 0.5
                g[y][x] = c_punta if d > largo * 0.55 else c_dentro

def perfilar(g):
    r = [f[:] for f in g]
    for y in range(H):
        for x in range(W):
            if g[y][x] != '.':
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < W and 0 <= yy < H and g[yy][xx] not in '.':
                    r[y][x] = 'k'
                    break
    return r

ALAS = {  # polígono, punta y base del ala de cerca, en cada momento del aleteo
    1: ([(15, 16), (29, 16), (23, 6), (9, 1)], (9, 1), (22, 16)),
    2: ([(15, 15), (30, 15), (21, 10), (4, 8)], (4, 8), (22, 15)),
    3: ([(15, 19), (29, 19), (23, 27), (11, 31)], (11, 31), (22, 19)),
}

def ciguena(k, cuerpo, tripa, cuello, plumas, puntas):
    g = lienzo()
    linea(g, 14, 19, 3, 21, 'r')                               # patas hacia atrás
    linea(g, 14, 20, 4, 23, 'r')
    elipse(g, 22, 18, 9, 4, cuerpo)
    elipse(g, 22, 18, 9, 4, tripa, lambda x, y: y >= 19)
    linea(g, 13, 17, 16, 17, puntas)                           # cola
    linea(g, 29, 16, 38, 12, cuello, 2)                        # cuello estirado
    elipse(g, 39, 12, 2.4, 2.2, cuello)
    linea(g, 41, 12, 47, 13, 'r')                              # pico
    linea(g, 41, 13, 45, 13, 'r')
    pon(g, 40, 11, 'k' if cuello == 'w' else 'w')              # ojo
    pol, punta, base = ALAS[k]
    ala(g, pol, punta, base, plumas, puntas)
    return perfilar(g)

def buho(k):
    g = lienzo()
    elipse(g, 23, 18, 9, 5, 'b')
    elipse(g, 23, 18, 9, 5, 't', lambda x, y: y >= 20)
    linea(g, 12, 17, 15, 18, 'B', 2)                           # cola corta
    elipse(g, 33, 14, 5, 5, 'b')                               # cabeza
    linea(g, 30, 9, 31, 7, 'B'); linea(g, 35, 9, 36, 7, 'B')   # penachos
    elipse(g, 35, 13, 1.6, 1.6, 'Y'); pon(g, 35, 13, 'k')      # ojo
    pon(g, 38, 15, 'A'); pon(g, 38, 16, 'A')                   # pico
    linea(g, 24, 22, 27, 24, 'Y')                              # garras
    pol, punta, base = ALAS[k]
    ala(g, pol, punta, base, 'b', 'B')
    return perfilar(g)

AVES = {
    'ciguena': (lambda k: ciguena(k, 'w', 'w', 'w', 'w', 'e'), 'cigüeña blanca: cuerpo blanco, plumas largas negras, pico y patas rojos'),
    'ciguena_negra': (lambda k: ciguena(k, 'e', 'w', 'e', 'e', 'A'), 'cigüeña negra: cuerpo oscuro, tripa blanca, pico y patas rojos'),
    'buho': (lambda k: buho(k), 'búho real: pardo, de cabeza grande, con penachos'),
}

if __name__ == '__main__':
    aqui = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'arte', 'vuelo')
    os.makedirs(aqui, exist_ok=True)
    for nombre, (f, que) in AVES.items():
        for k in (1, 2, 3):
            g = f(k)
            with open(os.path.join(aqui, '%s_%d.txt' % (nombre, k)), 'w') as fo:
                fo.write('// VUELO - %s. Aleteo %d de 3 (%s). Lo dibuja herramientas/dibujos_vuelo.py\n' % (que, k, ['alas arriba', 'alas a media altura', 'alas abajo'][k - 1]))
                fo.write('\n'.join(''.join(fila) for fila in g) + '\n')
    print('dibujos de vuelo:', len(AVES) * 3)
