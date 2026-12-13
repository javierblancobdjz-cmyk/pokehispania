#!/usr/bin/env python3
"""Dibuja el icono de la app (la bellota del juego sobre fondo claro) en web_extra/, sin más dependencias que Python."""
import os, struct, zlib
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
paleta = {}
for l in open(os.path.join(RAIZ, 'arte/paleta.txt'), encoding='utf-8'):
    p = l.split()
    if len(p) >= 2 and len(p[0]) == 1 and len(p[1]) == 6:
        try: paleta[p[0]] = bytes.fromhex(p[1])
        except ValueError: pass
filas = [l.rstrip('\n') for l in open(os.path.join(RAIZ, 'arte/iconos/bellota.txt'), encoding='utf-8') if l.strip() and not l.startswith('//')]
FONDO = bytes.fromhex('f0f3e6')
def png(lado, ruta):
    celda = lado * 6 // 10 // len(filas)           # la bellota ocupa el 60 %: cabe en iconos redondos
    x0 = (lado - celda * len(filas[0])) // 2; y0 = (lado - celda * len(filas)) // 2
    datos = bytearray()
    for y in range(lado):
        datos.append(0)
        fy = (y - y0) // celda if y >= y0 else -1
        for x in range(lado):
            fx = (x - x0) // celda if x >= x0 else -1
            c = filas[fy][fx] if 0 <= fy < len(filas) and 0 <= fx < len(filas[fy]) else '.'
            datos += paleta.get(c, FONDO) if c != '.' else FONDO
    def trozo(t, d): return struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(ruta, 'wb').write(b'\x89PNG\r\n\x1a\n' + trozo(b'IHDR', struct.pack('>IIBBBBB', lado, lado, 8, 2, 0, 0, 0)) + trozo(b'IDAT', zlib.compress(bytes(datos), 9)) + trozo(b'IEND', b''))
for lado in (180, 192, 512):
    png(lado, os.path.join(RAIZ, 'web_extra', 'icono-%d.png' % lado))
print('iconos hechos')
