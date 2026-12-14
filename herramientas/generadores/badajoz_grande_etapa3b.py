# Badajoz grande, etapa 3b: carretera de Olivenza (Nuevo Vivero y dehesas de toros bravos) y Olivenza.
# Se pasó una vez (14-12). Los mapas se pueden retocar a mano después: este guion no se vuelve a pasar solo.
import os
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'MAPAS') + os.sep

def rejilla(w, h, c='.'):
    return [[c] * w for _ in range(h)]
def rect(g, x0, y0, x1, y1, c):
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            g[y][x] = c
def fila(g, y, x0, s):
    for i, c in enumerate(s):
        g[y][x0 + i] = c
def pon(g, c, *pts):
    for x, y in pts:
        g[y][x] = c
def texto_mapa(g):
    w = len(g[0])
    dec = '   ' + ''.join((str(i // 10) if i % 10 == 0 else ' ') for i in range(w))
    uni = '   ' + ''.join(str(i % 10) for i in range(w))
    return '\n'.join([dec.rstrip() + ' ', uni] + ['%02d %s' % (y, ''.join(r)) for y, r in enumerate(g)])
def escribe(nombre, notas, cabecera, g, salidas, cosas, mirar=''):
    t = '// Mapa «%s». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).\n' % nombre
    t += '// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.\n'
    t += ''.join('// %s\n' % n for n in notas) + '\n' + cabecera.strip() + '\n\nMAPA\n' + texto_mapa(g) + '\nFIN\n\nSALIDAS\n'
    t += '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)\n' + salidas.strip() + '\n\nCOSAS\n'
    t += '// Personas, carteles y animales. Cada una empieza con COSA columna,fila. En los textos, la barra | pasa de pantalla.\n\n' + cosas.strip() + '\n'
    if mirar:
        t += '\nMIRAR\n// Lo que se dice al mirar una zona con Hablar · Ver: columna,fila-columna,fila [letras]: texto | otra pantalla\n' + mirar.strip() + '\n'
    open(R + nombre + '.txt', 'w', encoding='utf-8').write(t)
def dentro(nombre, titulo, rotulo, notas, filas, salidas, cosas, mirar=''):
    escribe(nombre, notas, 'nombre: %s\nrotulo: %s\ninterior: si\nregion: badajoz' % (titulo, rotulo), [list(f) for f in filas], salidas, cosas, mirar)


# ------------------------------------------------------------------ CARRETERA DE OLIVENZA (34 x 38)
g = rejilla(34, 38)
rect(g, 0, 0, 33, 0, 'E'); rect(g, 0, 37, 33, 37, 'E'); rect(g, 33, 0, 33, 37, 'E')
rect(g, 0, 0, 2, 37, '~'); rect(g, 3, 0, 3, 37, '&')             # el Guadiana, que aquí baja hacia el sur
pon(g, 'E', (5, 1), (9, 2), (15, 1), (19, 3), (27, 1), (31, 1), (5, 14), (9, 16), (14, 15), (6, 19), (11, 20), (5, 23), (9, 25), (28, 11), (31, 13), (26, 15), (30, 17), (27, 20), (31, 21), (20, 22), (24, 23), (29, 24), (5, 35), (9, 34), (17, 36), (22, 35), (28, 36), (31, 35), (16, 16), (18, 19))
pon(g, 'i', (6, 2), (18, 1), (20, 5), (5, 8), (18, 14))
pon(g, 'f', (7, 15), (12, 17), (8, 21), (27, 13), (29, 19), (25, 21), (6, 33), (20, 36), (16, 25), (10, 23))
rect(g, 28, 14, 31, 16, 'j'); rect(g, 26, 17, 28, 19, 'j'); rect(g, 6, 16, 8, 18, 'j'); rect(g, 22, 20, 23, 21, 'j')
pon(g, 'j', (30, 20), (30, 21), (29, 21))
# cercados de toros bravos: cerrados del todo, no se pisan
def cercado(x0, y0, x1, y1):
    rect(g, x0, y0, x1, y1, '.')
    rect(g, x0, y0, x1, y0, 'v'); rect(g, x0, y1, x1, y1, 'v'); rect(g, x0, y0, x0, y1, 'v'); rect(g, x1, y0, x1, y1, 'v')
cercado(26, 3, 32, 9); pon(g, 'E', (28, 5), (31, 7), (29, 8))
cercado(18, 26, 32, 34); pon(g, 'E', (21, 28), (26, 29), (30, 31), (23, 32), (28, 27), (20, 32))
# la carretera: baja del Cerro de Reyes hacia el suroeste, por la vega
for y in range(0, 38):
    x0 = 22 if y <= 13 else (22 - (y - 13) if y <= 23 else 12)
    rect(g, x0, y, x0 + 2, y, 'R')
# estadio Nuevo Vivero, junto al río: aparcamiento y taquillas
rect(g, 7, 4, 16, 8, 'T'); fila(g, 9, 7, 'WW#WWP#WW#')     # puerta en 12,9
rect(g, 6, 10, 21, 12, 'R')
pon(g, 'k', (7, 10), (17, 10))
# el cortijo
rect(g, 5, 27, 10, 28, 'T'); fila(g, 29, 5, 'W#P#WW')      # puerta en 7,29
rect(g, 7, 30, 7, 31, ','); rect(g, 7, 31, 11, 31, ',')
escribe('carretera_olivenza', [
    'Badajoz grande, etapa 3 (plano v8 de Javier, 14-12): la carretera de Olivenza. Sale del Cerro de Reyes (arriba, 22-24) y',
    'baja hacia el suroeste por la vega, junto al Guadiana, que aquí va hacia el sur. Arriba, el estadio Nuevo Vivero, pegado',
    'al río, con aparcamiento y taquillas. Después, las dehesas y fincas de toros bravos: se miran desde la cerca, no se pisa',
    'el cercado. Fincas y personas, inventadas. Abajo (12-14), Olivenza. Hierba alta con alimañas; ningún entrenador.',
], """
nombre: Carretera de Olivenza
rotulo: CARRETERA DE OLIVENZA
interior: no
region: badajoz
pesca: badajoz_pesca
hierba j: dehesa_olivenza
""", g, """
22,0 -> valdepasillas 26,28 arriba
23,0 -> valdepasillas 27,28 arriba
24,0 -> valdepasillas 28,28 arriba
12,37 -> olivenza 16,1 abajo
13,37 -> olivenza 17,1 abajo
14,37 -> olivenza 18,1 abajo
12,9 -> nuevo_vivero 8,10 arriba
7,29 -> cortijo_toros 5,7 arriba
""", """
// ---- el Nuevo Vivero
COSA 18,9
tipo: cartel
rotulo: Nuevo Vivero
texto: ESTADIO NUEVO VIVERO. Taquillas, a la izquierda. Los domingos, paciencia.

COSA 10,10
tipo: npc
sprite: personas/guia
id: taquillera_vivero
nombre: la taquillera
texto: Taquillera: Hoy no hay partido, así que la entrada es gratis y el espectáculo, también: no hay. | Pasa si quieres. Están entrenando, y el utillero anda buscando un balón, para variar.

COSA 14,11
tipo: npc
sprite: personas/vecino
id: aficionado_aparcamiento
nombre: el Pepe Luis
texto: El Pepe Luis: Vengo los martes a coger sitio para el domingo. | Sí, ya sé que el aparcamiento está vacío. Pero el mío es este.

// ---- las dehesas de toros bravos. Los toros llevan «adorno: si»: se ven tras la cerca y no hace falta poder llegar a ellos.
COSA 28,6
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro bravo, negro como un tizón. Te mira sin moverse. Mejor así.

COSA 30,5
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro bravo pasta a su aire. La cerca está para algo.

COSA 22,30
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro enorme, tumbado a la sombra de la encina. No tiene pinta de querer visitas.

COSA 27,31
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro bravo. Rasca el suelo con la pezuña, por si acaso.

COSA 29,28
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro joven. Te sigue con la mirada hasta que te cansas tú.

COSA 24,28
tipo: cosa
sprite: personas/toro
adorno: si
texto: Un toro bravo come bellotas, que en la dehesa hay para todos.

COSA 25,10
tipo: npc
sprite: personas/vaquero
id: casero_norte
nombre: el casero
texto: Casero: Toros bravos, criatura. Se miran desde aquí y se dejan en paz. | Viven sueltos en la dehesa cuatro o cinco años, comiendo hierba y bellota. Mejor que tú y que yo.

COSA 16,30
tipo: npc
sprite: personas/guarda_campo
id: mayoral_sur
nombre: el mayoral
texto: Mayoral: La cerca no es para que no salgan ellos: es para que no entres tú. | En la dehesa cabe todo: el toro, la encina, la garcilla que le quita los bichos del lomo… Cada uno a lo suyo.

COSA 17,25
tipo: cartel
texto: DEHESAS Y FINCAS DE TOROS BRAVOS. No pasar de la cerca. Ganado suelto.

COSA 11,35
tipo: cartel
sprite: casillas/cartel_abajo
rotulo: Olivenza
texto: Olivenza, todo recto. Olivença, sempre em frente.

COSA 25,1
tipo: cartel
sprite: casillas/cartel_arriba
rotulo: Cerro de Reyes
texto: Carretera de Olivenza. Arriba, el Cerro de Reyes y Badajoz.
""", """
7,4-16,9 TW#: Estadio Nuevo Vivero, la casa del Badajoz desde 1999. Antes jugaba en El Vivero, al otro lado del río. La puerta está abierta.
26,3-32,9 v: La cerca de una finca de toros bravos. Aguanta lo que tiene que aguantar.
18,26-32,34 v: La cerca de la dehesa. Al otro lado, encinas y toros bravos.
5,27-10,29 TW#: Un cortijo encalado, con el zócalo pintado de añil. La puerta está abierta.
3,1-3,36 &: Carrizos. Detrás, el Guadiana baja aquí hacia el sur, ancho y tranquilo, camino de Olivenza y de Portugal.
28,14-31,16 j: Jaras entre las encinas. Algo corretea por debajo.
""")

dentro('nuevo_vivero', 'Estadio Nuevo Vivero', 'NUEVO VIVERO', ['El estadio por dentro: grada y césped. Hoy no hay partido: entrenan.',
       'El utillero da el recado del balón (MISIONES/S16). El partido de los domingos no está hecho.'], [
    'xxxxxxxxxxxxxxxxxx',
    'xggggggggggggggggx',
    'xssssssssssssssssx',
    'xs..............sx',
    'xs..............sx',
    'xs..............sx',
    'xs..............sx',
    'xs..............sx',
    'xs..............sx',
    'xssssssssssssssssx',
    'xgggggggssgggggggx',
    'xxxxxxxxaaxxxxxxxx'],
    '8,11 -> carretera_olivenza 12,10 abajo\n9,11 -> carretera_olivenza 12,10 abajo', """
COSA 4,9
tipo: npc
sprite: personas/ayudante
id: utillero_vivero
nombre: el utillero
texto: Utillero: Yo cuento balones. Salen doce y vuelven once. Todos los días.

COSA 13,5
tipo: npc
sprite: personas/mozo
id: delantero_vivero
nombre: el delantero
texto: Delantero: Estoy ensayando el chut. Potencia tengo. Lo que me falla es la dirección. | El utillero dice que apunte a lo blanco. Yo veo blanco por todas partes.

COSA 3,5
tipo: npc
sprite: personas/guarda
id: portero_vivero
nombre: el portero
texto: Portero: Llevo toda la mañana sin tocar un balón. No sé si es que soy muy bueno o que él es muy malo. | No se lo digas.

COSA 11,2
tipo: npc
sprite: personas/abuelo
id: abonado_vivero
nombre: el tío Marcelino
texto: Tío Marcelino: Abonado desde que se abrió, en 1999. Vengo también a los entrenamientos, que son más tranquilos y se pierde igual.

COSA 6,1
tipo: invisible
texto: El marcador: Local 0, Visitante 0. Lleva así desde el jueves.

COSA 14,1
tipo: invisible
texto: La grada, blanca y negra. En un asiento hay una almohadilla con las iniciales bordadas.
""", '2,3-15,8 .: El césped del Nuevo Vivero. Recién cortado y con rayas, como un pijama.')

dentro('cortijo_toros', 'Cortijo de los toros', 'CORTIJO', ['Un cortijo de la carretera de Olivenza (finca y gente inventadas).'], [
    'xxxxxxxxxxxx', 'xLLssssssCCx', 'xssssssssssx', 'xssMMMsssssx', 'xssssssssssx', 'xssssssaaasx', 'xLsssssaaasx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> carretera_olivenza 7,30 abajo\n6,8 -> carretera_olivenza 7,30 abajo', """
COSA 6,2
tipo: npc
sprite: personas/pastora
id: casera_cortijo
nombre: la casera
texto: Casera: Pasa, que con este sol no se puede estar fuera. | Aquí criamos toros bravos, y entre las encinas hay de todo lo demás sin que nadie lo críe: conejos, perdices, garcillas… La dehesa da de comer a mucha gente que no paga.

COSA 3,3
tipo: invisible
texto: En la mesa, un botijo sudando y media hogaza. El botijo gana.

COSA 1,1
tipo: invisible
texto: Cencerros de todos los tamaños, colgados por orden. El más grande tiene nombre: «El Catedrático».

COSA 1,6
tipo: invisible
texto: Una foto vieja: el cortijo, las mismas encinas y un perro que mira a la cámara como si le debiera dinero.
""")

# ------------------------------------------------------------------ OLIVENZA (36 x 26)
g = rejilla(36, 26)
rect(g, 0, 0, 35, 0, 'E'); rect(g, 0, 25, 35, 25, 'E'); rect(g, 35, 0, 35, 25, 'E')
rect(g, 0, 0, 1, 25, '~'); rect(g, 2, 0, 2, 25, '&')
pon(g, 'E', (4, 1), (9, 1), (13, 2), (22, 1), (33, 1), (34, 10), (33, 16), (30, 22), (34, 23), (12, 23), (20, 23), (4, 14), (5, 23), (14, 5), (28, 12))
pon(g, 'f', (13, 4), (21, 4), (13, 8), (21, 9), (27, 11), (31, 14), (4, 12), (13, 17), (20, 18), (29, 20), (10, 22), (26, 23))
pon(g, 'b', (3, 10), (12, 10), (4, 19), (11, 19), (21, 19), (28, 19), (23, 9), (32, 9))
rect(g, 16, 0, 18, 11, 'R')                       # la calle que baja de la carretera
rect(g, 9, 12, 26, 15, 'R')                       # la plaza
pon(g, 'F', (17, 13)); pon(g, 'k', (11, 12), (24, 12), (13, 15), (22, 15))
rect(g, 16, 16, 18, 21, 'R')
rect(g, 3, 21, 26, 22, ',')
pon(g, '.', (3, 21)); rect(g, 3, 22, 4, 22, 'B')  # lo que queda del Puente de Ajuda, hacia el río
rect(g, 8, 11, 8, 11, ',')
rect(g, 7, 20, 7, 20, ','); rect(g, 24, 20, 24, 20, ',')
# la iglesia de la Magdalena
rect(g, 4, 5, 11, 9, 'T'); fila(g, 10, 4, 'WW#WP#WW')        # puerta en 8,10
# el castillo: muralla y torre del homenaje (monumento: se mira)
rect(g, 24, 3, 31, 8, 'A'); rect(g, 25, 4, 30, 7, '.'); pon(g, 'K', (24, 3), (31, 3), (24, 8), (31, 8)); rect(g, 27, 5, 28, 6, 'K')
# casas
rect(g, 5, 17, 10, 18, 'T'); fila(g, 19, 5, 'W#P#WW')        # la dulcería (puerta 7,19)
rect(g, 22, 17, 27, 18, 'T'); fila(g, 19, 22, 'W#P#WW')      # casa de la avó Glória (puerta 24,19)
escribe('olivenza', [
    'Badajoz grande, etapa 3 (plano v8 de Javier, 14-12): Olivenza, al final de la carretera. Fue portuguesa hasta 1801 y los',
    'mayores todavía hablan el portugués oliventino: aquí la gente mezcla palabras de los dos idiomas. Personas inventadas.',
    'La avó Glória cura a las alimañas (está lejos del hospital). Al oeste, el Guadiana y lo que queda del Puente de Ajuda.',
], """
nombre: Olivenza
rotulo: OLIVENZA · OLIVENÇA
interior: no
region: badajoz
pesca: badajoz_pesca
""", g, """
16,0 -> carretera_olivenza 12,36 arriba
17,0 -> carretera_olivenza 13,36 arriba
18,0 -> carretera_olivenza 14,36 arriba
8,10 -> olivenza_iglesia 5,7 arriba
7,19 -> olivenza_dulces 5,7 arriba
24,19 -> olivenza_casa 5,7 arriba
""", """
COSA 19,2
tipo: cartel
rotulo: Olivenza
texto: OLIVENZA · OLIVENÇA. Bienvenido. Bem-vindo.

COSA 15,13
tipo: npc
sprite: personas/abuelo
id: tio_joaquim
nombre: el tío Joaquim
texto: Tío Joaquim: Bom dia, criatura. Aquí decimos «bom dia» por la mañana y «buenas tardes» por la tarde, para repartir. | Olivenza fue portuguesa hasta 1801. Mi abuelo contaba que la frontera se movió una noche y nadie avisó a las gallinas.

COSA 21,14
tipo: npc
sprite: personas/madre
id: conceicao
nombre: la Conceição
texto: La Conceição: ¿Vienes de Badajoz? Pois has andado un bom bocado. | Los mayores todavía hablamos el portugués de aquí, el oliventino. Los chiquininos ya lo mezclan todo. Como yo, vaya.

COSA 12,14
tipo: npc
sprite: personas/nino
id: nino_olivenza
nombre: un niño
texto: Niño: Mi avó me riñe en portugués y me da la merienda en español. | Yo entiendo las dos cosas. Sobre todo la merienda.

COSA 19,16
tipo: cartel
texto: Mira el suelo: piedrecitas blancas y negras haciendo dibujos, como en las plazas de Portugal.

COSA 6,22
tipo: npc
sprite: personas/pescador
id: pescador_ajuda
nombre: el Zé
texto: El Zé: Ese es el Puente de Ajuda. Por ahí se iba a Elvas andando. Lleva siglos roto y nadie se pone de acuerdo en quién lo arregla. | Mientras lo discuten, yo pesco. A los barbos les da igual de qué lado pican.

COSA 23,10
tipo: cartel
rotulo: Castillo
texto: Castillo de Olivenza. La torre del homenaje la mandaron levantar los reyes de Portugal.
""", """
4,5-11,10 TW#: Iglesia de Santa María Magdalena, de estilo manuelino, el gótico portugués. Dentro, las columnas se retuercen como sogas. La puerta está abierta.
24,3-31,8 AK: El castillo de Olivenza, con su torre del homenaje en medio. Desde arriba, dicen, se ve Portugal sin ponerse de puntillas.
5,17-10,19 TW#: Una dulcería. El escaparate tiene más almendra que cristal. La puerta está abierta.
22,17-27,19 TW#: Una casa blanca con azulejos azules junto a la puerta, a la portuguesa. La puerta está abierta.
3,22-4,22 B: Lo que queda del Puente de Ajuda. Los arcos se quedan a medio río, mirando a Portugal.
2,1-2,24 &: Carrizos y, detrás, el Guadiana. La otra orilla ya es Portugal.
17,13 F: La fuente de la plaza. El agua no entiende de fronteras.
""")

dentro('olivenza_iglesia', 'Iglesia de la Magdalena', 'SANTA MARÍA MAGDALENA', ['La Magdalena de Olivenza: columnas torsas, estilo manuelino.'], [
    'xxxxxxxxxxxx', 'xsseeeeeessx', 'xssssssssssx', 'xscsssssscsx', 'xssssssssssx', 'xscsssssscsx', 'xssssssssssx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> olivenza 8,11 abajo\n6,8 -> olivenza 8,11 abajo', """
COSA 4,4
tipo: npc
sprite: personas/guia
id: rosario_iglesia
nombre: la Rosário
texto: La Rosário: Mira las columnas: se retuercen como una soga de barco. Eso es manuelino, el estilo de cuando Portugal andaba descubriendo mares. | La hicieron cuando esto era Portugal. Ahora es de los dos, que es como mejor se cuidan las cosas.

COSA 2,3
tipo: invisible
texto: Una columna retorcida, de piedra. Dan ganas de desenroscarla.

COSA 9,5
tipo: invisible
texto: Otra columna torsa. Arriba se abre en nervios, como una palmera.

COSA 5,1
tipo: invisible
texto: El retablo, dorado de arriba abajo. Y azulejos azules y blancos por las paredes.
""")

dentro('olivenza_dulces', 'Dulcería de Olivenza', 'DULCERÍA', ['Una dulcería de Olivenza (inventada; el dulce no lleva nombre de marca).'], [
    'xxxxxxxxxxxx', 'xLLLLLLLLLLx', 'xMMMMMMMsssx', 'xssssssssssx', 'xssssssssssx', 'x=ssMMsss=sx', 'xssssssssssx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> olivenza 7,20 abajo\n6,8 -> olivenza 7,20 abajo', """
COSA 3,3
tipo: npc
sprite: personas/frutera
id: fatima_dulces
nombre: la Fátima
texto: La Fátima: Almendra, yema y azúcar. La receta era de mi bisavó y no se la doy ni a mi hijo. | A él le doy el dulce, que es lo que quiere.

COSA 8,4
tipo: npc
sprite: personas/turista
id: turista_dulces
nombre: un turista
texto: Turista: He venido por el castillo y me quedo por los dulces. | Obrigado, he aprendido a decir. Y «otro», que es igual en los dos idiomas.

COSA 4,2
tipo: invisible
texto: Bandejas de dulces de almendra. Huelen tan bien que el mostrador parece más cerca de lo que está.
""")

dentro('olivenza_casa', 'Casa de la avó Glória', 'CASA DE LA AVÓ GLÓRIA', ['La avó Glória cura a las alimañas: Olivenza está lejos del hospital.'], [
    'xxxxxxxxxxxx', 'xLLsssssCCsx', 'xssssssssssx', 'xssMMssssssx', 'xssMMssssssx', 'xssssssssssx', 'xLsssssssaax', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> olivenza 24,20 abajo\n6,8 -> olivenza 24,20 abajo', """
COSA 6,3
tipo: npc
sprite: personas/abuela_petra
id: avo_gloria
nombre: la avó Glória
guion: curar
texto: Avó Glória: Entra, menino, entra. Tus bichinhos vienen cansados del camino. | Un caldinho y a dormir, que eso lo cura todo, aquí y en Portugal.
texto_despues: Avó Glória: Pronto. Ya están como nuevos. Y tú come algo, que estás muy delgado.

COSA 1,1
tipo: invisible
texto: Un gallo de barro pintado, de los portugueses, y al lado una Virgen de Guadalupe. No se llevan mal.

COSA 1,6
tipo: invisible
texto: Una radio que coge emisoras de los dos lados. Ahora mismo suena un fado. O una copla. Es difícil saberlo.
""")
print('etapa 3b escrita')
