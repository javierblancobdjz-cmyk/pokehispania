#!/usr/bin/env python3
"""Saca los dos dibujos de «hierba que se mueve» de cada hierba alta a partir de su dibujo quieto:
arte/casillas/<nombre>_mueve1.txt y _mueve2.txt. Las matas se ladean (arriba más que abajo, la raíz no se mueve)
y sueltan alguna brizna; el pedregal de la cueva hace saltar las piedras de una mitad y luego de la otra.
Son ficheros de texto como los demás: después se pueden retocar a mano (si se vuelve a lanzar esto, se pisan).
Uso: python3 herramientas/hierba_mueve.py      Solo biblioteca estándar."""
import os
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
MATAS = {"jara": "G", "carrizo": "Y", "cesped_alto": "v", "hierba_petalos": "v"}   # nombre -> color de la brizna que salta
PIEDRAS = ["cueva_pedregal"]

def leer(nombre):
    ruta = os.path.join(RAIZ, "arte", "casillas", nombre + ".txt")
    lineas = [l.rstrip("\n") for l in open(ruta, encoding="utf-8")]
    return [l for l in lineas if l and not l.startswith("//")]

def escribir(nombre, k, filas, que):
    ruta = os.path.join(RAIZ, "arte", "casillas", "%s_mueve%d.txt" % (nombre, k))
    with open(ruta, "w", encoding="utf-8") as f:
        f.write("// %s (dibujo %d de 2 de la hierba que se mueve; sale de herramientas/hierba_mueve.py)\n" % (que, k))
        f.write("\n".join(filas) + "\n")

def ladear(filas, sentido, brizna):
    alto = len(filas)
    out = []
    for y, fila in enumerate(filas):
        corre = 3 if y < alto * 0.3 else (2 if y < alto * 0.55 else (1 if y < alto * 0.8 else 0))
        if corre == 0:
            out.append(fila)
        elif sentido < 0:
            out.append(fila[corre:] + "." * corre)
        else:
            out.append("." * corre + fila[:-corre])
    # dos briznas sueltas arriba, hacia donde se ladea
    arriba = list(out[0])
    for x in ((2, 9) if sentido < 0 else (6, 13)):
        if arriba[x] == ".":
            arriba[x] = brizna
    out[0] = "".join(arriba)
    return out

def saltar(filas, mitad):
    ancho = len(filas[0])
    cols = range(0, ancho // 2) if mitad == 0 else range(ancho // 2, ancho)
    out = [list(f) for f in filas]
    for x in cols:
        col = [filas[y][x] for y in range(len(filas))]
        col = col[1:] + col[:1]
        for y in range(len(filas)):
            out[y][x] = col[y]
    return ["".join(f) for f in out]

for nombre, brizna in MATAS.items():
    filas = leer(nombre)
    escribir(nombre, 1, ladear(filas, -1, brizna), "%s agitándose hacia la izquierda" % nombre)
    escribir(nombre, 2, ladear(filas, 1, brizna), "%s agitándose hacia la derecha" % nombre)
for nombre in PIEDRAS:
    filas = leer(nombre)
    escribir(nombre, 1, saltar(filas, 0), "%s: saltan las piedras de la izquierda" % nombre)
    escribir(nombre, 2, saltar(filas, 1), "%s: saltan las piedras de la derecha" % nombre)
print("hechos:", ", ".join(list(MATAS) + PIEDRAS))
