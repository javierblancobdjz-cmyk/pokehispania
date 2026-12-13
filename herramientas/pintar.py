#!/usr/bin/env python3
"""Convierte los dibujos de texto de arte/ en PNG ampliados, para poder mirarlos.
Uso: python3 herramientas/pintar.py arte/alimanas/berreon.txt [otro.txt ...] [--escala 8] [--fondo 7fb069]
Deja el PNG en capturas/arte/<nombre>.png. Con varios ficheros hace ademas una hoja: capturas/arte/_hoja.png
Solo biblioteca estandar. El juego NO usa estos PNG: lee los .txt directamente."""
import sys, os, zlib, struct
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))

def paleta():
    p = {}
    for l in open(os.path.join(RAIZ, "arte", "paleta.txt"), encoding="utf-8"):
        l = l.rstrip("\n")
        if not l or l.startswith("//"): continue
        c, v = l[0], l[2:].strip()
        p[c] = None if v == "transparente" else tuple(int(v[i:i+2], 16) for i in (0, 2, 4))
    return p

def leer(ruta):
    filas = [l.rstrip("\n") for l in open(ruta, encoding="utf-8") if not l.startswith("//")]
    filas = [f for f in filas if f != ""]
    ancho = max(len(f) for f in filas)
    return [f.ljust(ancho, ".") for f in filas]

def png(ruta, pix):
    alto, ancho = len(pix), len(pix[0])
    crudo = b"".join(b"\x00" + bytes(v for px in fila for v in px) for fila in pix)
    def trozo(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    open(ruta, "wb").write(b"\x89PNG\r\n\x1a\n" + trozo(b"IHDR", struct.pack(">IIBBBBB", ancho, alto, 8, 2, 0, 0, 0)) + trozo(b"IDAT", zlib.compress(crudo)) + trozo(b"IEND", b""))

def pintar(filas, pal, escala, fondo):
    out = []
    for f in filas:
        fila = []
        for ch in f:
            if ch not in pal: raise SystemExit("caracter fuera de la paleta: %r" % ch)
            fila += [pal[ch] or fondo] * escala
        out += [fila] * escala
    return out

def main():
    args = sys.argv[1:]; escala = 8; fondo = (127, 176, 105)
    if "--escala" in args: i = args.index("--escala"); escala = int(args[i+1]); del args[i:i+2]
    if "--fondo" in args: i = args.index("--fondo"); h = args[i+1]; fondo = tuple(int(h[j:j+2], 16) for j in (0, 2, 4)); del args[i:i+2]
    pal = paleta(); dest = os.path.join(RAIZ, "capturas", "arte"); os.makedirs(dest, exist_ok=True)
    imgs = []
    for r in args:
        filas = leer(r); img = pintar(filas, pal, escala, fondo); imgs.append(img)
        nombre = os.path.splitext(os.path.basename(r))[0]
        png(os.path.join(dest, nombre + ".png"), img)
        print("%s: %dx%d -> capturas/arte/%s.png" % (r, len(filas[0]), len(filas), nombre))
    if len(imgs) > 1:
        alto = max(len(i) for i in imgs); sep = [(20, 32, 27)] * 8; hoja = []
        for y in range(alto):
            fila = []
            for i in imgs:
                fila += (i[y] if y < len(i) else [fondo] * len(i[0])) + sep
            hoja.append(fila)
        png(os.path.join(dest, "_hoja.png"), hoja); print("hoja -> capturas/arte/_hoja.png")
main()
