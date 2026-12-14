# Badajoz v6, segunda entrega (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6, 14-12): un interior para cada puerta cerrada de
# MAPAS/badajoz_v6.txt. Abre la puerta en el mapa, le pone su salida y escribe MAPAS/v6_cNN.txt. Se pasa UNA vez.
# Uso: python3 herramientas/generadores/badajoz_v6_casas.py
import json, os, re, sys, glob
AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from badajoz_v6_zonas import zona
RAIZ = os.path.join(AQUI, '..', '..')
J = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))
ruta = os.path.join(RAIZ, 'MAPAS', 'badajoz_v6.txt')
t = open(ruta, encoding='utf-8').read()
cab, resto = t.split('MAPA\n', 1)
dib, cola = resto.split('FIN', 1)
lin = dib.split('\n')
enc, filas_txt = lin[:2], [l for l in lin[2:] if l]
G = [list(re.sub(r'^\d+ ', '', l)) for l in filas_txt]
ABRIR = {'ƥ': '3', 'ƈ': '4', 'ƙ': '«', 'Ƥ': 'P'}

# Planos de casa (12 x 9, se sale por 5,8 y 6,8). «n» = donde está la persona; «o» = donde va lo que se encuentra;
# «1» «2» = rincones que al mirarlos dicen algo. Lo demás, letras de interior del juego.
PLANOS = {
 'casa':    ['xxxxxxxxxxxx', 'xLL1sssssCCx', 'xssssssssssx', 'xssMMsnssssx', 'xssssssssssx', 'xsssssss=2sx', 'xossssssssCx', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'casa2':   ['xxxxxxxxxxxx', 'xCsss1LLsssx', 'xssssssssssx', 'xsssssnsMMsx', 'xssssssssssx', 'xs=ssssssssx', 'xs2ssssssosx', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'cocina':  ['xxxxxxxxxxxx', 'xLLLL1sssLLx', 'xssssssssssx', 'xsnssMMMsssx', 'xssssssssssx', 'xssssssss=sx', 'xosssssss2sx', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'bar':     ['xxxxxxxxxxxx', 'xLLLLLL1sssx', 'xsnssssssssx', 'xMMMMMMsssMx', 'xssssssssssx', 'xsMssMsss=sx', 'xsssssss2sox', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'tienda':  ['xxxxxxxxxxxx', 'xLLLsssLLLLx', 'xsssnssssssx', 'xsMMMMsssL1x', 'xssssssssssx', 'xLsssssssLsx', 'xL2ssssssLox', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'taller':  ['xxxxxxxxxxxx', 'xLL1ssMMsLLx', 'xssssssssssx', 'xsMsssnssssx', 'xsMssssssMsx', 'xsssssss2Msx', 'xossssssss=x', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'piso':    ['xxxxxxxxxxxx', 'xCsxLL1sssCx', 'xssxsssssssx', 'xssxsMMsnssx', 'xssssssssssx', 'xxxxsssss=sx', 'xo2ssssssssx', 'xssssssssssx', 'xxxxxaaxxxxx'],
 'patio':   ['xxxxxxxxxxxx', 'xscs1sssscsx', 'xssssssssssx', 'xssss=sssssx', 'xscsssnsscsx', 'xssssssssssx', 'xo=sssss2ssx', 'xssssssssssx', 'xxxxxaaxxxxx'],
}
# Cada casa: (barrio, plano, nombre del sitio, dibujo, nombre de quien vive, lo que dice, extra, rincón 1, rincón 2)
# extra: None · 'curar:<texto después>' · 'objeto:<id>:<n>:<texto al cogerlo>' · 'tienda:<puesto>'
C = 'casco'; R = 'san_roque'; V = 'valdepasillas'; W = 'vivero'
CASAS = [
 (C, 'bar', 'Taberna de la Puerta', 'vecino', 'el Froilán', 'Froilán: Bienvenido a la taberna. Aquí se sirve vino de pitarra, migas los domingos y conversación a todas horas. | A las alimañas, agua. Que luego se ponen tontas.', None, 'Botellas sin etiqueta. El Froilán sabe cuál es cuál; los demás se fían.', 'Una mesa de dominó a medio jugar. Alguien va perdiendo y se ha ido «un momento».'),
 (C, 'casa', 'Casa de la Engracia', 'abuela_petra', 'la tía Engracia', 'Tía Engracia: ¡Ay, criatura, qué cara de cansado! Y esos bichos, igual. | Siéntate, que tengo el caldo al fuego.', 'curar:Tía Engracia: Hala, ya estáis todos para otra caminata. Y abrígate, que refresca.', 'Una foto de boda de color sepia. El novio se parece a la farola de la plaza: igual de tieso.', 'Un brasero bajo la mesa camilla. Apagado, pero la costumbre de arrimar los pies se queda.'),
 (C, 'tienda', 'Ultramarinos La Parra', 'frutera', 'la Paulina', 'Paulina: Ultramarinos La Parra, lo que no hay aquí no hace falta.', 'tienda:v6_ultramarinos', 'Latas apiladas en pirámide. Sacar la de abajo sería una mala idea.', 'Un bacalao colgado, tieso como una tabla. Huele a Cuaresma.'),
 (C, 'taller', 'Guitarrería', 'abuelo', 'el maestro Evaristo', 'Maestro Evaristo: Una guitarra son seis cuerdas y mucha paciencia. Llevo cuarenta años con las dos cosas. | En Carnaval me las devuelven todas rotas. Es mi temporada alta.', None, 'Guitarras a medio hacer, sin cuerdas. Parecen estar esperando turno para hablar.', 'Virutas de ciprés por el suelo. Huele mejor que una perfumería.'),
 (C, 'casa2', 'Casa del Ceferino', 'abuelo', 'el tío Ceferino', 'Tío Ceferino: Yo de aquí no me he movido en ochenta años. ¿Para qué? Todo lo que quiero ver pasa por delante de mi ventana. | Tú también has pasado. Dos veces.', None, 'Un sillón de orejas mirando a la ventana. Tiene la forma exacta de su dueño.', 'Un almanaque de hace seis años. «Era un año bueno», dice una nota a lápiz.'),
 (C, 'cocina', 'Casa de la Lolina', 'madre', 'la Lolina', 'Lolina: Pasa, pasa, pero no pises lo fregado. | … | Lo has pisado.', 'objeto:unguento:1:En la alacena, junto al aceite, hay un tarro de ungüento. «Llévatelo», dice la Lolina, «que a mí me sobra».', 'Una olla tapada haciendo «chup, chup». Cocido, seguro.', 'Un paño de cocina bordado: «Donde se come, no se discute».'),
 (C, 'taller', 'Zapatería de viejo', 'vecino', 'el Ildefonso', 'Ildefonso: Zapatero remendón, para servirte. Esas botas tuyas han andado lo suyo: se les nota el campo. | Cuando se rindan, tráemelas. Antes no, que todavía aguantan.', None, 'Hormas de madera de todos los tamaños. Hay un pie de cada vecino del barrio.', 'Un bote de betún y un cepillo. El olor te lleva a los domingos de pequeño.'),
 (C, 'casa', 'Casa de las mellizas', 'tia_paca', 'la Pura', 'Pura: Mi hermana y yo vivimos juntas desde que nacimos. Ella dice que el caldo se hace con apio. Yo digo que no. | Llevamos sesenta años con la misma conversación y sin aburrirnos.', None, 'Dos mecedoras iguales. Una se mueve sola todavía: su dueña acaba de levantarse.', 'Dos tazas, dos platos, dos cucharas. Y un solo mando de la tele, que es el problema.'),
 (C, 'patio', 'Patio de los naranjos', 'senora_migas', 'la Remigia', 'Remigia: Este patio lo fregaba mi abuela, luego mi madre y ahora yo. Las columnas son más viejas que las tres juntas. | Cuentan que eran de un palacio moro. Yo solo sé que cogen mucho polvo.', None, 'Una columna de mármol con el capitel gastado. Alguien ha atado en ella la cuerda de tender.', 'Macetas de aspidistra en fila. No hay casa en Badajoz sin una.'),
 (C, 'bar', 'Casa de comidas', 'posadera', 'la Florentina', 'Florentina: Hoy hay cocido. Mañana, ropa vieja, que es el cocido de hoy. | Aquí no se tira nada, criatura.', 'curar:Florentina: Un plato caliente y como nuevos. Las alimañas también, que les he puesto un cuenco.', 'Un mostrador de cinc con una jarra de agua fresca. Las gotas le resbalan por fuera.', 'El menú escrito con tiza: «Lo que hay». Debajo, más pequeño: «Y está bueno».'),
 (C, 'casa2', 'Casa del practicante', 'vecino', 'don Anselmo, el practicante', 'Don Anselmo: Fui practicante cuarenta años. He puesto inyecciones a medio Badajoz. | Todavía hay quien cruza de acera al verme.', 'objeto:unguento:2:Don Anselmo abre un cajón: «Ungüento del bueno, del de antes. Para tus alimañas. No escuece… mucho».', 'Un maletín de cuero negro, cerrado. Mejor así.', 'Un diploma enmarcado, amarillo por los bordes.'),
 (C, 'casa', 'Casa de la murga', 'mozo', 'el Chispa', 'Chispa: ¡Chsss! Estamos ensayando la murga para Carnaval. La letra es secreta. | Va de un alcalde, de una rotonda y de un pavo real. No puedo decir más.', None, 'Un bombo y unos platillos. Y un disfraz de pavo real a medio coser.', 'Una libreta con rimas tachadas. «Rotonda» no rima con casi nada.'),
 (C, 'cocina', 'Casa de la Visitación', 'abuela_petra', 'la tía Visitación', 'Tía Visitación: Estoy haciendo perrunillas. No se tocan hasta que se enfríen. | … | Bueno, una. Pero no se lo digas a nadie.', None, 'Una bandeja de perrunillas recién hechas. Huelen a manteca y a canela.', 'Una orza de barro con la tapa atada. Lo que hay dentro es para Navidad.'),
 (C, 'tienda', 'Espartería del casco', 'vecino', 'el Braulio', 'Braulio: Esparto del bueno, trenzado a mano. Redes, serones y lo que haga falta.', 'tienda:v6_esparteria', 'Rollos de soga de todos los gruesos. Huele a campo seco.', 'Un serón enorme colgado del techo. Cabrías dentro, pero no lo pruebes.'),
 (C, 'piso', 'Piso de estudiantes', 'mozo', 'el Rober', 'Rober: Somos cuatro en el piso y un solo flexo. Estudiamos por turnos. | A mí me toca de tres a cinco de la mañana. Por eso tengo esta cara.', None, 'Una torre de apuntes subrayados en cuatro colores. Ya no se lee lo de debajo.', 'Una nevera con una nota: «El yogur es de Marta. Se sabrá quién ha sido».'),
 (C, 'casa2', 'Casa del relojero', 'abuelo', 'el Segismundo', 'Segismundo: Arreglo relojes. Tengo treinta en casa y cada uno da una hora. | Así siempre acierto con alguno.', None, 'Un reloj de pared con el péndulo parado. Marca las cinco. Siempre son las cinco.', 'Una lupa, unas pinzas y un muelle diminuto que no hay que tocar.'),
 (C, 'casa', 'Casa de la costurera', 'madre', 'la Rosalía', 'Rosalía: Coso para toda la calle. Bajos, cremalleras y disfraces de Carnaval. | Este año me han pedido doce de cigüeña. No sé qué van a hacer doce cigüeñas juntas.', None, 'Una máquina de coser de pedal, negra y dorada. Funciona mejor que las nuevas.', 'Un acerico lleno de alfileres. Parece un erizo chico.'),
 (C, 'patio', 'Corral de vecinos', 'tia_paca', 'la Tomasa del corral', 'Tomasa: En este corral vivimos seis familias y hay un solo pozo. Nos llevamos bien. | Menos los lunes, que es día de colada.', None, 'Ropa tendida de lado a lado. Hay que agacharse para pasar.', 'Un pozo con su carrillo. El agua está fresca hasta en agosto.'),
 (C, 'casa', 'Casa del sereno', 'vecino', 'el Nicanor', 'Nicanor: Mi padre fue el último sereno de Badajoz. Tenía las llaves de todos los portales. | Yo solo tengo las mías, y las pierdo.', None, 'Un manojo de llaves antiguas colgado de un clavo. Ya no abren nada.', 'Un chuzo y un farol en un rincón. Recuerdos de familia.'),
 (C, 'cocina', 'Casa de la Sole', 'senora_migas', 'la Sole', 'Sole: ¿Tú eres el de las alimañas? Pues mira si me quitas la salamanquesa de la cocina. | … | No, déjala. Se come los mosquitos. Le he cogido cariño.', None, 'En lo alto de la pared, una salamanquesa quieta. Os miráis. Ninguno se mueve.', 'Una ristra de ajos y otra de pimientos secos. La despensa de toda la vida.'),
 (C, 'taller', 'Alfarería', 'vecino', 'el Policarpo', 'Policarpo: Hago tinajas, cántaros y botijos. El botijo es el invento más listo que hay: agua fresca sin enchufe. | Las tinajas de la calle son mías. Las rotas, no.', None, 'Un torno de alfarero con barro fresco. Dan ganas de meter las manos.', 'Botijos puestos a secar. Uno tiene dos pitorros: «Encargo», dice el Policarpo.'),
 (C, 'casa2', 'Casa de doña Amparo', 'profesora', 'doña Amparo', 'Doña Amparo: He sido maestra de medio barrio. Al alcalde le enseñé yo a dividir. | No se le da bien todavía.', None, 'Un mapa de Extremadura de hule, con el Guadiana y el Tajo en azul. Has pisado ya un buen trozo.', 'Cuadernos antiguos, forrados de papel de estraza. Buena letra, toda.'),
 (C, 'casa', 'Casa del cartero', 'mozo', 'el Germán', 'Germán: Soy el cartero. Me sé todos los portales, todos los perros y todos los motes. | Si buscas a alguien en Badajoz, pregúntame. Si es para cobrarle, no sé nada.', 'objeto:red:2:Germán rebusca en la cartera: «Este paquete lleva un año sin dueño. Dos redes de esparto. Para ti, que les vas a dar uso».', 'Una cartera de cuero colgada de la silla. Pesa lo suyo.', 'Una bicicleta apoyada en el pasillo. Dentro de casa, sí: fuera se la quitan.'),
 (C, 'bar', 'Bodega del Pilar', 'vecino', 'el Antolín', 'Antolín: Esta bodega está pegada a la muralla. Cuentan que detrás de esa pared hay un pasadizo que sale al río. | Yo no la pico por si acaso es verdad y se me escapa el fresco.', None, 'Tinajas enormes, de las de vino. Dentro cabría un hombre de pie.', 'Una pared de piedra fría y húmeda. Es la muralla misma.'),
 (C, 'casa', 'Casa de la Milagros', 'abuela_petra', 'la tía Milagros', 'Tía Milagros: Tengo seis nietos y ninguno viene a verme. Bueno, vienen los domingos. | Bueno, y los jueves. Pero hoy no ha venido ninguno.', 'curar:Tía Milagros: Ea, caldo para todos. Y ahora os quedáis un rato, que no tenéis prisa.', 'Seis fotos de primera comunión en fila. Todos con la misma cara de susto.', 'Una caja de galletas de lata. Dentro hay hilos y botones, como en todas.'),
 (C, 'casa2', 'Casa del pescador', 'pescador', 'el Salmonete', 'Salmonete: Me llaman Salmonete y soy pescador. No es broma, es el mote. | En el Guadiana hay barbos como mi brazo. El que diga que exagero, que venga conmigo a las seis.', None, 'Cañas apoyadas en la pared, de la más corta a la más larga.', 'Un barbo disecado sobre una tabla. La placa dice: «Casi».'),
 (C, 'cocina', 'Horno de la calle', 'posadera', 'la Petronila', 'Petronila: Aquí se ha cocido el pan de esta calle desde antes de mi abuela. | Las vecinas traen también sus dulces a hornear. Yo cobro en dulces. No me quejo.', None, 'La boca del horno, todavía caliente. Huele a pan como para quedarse a vivir.', 'Tablas con hogazas reposando bajo un paño.'),
 (C, 'piso', 'Pensión La Giralda', 'posadera', 'la Custodia', 'Custodia: Pensión completa, agua caliente y nada de bichos en las habitaciones. | Los tuyos, si no ladran ni muerden, pueden pasar al recibidor.', 'curar:Custodia: Han descansado en el recibidor como benditos. Ya están listos.', 'Un tablero con llaves numeradas. Faltan la 3 y la 7.', 'Un libro de huéspedes. El último firmó: «Volveré por las migas».'),
 (C, 'casa', 'Casa del cabezudo', 'mozo', 'el Toñín', 'Toñín: Yo soy el que va debajo del cabezudo del alcalde. Pesa como un demonio. | Lo peor no es el peso: es que no puedo rascarme la nariz.', None, 'Una cabeza enorme de cartón piedra en un rincón. Te sonríe sin parar.', 'Botes de pintura y pinceles: el cabezudo necesita colorete nuevo cada año.'),
 (C, 'taller', 'Barbería', 'vecino', 'el Paquito', 'Paquito: Corte, afeitado y noticias. Las noticias son gratis. | A ti te hacía falta un repaso, pero con ese sombrero no se nota.', None, 'Un sillón de barbero giratorio. Das una vuelta. Solo una.', 'Un frasco de colonia de la que pica. Huele a domingo.'),
 (C, 'casa2', 'Casa de la Dolores', 'senora_migas', 'la Dolores', 'Dolores: Estoy escuchando el serial de la radio. Hoy se descubre quién es el padre. | Llevan diciéndolo desde marzo.', None, 'Una radio de madera, grande como un baúl. Dentro alguien llora, pero con música.', 'Un tapete de ganchillo encima de todo. De todo.'),
 (C, 'patio', 'Casa de las macetas', 'tia_paca', 'la Fidela', 'Fidela: Tengo ciento doce macetas. A cada una le hablo. | Las que mejor crecen son a las que les cuento los chismes.', None, 'Geranios, gitanillas y claveles. No queda un palmo de pared libre.', 'Una regadera de latón. Está llena: aquí se riega dos veces al día.'),
 (C, 'casa', 'Casa del músico', 'abuelo', 'el maestro Leandro', 'Maestro Leandro: Toqué el bombardino en la banda cincuenta años. Los domingos, en el quiosco de San Francisco. | Ahora solo toco cuando no está mi mujer.', None, 'Un bombardino abollado y brillante. Tiene más desfiles que un general.', 'Partituras amarillas en un atril. Pasodobles, casi todas.'),
 (C, 'cocina', 'Casa de la Chari', 'madre', 'la Chari', 'Chari: Tengo tres chiquininos y los tres quieren ser naturalistas desde que te han visto pasar. | Ayer me trajeron un sapo. Lo tengo en el lebrillo hasta que decidan quién lo devuelve.', None, 'Un lebrillo con agua. Dentro, un sapo con cara de resignación.', 'Dibujos pegados en la pared: un zorro, un lince y algo que puede ser una vaca.'),
 (C, 'casa2', 'Casa del guarda del parque', 'guarda_campo', 'el Venancio', 'Venancio: Soy el guarda de Castelar. Conozco a cada pavo real por su nombre. | El más chulo se llama Marqués. Si te quita el bocadillo, no es nada personal.', 'objeto:red_fina:1:Venancio te da una red: «Fina, de las buenas. En el césped alto del parque hay bichos que con la otra se te escapan».', 'Una pluma de pavo real en un jarrón. Larga como tu brazo.', 'Un silbato y una gorra de plato colgados del perchero.'),
 (C, 'casa', 'Casa de la Paca la del estanco', 'tia_paca', 'la Paca', 'Paca: Yo lo sé todo de todos. No por cotilla: es que me lo cuentan. | De ti ya sé que vienes del campo, que has subido a la Alcazaba y que no has merendado.', None, 'Un visillo descorrido lo justo. Desde aquí se ve toda la calle.', 'Una silla baja junto a la puerta. El puesto de mando.'),
 (C, 'bar', 'Churrería', 'posadera', 'la Mari Luz', 'Mari Luz: Churros y porras, recién hechos. El chocolate, espeso: si la cuchara no se tiene de pie, no vale.', 'curar:Mari Luz: Con el estómago lleno se anda mejor. Tus alimañas también han mojado.', 'Una sartén enorme de aceite. Mejor no acercarse.', 'Un cucurucho de papel de estraza, transparente de grasa. Así tiene que ser.'),
 (C, 'casa', 'Casa del sacristán', 'abuelo', 'el Wenceslao', 'Wenceslao: Soy el que toca las campanas de la Catedral. A las doce, doce. A la una, una. | El día que me equivoqué y di trece, medio Badajoz miró el reloj.', None, 'Una cuerda gruesa enrollada. Es de repuesto, por si la de la campana dice basta.', 'Un misal con las tapas gastadas y una estampa de San Juan.'),
 (C, 'casa2', 'Casa de la Trini', 'madre', 'la Trini', 'Trini: Vivo pegada a la muralla. En invierno no me entra el sol hasta las doce. | En verano tampoco, y entonces presumo.', None, 'Una ventana que da a un paño de muralla. Entre las piedras crece una higuera.', 'Un botijo en el poyete, sudando. Señal de que funciona.'),
 (C, 'taller', 'Imprenta', 'vecino', 'el Aurelio', 'Aurelio: Aquí se imprimen los programas de la feria, las esquelas y las coplas de Carnaval. | Todo con las mismas letras. Hay que saber colocarlas.', None, 'Cajas llenas de letras de plomo. La «ñ» está muy gastada.', 'Un cartel recién impreso: «Gran Concurso de Murgas». La tinta aún mancha.'),
 (C, 'casa', 'Casa del farolero', 'abuelo', 'el tío Liborio', 'Tío Liborio: Yo encendía las farolas de gas, una por una, con una caña larga. | Ahora se encienden solas. No es lo mismo: nadie les da las buenas noches.', None, 'Una caña larguísima con un gancho en la punta, colgada sobre la puerta.', 'Un farol antiguo, de cristales verdosos. Limpio como una patena.'),
 (C, 'cocina', 'Casa de la Josefa', 'abuela_petra', 'la tía Josefa', 'Tía Josefa: Cuando la riada yo era chica. El agua subió hasta ese clavo. | Mi madre nos sacó por el tejado. Desde entonces, cuando llueve fuerte, duermo vestida.', None, 'Un clavo en la pared, alto. Debajo, una raya a lápiz y una fecha.', 'Una estampa y una vela apagada. «Por si acaso», dice la Josefa.'),
 (C, 'casa', 'Cuerpo de guardia del fuerte', 'guarda', 'el guarda del fuerte', 'Guarda: Esto fue el cuerpo de guardia de San Cristóbal. Aquí dormían los soldados que vigilaban el puente. | Ahora vigilo yo. Lo más peligroso que he visto es una cabra en la muralla.', None, 'Una tronera estrecha. Por ella se ve el Puente de Palmas entero.', 'Un plano del fuerte con forma de estrella de cuatro puntas.'),
 # San Roque
 (R, 'casa', 'Casa de la Antoñita', 'abuela_petra', 'la tía Antoñita', 'Tía Antoñita: En San Roque, cuando alguien guisa, comen tres casas. | Hoy guiso yo. Siéntate.', 'curar:Tía Antoñita: Barriga llena, corazón contento. Los bichos, igual.', 'Un puchero de barro grande como un barreño.', 'Un banquito bajo. Es para los nietos, pero te lo ofrecen.'),
 (R, 'bar', 'Bar de la plaza', 'vecino', 'el Sixto', 'Sixto: Aquí se juega al dominó. Las reglas: no se habla, no se canta la jugada y el que pierde paga. | La cuarta regla es que no hay cuarta regla.', None, 'Fichas de dominó boca abajo. Alguien ha marcado el seis doble con una muesca.', 'Un trofeo de latón: «Campeón de San Roque». Lleva ahí desde antes del bar.'),
 (R, 'casa2', 'Casa del hortelano', 'hortelano', 'el Eulogio', 'Eulogio: Mi huerta está pasado el Rivillas. Tomates como puños. | El secreto es el agua del arroyo y hablarles poco: los tomates son tímidos.', 'objeto:caldo:1:Eulogio señala una fiambrera: «Caldo de mi mujer, con verdura de la huerta. Llévatelo, que resucita a un muerto».', 'Una cesta de tomates recién cogidos. Huelen a mata.', 'Una azada con el mango pulido de tanto uso.'),
 (R, 'cocina', 'Casa de la Benita', 'senora_migas', 'la Casilda', 'Casilda: Cuando la riada, el Rivillas se nos metió en casa sin llamar. | Lo perdimos todo menos las ganas. Aquí seguimos.', None, 'Una marca oscura en la pared, a la altura del pecho. Hasta ahí llegó el agua.', 'Una foto de la calle llena de barro y de vecinos con escobas.'),
 (R, 'casa', 'Casa del Chato', 'mozo', 'el Chato', 'Chato: Juego en el equipo del barrio. De portero. | El año pasado me metieron cuarenta goles. Pero paré un penalti, y de eso es de lo que se habla.', None, 'Unos guantes de portero remendados con esparadrapo.', 'Un balón pelado de tanto asfalto.'),
 (R, 'patio', 'Corralón de San Roque', 'tia_paca', 'la Nati', 'Nati: En el corralón criamos gallinas, tres familias a medias. | Los huevos se reparten bien. El gallo es de todos y canta para todos, a las cinco.', None, 'Un ponedero con paja. Hay un huevo todavía caliente.', 'Un gallo en lo alto de la tapia. Te mira como a un forastero.'),
 (R, 'casa2', 'Casa de la Pepa', 'madre', 'la Pepa', 'Pepa: Trabajo en una de las torres de Santa Marina, limpiando. Subo en ascensor y bajo andando, por ver quién vive. | Hay más macetas en mi patio que en todas esas torres juntas.', None, 'Un cubo, una fregona y un mandil colgado. Uniforme de faena.', 'Una maceta de hierbabuena en el alféizar.'),
 (R, 'taller', 'Carpintería', 'vecino', 'el Serafín', 'Serafín: Puertas, ventanas y ataúdes. De lo último no hay prisa, que nadie viene a reclamar. | Las puertas de esta calle son todas mías. Por eso cierran bien.', None, 'Un banco de carpintero lleno de serrín. Huele a pino.', 'Una puerta a medio hacer, apoyada en la pared. Aún no sabe de quién será.'),
 (R, 'casa', 'Casa del Ricardo', 'abuelo', 'el tío Ricardo', 'Tío Ricardo: Cuentan que el arroyo se llevó una vez un puente entero y lo dejó de pie en una huerta. | Yo lo conté tantas veces que ya no sé si lo vi.', None, 'Una garrota colgada del respaldo de la silla.', 'Una boina en el perchero. Hay otra igual en su cabeza.'),
 (R, 'cocina', 'Casa de la Isabelita', 'madre', 'la Isabelita', 'Isabelita: Hago dulces para las bodas del barrio. Para la de la Reme llevo ya doscientas flores de sartén. | Si se rompe alguna, me la como. Se rompen muchas.', 'objeto:caldo:1:«Toma», dice la Isabelita, «que con dulces solo no se anda». Te da una fiambrera de caldo.', 'Bandejas de flores de sartén, doradas, con su azúcar.', 'Un molde de hierro con forma de flor, negro de tanto aceite.'),
 (R, 'casa2', 'Casa del Tinín', 'pescador', 'el Tinín', 'Tinín: Yo pesco en el Rivillas. Se ríen de mí porque no hay más que ranas. | Pues a mí las ranas me hacen compañía, y no hay que limpiarlas.', None, 'Una caña cortita, de niño. «Para el arroyo sobra», dice.', 'Un bote de lombrices. Mejor no abrirlo.'),
 (R, 'casa', 'Casa de la Reme', 'madre', 'la Reme', 'Reme: ¡Que me caso el sábado! Media ciudad lo sabe ya, y la otra media está invitada. | Tú también, si traes a los bichos peinados.', None, 'Un vestido blanco colgado de la lámpara, para que no se arrugue.', 'Una lista de invitados larguísima. Hay nombres tachados y vueltos a poner.'),
 (R, 'piso', 'Casa de los primos', 'nino', 'la Vero', 'Vero: Somos siete primos y dormimos en dos camas. Yo me pido siempre el lado de la pared. | Cuando vengas otro día te enseño mi colección de chapas.', None, 'Una caja de zapatos llena de chapas. Están ordenadas por colores.', 'Dos camas juntas con una sola manta enorme.'),
 (R, 'casa', 'Casa del tío Blas', 'abuelo', 'el tío Blas', 'Tío Blas: Aquí donde me ves, he sido pastor, albañil y acomodador de cine. | Lo que más me gustó fue lo del cine. Las ovejas no aplaudían.', None, 'Una linterna de acomodador, de las largas.', 'Un cayado en el rincón. Ya solo guarda la puerta.'),
 # Valdepasillas
 (V, 'casa', 'Casa de la parra', 'senora_migas', 'la Agustina', 'Agustina: La parra de la puerta la plantó mi padre. Da uvas para todo el barrio y avispas para todo el verano. | Coge un racimo al salir. Con cuidado.', None, 'Un cesto de uvas. Dulces y con pepitas, como tienen que ser.', 'Unas tijeras de podar colgadas junto a la puerta.'),
 (V, 'cocina', 'Casa de la Montaña', 'abuela_petra', 'la tía Montaña', 'Tía Montaña: Me pusieron Montaña por la Virgen de Cáceres, y aquí en el llano me tienes. | Entra, que esos animalitos tuyos vienen con la lengua fuera.', 'curar:Tía Montaña: Ya están. Les he dado sopas de ajo, que eso levanta a cualquiera.', 'Una cazuela de sopas de ajo. Huele a pimentón de La Vera.', 'Una estampa de la Virgen de la Montaña, con su vela.'),
 (V, 'casa2', 'Casa del taxista', 'vecino', 'el Faustino', 'Faustino: Soy taxista. Me conozco todas las rotondas de Badajoz. Hay más rotondas que calles. | Mi récord son siete vueltas a la misma con un cliente que no se decidía.', None, 'Las llaves del taxi y un ambientador de pino.', 'Un plano de Badajoz lleno de círculos rojos. Son las rotondas.'),
 (V, 'casa', 'Casa de la peña', 'mozo', 'el Juanma', 'Juanma: Los domingos vamos al estadio, llueva o truene. Blanquinegros hasta la muerte. | Este año subimos. Lo digo todos los años, y algún año acertaré.', None, 'Una bufanda blanca y negra clavada en la pared como un cuadro.', 'Una radio vieja: para oír el partido cuando no hay entradas.'),
 (V, 'piso', 'Casa de la enfermera', 'madre', 'la Maite', 'Maite: Soy enfermera en el hospital, al otro lado del río. Turno de noche. | Si me ves bostezar no es por ti.', 'objeto:unguento:1:Maite te alcanza un tarro: «Ungüento. Para las alimañas, que para ti no vale. Bueno, para los rozones, sí».', 'Un uniforme blanco planchado, listo para esta noche.', 'Un despertador enorme. Y otro al lado, por si el primero falla.'),
 (V, 'cocina', 'Casa de los mellizos', 'nino', 'el Saúl', 'Saúl: Mi hermano y yo tenemos una caja con bichos bola. Los soltamos todas las noches y los volvemos a coger por la mañana. | Mamá no lo sabe. Los bichos bola, sí.', None, 'Una caja de zapatos con agujeros en la tapa. Dentro se mueve algo, despacito.', 'Dos mochilas iguales con dos nombres distintos.'),
 (V, 'casa2', 'Casa del jardinero', 'hortelano', 'el Isidro', 'Isidro: Yo cuido los parques del barrio. El césped alto lo dejo a propósito en un rincón: ahí crían los bichos. | Los vecinos protestan. Los erizos me dan las gracias.', 'objeto:red:2:Isidro te da dos redes: «Me las encuentro enganchadas en los setos. Algún naturalista con peor puntería que tú».', 'Unas botas de agua llenas de barro seco.', 'Semillas en sobres de papel, con el nombre a lápiz.'),
 (V, 'casa', 'Casa de la Conchi', 'tia_paca', 'la Conchi', 'Conchi: Antes de salir al campo pásate por La Alimaña Inglesa, que tienen de todo. | Yo voy solo a mirar. Mirar es gratis y se echa la tarde.', None, 'Bolsas de la tienda dobladas y guardadas dentro de otra bolsa.', 'Un catálogo con las esquinas dobladas. Hay muchas esquinas dobladas.'),
 (V, 'patio', 'Patio del pozo', 'abuelo', 'el tío Valentín', 'Tío Valentín: Cuando hice esta casa, esto era campo. Venían las perdices a comer al patio. | Ahora vienen los gorriones. Algo es algo.', None, 'Un pozo tapado con una tabla. «Tiene agua», dice. «Y una rana».', 'Un banco de piedra a la sombra. El mejor sitio de la casa.'),
 (V, 'casa2', 'Casa de la profesora de música', 'profesora', 'la señorita Elvira', 'Señorita Elvira: Doy clases de piano. Ahora mismo tengo un descanso entre dos escalas. | Aprovecha el silencio. Dura poco.', None, 'Un piano de pared con un metrónomo encima. Tic, tac.', 'Una partitura con anotaciones en rojo: «¡Despacio!», tres veces.'),
 (V, 'casa', 'Casa del camionero', 'vecino', 'el Emiliano', 'Emiliano: Llevo corcho a Portugal y traigo toallas. Así toda la vida. | Lo mejor del viaje es la vuelta: desde la carretera se ve la Alcazaba y ya huele a casa.', None, 'Un termo abollado y una manta de cuadros.', 'Un mapa de carreteras desplegado. Está roto por los dobleces.'),
 (V, 'cocina', 'Casa de la Macarena', 'madre', 'la Macarena', 'Macarena: Tengo la casa llena de plantas y de gatos. Los gatos se comen las plantas. | Es un equilibrio.', None, 'Un gato dormido dentro de una maceta. La planta se ha resignado.', 'Cuencos de agua por todos los rincones.'),
 (V, 'casa', 'Casa del Tobías', 'abuelo', 'el tío Tobías', 'Tío Tobías: Por las noches oigo hozar en el parque. Los vecinos dicen que es el viento. | El viento no deja huellas de pezuña, chacho.', None, 'Unos prismáticos en el alféizar, apuntando al parque.', 'Una libreta: «Martes, 3 de la mañana: ruido. Miércoles: más ruido».'),
 # El Vivero y cabeza del puente
 (W, 'casa', 'Casa del barquero', 'pescador', 'el Gervasio del río', 'Gervasio: Antes de los puentes nuevos yo pasaba a la gente en barca. Ahora paso las tardes. | El río es el mismo. Los que tienen prisa son otros.', None, 'Un remo colgado sobre la chimenea, como una escopeta.', 'Una foto de una barca llena de gente endomingada.'),
 (W, 'cocina', 'Casa de la Carmela', 'abuela_petra', 'la tía Carmela', 'Tía Carmela: Desde mi cocina se ve la Alcazaba. Cuando se pone colorada es hora de hacer la cena. | Pasa, que algo habrá también para tus bichos.', 'curar:Tía Carmela: Listos. Han cenado mejor que tú.', 'Una ventana con la Alcazaba enmarcada, como un cuadro.', 'Una sartén de patatas a lo pobre. Poco pobre: lleva huevo.'),
 (W, 'piso', 'Piso de la residente', 'madre', 'la Nuria', 'Nuria: Soy médica residente en el hospital de aquí al lado. Llevo treinta horas despierta. | Si digo algo raro, es el café el que habla.', 'objeto:unguento:1:Nuria abre un cajón: «Me dieron esto en un congreso. Ungüento para animales. Yo solo curo personas».', 'Una cafetera italiana, todavía caliente. Es la tercera de hoy.', 'Libros gordísimos con marcapáginas de colores.'),
 (W, 'casa2', 'Casa del entrenador', 'vecino', 'el Míster', 'Míster: Entreno a los alevines. Jugaban donde estaba el campo viejo, aquí mismo. | No ganamos nunca, pero nos lo pasamos como si sí.', None, 'Una pizarra con flechas y círculos. La táctica: «Todos arriba».', 'Una red llena de balones. Ninguno está inflado del todo.'),
 (W, 'casa', 'Casa de la Feli', 'tia_paca', 'la Feli', 'Feli: Vivimos a este lado del río y decimos «voy a Badajoz» cuando cruzamos el puente. | Mi marido dice que somos de Badajoz igual. Yo digo que con mejores vistas.', None, 'Un visillo bordado con un puente. Tiene todos sus ojos.', 'Un paraguas junto a la puerta: en el puente siempre sopla.'),
 (W, 'bar', 'Bar del puente', 'posadera', 'la Rosario', 'Rosario: Aquí para todo el que cruza el puente andando. La mitad, a por agua. La otra mitad, a por otra cosa. | ¿A ti qué te pongo?', 'curar:Rosario: Agua para ti y para la tropa. Ya podéis cruzar.', 'Una pizarra: «Hoy, caldereta». Debajo: «Ayer también».', 'Un ventilador de techo que da vueltas sin muchas ganas.'),
 (W, 'casa2', 'Casa del portugués', 'abuelo', 'el señor Amândio', 'Señor Amândio: Vine de Elvas hace cincuenta años a comprar caramelos y me quedé. | Me casé con la de los caramelos.', None, 'Un gallo de barro pintado de colores, sobre la tele.', 'Una caja de caramelos de las de antes. Está llena de fotos.'),
 (W, 'cocina', 'Casa de la Presen', 'senora_migas', 'la Presen', 'Presen: Los domingos hago migas para toda la escalera. Con sus torreznos y sus uvas. | El que diga que las migas llevan chocolate, que no pase de la puerta.', None, 'Una sartén de migas de un metro de ancha. No cabe en el fuego: se le da vueltas.', 'Un cuenco de uvas, para acompañar.'),
 (W, 'casa', 'Casa del anillador', 'anillador', 'el Abundio', 'Abundio: Anillo pájaros en la ribera. A cada uno le pongo su anilla con un número, y luego lo suelto. | Uno volvió a los tres años desde África. No trajo nada.', 'objeto:red_fina:1:Abundio te da una red: «Fina, de anillar. Con esta no se hace daño a nadie. Úsala bien».', 'Anillas de metal diminutas, ensartadas en un alambre.', 'Un cuaderno de campo con dibujos de martinetes y garzas.'),
 (W, 'piso', 'Piso del conductor', 'vecino', 'el Evelio', 'Evelio: Conduzco el autobús de la línea del puente. El horario lo llevo en la cabeza. | Por eso no coincide con el de la parada.', None, 'Una gorra de conductor y un taco de billetes.', 'Un reloj de pulsera parado. «El bueno lo tengo en el autobús».'),
]
PUESTOS = {
 'v6_ultramarinos': (['unguento', 'caldo'], {'entrar': 'Paulina: Ultramarinos La Parra. Ungüento del de siempre y caldo de la casa. ¿Qué te pongo?', 'compra': 'Paulina: Apuntado. Bueno, cobrado, que aquí ya no se fía.', 'otra': 'Paulina: ¿Algo más?', 'sin_dinero': 'Paulina: No te llega, hijo. Vuelve cuando vendas algo.', 'salir': 'Paulina: Con Dios. Y cierra, que se escapa el fresco.'}),
 'v6_esparteria': (['red', 'red_fina'], {'entrar': 'Braulio: Redes de esparto y redes finas. Las hago yo. ¿Cuántas?', 'compra': 'Braulio: Ahí va. Trenzada esta misma semana.', 'otra': 'Braulio: ¿Otra?', 'sin_dinero': 'Braulio: Con eso no te llega ni para la soga.', 'salir': 'Braulio: Que se te dé bien. Y no las tires al río.'}),
}

# ---- puertas
cosas_pos = {(int(a), int(b)) for a, b in re.findall(r'^COSA (\d+),(\d+)', cola, flags=re.M)}
def solida(x, y): return not (0 <= x < 100 and 0 <= y < 130) or J.get(G[y][x], {}).get('solido', False)
puertas = [(x, y) for y in range(130) for x in range(100) if G[y][x] in ABRIR]
GRUPO = {'casco': C, 'plaza_alta': C, 'avenida': C, 'san_cristobal': C, 'alcazaba': C, 'trinidad': C, 'castelar': C, 'san_roque': R,
         'valdepasillas': V, 'bulevar': V, 'vivero': W, 'cabeza_puente': W, 'rio': W, 'ronda': W, 'universidad': W}
pend = {g: [c for c in CASAS if c[0] == g] for g in (C, R, V, W)}
fuerte = next(c for c in CASAS if c[2].startswith('Cuerpo de guardia'))
existentes = set(re.findall(r'^nombre: (.+)$', '\n'.join(open(f, encoding='utf-8').read() for f in glob.glob(os.path.join(RAIZ, 'MAPAS', '*.txt')) if not os.path.basename(f).startswith('v6_c')), flags=re.M))
salidas, movidas, sin_casa, n = [], 0, [], 0
for (x, y) in puertas:
    z = zona(x, y); g = GRUPO.get(z, C)
    if z == 'san_cristobal': casa = fuerte; pend[C].remove(fuerte) if fuerte in pend[C] else None
    else:
        lista = [c for c in pend[g] if c is not fuerte] or [c for gg in (C, V, R, W) for c in pend[gg] if c is not fuerte]
        if not lista: sin_casa.append((x, y)); continue
        casa = lista[0]
        for gg in pend: 
            if casa in pend[gg]: pend[gg].remove(casa)
    # hueco delante de la puerta
    if solida(x, y + 1):
        if G[y + 1][x] in 'ǹñļűÞþ': G[y + 1][x] = J[G[y + 1][x]].get('base', 'ǎ')
        else: sin_casa.append((x, y)); 
    if (x, y + 1) in cosas_pos:
        # la cosa de delante se corre a un lado (o se va si no hay sitio)
        m = re.search(r'^COSA %d,%d\n(?:.+\n)+' % (x, y + 1), cola, flags=re.M)
        nuevo = None
        for dx in (1, -1, 2, -2):
            q = (x + dx, y + 1)
            if not solida(*q) and q not in cosas_pos and G[y][x + dx] not in ABRIR and G[y][x + dx] not in '34«P':
                nuevo = q; break
        if nuevo: cola = cola.replace(m.group(0), m.group(0).replace('COSA %d,%d' % (x, y + 1), 'COSA %d,%d' % nuevo, 1), 1); cosas_pos.add(nuevo)
        else: cola = cola.replace(m.group(0) + '\n', '', 1) if (m.group(0) + '\n') in cola else cola.replace(m.group(0), '', 1)
        cosas_pos.discard((x, y + 1)); movidas += 1
    n += 1
    idm = 'v6_c%02d' % n
    G[y][x] = ABRIR[G[y][x]]
    salidas.append('%d,%d -> %s 5,7 arriba' % (x, y, idm))
    _, plano, sitio, dib_p, nombre, texto, extra, r1, r2 = casa
    assert nombre not in existentes, nombre
    P = [list(f) for f in PLANOS[plano]]
    pos = {}
    for yy, f in enumerate(P):
        for xx, c in enumerate(f):
            if c in 'no12': pos[c] = (xx, yy); P[yy][xx] = {'n': 's', 'o': 's', '1': 'c' if plano == 'patio' else 'L', '2': '=' if plano == 'patio' else 'M'}[c]
    o = ['// Mapa «%s». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).' % idm,
         '// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.',
         '// Badajoz de la maqueta v6: %s. Se entra desde badajoz_v6 %d,%d.' % (sitio, x, y), '',
         'nombre: ' + sitio, 'rotulo: ' + sitio.upper(), 'interior: si', 'region: badajoz', '', 'MAPA', '   0         1 ', '   012345678901']
    o += ['%02d %s' % (i, ''.join(f)) for i, f in enumerate(P)]
    o += ['FIN', '', 'SALIDAS', '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)',
          '5,8 -> badajoz_v6 %d,%d abajo' % (x, y + 1), '6,8 -> badajoz_v6 %d,%d abajo' % (x, y + 1), '', 'COSAS',
          '// Personas, carteles y animales. Cada una empieza con COSA columna,fila. En los textos, la barra | pasa de pantalla.', '',
          'COSA %d,%d' % pos['n'], 'tipo: npc', 'sprite: personas/' + dib_p, 'id: %s_vecino' % idm, 'nombre: ' + nombre]
    if extra and extra.startswith('curar:'): o += ['guion: curar', 'texto: ' + texto, 'texto_despues: ' + extra[6:]]
    elif extra and extra.startswith('tienda:'): o += ['guion: tienda', 'puesto: ' + extra[7:], 'texto: ' + texto]
    else: o += ['texto: ' + texto]
    o += ['']
    if extra and extra.startswith('objeto:'):
        _, ido, cant, txt = extra.split(':', 3)
        o += ['COSA %d,%d' % pos['o'], 'tipo: objeto', 'objeto: ' + ido, 'cantidad: ' + cant, 'bandera: %s_cogido' % idm, 'texto: ' + txt, '']
    o += ['COSA %d,%d' % pos['1'], 'tipo: invisible', 'texto: ' + r1, '', 'COSA %d,%d' % pos['2'], 'tipo: invisible', 'texto: ' + r2, '']
    open(os.path.join(RAIZ, 'MAPAS', idm + '.txt'), 'w', encoding='utf-8').write('\n'.join(o))
# volver a escribir el mapa grande
nuevas = [re.match(r'^(\d+ )', l).group(1) + ''.join(g) for l, g in zip(filas_txt, G)]
cola = cola.replace('\nCOSAS', '\n'.join(salidas) + '\n\nCOSAS', 1) if '\n\nCOSAS' not in cola else cola.replace('\n\nCOSAS', '\n' + '\n'.join(salidas) + '\n\nCOSAS', 1)
open(ruta, 'w', encoding='utf-8').write(cab + 'MAPA\n' + '\n'.join(enc + nuevas) + '\nFIN' + cola)
# tiendas y región
pt = os.path.join(RAIZ, 'datos', 'tienda.json'); T = json.load(open(pt, encoding='utf-8'))
for k, (s, tx) in PUESTOS.items(): T['surtido_' + k] = s; T['textos_' + k] = tx
json.dump(T, open(pt, 'w', encoding='utf-8'), ensure_ascii=False, indent='\t')
pr = os.path.join(RAIZ, 'datos', 'region.json'); tr = open(pr, encoding='utf-8').read()
a = '"v6_alcazaba_museo"'; assert tr.count(a) == 1
tr = tr.replace(a, a + ''.join(', "v6_c%02d"' % i for i in range(1, n + 1))); json.loads(tr); open(pr, 'w', encoding='utf-8').write(tr)
print('casas hechas: %d de %d puertas; cosas corridas de delante de una puerta: %d; sin casa: %s; fichas sin usar: %d' % (n, len(puertas), movidas, sin_casa, sum(len(v) for v in pend.values())))
