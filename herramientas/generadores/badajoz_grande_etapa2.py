# Badajoz grande, etapa 2: Santa Marina (torres de pisos y La Alimaña Inglesa), con sus interiores.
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

# ------------------------------------------------------------------ SANTA MARINA (44 x 26)
g = rejilla(44, 26)
rect(g, 0, 0, 43, 0, 'E'); rect(g, 0, 25, 43, 25, 'E'); rect(g, 0, 0, 0, 25, 'E'); rect(g, 43, 0, 43, 25, 'E')
for y, (a, b) in {0: (8, 10), 1: (8, 10), 2: (8, 10), 3: (7, 10), 4: (7, 9), 5: (7, 9), 6: (7, 9), 7: (7, 10), 8: (8, 10), 9: (8, 10), 10: (8, 10), 11: (8, 10)}.items():
    rect(g, a, y, b, y, ',')                      # avenida de Santa Marina (viene del Puente de la Universidad)
for y, (a, b) in {0: (30, 32), 1: (30, 32), 2: (30, 33), 3: (31, 33), 4: (31, 33), 5: (31, 33), 6: (30, 33), 7: (30, 32), 8: (30, 32), 9: (30, 32), 10: (30, 32), 11: (30, 32)}.items():
    rect(g, a, y, b, y, ',')                      # calle San Juan (baja de la Plaza de España)
rect(g, 3, 12, 41, 14, 'R')                       # la avenida de abajo
pon(g, 'b', (1, 12), (2, 12), (1, 13), (2, 13), (1, 14), (2, 14), (42, 12), (42, 13), (42, 14))
rect(g, 14, 2, 25, 6, 'T'); fila(g, 7, 14, 'WW#WW#P#WW#W')        # La Alimaña Inglesa (puerta en 20,7)
rect(g, 12, 8, 27, 11, 'R')                       # su plaza
rect(g, 11, 9, 11, 10, 'R'); rect(g, 28, 9, 29, 10, 'R')
pon(g, 'F', (16, 9)); pon(g, 'k', (14, 8), (25, 8), (26, 10))
rect(g, 5, 16, 9, 20, 'T'); fila(g, 21, 5, 'W#P#W')               # torre 1 (portal en 7,21)
rect(g, 16, 16, 20, 20, 'T'); fila(g, 21, 16, 'W#P#W')            # torre 2 (portal en 18,21)
rect(g, 3, 22, 41, 23, ',')                       # calle de los portales
rect(g, 12, 15, 13, 21, ','); rect(g, 24, 15, 25, 21, ',')
pon(g, ',', (40, 15), (40, 16), (41, 16), (41, 17), (41, 18), (40, 18), (40, 19), (40, 20), (41, 20), (41, 21), (40, 21))
# jardín del barrio
pon(g, 'i', (28, 16), (33, 16), (38, 17), (29, 20), (36, 20))
pon(g, 'u', (31, 18), (32, 18)); pon(g, 't', (35, 18)); pon(g, 'n', (30, 16), (34, 20), (37, 16))
pon(g, 'f', (27, 18), (33, 19), (38, 19), (29, 17), (36, 17))
pon(g, 'b', (4, 15), (10, 15), (15, 15), (21, 15), (3, 21), (11, 21), (14, 21), (22, 21), (27, 21), (39, 21))
pon(g, 'f', (2, 3), (4, 6), (12, 3), (27, 3), (36, 4), (39, 8), (2, 17), (22, 18), (11, 18))
pon(g, 'i', (3, 2), (5, 8), (2, 9), (12, 5), (27, 5), (36, 2), (40, 5), (37, 9), (35, 7), (2, 19), (22, 17), (15, 19))
pon(g, 'E', (1, 1), (42, 1), (1, 24), (12, 24), (22, 24), (30, 24), (42, 24), (6, 24), (36, 24), (41, 10), (5, 3))
escribe('santa_marina', [
    'Badajoz grande, etapa 2 (plano v8 de Javier, 14-12): Santa Marina, al sur del casco. Por arriba entran la avenida de Santa',
    'Marina (8-10, viene del Puente de la Universidad por el Paseo Fluvial) y la calle San Juan (30-32, baja de la Plaza de',
    'España). «La Alimaña Inglesa» es la tienda grande del juego (parodia inventada, sin logo): cinco plantas. Dos torres de',
    'pisos, con portal, ascensor y un vecino en cada piso. En la plaza, la Fermina regala las zapatillas a quien pasa.',
    'La avenida de abajo seguirá al oeste hacia el Cerro de Reyes y Valdepasillas (etapa siguiente): hoy la cierran setos.',
], '''
nombre: Santa Marina
rotulo: SANTA MARINA
interior: no
region: badajoz
''', g, '''
8,0 -> paseo_oeste 27,20 arriba
9,0 -> paseo_oeste 28,20 arriba
10,0 -> paseo_oeste 29,20 arriba
30,0 -> badajoz 18,28 arriba
31,0 -> badajoz 19,28 arriba
32,0 -> badajoz 20,28 arriba
20,7 -> alimana_inglesa 5,7 arriba
7,21 -> torre1_portal 5,7 arriba
18,21 -> torre2_portal 5,7 arriba
''', '''
// La que regala las zapatillas (decisión de Javier, 14-12 18:16): en la plaza de la puerta de La Alimaña Inglesa. Mira a la
// avenida: a quien pasa por delante sin zapatillas le llama. Conserva su id y su bandera.
COSA 22,11
tipo: npc
sprite: personas/vecino
id: vecina_zapatillas
nombre: la Fermina
guion: regalo
objeto: zapatillas
bandera: zapatillas_regaladas
vista: 3
mira: abajo
texto: La Fermina: ¡Oye, tú! Me he comprado estas zapatillas y me quedan chicas. | Para ti, chacho, que tienes pinta de andar mucho.
texto_como: Para ponértelas o quitártelas, toca el botón de las Zapatillas. Puestas vas al trote; quitadas, despacio.
texto_despues: La Fermina: ¿Qué tal las zapatillas? A mí me hacían rozadura; a ti te van como un guante.

COSA 18,8
tipo: cartel
rotulo: La Alimaña Inglesa
texto: LA ALIMAÑA INGLESA. Todo para el campo, en cinco plantas. | Baja: redes. Primera: botica. Segunda: plantas y semillas. Tercera: ropa. Azotea: vistas.

COSA 24,9
tipo: npc
sprite: personas/madre
id: senora_bolsas
nombre: la Paqui
texto: La Paqui: A La Alimaña Inglesa entras a por una red y sales con tres bolsas y sin perras. | Cuentan que uno subió a la azotea en rebajas y todavía no ha bajado.

COSA 15,9
tipo: npc
sprite: personas/abuelo
id: abuelo_plaza_marina
nombre: el tío Gervasio
texto: Tío Gervasio: Antes aquí había huertas. Ahora hay torres. | Los tomates eran más bajos, pero daban menos sombra.

COSA 33,18
tipo: npc
sprite: personas/nino
id: nino_torres
nombre: un niño
texto: Niño: ¡Mi torre es la más alta! Tiene dos pisos y un ascensor que hace «clonc».

COSA 31,16
tipo: npc
sprite: personas/abuela_petra
id: abuela_jardin_marina
nombre: la tía Manuela
texto: Tía Manuela: Yo bajo al banco a las cinco y subo a las ocho. | Lo que pasa en el barrio entre medias, pregúntamelo a mí.

COSA 15,22
tipo: npc
sprite: personas/mozo
id: mozo_portales
nombre: el Goyo
texto: El Goyo: Santa Marina: torres, ascensores y la tienda más grande de Extremadura. | De campo, lo que se dice campo, las macetas.

COSA 11,2
tipo: cartel
sprite: casillas/cartel_arriba
rotulo: Paseo Fluvial
texto: Avenida de Santa Marina. Arriba, el Paseo Fluvial y el Puente de la Universidad.

COSA 29,2
tipo: cartel
sprite: casillas/cartel_arriba
rotulo: Plaza de España
texto: Calle San Juan. Arriba, la Plaza de España, la Catedral y el Ayuntamiento.

COSA 4,22
tipo: cartel
texto: Torre 1 de Santa Marina. «Se ruega no dejar la puerta del ascensor abierta. La comunidad».

COSA 21,22
tipo: cartel
texto: Torre 2 de Santa Marina. «Prohibido jugar a la pelota en el portal. Y a la murga, a partir de las diez».

COSA 3,11
tipo: cartel
texto: Al Cerro de Reyes y Valdepasillas. Acera levantada: de momento no se pasa.
''', '''
14,2-25,7 TW#: La Alimaña Inglesa, la tienda grande de Badajoz. Cinco plantas y una azotea. La puerta está abierta.
5,16-9,21 TW#: Una torre de pisos de Santa Marina. Desde abajo hay que echar la cabeza atrás para verle el final. El portal está abierto.
16,16-20,21 TW#: Otra torre de pisos. De alguna ventana sale un redoble de caja. El portal está abierto.
16,9 F: La fuente de la plaza. Los gorriones la usan de piscina municipal.
31,18-32,18 u: Columpios del barrio.
35,18 t: Un tobogán. Tiene cola.
1,12-2,14 b: Setos y una acera levantada. Por aquí seguirá la avenida hacia el Cerro de Reyes.
''')

# ------------------------------------------------------------------ LA ALIMAÑA INGLESA: cinco plantas
# Escaleras: la de subir, arriba a la derecha (10,1); la de bajar, arriba a la izquierda (1,1).
def planta(n, sube=True, baja=True, puerta=False):
    f = ['xxxxxxxxxxxx',
         'x' + ('H' if baja else 'L') + 'LLLLLLLL' + ('H' if sube else 'L') + 'x',
         'xssssssssssx', 'xsssMMMMsssx', 'xssssssssssx', 'xsLssssssLsx', 'xsLssssssLsx', 'xssssssssssx',
         'xxxxxaaxxxxx' if puerta else 'xxxxxxxxxxxx']
    return f
NOM = ['alimana_inglesa', 'alimana_inglesa_1', 'alimana_inglesa_2', 'alimana_inglesa_3', 'alimana_inglesa_azotea']
def escaleras(i):
    s = []
    if i == 0:
        s += ['5,8 -> santa_marina 20,8 abajo', '6,8 -> santa_marina 20,8 abajo']
    if i < 4:
        s.append('10,1 -> %s %s abajo' % (NOM[i + 1], '1,2'))
    if i > 0:
        s.append('1,1 -> %s 10,2 abajo' % NOM[i - 1])
    return '\n'.join(s)
MIR_ESC = lambda sube, baja: (('10,1 H: La escalera que sube a la planta de arriba.\n' if sube else '') + ('1,1 H: La escalera que baja.\n' if baja else ''))

dentro(NOM[0], 'La Alimaña Inglesa · planta baja', 'LA ALIMAÑA INGLESA · REDES', ['La tienda grande de Badajoz (parodia inventada, sin logo). Planta baja: redes.'],
       planta(0, True, False, True), escaleras(0), '''
COSA 5,4
tipo: npc
sprite: personas/ayudante
id: dependiente_redes
nombre: el dependiente de las redes
guion: tienda
puesto: alimana_redes

COSA 8,7
tipo: npc
sprite: personas/guia
id: senorita_informacion
nombre: la de información
texto: Información: Bienvenido a La Alimaña Inglesa. Planta baja, redes. Primera, botica: ungüentos y caldos. | Segunda, plantas y semillas. Tercera, ropa. Y arriba del todo, la azotea, que es gratis y es lo mejor.

COSA 4,1
tipo: invisible
texto: Redes de esparto, redes finas, redes de colores. Una lleva un cartel: «La que usan en la tele» (no dice en qué tele).

COSA 2,5
tipo: invisible
texto: Un expositor de anzuelos. «No tocar. Va en serio».
''', MIR_ESC(True, False))

dentro(NOM[1], 'La Alimaña Inglesa · primera planta', 'PRIMERA PLANTA · BOTICA', ['Primera planta: ungüentos y caldos.'],
       planta(1), escaleras(1), '''
COSA 5,4
tipo: npc
sprite: personas/dra
id: boticaria_inglesa
nombre: la boticaria
guion: tienda
puesto: alimana_botica

COSA 9,7
tipo: npc
sprite: personas/abuela_petra
id: clienta_botica
nombre: la tía Sagrario
texto: Tía Sagrario: El caldo de bote levanta a una alimaña, no te digo que no. | Pero el mío levanta a un muerto. Y no lleva conservantes: lleva gallina.

COSA 5,1
tipo: invisible
texto: Tarros de ungüento en fila. Todos huelen a romero y a algo que es mejor no preguntar.

COSA 9,5
tipo: invisible
texto: Una balanza de las de antes. Marca dos kilos sin nada encima. Es optimista.
''', MIR_ESC(True, True))

dentro(NOM[2], 'La Alimaña Inglesa · segunda planta', 'SEGUNDA PLANTA · PLANTAS Y SEMILLAS', ['Segunda planta: plantas y semillas. De momento se mira y se aprende; no se vende nada.'],
       planta(2), escaleras(2), '''
COSA 5,4
tipo: npc
sprite: personas/botanica
id: jardinera_inglesa
nombre: la jardinera
texto: Jardinera: Las semillas llegan con la primavera, y este año la primavera viene con retraso. | Mientras, apúntate esto: la encina da bellotas; el alcornoque, bellotas y corcho. Si le ves la corteza gorda, es alcornoque.

COSA 2,7
tipo: npc
sprite: personas/hortelano
id: cliente_semillas
nombre: el Benito
texto: El Benito: Vengo por pimiento para pimentón. Me han dicho que eso es de La Vera y que aquí me conforme con tomate. | Pues tomate.

COSA 6,1
tipo: invisible
texto: Macetas de jara, romero y cantueso. En la etiqueta: «Riéguese poco. En serio, poco».

COSA 2,6
tipo: invisible
texto: Un saco de bellotas. Alguien ha escrito encima: «No son muestras».
''', MIR_ESC(True, True))

dentro(NOM[3], 'La Alimaña Inglesa · tercera planta', 'TERCERA PLANTA · ROPA', ['Tercera planta: ropa. Aquí compró la Fermina las zapatillas que le quedan chicas.'],
       planta(3), escaleras(3), '''
COSA 5,4
tipo: npc
sprite: personas/turista
id: dependienta_ropa
nombre: la dependienta de la ropa
texto: Dependienta: ¿Zapatillas? Se llevó el último par una señora, la Fermina. Le dije que eran un número menos y me dijo que ya cederían. | Búscala en la plaza, que no han cedido.

COSA 8,6
tipo: npc
sprite: personas/mozo
id: probador_ropa
nombre: el Josemi
texto: El Josemi: Llevo una hora con este sombrero. No sé si me hace cara de pastor o de turista. | …De turista, ¿verdad? Me lo temía.

COSA 3,1
tipo: invisible
texto: Sombreros de paja de todos los tamaños. El tuyo sigue siendo el mejor.

COSA 9,6
tipo: invisible
texto: Un espejo. Te miras: sombrero de paja, camisa azul y cara de ir a alguna parte.
''', MIR_ESC(True, True))

dentro(NOM[4], 'La Alimaña Inglesa · azotea', 'AZOTEA · VISTAS DE BADAJOZ', ['La azotea: se ve toda la ciudad, según el plano v8.'], [
    'AAAAAAAAAAAA',
    'AHRRRRRRRRRA',
    'ARRRRRRRRRRA',
    'ARRRRkkRRRRA',
    'ARRRRRRRRRRA',
    'ARRRRRRRRRRA',
    'ARRRRRRRRRRA',
    'ARRRRRRRRRRA',
    'AAAAAAAAAAAA'], escaleras(4), '''
COSA 5,0
tipo: invisible
texto: Al norte: el Guadiana y sus puentes. De izquierda a derecha, el Real, el de la Universidad, el de Palmas y el de la Autonomía. | Al otro lado del río, El Vivero y la avenida de Elvas.

COSA 11,3
tipo: invisible
texto: Al este: el casco antiguo. En lo alto del cerro, la Alcazaba y la torre de Espantaperros.

COSA 6,8
tipo: invisible
texto: Al sur: el Cerro de Reyes y la carretera de Olivenza, que se pierde por la vega entre encinas.

COSA 0,5
tipo: invisible
texto: Al oeste: Valdepasillas y, detrás, el Guadiana, que gira y baja hacia el sur. | Aquella mancha clara junto al río es el estadio Nuevo Vivero.

COSA 8,5
tipo: npc
sprite: personas/turista
id: turista_azotea
nombre: una turista
texto: Turista: He subido cinco plantas para hacer una foto y me he dejado la cámara en la baja. | Da igual. Esto se mira mejor con los ojos.

COSA 3,6
tipo: npc
sprite: personas/anillador
id: pajarero_azotea
nombre: el Nacho
texto: El Nacho: ¿Ves esos puntos que dan vueltas sobre la Alcazaba? Cernícalos primilla. Crían en los mechinales de la muralla. | Y las de las torres son cigüeñas, pero esas se ven sin subir aquí.
''', MIR_ESC(False, True))

# ------------------------------------------------------------------ LAS DOS TORRES DE PISOS (portal, piso 1 y piso 2)
# Como en la tienda: se sube por la derecha (10,1) y se llega arriba junto al de bajar (1,2); se baja por la izquierda.
PORTAL = ['xxxxxxxxxxxx', 'xLLsssssssHx', 'xssssssssssx', 'xssssssssssx', 'xssMsssssssx', 'xssssssssssx', 'xssssssssssx', 'xssssssssssx', 'xxxxxaaxxxxx']
PISO1 = ['xxxxxxxxxxxx', 'xHssLLsssCHx', 'xssssssssssx', 'xssssssssssx', 'xssMMssssssx', 'xssMMssssssx', 'xssssssssssx', 'xLssssssaaax', 'xxxxxxxxxxxx']
PISO2 = ['xxxxxxxxxxxx', 'xHssLLLssCCx', 'xssssssssssx', 'xssssssssssx', 'xsssssMMsssx', 'xssssssssssx', 'xssaaasssssx', 'xssssssssLLx', 'xxxxxxxxxxxx']
def torre(n, puerta, portal, piso1, piso2):
    a, b, c = 'torre%d_portal' % n, 'torre%d_piso1' % n, 'torre%d_piso2' % n
    dentro(a, 'Torre %d · portal' % n, 'TORRE %d · PORTAL' % n, ['Portal de la torre %d de Santa Marina. El ascensor (10,1) sube a los pisos.' % n], PORTAL,
           '5,8 -> santa_marina %s abajo\n6,8 -> santa_marina %s abajo\n10,1 -> %s 1,2 abajo' % (puerta, puerta, b), portal, '10,1 H: El ascensor. Sube al primero.')
    dentro(b, 'Torre %d · primer piso' % n, 'TORRE %d · PRIMERO' % n, ['Primer piso de la torre %d.' % n], PISO1,
           '10,1 -> %s 1,2 abajo\n1,1 -> %s 10,2 abajo' % (c, a), piso1, '10,1 H: El ascensor, para subir al segundo.\n1,1 H: El ascensor, para bajar al portal.')
    dentro(c, 'Torre %d · segundo piso' % n, 'TORRE %d · SEGUNDO' % n, ['Segundo piso de la torre %d.' % n], PISO2,
           '1,1 -> %s 10,2 abajo' % b, piso2, '1,1 H: El ascensor, para bajar al primero.')

torre(1, '7,22', '''
COSA 4,5
tipo: npc
sprite: personas/tomasa
id: portera_torre1
nombre: la Reme, la portera
texto: La Reme: En esta torre no se mueve una mosca sin que yo me entere. | En el primero vive el Nando, el de los peces. En el segundo, la tía Angelita, que lo ve todo desde el balcón. Como yo, pero con mejores vistas.

COSA 1,1
tipo: invisible
texto: Los buzones. En uno pone «Publicidad NO». Es el que más publicidad tiene.

COSA 3,4
tipo: invisible
texto: La mesa de la portera: un transistor, un bolígrafo atado con cuerda y una libreta que dice «INCIDENCIAS».
''', '''
COSA 6,3
tipo: npc
sprite: personas/mozo
id: lolo_peces
nombre: el Nando
texto: El Nando: Tengo un barbo en la bañera. Se llama Paco. Mi madre dice que o Paco o ella. | De momento gana Paco, que no protesta. | No, en serio: el domingo lo devuelvo al Guadiana, que es donde tiene que estar.

COSA 4,1
tipo: invisible
texto: Libros de peces de río: barbos, bogas, pardillas y jarabugos. El del jarabugo está muy sobado.

COSA 9,1
tipo: invisible
texto: Una cama sin hacer. Debajo asoma un cubo.
''', '''
COSA 5,3
tipo: npc
sprite: personas/abuela_petra
id: tia_angelita
nombre: la tía Angelita
texto: Tía Angelita: Desde este balcón veo la Alcazaba, el río y a la Reme fumando a escondidas. | Cuentan que desde el tercero se ve Portugal. Esta torre no tiene tercero, así que nos quedamos con la duda.

COSA 4,1
tipo: invisible
texto: Fotos de comuniones, bodas y una de un perro con gafas de sol.

COSA 9,7
tipo: invisible
texto: La puerta del balcón. Abajo, la plaza de La Alimaña Inglesa parece de juguete.
''')

torre(2, '18,22', '''
COSA 8,3
tipo: npc
sprite: personas/nino_tirachinas
id: nino_ascensor
nombre: un niño
texto: Niño: Estoy esperando al ascensor. | Lo he llamado desde el portal, desde el primero y desde el segundo. A ver por dónde llega antes.

COSA 1,1
tipo: invisible
texto: Los buzones. Uno está forrado de pegatinas de murgas.

COSA 3,4
tipo: invisible
texto: Una mesita con una planta de plástico. Alguien la riega: tiene un charco.
''', '''
COSA 6,3
tipo: npc
sprite: personas/corchero
id: murguista_torre2
nombre: el Quini
texto: El Quini: ¿Se oye desde la calle? Es que ensayo la caja para la murga. | Los vecinos dicen que hasta las diez. Yo digo que el Carnaval de Badajoz no entiende de horas. Ganan los vecinos.

COSA 4,1
tipo: invisible
texto: Letras de murga a medio escribir. Una rima «Guadiana» con «semana» y otra con «mañana». Ninguna convence.

COSA 9,1
tipo: invisible
texto: Sobre la cama, un disfraz a medio coser. Podría ser un pavo real. O una lechuga.
''', '''
COSA 5,3
tipo: npc
sprite: personas/frutera
id: senora_macetas
nombre: la Lourdes
texto: La Lourdes: Tengo cuarenta y dos macetas en el balcón. El administrador dice que pesan. | Yo le digo que más pesa él y nadie lo ha bajado al portal.

COSA 4,1
tipo: invisible
texto: Un estante entero de geranios, uno de albahaca «para los mosquitos» y un cactus con un lazo.

COSA 9,7
tipo: invisible
texto: Regaderas de tres tamaños. La pequeña es para el cactus.
''')
print('etapa 2 escrita')
