# Badajoz grande, etapa 3a: Valdepasillas (avenida Sinforiano Madroñero en diagonal) y el Cerro de Reyes.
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


# ------------------------------------------------------------------ VALDEPASILLAS Y EL CERRO DE REYES (42 x 30)
g = rejilla(42, 30)
rect(g, 0, 0, 41, 0, 'E'); rect(g, 0, 29, 41, 29, 'E'); rect(g, 0, 0, 0, 29, 'E'); rect(g, 41, 0, 41, 29, 'E')
pon(g, 'i', (9, 2), (12, 4), (20, 2), (2, 6), (4, 9), (1, 11), (8, 11), (20, 9), (11, 15), (2, 20), (17, 23), (3, 27), (12, 27), (20, 27), (33, 27), (39, 27), (38, 15), (39, 20), (26, 19), (24, 16))
pon(g, 'E', (1, 1), (40, 1), (1, 28), (40, 28), (10, 9), (6, 12), (1, 24), (30, 28), (36, 21), (40, 16), (23, 28))
pon(g, 'f', (6, 4), (11, 7), (2, 9), (9, 13), (10, 17), (15, 16), (3, 21), (13, 24), (19, 21), (22, 20), (28, 21), (38, 22), (36, 27), (24, 27), (16, 27))
pon(g, 'b', (13, 6), (20, 6), (1, 16), (8, 16), (4, 23), (11, 23), (30, 19), (37, 19), (21, 13), (21, 3))
# el parque de Valdepasillas (noreste): césped alto, estanque y paseos
rect(g, 22, 2, 39, 13, '.')
pon(g, 'b', (22, 2), (25, 2), (28, 2), (33, 2), (36, 2), (39, 2), (39, 5), (39, 9), (39, 13), (22, 6), (22, 10), (22, 13), (26, 13), (34, 13))
rect(g, 24, 4, 28, 6, 'y'); rect(g, 33, 10, 37, 12, 'y'); rect(g, 24, 10, 27, 11, 'y')
rect(g, 33, 4, 36, 5, '~')
rect(g, 30, 3, 30, 16, ','); rect(g, 23, 8, 38, 8, ','); rect(g, 20, 16, 30, 16, ',')
pon(g, 'n', (29, 7), (31, 9), (35, 7)); pon(g, 'u', (26, 9)); pon(g, 't', (28, 9))
pon(g, 'i', (23, 3), (38, 3), (32, 7), (37, 7), (23, 12), (29, 12), (31, 12), (38, 12))
pon(g, 'f', (31, 4), (37, 6), (29, 4), (32, 11), (28, 12))
# jardincillo del suroeste
rect(g, 14, 20, 18, 22, 'y'); rect(g, 12, 19, 12, 24, ',')
# calles de atrás
rect(g, 16, 7, 16, 12, ','); rect(g, 4, 17, 4, 18, ','); rect(g, 3, 18, 18, 18, ','); rect(g, 7, 24, 7, 25, ','); rect(g, 6, 25, 21, 25, ',')
rect(g, 33, 20, 33, 22, ',')
# la avenida de Sinforiano Madroñero: baja en diagonal desde el Puente Real hasta el Cerro de Reyes
for y in range(0, 23):
    x0 = 3 if y <= 2 else y + 1
    rect(g, x0, y, x0 + 2, y, 'R')
rect(g, 22, 23, 41, 25, 'R')                      # el Cerro de Reyes: la plaza y la salida a Santa Marina
pon(g, 'F', (31, 24)); pon(g, 'k', (28, 23), (35, 23))
rect(g, 26, 26, 28, 28, 'R'); rect(g, 26, 28, 28, 28, 'v')   # carretera de Olivenza: cortada hasta la etapa siguiente
# casas (todas se entran)
rect(g, 14, 3, 19, 5, 'T'); fila(g, 6, 14, 'W#P#WW')      # bloque de vecinos (puerta 16,6)
rect(g, 2, 13, 7, 15, 'T'); fila(g, 16, 2, 'W#P#WW')      # la peña (puerta 4,16)
rect(g, 5, 21, 10, 22, 'T'); fila(g, 23, 5, 'W#P#WW')     # casa del Cerro (puerta 7,23)
rect(g, 31, 17, 36, 18, 'T'); fila(g, 19, 31, 'W#P#WW')   # churrería (puerta 33,19)
escribe('valdepasillas', [
    'Badajoz grande, etapa 3 (plano v8 de Javier, 14-12): Valdepasillas. La avenida de Sinforiano Madroñero entra por arriba',
    '(3-5, viene del Puente Real por el Paseo Fluvial) y baja EN DIAGONAL hasta el Cerro de Reyes (abajo a la derecha).',
    'Del Cerro de Reyes se sale al este a Santa Marina (41,23-25) y al sur a la carretera de Olivenza (26-28).',
    'El parque tiene césped alto con alimañas (y jabalíes de noche), pero ningún entrenador: en la ciudad no se pelea.',
], """
nombre: Valdepasillas
rotulo: VALDEPASILLAS · SINFORIANO MADROÑERO
interior: no
region: badajoz
hierba y: valdepasillas_parque
""", g, """
3,0 -> paseo_oeste 3,20 arriba
4,0 -> paseo_oeste 4,20 arriba
5,0 -> paseo_oeste 5,20 arriba
41,23 -> santa_marina 1,12 derecha
41,24 -> santa_marina 1,13 derecha
41,25 -> santa_marina 1,14 derecha
16,6 -> valdepasillas_bloque 5,7 arriba
4,16 -> pena_blanquinegra 5,7 arriba
7,23 -> cerro_casa 5,7 arriba
33,19 -> churreria 5,7 arriba
""", """
COSA 6,1
tipo: cartel
sprite: casillas/cartel_arriba
rotulo: Puente Real
texto: Avenida de Sinforiano Madroñero. Baja en diagonal, de punta a punta de Valdepasillas, hasta el Cerro de Reyes. | Arriba, el Paseo Fluvial y el Puente Real.

COSA 12,9
tipo: npc
sprite: personas/mozo
id: corredor_sinforiano
nombre: el Fali
texto: El Fali: Avenida arriba, avenida abajo. Cuarenta veces al día. | En diagonal se llega antes, lo dice la geometría. Lo que no dice es adónde.

COSA 19,15
tipo: npc
sprite: personas/madre
id: vecina_valdepasillas
nombre: la Mamen
texto: La Mamen: Valdepasillas es esto: la avenida, el parque y la churrería. Por ese orden no, por el contrario. | Si buscas el campo de fútbol, sigue hasta el Cerro de Reyes y tira por la carretera de Olivenza.

// ---- el parque
COSA 31,15
tipo: cartel
rotulo: Parque
texto: Parque de Valdepasillas. En el césped alto hay bichos: gazapos, erizos, cigüeñas. | De noche bajan los jabalíes. Se ruega no darles de merendar.

COSA 31,6
tipo: npc
sprite: personas/abuela_petra
id: abuela_patos
nombre: la tía Felisa
texto: Tía Felisa: Vengo a echarles pan a los patos y el médico de los patos dice que no, que pan no. | Ahora les echo lechuga. Me miran peor, pero están más finos.

COSA 27,8
tipo: npc
sprite: personas/nino
id: nino_jabalies
nombre: un niño
texto: Niño: Dicen que por la noche bajan jabalíes al parque. Yo no los he visto porque me acuesto a las nueve. | Pero por la mañana está todo levantado. O son jabalíes o es mi hermano.

COSA 36,8
tipo: npc
sprite: personas/anillador
id: pajarero_parque
nombre: el Emilio
texto: El Emilio: En el césped alto se esconde de todo. Entra despacio y con una red a mano. | Aquí nadie te va a retar: en la ciudad no se pelea. Las alimañas, eso sí, no se han leído las normas.

// ---- el Cerro de Reyes
COSA 29,22
tipo: cartel
rotulo: Cerro de Reyes
texto: Cerro de Reyes. Al este, Santa Marina. Al sur, la carretera de Olivenza y el estadio Nuevo Vivero.

COSA 34,22
tipo: npc
sprite: personas/abuelo
id: abuelo_cerro
nombre: el tío Baldomero
texto: Tío Baldomero: Desde el Cerro de Reyes se ve toda la vega. | Cuentan que aquí acamparon reyes. Qué reyes, cada uno dice los suyos. Yo digo que los Magos, que son los que traen algo.

COSA 25,26
tipo: cartel
sprite: casillas/cartel_abajo
rotulo: Olivenza
texto: Carretera de Olivenza. Recién asfaltada: no se pisa hasta que seque.

COSA 14,18
tipo: npc
sprite: personas/vecino
id: vecino_bufanda
nombre: el Manolín
texto: El Manolín: ¿Tú de quién eres? Aquí se es del Badajoz o se está de paso. | La peña está ahí mismo, en la casa del tejado. Entra, que no cobran por mirar las bufandas.
""", """
14,3-19,6 TW#: Un bloque de vecinos de Valdepasillas. En un balcón hay una jaula con canarios. La puerta está abierta.
2,13-7,16 TW#: La peña blanquinegra. En la fachada, un escudo pintado a mano, con más cariño que pulso. La puerta está abierta.
5,21-10,23 TW#: Una casa baja, de las primeras del Cerro de Reyes. La puerta está abierta.
31,17-36,19 TW#: Churrería «La Diagonal». Huele a aceite desde la otra acera. La puerta está abierta.
33,4-36,5 ~: El estanque del parque. Los patos hacen cola delante del banco.
24,4-28,6 y: Césped alto. Algo se mueve dentro.
33,10-37,12 y: Césped alto, levantado a trozos. Hozaduras de jabalí.
26,28-28,28 v: Vallas. Al otro lado, la carretera de Olivenza baja por la vega.
31,24 F: La fuente del Cerro de Reyes.
""")

dentro('valdepasillas_bloque', 'Piso de Valdepasillas', 'PISO DE LA TÍA REMEDIOS', ['Un piso de Valdepasillas: la tía Remedios y sus canarios.'], [
    'xxxxxxxxxxxx', 'xLLsssssCCsx', 'xssssssssssx', 'xssMMssssssx', 'xssMMssssssx', 'xssssssssssx', 'xLsssssssaax', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> valdepasillas 16,7 abajo\n6,8 -> valdepasillas 16,7 abajo', """
COSA 6,3
tipo: npc
sprite: personas/senora_migas
id: tia_remedios
nombre: la tía Remedios
texto: Tía Remedios: Tengo siete canarios y los siete cantan a la vez. Los vecinos dicen que es ruido. Yo digo que es una murga con plumas. | El gordo se llama Sinforiano, por la avenida. Es el que peor canta y el que más come.

COSA 1,1
tipo: invisible
texto: Siete jaulas en fila. En la séptima, un canario muy gordo te mira sin cantar.

COSA 1,6
tipo: invisible
texto: Alpiste, lechuga y una revista: «El canario feliz. Número 214».
""")

dentro('pena_blanquinegra', 'Peña blanquinegra', 'PEÑA BLANQUINEGRA', ['La peña del Badajoz en Valdepasillas (inventada para el juego). De aquí saldrá el recado del balón del Nuevo Vivero.'], [
    'xxxxxxxxxxxx', 'xLLLssssLLLx', 'xssssssssssx', 'xssMMMMMMssx', 'xssssssssssx', 'x=ssssssss=x', 'xssssssssssx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> valdepasillas 4,17 abajo\n6,8 -> valdepasillas 4,17 abajo', """
COSA 5,2
tipo: npc
sprite: personas/barrigon_collar
id: presidente_pena
nombre: el presidente de la peña
texto: Presidente: Bienvenido a la peña blanquinegra. Aquí se viene a sufrir en compañía. | Los domingos, al Nuevo Vivero. El resto de la semana, a hablar del domingo.

COSA 8,6
tipo: npc
sprite: personas/abuelo
id: socio_pena
nombre: el tío Curro
texto: Tío Curro: Soy el socio número cuatro. Los tres primeros ya no vienen: uno se mudó, otro se enfadó y el otro soy yo, que me apunté dos veces.

COSA 2,1
tipo: invisible
texto: Bufandas blancas y negras de todas las temporadas. La más vieja está zurcida.

COSA 9,1
tipo: invisible
texto: Una vitrina con una copa. La placa dice: «Trofeo de verano. Subcampeones».

COSA 5,3
tipo: invisible
texto: La mesa de la junta: una quiniela a medio rellenar y un plato de aceitunas.
""")

dentro('cerro_casa', 'Casa del Cerro de Reyes', 'CASA DEL CERRO', ['Una casa del Cerro de Reyes: la Chelo, que cose disfraces de Carnaval.'], [
    'xxxxxxxxxxxx', 'xLsssssLLLsx', 'xssssssssssx', 'xssssMMssssx', 'xssssssssssx', 'xsaaasssssCx', 'xsaaasssssCx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> valdepasillas 7,24 abajo\n6,8 -> valdepasillas 7,24 abajo', """
COSA 6,2
tipo: npc
sprite: personas/tomasa
id: chelo_disfraces
nombre: la Chelo
texto: La Chelo: Coso disfraces para el Carnaval. Este año mi comparsa va de camalote: todo verde y no hay quien nos saque del río. | El año pasado fuimos de cigüeñas. Ganamos el premio al disfraz más difícil de sentar.

COSA 8,1
tipo: invisible
texto: Rollos de tela verde, blanca y negra. Y una caja que dice «LENTEJUELAS (NO ABRIR CON VENTILADOR)».

COSA 5,3
tipo: invisible
texto: Una máquina de coser con un pico de cigüeña a medio hacer.
""")

dentro('churreria', 'Churrería La Diagonal', 'CHURRERÍA LA DIAGONAL', ['Churrería de Valdepasillas (inventada para el juego).'], [
    'xxxxxxxxxxxx', 'xLLLLLLLLLLx', 'xMMMMMMMsssx', 'xssssssssssx', 'x=ssMMsss=sx', 'xssssssssssx', 'x=ssssMMs=sx', 'xssssssssssx', 'xxxxxaaxxxxx'],
    '5,8 -> valdepasillas 33,20 abajo\n6,8 -> valdepasillas 33,20 abajo', """
COSA 3,3
tipo: npc
sprite: personas/posadera
id: churrera
nombre: la Loli
texto: La Loli: Churros y porras. Chocolate, también. Lo que no hay es prisa. | A las alimañas no les des, que luego no quieren otra cosa. Me lo dijo una señora con un hurón muy redondo.

COSA 8,5
tipo: npc
sprite: personas/guarda_campo
id: cliente_churros
nombre: el Tomás
texto: El Tomás: Vengo del turno de noche en el parque. Jabalíes, tres. Churros, seis. | Cada uno lleva sus cuentas.

COSA 4,2
tipo: invisible
texto: El mostrador. Una rueda de churros del tamaño de un volante.

COSA 6,6
tipo: invisible
texto: Una mesa con azúcar por todas partes. Alguien ha dibujado en ella un escudo del Badajoz con el dedo.
""")
print('etapa 3a escrita')
