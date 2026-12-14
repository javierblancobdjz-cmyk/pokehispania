# Maqueta v6 de Badajoz (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6, 14-12): escribe MAPAS/badajoz_v6.txt a partir del material de
# Javier (herramientas/generadores/badajoz_v6/). Se pasa UNA vez; después el mapa se retoca a mano y esto ya no se usa.
# Uso: python3 herramientas/generadores/badajoz_v6_mapa.py
import json, os, sys, collections
AQUI = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, AQUI)
from badajoz_v6_zonas import zona
RAIZ = os.path.join(AQUI, '..', '..')
M = os.path.join(AQUI, 'badajoz_v6')

filas = [l[3:] for l in open(os.path.join(M, 'badajoz_v6_mapa.txt'), encoding='utf-8').read().split('\n') if len(l) == 103 and l[:2].strip().isdigit() or (len(l) == 103 and l[:3].isdigit())]
assert len(filas) == 130 and all(len(f) == 100 for f in filas), (len(filas),)
filas = [f.replace('v', 'ø') for f in filas]   # en el juego «v» es la valla; en la maqueta, hierba que no se pisa
cosas = json.load(open(os.path.join(M, 'badajoz_v6_cosas.json'), encoding='utf-8'))

QUIEN = {'turista': ('Turista', 'un turista'), 'abuelo': ('Abuelo', 'un abuelo'), 'pescador': ('Pescador', 'un pescador'),
         'madre': ('Vecina', 'una vecina'), 'mozo': ('Mozo', 'un mozo'), 'posadera': ('Vecina', 'una vecina'),
         'profesora': ('Señora', 'una señora'), 'frutera': ('Frutera', 'una frutera'), 'senora_migas': ('Señora', 'una señora'),
         'tia_paca': ('Vecina', 'una vecina'), 'hortelano': ('Hortelano', 'un hortelano'), 'obrero': ('Obrero', 'un obrero'),
         'pastor': ('Mayoral', 'el mayoral'), 'corredor': ('Corredor', 'un corredor'), 'nino': ('Niño', 'un niño')}

# Lo que dice la gente, por barrios. Leyendas, siempre como «cuentan que». Nadie real, ninguna marca.
DICE = {
 'san_cristobal': ['El Fuerte de San Cristóbal. Desde aquí se ve Badajoz entero, con la Alcazaba enfrente. | Y desde allí se ve esto. Por eso lo hicieron.',
                   'Cuentan que este cerro lo fortificaron para que nadie pusiera aquí un cañón mirando a la ciudad. | Ahora lo único que apunta a Badajoz son los turistas.',
                   'Aquí arriba siempre corre el aire. En agosto se agradece; en enero, ni te cuento.'],
 'cabeza_puente': ['El Puente de Palmas tiene más de treinta ojos. Yo los cuento cada vez que cruzo y cada vez me sale un número distinto.',
                   'Por este puente se entra en Badajoz como se ha entrado siempre: andando y mirando el río.',
                   'Aquí paraban los que venían de Portugal a descansar antes de cruzar. La costumbre de descansar se ha quedado.'],
 'vivero': ['El Vivero es barrio tranquilo. Lo más que pasa es que se escapa un perro, y siempre vuelve.',
            'Desde esta orilla, cuando cae el sol, la Alcazaba se pone colorada. No hay que pagar entrada.',
            'En el hospital curan a la gente. A las alimañas te las curan en las casas, si lo pides con educación.'],
 'ronda': ['Por la avenida de Elvas se va a Portugal. Está cortada por obras: dicen que para pronto, pero llevan diciéndolo un rato.',
           'La Ronda del Pilar va pegada a la muralla. Los coches por fuera, la gente por dentro: así no nos estorbamos.',
           'Cruza siempre por el paso de cebra, criatura, que aquí los coches llevan prisa.'],
 'universidad': ['En la Universidad estudian las alimañas con libros. Tú las estudias en el campo. Hacen falta las dos cosas.',
                 'Tengo examen mañana. Me sé de memoria en qué hierba sale cada alimaña, pero eso no entra.',
                 'Los de Biología bajan al río a contar pájaros. Vuelven con barro hasta las rodillas y muy contentos.',
                 'Aquí viene gente de toda Extremadura a estudiar. Los fines de semana se nota: se quedan cuatro.'],
 'estadio': ['El estadio. Los domingos de partido no hay quien aparque ni quien se oiga.'],
 'parque_rio': ['Este parque de la orilla es para pasear despacio. En el césped alto se mueve algo: tú verás.',
                'Aquí vengo a andar por las mañanas. El médico dice que una hora; yo ando media y me siento la otra media.',
                'En la ribera crían las garzas y los martinetes. Si te quedas quieto, se dejan ver.',
                'El Puente Real, el de los tirantes. De noche lo encienden y parece un arpa.',
                'Cuando el río baja crecido esta orilla se moja la primera. Por eso aquí no hay casas, hay parque.'],
 'dehesa': ['Estos toros son bravos. Se miran desde la cerca y con respeto. | En la hierba alta de la dehesa sí puedes entrar: ahí lo que hay son alimañas.'],
 'alcazaba': ['La Alcazaba. Cuentan que la fundó Ibn Marwán hace más de mil años, y que escogió el cerro por lo mismo que nosotros: por las vistas.'],
 'trinidad': ['Los jardines de la Trinidad, al pie de la muralla. Aquí se viene a no hacer nada, que también hay que hacerlo.'],
 'plaza_alta': ['La Plaza Alta. Las casas pintadas de colorado y blanco son las Casas Coloradas. No se ha esmerado mucho quien les puso el nombre.',
                'Aquí se hacía el mercado. Los martes sigue viniendo gente a vender, y los demás días a mirar los soportales.',
                'Cuentan que en esta plaza se ha vendido de todo: telas, cacharros, pájaros… y alguna que otra mentira.',
                'Bajo los soportales se está fresco hasta en agosto. Los moros sabían lo que hacían.',
                'La torre de ahí arriba es la de Espantaperros. Cuentan que su campana sonaba tan fuerte que los perros salían corriendo.',
                'Sube a la Alcazaba por el arco, que desde arriba se ve hasta Portugal.',
                'Yo me siento aquí a ver pasar gente. Hoy has pasado tú: ya tengo el día hecho.'],
 'casco': ['En el casco antiguo las calles son estrechas para que quepa la sombra.',
           'La Catedral parece un castillo porque cuando la hicieron estaba la frontera a un paso. Primero las murallas y luego los adornos.',
           'La Plaza de España es la de la Catedral y el Ayuntamiento. Si has quedado con alguien en Badajoz, has quedado ahí.',
           'La calle Menacho es para andar: ni un coche. Se sube mirando escaparates y se baja con bolsas.',
           'En la plaza de San Francisco está el quiosco de la música. Los domingos toca la banda, si no llueve y si se acuerdan.',
           'El museo redondo es de arte de ahora. Antes fue cárcel. Los cuadros están más a gusto que los presos.',
           'Cuentan que debajo de estas casas hay pasadizos que van de la Alcazaba al río. Yo en mi sótano solo he encontrado tinajas.',
           'En Carnaval esto se llena de murgas y de gente disfrazada. El resto del año vamos disfrazados de personas serias.',
           'Las macetas las riego yo, las mías y las de la vecina, que está en el pueblo. Luego dice que las suyas están más lucidas.',
           'Aquí todo el mundo te da los buenos días. Si no contestas, se enteran en tu casa antes de que llegues.',
           'A la hora de la siesta no se llama a ninguna puerta, chacho. Ni aunque traigas un jamón.',
           'Mi abuela decía que en Badajoz hay dos estaciones: el verano y la del tren.',
           'Las murallas tienen forma de estrella, con sus baluartes en las puntas. Desde el suelo no se nota; hay que ser cigüeña.',
           'Los vencejos crían bajo los aleros. Llegan en primavera chillando y se van sin despedirse.',
           'Si buscas alimañas, en la ciudad pocas: algún gorrión y las salamanquesas de las farolas. Lo bueno está fuera.',
           'Las naranjas de estos naranjos son amargas. Todo forastero prueba una. Una.',
           'Cuando la riada, el agua llegó hasta aquí. Mi madre lo contaba señalando la pared, cada año un palmo más arriba.',
           'Esta calle baja a la Puerta de Palmas, la de los dos torreones. Por ahí se sale al puente viejo.',
           'Voy a la plaza a por pan. Salí hace una hora: es que me paro con todo el mundo.',
           'El alcalde dice que va a arreglar esta calle. Lo dijo también el anterior, y era su padre.',
           'En verano sacamos las sillas a la puerta cuando se va el sol. Es la tertulia más barata que hay.',
           'Las tinajas eran para el aceite y el vino. Ahora son para que tropiecen los turistas.',
           'Desde la torre de la Catedral se ven todos los tejados. Y a mi vecino, que tiende en la azotea en pijama.',
           'Aquí se come temprano para lo que es Badajoz: a las tres.',
           'En esta casa nació mi abuelo, mi padre y yo. Mi hijo nació en el hospital, que ya era otra cosa.',
           'Los soportales, las rejas, los balcones… Aquí las casas se hacían para durar y para mirar a la calle.',
           'Si oyes una campana es la de la Catedral. Si oyes dos, es que el campanero de San Andrés va con retraso.',
           'Vengo de la botica. Me han dado un jarabe para la tos y conversación para una semana.',
           'En esta esquina da el sol en invierno y la sombra en verano. No es casualidad: es que los antiguos pensaban.',
           'La fuente de la plaza es de agua buena. Bebe, chacho, que de aquí al campo hay un trecho.',
           'Cuentan que un tal Godoy, que nació aquí, llegó a mandar en toda España. Para que luego digan de los de Badajoz.',
           'Cuentan que el pintor Morales, al que decían «el Divino», pintaba aquí mismo. Tiene su estatua en la plaza.',
           'A las cigüeñas de la torre las conocemos por el nombre. Vuelven cada febrero, antes que los turistas.',
           'Mi gato se sube al tejado y no baja hasta que huele la cena. Es el más listo de la casa.',
           'Esta calle se llamó de tres maneras distintas. Los viejos la seguimos llamando de la primera.',
           '¿Tú eres el que anda con una red detrás de los bichos? En el barrio no se habla de otra cosa. | Bueno, de eso y de la boda de la Reme.'],
 'castelar': ['El parque de Castelar. Los pavos reales andan sueltos y se creen los dueños. No les lleves la contraria.',
              'En el estanque hay patos y algún galápago tomando el sol. Los patos piden pan; el galápago no pide nada, es más señor.',
              'Las palmeras del parque son más viejas que mi abuelo, y mi abuelo ya era viejo cuando yo nací.'],
 'av_santa_marina': ['La avenida de Santa Marina, con sus palmeras. De aquí para abajo las casas van creciendo: primero pisos y luego torres.',
                     'Por las tardes el bulevar se llena: los mayores en los bancos y los chicos dando vueltas en bicicleta.',
                     'Al final de la avenida está La Alimaña Inglesa. No tiene pérdida: es lo más grande que vas a ver.',
                     'Vivo en un séptimo. Desde mi ventana veo el río, el puente y a quien aparca mal.',
                     'El autobús para ahí mismo. Pasa cuando le parece, pero pasar, pasa.',
                     'Aquí antes eran todo huertas. Mi padre tenía una donde ahora está la rotonda.',
                     'Cuidado al cruzar, que en la avenida corren más que en la carretera.'],
 'santa_marina': ['Las torres de Santa Marina. Cuanto más al sur, más altas: parece que se ponen de puntillas para ver la tienda.',
                  'En mi torre somos cuarenta vecinos y un ascensor. El ascensor es el que menos trabaja.',
                  'Entre torre y torre han dejado jardín. Los chiquininos lo llaman «el campo», pobres.',
                  'Abajo aparcar es una lotería. Yo he llegado a dejar el coche tan lejos que he vuelto en autobús.',
                  'Desde los pisos altos se ve llegar la tormenta por Portugal. Da tiempo a recoger la ropa y a merendar.',
                  'Aquí nadie conoce a los de su rellano, pero todos conocemos al perro del quinto.'],
 'alimana': ['La Alimaña Inglesa. Cinco plantas de cosas para el campo, alrededor de un jardín con su fuente.',
             'Vine a por una red y llevo aquí desde por la mañana. Es que en la segunda planta hay sillas.',
             'En el patio de dentro hay un jardín. Es lo único de la tienda que no se vende. Todavía.',
             'He quedado con mi marido en la puerta. Cuál de las puertas no lo dijimos, y llevamos así media hora.',
             'En rebajas hay que venir con el desayuno hecho y las ideas claras.'],
 'legion': ['El parque de la Legión, con su estanque. Los patos de aquí están más gordos que los de Castelar: hay más abuelos con pan.'],
 'bulevar': ['El bulevar de Sinforiano Madroñero. Viene del Puente Real y parte Valdepasillas de Santa Marina.',
             'En las rotondas el que está dentro tiene preferencia. Eso dice la norma. La costumbre dice otra cosa.',
             'Cruzando el Puente Real se llega al otro lado del río: el parque, el estadio y, más allá, las dehesas.',
             'Por aquí se pasea al caer la tarde, bulevar arriba y bulevar abajo, hasta que se hace la hora de cenar.',
             'Estoy esperando a que se ponga verde. Llevo un rato. Empiezo a pensar que no hay semáforo.',
             'Hacia abajo sale la carretera de Olivenza. Hacia arriba, todo Badajoz.',
             'Los naranjos del bulevar los plantaron cuando yo era chico. Ellos han crecido más que yo.',
             'Aquí el aire viene del río. En verano es lo único que viene.',
             'Dicen que van a poner un carril para bicicletas. Yo mientras tanto voy por la acera, despacito.'],
 'valdepasillas': ['Valdepasillas es barrio de familias: muchos parques, muchos columpios y muchas madres llamando a merendar.',
                   'En el parque hay césped alto. Los niños dicen que ahí se esconde algo. Los niños suelen tener razón.',
                   'Yo vine a este barrio cuando era todo campo. Ahora me pierdo yendo a por el pan.',
                   'Los domingos por la mañana el barrio huele a churros. Es la mejor campana que tenemos.',
                   'Aquí al lado empieza la carretera de Olivenza. Y por el otro lado, el bulevar, que te lleva al río.',
                   'Mi hijo dice que de mayor quiere ser naturalista, como tú. Yo le digo que primero se coma las lentejas.',
                   'En la plazoleta de la fuente quedamos todos. No hace falta decir la hora: a la fresca.',
                   'Las casas de aquí son bajas, con su tejado y su parra. A mí que no me suban a una torre.',
                   'El quiosco del parque lo pintaron el año pasado. De azul. Hubo quien lo quería verde y todavía no se hablan.',
                   'Por la noche, en el césped alto, andan los erizos. Y dicen que algún jabalí que baja del campo, pero eso no lo he visto.',
                   'Cuando hay partido en el estadio se oye desde aquí. Si gritan mucho, hemos marcado; si no se oye nada, mal asunto.',
                   'Tengo la compra hecha, la comida puesta y los niños en el colegio. Este rato en el banco no me lo quita nadie.',
                   'Antes de salir al campo pásate por La Alimaña Inglesa, que más vale red de sobra que alimaña que se escapa.',
                   '¿Buscas bichos? Mira en los parterres al atardecer. Yo no sé cómo se llaman, pero haberlos, haylos.'],
 'san_roque': ['San Roque, al otro lado del Rivillas. Aquí nos conocemos todos, para lo bueno y para lo otro.',
               'El Rivillas parece poca cosa. Cuando la riada bajó como un río de los grandes. Desde entonces lo miramos de reojo.',
               'La iglesia del barrio es chica, pero en la fiesta de San Roque no cabe un alfiler.',
               'En esta plaza se juega al dominó desde que se va el sol hasta que alguien se enfada.',
               'Para ir al centro cruzamos el puentecillo. Decimos «voy a Badajoz», como si esto no lo fuera.',
               'Cuentan que el arroyo se llevó una vez un puente entero, y que apareció en una huerta, de pie. Yo no lo vi.'],
 'huertas': ['Estas huertas se riegan con el agua del Rivillas. Tomates, lechugas y lo que se tercie.',
             'El espantapájaros lo hizo mi nieto. A los pájaros no los espanta, pero a mí de noche me da un susto cada vez.',
             'Las lechugas no se pisan. Las tomateras, tampoco. Por el caballón, que para eso está.',
             'Este año los tomates han venido buenos. El que diga que los del mercado saben igual es que no ha probado estos.',
             'Entre los surcos andan las alimañas chicas: algún sapo, algún erizo. Yo los dejo, que se comen los caracoles.',
             'La caseta es para los aperos. Y para la siesta, pero eso no se lo digas a mi mujer.',
             'Aquí se madruga. A las seis ya estoy regando; a las doce no hay quien pare.',
             'Antes la huerta llegaba hasta donde ahora están las torres. La ciudad se nos va comiendo los surcos.'],
 'avenida': ['Esta avenida sube al Puente de la Autonomía, el del arco. Y de ahí, a las Vegas y a donde quieras.'],
 'rio': ['El Guadiana. Viene de lejos y no tiene prisa.'],
}
NINOS = ['¡Tú la llevas! … Ah, que no estabas jugando.', 'De mayor quiero una red como la tuya. Mi madre dice que primero los deberes.',
         'He visto una salamanquesa en la farola. Le he puesto nombre. No te lo digo.', '¿Cuántas alimañas tienes? Yo tengo un perro. Bueno, es de mi tío.',
         'Me han dicho que no me mueva de aquí. Llevo sin moverme lo menos un minuto.', 'Si pisas las rayas de la acera, pierdes. Yo no he perdido nunca.',
         '¡Mira lo que salto! … Espera, que no me ha salido. Otra vez.', 'Mi abuelo dice que antes cabía todo Badajoz dentro de la muralla. No me lo creo.',
         'En el recreo jugamos a naturalistas. Yo siempre me pido ser la alimaña.', 'Tengo una moneda. Estoy pensando en qué me la gasto. Llevo así desde ayer.',
         '¿A que no sabes cuántos ojos tiene el Puente de Palmas? Yo tampoco.', 'El pavo real del parque me ha quitado el bocadillo. Se lo voy a decir a mi madre.',
         'Estoy esperando a que sea la hora de merendar.', 'Chacho, ¿eso que llevas es una bellota de las de guardar alimañas? ¡Qué chula!',
         'Hoy no hay cole. Mañana sí. No me lo recuerdes.', 'Mi hermano dice que en el césped alto hay monstruos. Yo he mirado y solo hay bichos.',
         'Estamos jugando al escondite y yo la paro. No se lo digas, pero sé dónde están todos.']
SUELTOS = {
 'pescador': ['Pescador: Aquí pican barbos y alguna carpa. Hoy lo que pica es el sol.', 'Pescador: Chitón, que se espantan. | … | Nada. Hoy no era por el ruido.',
              'Pescador: El Guadiana da para todos: para las garzas, para los galápagos y, cuando sobra, para mí.', 'Pescador: Llevo aquí desde las seis. No he sacado nada, pero he visto amanecer, que también alimenta.',
              'Pescador: Cuando el río baja turbio es que ha llovido en Mérida. Entonces ni lo intentes.', 'Pescador: El día que saqué el más grande no había nadie mirando. Así es la vida.'],
 'obrero': ['Obrero: Cortado por obras. ¿A Portugal? Vuelve cuando acabemos. | Calculo que pronto. O no.', 'Obrero: Por aquí no se pasa, criatura. Estamos poniendo la avenida nueva encima de la vieja.'],
 'corredor': ['Corredor: Uf… uf… Doy tres vueltas al paseo cada mañana. | Bueno, dos. | Hoy, una.'],
 'pastor': ['Mayoral: Los toros se miran desde la cerca. Ellos también te miran a ti, que lo sepas.'],
 'perro': ['Un perro. Mueve el rabo sin decidir todavía si eres amigo.', 'Un perro tumbado a la sombra. Abre un ojo, te ve y lo cierra.', 'Un perro. Te huele los zapatos con mucho interés: has pisado campo.',
           'Un perro sin collar pero con dueño: todo el barrio.', 'Un perro. Ladra una vez, por cumplir.', 'Un perro. Lleva un palo y no piensa dártelo.', 'Un perro esperando en la puerta a alguien que ha entrado «un momento».'],
 'pavo_real': ['Un pavo real. Abre la cola como si te hiciera un favor.', 'Un pavo real. Te mira de arriba abajo y sigue a lo suyo.', 'Un pavo real. Suelta un grito que se oye en Portugal.',
               'Una pava. Más discreta que el pavo, y por eso vive más tranquila.', 'Un pavo real subido donde no debe. Nadie se atreve a decírselo.'],
 'toro': ['Un toro bravo. Está lejos, detrás de la cerca, y aun así impone.'],
 'cabezudo_alcalde': ['Cabezudo: ¡Que te pillo! | … | Es broma, hombre. Hasta Carnaval no salimos a correr. Estamos ensayando.', 'Cabezudo: Con esta cabeza no veo por dónde piso. Si me caigo, me levantas, ¿eh?'],
 'cabezuda_abuela': ['Cabezuda: Soy la abuela de los cabezudos. Debajo va mi nieto, que es el único que aguanta el peso. | En Carnaval corremos detrás de los chiquininos. Hoy no: hoy se pasea.'],
}
COSAS_TXT = {
 'farola': ['Una farola. De noche tiene salamanquesas alrededor de la luz, cazando mosquitos.', 'Una farola de hierro. Alguien ha atado en ella una bicicleta hace mucho.', 'Una farola. Todavía está apagada.'],
 'maceta': ['Una maceta de geranios. Regada hace nada.', 'Una maceta con albahaca: dicen que espanta a los mosquitos.', 'Una maceta de claveles. No se tocan.', 'Una maceta. Entre las hojas duerme un caracol.'],
 'tinaja': ['Una tinaja de barro, más vieja que la casa. Huele a bodega.', 'Una tinaja. Dentro solo hay eco.', 'Una tinaja con una grieta arreglada con lañas.'],
 'coche_blanco': ['Un coche blanco aparcado. Tiene polvo del camino.', 'Un coche blanco. En el cristal, un papel: «Vuelvo en cinco minutos».'],
 'coche_rojo': ['Un coche rojo. Dentro hay un perro de peluche que mueve la cabeza.', 'Un coche rojo, recién lavado. Va a llover.'],
 'coche_amarillo': ['Un coche amarillo. No pasa desapercibido, ni lo pretende.', 'Un coche amarillo con una silla de niño detrás.'],
 'coche_azul': ['Un coche azul. Mal aparcado, pero poco.', 'Un coche azul con una caña de pescar asomando por la ventanilla.'],
 'espantapajaros': ['Un espantapájaros con sombrero de paja. Tiene un gorrión en el hombro.', 'Un espantapájaros. La chaqueta es mejor que la tuya.'],
 'pato': ['Un pato. Te mira las manos por si llevas pan.', 'Un pato dormido con la cabeza bajo el ala.', 'Un pato muy digno. Luego mete la cabeza en el agua y pierde toda la dignidad.'],
 'barca': ['Una barca amarrada. Se mece con la corriente.', 'Una barca de pescador. Huele a río.'],
 'caseta_huerta': ['Una caseta de aperos. Por la rendija se ven una azada y una silla de enea.'],
 'quiosco': ['El quiosco de la música. Los domingos toca la banda.'],
 'rotonda': ['Una rotonda con su farola en medio. Los coches la rodean; tú, mejor por el paso de cebra.'],
 'colegio': ['Un edificio de aulas. Por las ventanas se oye a una clase entera recitando.'],
 'hospital': ['El hospital. Entra y sale gente a todas horas.'],
 'estadio': ['El estadio. Hoy no hay partido: se oye regar el césped.'],
 'cortijo': ['Un cortijo encalado en mitad de la dehesa. La puerta está cerrada y los perros, sueltos.'],
 'arco_autonomia': ['El arco del Puente de la Autonomía. De lejos parece el asa de una cesta.'],
 'torre_espantaperros': ['La torre de Espantaperros. Ocho lados y una campana. | Cuentan que sonaba tan recio que los perros echaban a correr.'],
 'puerta_palmas': ['La Puerta de Palmas, con sus dos torreones redondos. Por aquí se ha entrado a Badajoz toda la vida.'],
 'catedral': ['La Catedral de San Juan. Muros gordos, torre cuadrada y pocas ventanas: se hizo mirando a la frontera.'],
 'meiac': ['El museo de arte de ahora, redondo porque antes fue cárcel. Los cuadros no tienen prisa por salir.'],
 'escultura': ['Una escultura moderna. Has dado dos vueltas alrededor y aún no sabes qué es. Te gusta.'],
 'iglesia_barrio': ['Una iglesia de barrio, encalada, con su espadaña y su nido de cigüeña.'],
 'marquesina': ['Una parada de autobús. El horario está borrado por el sol.'],
 'autobus': ['Un autobús urbano. El conductor lee el periódico: sale «ahora mismo».'],
 'alimana_tocho': ['LA ALIMAÑA INGLESA. Todo para el campo, en cinco plantas, alrededor de un jardín.'],
 'mastil_real': ['El mástil del Puente Real. Los tirantes zumban cuando sopla el viento.'],
 'cartel_izquierda': ['A Portugal, por la avenida de Elvas. CORTADO POR OBRAS.'], 'cartel_derecha': ['A Madrid. CORTADO POR OBRAS.'],
 'cartel_abajo': ['A Olivenza, todo recto hacia abajo.'], 'cartel_arriba': ['Hacia arriba, el Puente de la Autonomía.'],
}
for t in range(48, 129, 16):
    for k in (0, 1, 2):
        COSAS_TXT['torre_%d_%d' % (t, k)] = ['Una torre de pisos. Hay que echar la cabeza atrás para verle el final.', 'Una torre de pisos. En un balcón alguien riega y abajo alguien se queja.', 'Una torre de pisos. Cuentas las plantas y te pierdes por la mitad.']

J = json.load(open(os.path.join(RAIZ, 'datos', 'casillas.json'), encoding='utf-8'))

# ---- Arreglos para que se pueda andar (la maqueta es un dibujo: no todo estaba comunicado) ----
G = [list(f) for f in filas]
def dentro(x, y): return 0 <= x < 100 and 0 <= y < 130
def solida(x, y): return not dentro(x, y) or J.get(G[y][x], {}).get('solido', False)
G[22][51] = 'H'                       # Puerta del Capitel: escalera a la Alcazaba junto a Espantaperros, desde la Plaza Alta
G[12][45] = '#'                       # el paño de pared de encima de la puerta del palacio de la Alcazaba, con la letra de casa del juego
G[30][87] = 'ǎ'                       # el naranjo que tapaba el puentecillo del Rivillas
for y in range(8, 54):                # paseo del Rivillas: una acera entre el arroyo y las casas de San Roque
    if G[y][90] not in '~ǧR,': G[y][90] = 'ǎ'
# Huertas: un caballón para andar en cada bancal (columna 91 a la izquierda de la acequia, 96 a la derecha), un paso en
# cada linde y los puentecillos de la acequia con tierra a los dos lados.
for y in range(61, 130):
    for x in (91, 96):
        if G[y][x] in 'øhṫḷ' and zona(x, y) == 'huertas': G[y][x] = ','
    if G[y][94] == 'B':
        for x in (93, 95):
            if solida(x, y): G[y][x] = ','
# Edificios grandes: lo que tapa su base no se pisa (la maqueta dejaba suelta alguna casilla: la torre de la Catedral,
# el cortijo, la cola del autobús). La Puerta de Palmas se cruza por debajo y las rotondas son suelo pintado.
HUECO = {'ā': 'ǅ', 'ē': 'ǅ', 'ī': 'ǅ', 'ǎ': 'ȁ', 'ǒ': 'ȅ', 'ǧ': 'ǥ', '.': 'ø', 'y': 'ø', ',': 'ø', 'R': 'ȁ'}
tapadas = 0
for c in cosas:
    base = c[2].split('/')[1]
    if len(c) < 4 or base in ('puerta_palmas', 'rotonda', 'arco_autonomia', 'mastil_real'): continue
    fl = [l for l in open(os.path.join(RAIZ, 'arte', *(c[2] + '.txt').split('/')), encoding='utf-8').read().split('\n') if l and not l.startswith('//')]
    w = max(len(l) for l in fl) // 16; alto = len(fl)
    for ty in range(min((alto + 15) // 16, 3)):
        for tx in range(w):
            y0 = alto - (ty + 1) * 16
            opaco = sum(1 for yy in range(max(0, y0), y0 + 16) for xx in range(tx * 16, tx * 16 + 16) if fl[yy][xx:xx + 1] not in ('.', '', ' '))
            cx, cy = c[0] + tx, c[1] - ty
            if opaco > 150 and dentro(cx, cy) and (tx, ty) != (0, 0) and G[cy][cx] in HUECO: G[cy][cx] = HUECO[G[cy][cx]]; tapadas += 1
print('casillas tapadas bajo edificios grandes:', tapadas)
# Puertas: de momento cerradas (se abren al hacer los interiores). Se ven igual y al mirarlas dicen algo.
ABIERTAS = {(45, 13): 'v6_alcazaba_museo 5,7 arriba'}   # las que ya tienen interior
CERRADA = {'3': 'ƥ', '4': 'ƈ', '«': 'ƙ', 'P': 'Ƥ'}
for y in range(130):
    for x in range(100):
        if G[y][x] in CERRADA and (x, y) not in ABIERTAS: G[y][x] = CERRADA[G[y][x]]
# Macetas, tinajas, farolas, espantapájaros y gente que cortan una calle: lo que es adorno se arrima a la pared o al
# bancal (se pinta sobre el zócalo de la casa) y la gente se aparta a la casilla libre más cercana.
ARRIMAR = ('maceta', 'tinaja', 'farola', 'espantapajaros')
def ocupadas(): return {(c[0], c[1]) for c in cosas}
def estrecho(x, y):
    if solida(x, y): return False
    return (solida(x - 1, y) and solida(x + 1, y)) or (solida(x, y - 1) and solida(x, y + 1))
def componentes():
    oc = ocupadas(); comp = {}; tam = []
    for y in range(130):
        for x in range(100):
            if not solida(x, y) and (x, y) not in oc and (x, y) not in comp:
                k = len(tam); cola = [(x, y)]; comp[(x, y)] = k; n = 0
                while cola:
                    a, b = cola.pop(); n += 1
                    for d, e in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        q = (a + d, b + e)
                        if q not in comp and not solida(*q) and q not in oc: comp[q] = k; cola.append(q)
                tam.append(n)
    return comp, tam
ANILLO = ((-1, -1), (0, -1), (1, -1), (1, 0), (1, 1), (0, 1), (-1, 1), (-1, 0))
def cortaria(q, oc):
    # ¿Alguien de pie en q partiría el paso? Sus vecinas libres tienen que seguir unidas entre sí rodeándole.
    libre = [not solida(q[0] + a, q[1] + b) and (q[0] + a, q[1] + b) not in oc for a, b in ANILLO]
    lados = [i for i in (1, 3, 5, 7) if libre[i]]
    if len(lados) <= 1: return False
    visto = {lados[0]}; cola = [lados[0]]
    while cola:
        i = cola.pop()
        for j in ((i + 1) % 8, (i - 1) % 8):
            if libre[j] and j not in visto: visto.add(j); cola.append(j)
    return any(i not in visto for i in lados)
def apartar(c):
    x, y, base = c[0], c[1], c[2].split('/')[1]; oc = ocupadas()
    if base in ARRIMAR:
        for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
            q = (x + dx, y + dy)
            if dentro(*q) and solida(*q) and q not in oc and G[q[1]][q[0]] not in '~ȁȅǅƥƈƙƤAKBň':
                c[0], c[1] = q; return True
        return False
    if c[2].startswith('personas/'):
        oc.discard((x, y))
        for r in (1, 2, 3, 4, 5, 6, 7, 8):
            for dx in range(-r, r + 1):
                for dy in range(-r, r + 1):
                    q = (x + dx, y + dy)
                    if max(abs(dx), abs(dy)) == r and not solida(*q) and not estrecho(*q) and q not in oc and G[q[1]][q[0]] not in 'HSāēīōūǅ' and zona(*q) == zona(x, y) and not cortaria(q, oc):
                        c[0], c[1] = q; return True
    return False
movidas = quitadas = 0
def tratar(c):
    global movidas, quitadas
    if apartar(c): movidas += 1
    else: c.append('QUITAR'); quitadas += 1
for c in cosas:
    if len(c) == 3 and estrecho(c[0], c[1]) and (c[2].split('/')[1] in ARRIMAR or c[2].startswith('personas/')): tratar(c)
cosas = [c for c in cosas if c[-1] != 'QUITAR']
for vuelta in range(300):             # lo que aún separa dos trozos de ciudad
    comp, tam = componentes(); main = comp[(85, 1)]; cambio = False
    for c in cosas:
        if len(c) != 3 or solida(c[0], c[1]) or c[2].split('/')[1] in ('toro', 'pato', 'barca'): continue
        v = {comp[(c[0] + d, c[1] + e)] for d, e in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (c[0] + d, c[1] + e) in comp}
        if len(v) > 1 and sorted(tam[k] for k in v)[-2] >= 3: tratar(c); cambio = True; break
    cosas = [c for c in cosas if c[-1] != 'QUITAR']
    if not cambio: break
comp, tam = componentes(); main = comp[(85, 1)]
for c in cosas:
    v = {comp[(c[0] + d, c[1] + e)] for d, e in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (c[0] + d, c[1] + e) in comp}
    if not solida(c[0], c[1]) and len(v) > 1 and any(tam[k] >= 5 for k in v - {main}): print('  aún corta:', c, [tam[k] for k in v])
V = {p for p, k in comp.items() if k == main}
# Hierba alta y carrizo a los que no se llega: pasan a carrizal espeso o a césped.
for y in range(130):
    for x in range(100):
        if J.get(G[y][x], {}).get('encuentro') and (x, y) not in V:
            G[y][x] = '&' if G[y][x] in 'rj' else 'ǒ'
# Gente a la que no se llega (un callejón cerrado): fuera. Los adornos se quedan, marcados como adorno.
def se_llega(c): return (c[0], c[1]) in V or any((c[0] + d, c[1] + e) in V for d, e in ((1, 0), (-1, 0), (0, 1), (0, -1)))
antes = len(cosas)
cosas = [c for c in cosas if se_llega(c) or not c[2].startswith('personas/') or c[2].split('/')[1] in ('toro', 'perro', 'pavo_real')]
LEJOS = {(c[0], c[1]) for c in cosas if not se_llega(c)}
filas = [''.join(g) for g in G]
print('arrimadas o apartadas: %d; quitadas: %d; gente fuera por no llegarse: %d; casillas a las que se llega: %d; adornos lejos: %d' % (movidas, quitadas, antes - len(cosas), len(V), len(LEJOS)))
print('trozos sueltos de 5 o más:', sorted([(tam[k], next(p for p, q in comp.items() if q == k)) for k in range(len(tam)) if k != main and tam[k] >= 5], reverse=True))

usados = collections.Counter()
def toca(lista, clave):
    i = usados[clave]; usados[clave] += 1
    return lista[i % len(lista)]

sal = ['// Mapa «badajoz_v6». Una letra por casilla. Qué es cada letra: python3 herramientas/mapas.py leyenda (o MAPAS/LEEME.md).',
       '// Las líneas que empiezan por // son notas. Las casillas se cuentan desde 0: columna, fila.',
       '// Badajoz según la maqueta v6 de Javier (14-12, D-POKEHISPANIA-BADAJOZ-CIUDAD-V6): el Guadiana por arriba y por el oeste,',
       '// con sus cuatro puentes (Autonomía 84-86,0; Palmas fila 30-32; Universidad fila 57-59; Real fila 102-105). Casco con la',
       '// Alcazaba, la Plaza Alta, la Catedral, la Pl. de España, Menacho, San Francisco, el museo y Castelar; Ronda del Pilar;',
       '// Santa Marina con sus torres y La Alimaña Inglesa; parque de la Legión; bulevar de Sinforiano Madroñero; Valdepasillas;',
       '// margen derecha con el Fuerte de San Cristóbal, El Vivero, la Universidad, el estadio y la dehesa de toros; San Roque y',
       '// las huertas al este del Rivillas. Los dibujos grandes (torres, catedral, estadio…) son cosas con «ancla: esquina»:',
       '// el hueco que ocupan lo cierran las letras de «hueco de un edificio grande». En la ciudad no pelea nadie.', '',
       'nombre: Badajoz', 'rotulo: BADAJOZ', 'interior: no', 'region: badajoz', 'pesca: badajoz_pesca', 'hierba r: badajoz_rio',
       'hierba y: valdepasillas_parque', '', 'MAPA', '   ' + ''.join(str(i // 10 % 10) if i % 10 == 0 else ' ' for i in range(100)),
       '   ' + ''.join(str(i % 10) for i in range(100))]
for y, f in enumerate(filas):
    sal.append('%02d %s' % (y, f) if y < 100 else '%d %s' % (y, f))
sal += ['FIN', '', 'SALIDAS', '// columna,fila -> mapa columna,fila dirección (hacia dónde queda mirando)',
        '84,0 -> badajoz 9,28 arriba', '85,0 -> badajoz 10,28 arriba', '86,0 -> badajoz 11,28 arriba'] + ['%d,%d -> %s' % (x, y, d) for (x, y), d in ABIERTAS.items()] + ['',
        'COSAS', '// Personas, animales, coches, farolas y edificios grandes, cada uno en la casilla de la maqueta.', '']
n = 0
for c in sorted(cosas, key=lambda c: (c[1], c[0])):
    x, y, spr = c[0], c[1], c[2]
    base = spr.split('/')[1]; z = zona(x, y); n += 1
    sal.append('COSA %d,%d')
    sal[-1] = 'COSA %d,%d' % (x, y)
    if spr.startswith('personas/') and base in QUIEN:
        voz, nombre = QUIEN[base]
        if base == 'profesora' and z == 'universidad': voz, nombre = 'Profesora', 'una profesora'
        if base == 'mozo' and z == 'universidad': voz, nombre = 'Estudiante', 'un estudiante'
        if base == 'nino': texto = 'Niño: ' + toca(NINOS, 'nino')
        elif base in SUELTOS: texto = toca(SUELTOS[base], base)
        else: texto = voz + ': ' + toca(DICE[z], z)
        sal += ['tipo: npc', 'sprite: ' + spr, 'id: v6_%s_%d' % (base, n), 'nombre: ' + nombre, 'texto: ' + texto]
    else:
        lista = SUELTOS.get(base) or COSAS_TXT[base]
        sal += ['tipo: cosa', 'sprite: ' + spr, 'texto: ' + toca(lista, base)]
        if len(c) > 3: sal.append('ancla: esquina')
        if base == 'rotonda': sal.append('plano: si')
    if (x, y) in LEJOS or base in ('toro', 'pato', 'barca', 'rotonda', 'mastil_real', 'arco_autonomia'): sal.append('adorno: si')
    sal.append('')
open(os.path.join(RAIZ, 'MAPAS', 'badajoz_v6.txt'), 'w', encoding='utf-8').write('\n'.join(sal) + '\n')
print('badajoz_v6.txt: %d filas, %d cosas' % (len(filas), n))
for z, lista in DICE.items():
    if usados[z] > len(lista): print('  se repiten frases en', z, usados[z], 'de', len(lista))
