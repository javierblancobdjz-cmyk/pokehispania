# Badajoz grande, etapa 1: El Vivero (otra orilla) y el Paseo Fluvial oeste, con sus interiores.
import os, sys
R = os.path.expanduser('~/JAVIER_SYSTEMS/POKEHISPANIA/MAPAS/')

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

# ------------------------------------------------------------------ EL VIVERO (56 x 18)
g = rejilla(56, 18)
rect(g, 0, 0, 55, 0, 'E'); rect(g, 0, 17, 55, 17, 'E'); rect(g, 0, 0, 0, 17, 'E'); rect(g, 55, 0, 55, 17, 'E')
rect(g, 0, 10, 54, 12, 'R')                       # avenida de Elvas
rect(g, 3, 9, 3, 13, 'v')                         # cortada hacia Portugal: vallas de lado a lado
pon(g, 'b', (1, 9), (2, 9), (1, 13), (2, 13))     # y setos, para que no se rodeen por la hierba
for x0 in (6, 26, 49):                            # cabezas de los puentes Real, Universidad y Palmas
    rect(g, x0, 13, x0 + 2, 17, ',')
for y, (a, b) in {9: (49, 51), 8: (49, 51), 7: (48, 51), 6: (47, 50), 5: (47, 49), 4: (46, 49), 3: (45, 48), 2: (44, 47), 1: (44, 46), 0: (44, 46)}.items():
    rect(g, a, y, b, y, ',')                      # calle Luis Chamizo, hasta la salida de Alburquerque
rect(g, 9, 5, 16, 7, 'T'); fila(g, 8, 9, 'WW#P#WWW'); pon(g, ',', (12, 9))      # hospital
rect(g, 32, 6, 37, 7, 'T'); fila(g, 8, 32, 'W#P#WW'); pon(g, ',', (34, 9))      # casa de El Vivero
pon(g, 'i', (2, 2), (4, 4), (6, 2), (19, 3), (21, 5), (23, 2), (26, 4), (29, 2), (40, 3), (41, 6), (53, 3), (53, 7), (52, 5), (2, 7), (20, 8), (28, 7))
pon(g, 'E', (1, 1), (18, 1), (30, 1), (38, 1), (54, 1), (1, 14), (2, 16), (15, 15), (20, 16), (36, 15), (40, 16), (45, 15), (54, 14), (54, 16))
pon(g, 'b', (8, 8), (17, 8), (31, 8), (38, 8), (5, 14), (9, 14), (25, 14), (29, 14), (48, 14), (52, 14), (43, 5))
pon(g, 'f', (24, 8), (25, 7), (39, 8), (42, 8), (11, 15), (12, 16), (32, 15), (33, 14), (43, 15), (22, 14))
pon(g, 'n', (14, 13), (22, 13), (33, 13), (42, 13))
escribe('vivero', [
    'Badajoz grande, etapa 1 (plano v8 de Javier, 14-12): la otra orilla. La avenida de Elvas une las cabezas de los puentes',
    'Real (6-8), de la Universidad (26-28) y de Palmas (49-51). El hospital cura. Al oeste, la autovía de Portugal, cortada.',
    'La calle Luis Chamizo sube desde la altura del Puente de Palmas hasta la salida de Alburquerque (la cancela de la misión 20).',
], '''
nombre: El Vivero
rotulo: EL VIVERO · AVENIDA DE ELVAS
interior: no
region: badajoz
''', g, '''
44,0 -> dehesa_norte 21,30 arriba
45,0 -> dehesa_norte 22,30 arriba
46,0 -> dehesa_norte 23,30 arriba
49,17 -> badajoz 9,1 abajo
50,17 -> badajoz 10,1 abajo
51,17 -> badajoz 11,1 abajo
6,17 -> paseo_oeste 6,1 abajo
7,17 -> paseo_oeste 7,1 abajo
8,17 -> paseo_oeste 8,1 abajo
26,17 -> paseo_oeste 26,1 abajo
27,17 -> paseo_oeste 27,1 abajo
28,17 -> paseo_oeste 28,1 abajo
12,8 -> hospital 5,7 arriba
34,8 -> vivero_casa 5,7 arriba
''', '''
// ---- la salida de Alburquerque, al final de la calle Luis Chamizo: la cancela que abre la misión 20 (bandera cancela_norte)
COSA 44,1
tipo: cosa
sprite: casillas/cancela
si_no_bandera: cancela_norte
texto: Una cancela con candado. Al otro lado, el camino de Alburquerque.

COSA 45,1
tipo: cosa
sprite: casillas/cancela
si_no_bandera: cancela_norte
texto: Una cancela con candado. Al otro lado, el camino de Alburquerque.

COSA 46,1
tipo: cosa
sprite: casillas/cancela
si_no_bandera: cancela_norte
texto: Una cancela con candado. Al otro lado, el camino de Alburquerque.

COSA 49,3
tipo: cartel
sprite: casillas/cartel_arriba
rotulo: Alburquerque
texto: Calle Luis Chamizo. Arriba del todo, la dehesa y el camino de Alburquerque.

// ---- la autovía de Portugal, cortada por obras
COSA 4,11
tipo: npc
sprite: personas/obrero
id: obrera_portugal
nombre: la obrera
texto: Obrera: Hacia Portugal tampoco, cariño. Elvas no se va a mover de donde está. | Mientras tanto, date una vuelta por Badajoz, que para algo has venido.

COSA 5,9
tipo: cartel
texto: PORTUGAL · ELVAS. Carretera cortada por obras.

// ---- el hospital
COSA 10,9
tipo: cartel
rotulo: Hospital
texto: Hospital. Aquí se cura a personas y a alimañas, cada uno en su planta.

// ---- las cabezas de los puentes
COSA 9,13
tipo: cartel
texto: Puente Real, de 1994. Es atirantado: el tablero cuelga de cables. Mide 452 metros.

COSA 29,13
tipo: cartel
texto: Puente de la Universidad, de arcos de hormigón, de 1960.

COSA 52,13
tipo: cartel
texto: Puente de Palmas. Al otro lado, la Puerta de Palmas y el casco antiguo.

// ---- gente del barrio
COSA 21,9
tipo: npc
sprite: personas/madre
id: vecina_vivero
nombre: la Encarna
texto: La Encarna: Esto es El Vivero, criatura. La avenida de Elvas, de punta a punta, con sus tres puentes. | El hospital lo tienes al fondo, junto al Puente Real. Si llevas las alimañas tocás, allí te las ponen buenas.

COSA 41,13
tipo: npc
sprite: personas/abuelo
id: abuelo_banco_vivero
nombre: el tío Fermín
texto: Tío Fermín: Desde este banco veo pasar los coches que no pueden ir a Portugal. | Llegan a la valla, dan la vuelta y vuelven. Entretenido estoy.

COSA 47,8
tipo: npc
sprite: personas/mozo
id: mozo_chamizo
nombre: el Chiqui
texto: El Chiqui: Por la calle Luis Chamizo arriba se sale al campo. | Cuentan que la cancela la cerraron un día por las vacas y ya nadie se acordó de abrirla.
''', '''
0,10-2,12 R: La autovía sigue hacia Portugal. De momento, solo la siguen las máquinas.
3,9-3,13 v: Vallas de obra. «Disculpen las molestias. Estamos trabajando para usted.»
9,5-16,8 TW#: El hospital de Badajoz, en la avenida de Elvas. La puerta está abierta.
32,6-37,8 TW#: Una casa baja de El Vivero, con la persiana a medio echar. La puerta está abierta.
''')

# ------------------------------------------------------------------ PASEO FLUVIAL OESTE (40 x 22)
g = rejilla(40, 22)
rect(g, 0, 21, 39, 21, 'E')
rect(g, 0, 0, 39, 0, 'E'); rect(g, 0, 1, 39, 1, '&')
rect(g, 0, 2, 39, 6, '~'); rect(g, 0, 7, 39, 7, '&')
rect(g, 0, 7, 1, 21, '~'); rect(g, 2, 8, 2, 21, '&')      # el Guadiana gira y baja al sur
for x0 in (6, 26):
    rect(g, x0, 0, x0 + 2, 1, ','); rect(g, x0, 2, x0 + 2, 6, '!'); rect(g, x0, 7, x0 + 2, 7, ',')
rect(g, 3, 8, 39, 10, 'R')                                 # el paseo
rect(g, 39, 11, 39, 20, 'E'); pon(g, '~', (39, 2), (39, 3), (39, 4), (39, 5), (39, 6))
# tramo de bares y discotecas (entre la Universidad y Palmas)
rect(g, 21, 12, 26, 14, 'T'); fila(g, 15, 21, 'W#P#WW')    # bar
rect(g, 30, 12, 36, 14, 'T'); fila(g, 15, 30, 'WW#P#WW')   # discoteca
rect(g, 19, 16, 38, 17, ',')                               # calle de los bares
rect(g, 19, 11, 20, 15, ','); rect(g, 27, 11, 29, 15, ','); rect(g, 37, 11, 38, 15, ',')
pon(g, 'k', (22, 8), (32, 8), (14, 8))
# tramo de pinos con columpios (cerca del Puente Real)
pon(g, 'i', (4, 12), (9, 12), (13, 12), (17, 13), (5, 16), (11, 17), (15, 15), (17, 18), (4, 19), (8, 19), (13, 19), (16, 11))
pon(g, 'u', (6, 14), (7, 14)); pon(g, 't', (10, 15)); pon(g, 'n', (12, 14), (7, 17), (14, 17))
pon(g, 'f', (3, 13), (9, 17), (16, 16), (18, 19))
pon(g, 'b', (21, 19), (25, 18), (30, 19), (34, 18), (37, 19), (24, 11), (33, 11))
pon(g, 'E', (3, 20), (10, 20), (18, 20), (22, 20), (28, 20), (33, 20), (38, 20))
escribe('paseo_oeste', [
    'Badajoz grande, etapa 1 (plano v8 de Javier, 14-12): el Paseo Fluvial, la calle-paseo de la orilla del casco. Dos puentes:',
    'el Real (6-8) y el de la Universidad (26-28). Tramo de pinos con columpios cerca del Real y tramo de bares y discotecas',
    'hacia Palmas. Al este (filas 8-10) sigue al Badajoz del Puente de Palmas. Al oeste el Guadiana gira y baja al sur.',
    'Las avenidas de Santa Marina y de Sinforiano Madroñero salen de aquí hacia el sur en la etapa siguiente.',
], '''
nombre: Paseo Fluvial
rotulo: PASEO FLUVIAL
interior: no
region: badajoz
pesca: badajoz_pesca
''', g, '''
6,0 -> vivero 6,16 arriba
7,0 -> vivero 7,16 arriba
8,0 -> vivero 8,16 arriba
26,0 -> vivero 26,16 arriba
27,0 -> vivero 27,16 arriba
28,0 -> vivero 28,16 arriba
39,8 -> badajoz 1,8 derecha
39,9 -> badajoz 1,9 derecha
39,10 -> badajoz 1,10 derecha
23,15 -> bar_ribera 5,7 arriba
33,15 -> discoteca 5,7 arriba
''', '''
// ---- gente sentada al sol (las tres frases del diseño)
COSA 15,8
tipo: npc
sprite: personas/abuelo
id: abuelo_paseo
nombre: el tío Julián
texto: Tío Julián: Aquí es donde mejor se está en primavera… los dos o tres días que dura.

COSA 23,8
tipo: npc
sprite: personas/madre
id: senora_paseo
nombre: la Puri
texto: La Puri: En Badajoz hay dos estaciones: el horno y la nevera. | Hoy ha tocado entretiempo, aprovecha.

COSA 25,16
tipo: npc
sprite: personas/mozo
id: mozo_terraza
nombre: el Rafa
texto: El Rafa: Una caña con el Guadiana delante y no me cambio por nadie.

// ---- los niños del pinar
COSA 8,15
tipo: npc
sprite: personas/nino
id: nino_columpios
nombre: un niño
texto: Niño: ¡Te echo una carrera hasta el tobogán! | …Vale, has ganado. Pero yo iba con chanclas.

COSA 11,13
tipo: npc
sprite: personas/nino_tirachinas
id: nina_pinar
nombre: una niña
texto: Niña: Mi madre dice que cuando den las dos, a comer. | Aún no han dado. Creo.

COSA 13,14
tipo: npc
sprite: personas/madre
id: madre_pinar
nombre: la Toñi
texto: La Toñi: Yo me siento aquí, a la sombra del pino, y ellos que se cansen solos. | Chacho, qué invento el columpio.

// ---- carteles
COSA 9,11
tipo: cartel
texto: Puente Real, de 1994. Es atirantado: el tablero cuelga de cables. Mide 452 metros.

COSA 25,7
tipo: invisible
texto: Puente de la Universidad, de arcos de hormigón, de 1960.

COSA 20,18
tipo: cartel
texto: PASEO FLUVIAL. A un lado, pinos y columpios. Al otro, bares que abren cuando cae el sol.
''', '''
6,2-8,6 !: Puente Real, de 1994. Es atirantado: el tablero cuelga de cables. Mide 452 metros.
26,2-28,6 !: Puente de la Universidad, de arcos de hormigón, de 1960.
2,8-2,20 &: Carrizos. Detrás, el Guadiana gira aquí y baja hacia el sur, camino de Olivenza.
21,12-26,15 TW#: «La Ribera», bar con terraza al río. La puerta está abierta.
30,12-36,15 TW#: «El Camalote», discoteca. De día ensayan; de noche no se oye ni el río. La puerta está abierta.
6,14-7,14 u: Unos columpios. Chirrían lo justo.
10,15 t: Un tobogán de los de antes, de chapa. En agosto no se puede ni mirar.
''')

# ------------------------------------------------------------------ INTERIORES (12 x 9)
def interior(nombre, titulo, rotulo, notas, filas, salida, cosas):
    g = [list(f) for f in filas]
    escribe(nombre, notas, 'nombre: %s\nrotulo: %s\ninterior: si\nregion: badajoz' % (titulo, rotulo), g,
            '5,8 -> %s abajo\n6,8 -> %s abajo' % (salida, salida), cosas)

interior('hospital', 'Hospital de Badajoz', 'HOSPITAL', ['El hospital de la avenida de Elvas: el centro de curación de Badajoz. La enfermera cura gratis.'], [
    'xxxxxxxxxxxx',
    'xLLsssssLLLx',
    'xMMMMsMMMMMx',
    'xssssssssssx',
    'xCssssssssCx',
    'xssssssssssx',
    'xCssssssssCx',
    'xssssssssssx',
    'xxxxxaaxxxxx'], 'vivero 12,9', '''
COSA 5,2
tipo: npc
sprite: personas/dra
id: enfermera_hospital
nombre: la enfermera
guion: curar
texto: Enfermera: ¡Pasa, pasa! Aquí curamos a personas y a alimañas, cada uno en su planta.
texto_despues: Enfermera: Ya están como nuevas. Y no corras por los pasillos.

COSA 2,4
tipo: npc
sprite: personas/abuelo
id: paciente_hospital
nombre: el tío Ramón
texto: Tío Ramón: A mí me han dicho que reposo. Y yo, reposando, soy el mejor de la planta.

COSA 9,6
tipo: npc
sprite: personas/nino
id: nino_hospital
nombre: un niño
texto: Niño: Mi Gazapín se comió un calcetín. La enfermera dice que sale solo. | Yo es que quiero el calcetín.

COSA 3,2
tipo: invisible
texto: El mostrador. Un cartel: «Alimañas, segunda planta. Se ruega no soltarlas en el ascensor».

COSA 8,2
tipo: invisible
texto: Una pila de historiales. El de arriba dice: «Paciente: galápago. Motivo: prisa».
''')

interior('vivero_casa', 'Casa de El Vivero', 'CASA DEL TÍO PACO', ['Casa de vecino de El Vivero: el tío Paco y sus recuerdos del campo viejo.'], [
    'xxxxxxxxxxxx',
    'xLLsssssCCsx',
    'xssssssssssx',
    'xssMMssssssx',
    'xssMMssssssx',
    'xssssssssssx',
    'xLsssssssaax',
    'xssssssssssx',
    'xxxxxaaxxxxx'], 'vivero 34,9', '''
COSA 5,3
tipo: npc
sprite: personas/abuelo
id: tio_paco_vivero
nombre: el tío Paco
texto: Tío Paco: Yo he visto jugar al Badajoz en el campo viejo, con barro hasta las orejas. | Desde 1999 juega en el Nuevo Vivero, río abajo. Más bonito, sí. Pero el barro era nuestro.

COSA 1,1
tipo: invisible
texto: Una foto en blanco y negro: once hombres con bigote y un balón que parece de piedra.

COSA 2,1
tipo: invisible
texto: Una bufanda blanquinegra, doblada con más mimo que la ropa de los domingos.

COSA 1,6
tipo: invisible
texto: Un transistor. Cuentan que solo coge una emisora, y que al tío Paco le sobra.
''')

interior('bar_ribera', 'Bar La Ribera', 'LA RIBERA', ['Bar del Paseo Fluvial. Nombre inventado para el juego.'], [
    'xxxxxxxxxxxx',
    'xLLLLLLLLLLx',
    'xMMMMMMMsssx',
    'xssssssssssx',
    'x=ssMMsss=sx',
    'xssssssssssx',
    'x=ssssMMs=sx',
    'xssssssssssx',
    'xxxxxaaxxxxx'], 'paseo_oeste 23,16', '''
COSA 4,2
tipo: invisible
texto: La barra. Detrás, botellas de todos los colores. La de más polvo dice «licor de bellota».

COSA 3,3
tipo: npc
sprite: personas/posadera
id: camarera_ribera
nombre: la Mari Carmen
texto: Mari Carmen: ¿Qué va a ser? …Ah, que vienes con alimañas. Pues agua para todos y aquí no ha pasado nada. | Si quieres curarlas de verdad, al hospital, cruzando el Puente Real.

COSA 8,5
tipo: npc
sprite: personas/pescador
id: cliente_ribera
nombre: el Sebas
texto: El Sebas: Antes se bajaba al río a pescar barbos. Ahora bajo a mirar el camalote, que crece más que mi sobrino. | Cuentan que un año tapó el río de orilla a orilla. Yo lo vi. Bueno, me lo contaron.

COSA 5,4
tipo: invisible
texto: Una tapa de migas a medio comer. Nadie la reclama. De momento.
''')

interior('discoteca', 'Discoteca El Camalote', 'EL CAMALOTE', ['Discoteca del Paseo Fluvial. Nombre inventado para el juego. De día se ensaya.'], [
    'xxxxxxxxxxxx',
    'xeeeeeeeeeex',
    'xssssssssssx',
    'xssssssssssx',
    'xssaaaaaassx',
    'xssaaaaaassx',
    'xssssssssssx',
    'xMMsssssssLx',
    'xxxxxaaxxxxx'], 'paseo_oeste 33,16', '''
COSA 5,2
tipo: npc
sprite: personas/mozo
id: pinchadiscos
nombre: el Dani
texto: El Dani: De día esto es mío: pruebo las luces, barro la pista y pongo lo que me da la gana. | Vuelve cuando caiga el sol. O no vuelvas, que mañana madrugas.

COSA 8,5
tipo: npc
sprite: personas/turista
id: bailona
nombre: una chica
texto: Chica: He venido a ensayar un paso. Se llama «el galápago»: es como bailar, pero sin prisa.

COSA 1,7
tipo: invisible
texto: La barra, con los taburetes patas arriba. Huele a lejía y a tarde de domingo.

COSA 10,7
tipo: invisible
texto: Una torre de altavoces. Tiene pegado un papel: «NO subir del 7. Los vecinos».
''')
print('etapa 1 escrita')
