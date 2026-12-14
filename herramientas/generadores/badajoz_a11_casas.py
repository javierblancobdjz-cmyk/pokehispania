#!/usr/bin/env python3
# Plano A11 de Badajoz (14-12), tercer paso: los interiores nuevos. Las siete casas de la Plaza de los Vecinos (la del
# campeón y las de los vecinos que enseñan algo) y las cinco plantas de La Alimaña Inglesa, a partir de
# badajoz_a11/alimana_plantas_2026-12-14.json. Lee badajoz_a11/frentes.json (lo deja badajoz_a11_puertas.py).
# Se puede volver a pasar: reescribe solo estos mapas.
import json, os
AQUI = os.path.dirname(os.path.abspath(__file__)); RAIZ = os.path.join(AQUI, '..', '..')
MP = os.path.join(RAIZ, 'MAPAS') + os.sep; A = os.path.join(AQUI, 'badajoz_a11') + os.sep
FR = json.load(open(A + 'frentes.json', encoding='utf-8'))
NOTA = ['// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.']
def escribe(mid, nota, nombre, rotulo, filas, salidas, cosas, mirar=()):
    w = len(filas[0])
    s = ['// Mapa «%s». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).' % mid] + NOTA + ['// ' + nota, '',
         'nombre: ' + nombre, 'rotulo: ' + rotulo, 'interior: si', 'region: badajoz', '', 'MAPA',
         '   ' + ''.join(str(i // 10 % 10) if i % 10 == 0 else ' ' for i in range(w)), '   ' + ''.join(str(i % 10) for i in range(w))]
    s += ['%02d %s' % (y, f) for y, f in enumerate(filas)] + ['FIN', '', 'SALIDAS', '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)'] + salidas + ['', 'COSAS',
         '// Personas, carteles y animales. Cada una empieza con COSA columna,fila. En los textos, la barra | pasa de pantalla.', '']
    for (x, y), lineas in cosas: s += ['COSA %d,%d' % (x, y)] + lineas + ['']
    if mirar: s += ['MIRAR', '// Lo que se dice al mirar una zona con Hablar · Ver: columna,fila-columna,fila [letras]: texto | otra pantalla'] + list(mirar) + ['']
    open(MP + mid + '.txt', 'w', encoding='utf-8').write('\n'.join(s))
def npc(sprite, pid, nombre, texto, extra=()): return ['tipo: npc', 'sprite: personas/' + sprite, 'id: ' + pid, 'nombre: ' + nombre] + list(extra) + ['texto: ' + texto]
def inv(texto): return ['tipo: invisible', 'texto: ' + texto]

# ---- Las casas de la Plaza de los Vecinos
SALA = ['xxxxxxxxxxxx', 'xLLLsssssCCx', 'xssssssssssx', 'xssMMssssssx', 'xssssssssssx', 'xsssssss=Msx', 'xsssssssssCx', 'xssssssssssx', 'xxxxxaaxxxxx']
CASAS = {
 'casa_campeon': ('Casa del campeón', 'CASA DEL CAMPEÓN', 'La casa del jardín vallado: aquí se descansa y se curan las alimañas.',
    npc('posadera', 'casera_campeon', 'la Engracia', 'La Engracia: Esta es la casa del campeón. O sea, la tuya, cada vez que vuelvas del campo. | Siéntate, que yo me ocupo de las alimañas.',
        ['guion: curar', 'texto_despues: La Engracia: Como nuevas. Y tú, come algo antes de salir, que estás en los huesos.']),
    ['Una cama hecha con la colcha de ganchillo. Da gusto verla.', 'Una estantería con copas. Están todas por ganar: tienen el hueco del nombre en blanco.']),
 'casa_tono': ('Casa de Toño', 'CASA DE TOÑO', 'Toño, tu amigo: carreras.',
    npc('corredor', 'tono_amigo', 'Toño', 'Toño: ¡Chacho! ¿A que no me ganas de aquí a la fuente? | Para correr, lo primero son las zapatillas. Sin ellas ni lo intentes. | Y el truco: se aprieta en lo llano. En las calles estrechas del casco, despacito, que te comes una maceta.'),
    ['Unas zapatillas viejas colgadas de un clavo. Tienen más kilómetros que el autobús.', 'Un cronómetro parado en 9,99. Toño dice que es su marca. Nadie estaba delante.']),
 'casa_pilar': ('Casa de la maestra Pilar', 'CASA DE LA MAESTRA PILAR', 'La maestra Pilar: cómo se usa el Cuaderno de campo.',
    npc('profesora', 'maestra_pilar', 'la maestra Pilar', 'Maestra Pilar: El Cuaderno no es para llevarlo: es para mirarlo. | Alimaña que ves, alimaña que queda apuntada. La que coges, con su ficha entera. | Antes de meterte en una hierba, mira qué te falta por apuntar. Así no das palos de ciego.'),
    ['Cuadernos de campo de hace treinta años, con hojas secas entre las páginas.', 'Una pizarra: «Hoy: las aves del río. Mañana: lo mismo, que no os lo sabéis».']),
 'casa_anselmo': ('Casa del señor Anselmo', 'CASA DEL SEÑOR ANSELMO', 'El señor Anselmo, pescador: historias del Guadiana.',
    npc('pescador', 'anselmo_pescador', 'el señor Anselmo', 'Señor Anselmo: El Guadiana pasa por Mérida, pasa por Badajoz y luego hace de raya con Portugal hasta llegar al mar. | Los romanos lo llamaban Anas. Los moros le pusieron delante «wadi», que es río. Así que «río Guadiana» es decir río dos veces. | Cuentan que allá arriba, en La Mancha, se esconde bajo tierra y vuelve a salir. Yo de aquí no lo he visto esconderse nunca.'),
    ['Cañas de pescar apoyadas en la pared, de la más larga a la más corta, como una familia.', 'Una foto del señor Anselmo con un barbo enorme. El barbo sale movido.']),
 'casa_matilde': ('Casa de doña Matilde', 'CASA DE DOÑA MATILDE, COSTURERA', 'Doña Matilde, costurera: te arregla la ropa.',
    npc('senora_migas', 'matilde_costurera', 'doña Matilde', 'Doña Matilde: Trae acá esa manga, criatura, que vienes del campo hecho un cristo. | Puntada corta y nudo doble. Lo que yo coso no lo descose ni un jabalí. | Ya está. Y la próxima vez, por la vereda, no por las zarzas.'),
    ['Una máquina de coser de pedal, negra, con letras doradas ya borradas.', 'Carretes de hilo ordenados por colores. Falta el verde: se gasta el primero.']),
 'casa_gomez': ('Casa de la familia Gómez', 'CASA DE LOS GÓMEZ', 'La familia Gómez: han perdido al gato.',
    npc('madre', 'senora_gomez', 'la señora Gómez', 'Señora Gómez: ¡Ay! ¿No habrás visto un gato pardo con una oreja mellada? Se llama Garbanzo. | Lleva dos días sin venir. Le tira el carrizal del río y las tapias de las huertas. | Un gato asustado no se persigue: te sientas, esperas y viene él. Eso lo sabe cualquiera que haya tenido uno.'),
    ['Un platito de leche en el suelo, sin tocar.', 'Un cojín lleno de pelos pardos. Nadie se ha atrevido a sacudirlo.']),
 'casa_rocio': ('Casa de Rocío', 'CASA DE ROCÍO', 'Rocío, tu amiga: cuida pájaros heridos.',
    npc('guia', 'rocio_amiga', 'Rocío', 'Rocío: Chist, despacito, que tengo un vencejo en la caja. | Un vencejo caído no sabe levantar el vuelo desde el suelo: hay que subirlo en la mano bien alto y dejar que se eche él. | Y ni pan ni leche, que les sienta fatal. Si encuentras un pájaro herido: caja con agujeros, oscuro, tranquilo, y a avisar a quien sabe.'),
    ['Una caja de zapatos con agujeros. Dentro, algo pequeño respira deprisa.', 'Una lista en la pared: «Vencejo: suelto el martes. Gorrión: suelto el jueves. Cigüeño: ese no cabe».']),
}
for mid, (nombre, rotulo, nota, persona, cosas) in CASAS.items():
    fx, fy, _ = FR[mid]
    escribe(mid, 'Plaza de los Vecinos (plano A11): ' + nota, nombre, rotulo, SALA, ['5,8 -> badajoz %d,%d abajo' % (fx, fy), '6,8 -> badajoz %d,%d abajo' % (fx, fy)],
            [((6, 3), persona), ((3, 1), inv(cosas[0])), ((9, 5), inv(cosas[1]))])

# ---- La Alimaña Inglesa: cinco plantas
C = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
if 'ǩ' not in C:   # «ǥ» ya era otra cosa en el juego: el estante de cosas de Extremadura va con «ǩ»
    C['ǩ'] = {'sprite': 'casillas/estante_extremadura', 'solido': True, 'base': 'ǡ', 'color': C['Ǣ']['color'], 'nombre': 'estante extremadura (sobre suelo tienda)'}
    json.dump(C, open(os.path.join(RAIZ, 'datos', 'casillas.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent='\t')
T = json.load(open(os.path.join(RAIZ, 'datos', 'tienda.json'), encoding='utf-8'))
T['surtido_alimana_plantas'] = ['unguento']
T['textos_alimana_plantas'] = {'entrar': 'La señá Juana: Primera planta, bayas y plantas. De lo que da el campo, el ungüento: romero, árnica y mucha paciencia.', 'compra': 'La señá Juana: Ahí lo llevas. Se da desde la Mochila.', 'otra': 'La señá Juana: Otro.', 'sin_dinero': 'La señá Juana: No te llega, hijo. Las bayas del campo son gratis: aquí no.', 'salir': 'La señá Juana: Con Dios. Y no pises el tomillo.'}
T['surtido_alimana_caldos'] = ['caldo']
T['textos_alimana_caldos'] = {'entrar': 'Camarera: Cuarta planta, caldos y cafetería. El caldo de la abuela levanta a una alimaña caída. El café, a ti.', 'compra': 'Camarera: Marchando. Se da desde la Mochila.', 'otra': 'Camarera: Otro caldo.', 'sin_dinero': 'Camarera: Con eso no te llega. Las vistas sí son gratis.', 'salir': 'Camarera: Hasta otra. Mira la Alcazaba antes de irte.'}
T['textos_alimana_redes'] = dict(T['textos_alimana_redes'], entrar='Dependiente: Planta baja, objetos. Redes de esparto, redes finas y cuerda de huida. Lo demás del escaparate está por llegar.',
                                 compra_cuerda_huida='Dependiente: Cuerda de huida. Para cuando la cueva se pone seria.',
                                 sin_dinero='Dependiente: Con eso no le llega. Arriba, en la cafetería, las vistas son gratis.')
json.dump(T, open(os.path.join(RAIZ, 'datos', 'tienda.json'), 'w', encoding='utf-8'), ensure_ascii=False, indent='\t')

PL = json.load(open(A + 'alimana_plantas_2026-12-14.json', encoding='utf-8'))
IDS = ['alimana_inglesa', 'alimana_inglesa_1', 'alimana_inglesa_2', 'alimana_inglesa_3', 'alimana_inglesa_4']
NOMBRES = ['planta baja', '1.ª planta', '2.ª planta', '3.ª planta', '4.ª planta']
ROT = ['OBJETOS', 'BAYAS Y PLANTAS', 'ATAQUES', 'COSAS DE EXTREMADURA', 'CALDOS Y CAFETERÍA']
QUIEN = [  # quien despacha (delante del mostrador) y la clientela, por planta
 [npc('ayudante', 'dependiente_redes', 'el dependiente de los objetos', '', ['guion: tienda', 'puesto: alimana_redes'])[:-1],
  npc('guia', 'senorita_informacion', 'la de información', 'Información: Bienvenido a La Alimaña Inglesa. Planta baja, objetos. Primera, bayas y plantas. Segunda, ataques. | Tercera, cosas de Extremadura. Y arriba del todo, caldos y cafetería, con vistas a la Alcazaba. | La escalera mecánica: por la izquierda se sube y por la derecha se baja. El ascensor va directo arriba.'),
  npc('nino', 'a11_nino_pb', 'un niño', 'Niño: He subido y bajado la escalera mecánica cuatro veces. Mi madre cree que estoy mirando redes.'),
  npc('abuelo', 'a11_abuelo_pb', 'un abuelo', 'Abuelo: Antes esto eran huertas. Ahora son cinco plantas. Yo vengo por el aire acondicionado.')],
 [npc('frutera', 'jardinera_inglesa', 'la señá Juana', '', ['guion: tienda', 'puesto: alimana_plantas'])[:-1],
  npc('senora_migas', 'a11_clienta_1', 'una señora', 'Señora: Poleo para la barriga y tomillo para el catarro. Mi abuela no tuvo otra botica y llegó a los noventa.'),
  npc('mozo', 'cliente_semillas', 'el Benito', 'El Benito: Vengo por pimiento para pimentón. Me han dicho que eso es de La Vera y que aquí me conforme con tomate. | Pues tomate.')],
 [npc('profesora', 'eusebia_ataques', 'doña Eusebia', 'Doña Eusebia: Segunda planta, ataques. Aquí se venderán cuadernillos: la alimaña estudia uno y lo aprende. | Todavía están en la imprenta. Esto se estudia, no se improvisa. Vuelve otro día.'),
  npc('mozo', 'a11_mozo_2', 'un mozo', 'Mozo: Yo creía que los ataques les salían solos. Resulta que también hay que estudiar. Como en todo.'),
  npc('turista', 'a11_turista_2', 'un turista', 'Turista: En mi tierra no hay tiendas así. Tampoco hay alimañas así, la verdad.')],
 [npc('posadera', 'dependienta_extremadura', 'la dependienta', 'Dependienta: Tercera planta, cosas de Extremadura: jamón de bellota, torta del Casar, pimentón de la Vera, perrunillas… | Son para regalar. Hay recados que se arreglan mejor con una torta que con una red. | Todavía no despachamos: estamos colocando el género.'),
  npc('turista', 'a11_turista_3', 'un turista', 'Turista: Me llevo pimentón de la Vera para toda la familia. En el avión voy a oler a chorizo y me da igual.'),
  npc('abuelo', 'a11_abuelo_3', 'un abuelo', 'Abuelo: La torta del Casar se abre por arriba, como una lata, y se moja pan. El que la corta en cuñas no es de aquí.')],
 [npc('posadera', 'camarera_cafeteria', 'la camarera', '', ['guion: tienda', 'puesto: alimana_caldos'])[:-1],
  npc('abuelo', 'a11_abuelo_4', 'un abuelo', 'Abuelo: En esta mesa se entera uno de todo. Dicen que en el carrizal del río se ha visto algo grande. Dicen.'),
  npc('madre', 'a11_madre_4', 'una señora', 'Señora: Desde aquí se ve la Alcazaba entera. De cerca impone; de lejos, con un café delante, acompaña.'),
  npc('mozo', 'a11_mozo_4', 'un mozo', 'Mozo: Aceite, miel de las Villuercas y vino de pitarra. Mi padre dice que con eso y pan ya está hecha la compra.')],
]
ESTANTE = {'Ǣ': 'Estantes de objetos: redes, cuerdas y cebos. Los precios, en cartelitos escritos a mano.', 'ǣ': 'Estantes de bayas y plantas: madroños, moras, higos, manojos de poleo y de tomillo.',
           'Ǥ': 'Estantes de cuadernillos. Los lomos dicen: «planta», «agua», «fuego», «roca»… Están precintados.', 'ǩ': 'Estantes de cosas de Extremadura: cerámica, pimentón en lata y dulces de convento.',
           'Ǧ': 'Estantes de botellas: aceite, miel y vino de la Ribera del Guadiana.'}
for k, p in enumerate(PL):
    filas = [list(f.replace('ǥ', 'ǩ')) for f in p['mapa']]
    assert len(filas) == 12 and all(len(f) == 20 for f in filas)
    salidas = []; mirar = []
    if k == 0:
        fx, fy, _ = FR['alimana_inglesa']
        salidas += ['%d,11 -> badajoz %d,%d abajo' % (x, fx + (1 if x >= 10 else 0), fy) for x in (8, 9, 10, 11)]
    else:
        for x in (8, 9, 10, 11): filas[11][x] = 'ǡ'              # el felpudo solo está en la planta de la calle
    # La escalera y el ascensor son dibujos: se toman pisando el felpudo que tienen delante.
    if k < 4: filas[5][1] = 'ǭ'; salidas.append('1,5 -> %s 1,6 abajo' % IDS[k + 1]); mirar.append('1,5: Por aquí se sube en la escalera mecánica.')
    if k > 0: filas[5][2] = 'ǭ'; salidas.append('2,5 -> %s 2,6 abajo' % IDS[k - 1]); mirar.append('2,5: Por aquí se baja en la escalera mecánica.')
    dest = IDS[4] if k == 0 else IDS[0]
    for x in (3, 4): filas[3][x] = 'ǭ'; salidas.append('%d,3 -> %s 3,4 abajo' % (x, dest))
    mirar.append('3,3-4,3: El ascensor. %s' % ('Sube directo a la cafetería de la cuarta planta.' if k == 0 else 'Baja directo a la planta de la calle.'))
    letras = {c for f in filas for c in f}
    for c, txt in ESTANTE.items():
        if c in letras: mirar.append('0,0-19,11 %s: %s' % (c, txt))
    cosas = []
    libres = lambda x, y: filas[y][x] == 'ǡ' and (x, y) not in {q for q, _ in cosas} and (x, y) not in [(1, 6), (2, 6), (3, 4), (4, 4), (0, 5), (0, 6), (9, 10), (10, 10)] and x >= 5
    gente = [c for c in p['cosas'] if c[2].startswith('personas/')]
    for c in p['cosas']:
        if c[2].startswith('casillas/'):
            base = c[2].split('/')[1]
            txt = {'escalera_mecanica': 'La escalera mecánica. Por la izquierda se sube; por la derecha se baja.', 'ascensor': 'El ascensor.', 'ventanal_alcazaba': 'Por el ventanal se ve la Alcazaba, con la torre de Espantaperros asomando por encima de la muralla.'}[base]
            cosas.append(((c[0], c[1]), ['tipo: cosa', 'sprite: ' + c[2], 'texto: ' + txt, 'ancla: esquina', 'adorno: si']))
    for i, bloque in enumerate(QUIEN[k]):
        x, y = (16, 5) if i == 0 else (gente[i][0], gente[i][1]) if i < len(gente) else (12, 9)
        if i > 0 and not libres(x, y): x, y = next((a, b) for b in range(6, 11) for a in range(5, 16) if libres(a, b))
        assert filas[y][x] == 'ǡ', (k, i, x, y)
        cosas.append(((x, y), bloque))
    escribe(IDS[k], 'La Alimaña Inglesa (parodia inventada, sin logo), plano A11 del 14-12: %s, %s. Escalera mecánica: el felpudo de 1,5 sube y el de 2,5 baja. Ascensor: felpudos de 3-4,3.' % (NOMBRES[k], ROT[k].lower()),
            'La Alimaña Inglesa · ' + NOMBRES[k], 'LA ALIMAÑA INGLESA · ' + ROT[k], [''.join(f) for f in filas], salidas, cosas, mirar)
for viejo in ('alimana_inglesa_azotea',):
    if os.path.exists(MP + viejo + '.txt'): os.remove(MP + viejo + '.txt')

# ---- Retoques de dos casas que ya existían y cambian de sitio
def retoca(mid, cambios):
    s = open(MP + mid + '.txt', encoding='utf-8').read()
    for a, b in cambios:
        if b in s: continue
        assert a in s, (mid, a); s = s.replace(a, b)
    open(MP + mid + '.txt', 'w', encoding='utf-8').write(s)
retoca('bar_ribera', [('nombre: Bar La Ribera', 'nombre: Bar La Plaza'), ('rotulo: LA RIBERA', 'rotulo: BAR LA PLAZA'), ('al hospital, cruzando el Puente Real.', 'a la casa del jardín, aquí mismo en la plaza.')])
retoca('valdepasillas_bloque', [('rotulo: PISO DE LA TÍA REMEDIOS', 'rotulo: CASA DE LA TÍA REMEDIOS'), ('nombre: Piso de Valdepasillas', 'nombre: Casa de la tía Remedios'),
       ('Es el que peor canta y el que más come.', 'Es el que peor canta y el que más come. | Y si te da el catarro en el campo: tomillo y poleo en infusión, bien caliente. Remedios de la tía Remedios.')])
retoca('hospital', [('rotulo: HOSPITAL', 'rotulo: AMBULATORIO'), ('nombre: Hospital de Badajoz', 'nombre: Ambulatorio de San Roque')])
print('casas nuevas: %d; plantas de la Alimaña: %d' % (len(CASAS), len(PL)))
