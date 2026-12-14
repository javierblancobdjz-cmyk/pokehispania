# Pokehispania — prototipo

Juego de rol 2D por casillas con animales reales de Extremadura («alimañas»). Proyecto personal de Javier, para jugar con sus amigos; no se publica ni se vende. Encargo: `D-POKEHISPANIA-PROTOTIPO` (13-12-2026).

## Jugar (en este Mac)

    godot --path ~/JAVIER_SYSTEMS/POKEHISPANIA

Flechas o WASD: moverse · Z, Intro o espacio: aceptar · X o Esc: atrás · M o tabulador: menú.

## Dónde está cada cosa

- `datos/alimanas.csv`: una fila por alimaña. **Añadir una fila añade una alimaña**, sin tocar código (si no tiene dibujo, sale una silueta gris).
- `datos/ataques.csv`, `datos/tipos.json`, `datos/encuentros.json` (qué salta en cada zona), `datos/config.json` (título, niveles, redes...).
- `datos/mapas/*.json`: los mapas, dibujados con letras (`datos/casillas.json` dice qué es cada letra).
- `arte/`: todo el arte es propio y está pintado con texto (ver `arte/LEEME_ARTE.md`). Sin material de Nintendo ni de terceros.
- `codigo/`: el motor (GDScript, Godot 4.8).
- `pruebas/`: pruebas que juegan solas. `capturas/`: capturas de pantalla.

## Conexión entre dos jugadores

Menú → Conexión. Sirve para un combate amistoso (no da experiencia ni deja heridas) o un intercambio.

- **Con código (vale en el móvil, cada uno en su red):** uno elige «Crear sala» y le sale un código de 4 letras o números; el otro elige «Unirme con código» y lo escribe. Los mensajes pasan por el servidor del guardado (Supabase, funciones `pkh_sala_*`, tablas `pkh_salas` y `pkh_mensajes`; no tocan `partidas`). Cada juego pregunta al servidor una vez por segundo. Una sala dura tres horas como mucho; si un jugador lleva 45 segundos sin dar señales (móvil bloqueado, sin cobertura), el otro ve «Se ha cortado la conexión».
- **Misma red (solo ordenador):** «Misma red: abrir sala» y «Misma red: unirme», con la dirección que sale en pantalla (puerto 24642).

Verse caminando en el mismo mapa queda para después. Código: `codigo/red.gd` (transporte), `codigo/combate_red.gd` (reglas; manda quien creó la sala).

## Versiones para pasar a los amigos

    godot --headless --path . --export-release "macOS" exportado/mac/Pokehispania.zip
    godot --headless --path . --export-release "Windows" exportado/windows/Pokehispania.exe

La de Mac va sin firmar con certificado de Apple: la primera vez hay que abrirla con botón derecho → Abrir. La de Windows no se ha podido probar en este Mac.

## En el móvil

Versión de navegador, con botones en pantalla (cruceta, A, B y M); vale para iPhone y Android, en horizontal o en vertical.

    godot --headless --path . --export-release "Web" exportado/web/index.html
    cd exportado/web && python3 -m http.server 8642 --bind 0.0.0.0

Con el móvil en la misma wifi que el Mac, abrir en el navegador `http://<dirección del Mac>:8642`. La partida se guarda en el navegador del móvil.

Fuera de casa: la versión de navegador está en GitHub Pages, en un repositorio público que solo lleva el juego exportado (no el código). Para subir una versión nueva: `bash herramientas/publicar_web.sh`.

### Recuperar la partida

- **En el aparato:** se guarda sola al cambiar de zona y tras cada combate (`guardado_automatico` en `config.json`).
- **En internet, con nombre y PIN:** al empezar partida nueva se elige un nombre y un PIN de 4 cifras; desde entonces cada guardado se sube solo. En otro aparato: pantalla de título → «Entrar con nombre y PIN». Una partida que empezó sin cuenta la consigue en Menú → «Cuenta y copia».
- **Servidor:** proyecto `pokehispania` de Supabase (plan gratuito). Tabla `partidas` sin acceso directo; solo dos funciones, `pkh_guardar` y `pkh_cargar`, que comprueban el PIN (guardado cifrado, bloqueo de 15 minutos tras 8 fallos, tope de 300 jugadores). Dirección y clave pública en `config.json` (`nube_url`, `nube_clave`); vacías = sin guardado en internet.
- **Código de partida:** sigue en «Cuenta y copia» como reserva sin servidor.
- Pruebas: `pruebas/nube.gd` (contra el servidor, con `--nube=1`) y `pruebas/codigo.gd`. Las demás pruebas no tocan el servidor.

### Panel táctil (móvil en vertical)

Debajo del juego sale un panel con botones grandes (`codigo/panel_tactil.gd`):
- **Caminando (maqueta v3, 14-12):** el panel empieza al 58 % del alto, con las esquinas de arriba redondeadas; la cámara centra al jugador en el mapa que queda encima. Cruceta a la izquierda, «Hablar · Ver» redondo a la derecha y, abajo, herramienta 1 (zapatillas; puestas = al trote), «Menú» y herramienta 2 (caña o prismáticos). Tocar una herramienta la usa; mantenerla pulsada abre el selector para cambiarla. Ya no hay botón Menú sobre el mapa. Medidas y colores, en el bloque de constantes del principio de `panel_tactil.gd`; en pantallas más bajas los botones encogen un poco con las mismas proporciones.
- **Cruceta sensible:** decide por el ángulo desde su centro; vale todo su dibujo y un margen alrededor, con una zona muerta mínima en el centro y la diagonal resuelta hacia el eje que domina (con histéresis). Responde al apoyar el dedo, cambia de dirección deslizando sin levantarlo (aunque el dedo se salga) y sigue andando mientras se mantiene. Multitoque: tocar Hablar con otro dedo no corta la dirección.
- **Al apretar cualquier botón:** se hunde y oscurece, vibra un momento (web: `navigator.vibrate`; el iPhone no vibra y no pasa nada) y suena el «clic» del autoload `Sonido` si está. Vibración más larga con un golpe muy eficaz y al capturar. Menú → «Vibración: sí/no» (solo con botones en pantalla; se guarda en la partida).
- **Combate (maqueta v4, 14-12):** la escena ocupa hasta el 55 % del alto (`UI.COMBATE_ESCENA`): fondo plano estilo Game Boy, plataformas ovaladas, el rival arriba a la derecha y la tuya abajo a la izquierda, siempre con los dibujos de texto de 32 × 32 (`Arte.alimana_txt`), y fichas del tema que nunca pisan los dibujos (`Combate._plan_movil`, `_draw_movil`, `_ficha_t`). Debajo, el panel (`PanelTactil._pinta_combate`): caja de texto con la pregunta y los mensajes, 2 × 2 botones (Luchar, Mochila, Alimañas, Huir), los ataques en tarjetas del color de su tipo con «Tipo · muy/poco eficaz» y un «?» que abre la ficha del ataque sin gastar el turno (fuerza, puntería, efecto y la frase de `datos/ataques_descripciones.csv`), y «Volver» en miel. «Mochila» abre red y ungüento; por dentro el combate sigue teniendo sus cinco opciones (con teclado no cambia nada). Las zonas del panel llevan `id` (luchar, mochila, alimanas, huir, red, unguento, atq0…, ayuda0…, volver, seguir).
- **Cualquier menú:** sus opciones como botones, y «Volver».

En ordenador: C pone o quita las zapatillas y V usa el objeto a mano. Los objetos especiales están en `datos/objetos.json`; dónde se pesca, en cada mapa (`"pesca"`) y en `encuentros.json`.

`pruebas/panel.gd` juega con el panel y `pruebas/cruceta.gd` prueba la cruceta, los dos dedos, el hundido, la vibración y las posiciones (las dos con ventana: `--resolution 540x1170 --tactil=1`, o `540x960` para un móvil más bajo; `--cap=<carpeta>` guarda capturas).

## Probar

    godot --headless --path . -- --prueba=res://pruebas/humo.gd --guardado=/tmp/p.json --semilla=7
    godot --headless --path . -- --prueba=res://pruebas/humo.gd --guardado=/tmp/p.json --fase=2

`pruebas/red.gd` prueba la conexión con dos procesos (uno con `--papel=anfitrion` y otro con `--papel=invitado`, y `--accion=combate` o `intercambio`). Con `--sala=<fichero>` en los dos, la prueba va por internet con sala de código (el anfitrión deja el código en ese fichero). `pruebas/panel.gd` necesita ventana: se lanza sin `--headless`.

## Sin confirmar por Javier (valores por defecto del encargo)

Reparto de tipos y nombres de las iniciales, tabla de tipos, niveles de cambio de etapa (14 y 28 desde la progresión del 14-12), Profesora Encina, Cuaderno de campo. Los datos de fauna llevan su marca «sin contrastar» en la columna `fuente`; los apuntes históricos de los carteles tampoco están contrastados.

## Cambios del 13-12 por la tarde

- **Instalable como app:** al publicar se añaden `web_extra/manifest.webmanifest` y los iconos (`herramientas/icono.py` los dibuja). Sin servicio de caché: necesita conexión para abrir.
- **Versión a la vista:** `datos/version.txt` (lo escribe `publicar_web.sh`) sale en el título, y el fichero del juego cambia de nombre en cada subida (`juego-MMDDHHMM.pck`) para que ningún navegador enseñe uno viejo.
- **Pantalla completa:** botón arriba a la derecha en la web; no sale en la app instalada.
- **Proporción en el móvil:** `zoom_movil` en `datos/config.json` (1 = 20 casillas de ancho; 1.6667 = 12, el valor de hoy). Para probar otro sin tocar nada: `?zoom=2` en la dirección.
- **Aspecto:** casas (`T # P W`) perfiladas solas con alero, arbusto `b`, hierba clara, camino con esquinas redondeadas, arboleda fuera del mapa. Colores nuevos al final de `arte/paleta.txt`.
- **Ritmo del combate:** `ritmo_combate` en `datos/config.json` (1 = normal; más alto = más lento). En las pruebas las pausas son casi cero; `--ritmo=1` las pone reales.
- **Alimañas editables:** carpeta `ALIMANAS/` (una ficha por alimaña, ver su `LEEME.md`); `python3 herramientas/alimanas.py aplicar` las comprueba y las pasa a `datos/alimanas.csv`.
- **Partidas de jugadores:** las de Supabase no se borran ni se cambian sin un sí expreso de Javier.

## Cambios del 13-12, segunda sesión (encargos 2, 3 y 3B)

- **Recorrido:** Badajoz → Vegas del Guadiana → Mérida → la Siberia → el jaral (laberinto) → el claro del venado. Ya no hay paso directo de Badajoz a la Siberia.
- **Misiones por fichas:** carpeta `MISIONES/` (ver su `LEEME.md`); `python3 herramientas/misiones.py aplicar` las comprueba y las pasa a `datos/misiones.json`. Reglas en `codigo/misiones.gd`. Diario en Menú → Misiones. El progreso va en la partida.
- **Dinero y tienda:** las perras se ganan con misiones y venciendo a los guardas del coto. Espartería de la tía Paca en Badajoz (`datos/tienda.json`): red de esparto, red fina (captura mejor), ungüento y caldo de la abuela (levanta a una alimaña caída; se da desde la Mochila).
- **Cuaderno de campo:** ya no se tiene desde el principio; lo da la Dra. Blanco (misión 1) junto con las primeras redes. Sin él no se apunta nada y la tienda no vende redes. Las partidas guardadas de antes lo conservan.
- **El arca:** las alimañas que no caben en el equipo. Se abre con la Dra. Blanco (Vegas) y con el ayudante del laboratorio.
- **Combates fijos:** una persona o animal del mapa con `"guion": "combate"` (especie, nivel, perras, textos). No se puede capturar ni huir. Al vencer queda la bandera `vencido_<id>`.
- **Mapa de la región:** Menú → Mapa (`datos/region.json`, `codigo/pantalla_region.gd`). Solo se viaja a sitios ya visitados andando.
- **Pruebas:** `pruebas/humo.gd` (partida nueva hasta la Dra. Blanco y una captura, en dos fases) y `pruebas/viaje.gd` (tienda, recorrido, misiones, laberinto, venado, región, partida antigua; parte de la partida que deja humo.gd). Las pruebas se curan o suben de nivel a propósito para no depender de la suerte; lo dicen al hacerlo.
- **Arreglo de la web:** las llamadas al servidor ya no piden gzip (`accept_gzip = false` en `codigo/nube.gd`): en el navegador fallaba unirse a una sala.
- **Alimañas en Drive:** las fichas viven en `Mi unidad/POKEHISPANIA/ALIMANAS` (un .docx por alimaña, editable desde el móvil). `python3 herramientas/alimanas_drive.py traer` las comprueba y las pasa a `ALIMANAS/` y a `datos/alimanas.csv`; si una falla, no aplica ninguna. Una alimaña nueva = un documento nuevo con otro `id`; su dibujo, un PNG con el nombre del id en `dibujos/` de Drive (se pasa solo a dibujo de texto de 32 × 32).
- **Mapas de texto:** los mapas viven en `MAPAS/*.txt` (una letra por casilla, salidas y cosas debajo; ver su `LEEME.md`). `python3 herramientas/mapas.py aplicar` los comprueba (puertas sin salida, zonas cerradas, hierba sin alimañas, mapas sin conectar) y rehace `datos/mapas/*.json`; después rehace sola la lista de personas de las misiones. `datos/mapas/*.json` ya no se toca a mano.
- **Ruta de Alcántara (mapas con barreras):** por el norte de Badajoz (cancela que se abre con `muralla_ganada`) se sale a `dehesa_norte`, `alburquerque` (castillo: curación y donde se despierta al perder en la ruta), `sierra_san_pedro` con `cueva_san_pedro`, y `alcantara` (el barquero, jefe, en el puente). Entrenadores que te ven (`vista`/`mira`), entrenadores y pruebas que tapan el paso y se apartan (`bloquea`, `se_aparta`, `tipo: prueba`), cosas que se recogen, paso oculto, objetos del suelo, bancales (`U`) y cueva oscura: todo en `MAPAS/LEEME.md`, «Mapas con barreras». Prueba: `pruebas/alcantara.gd` (parte de la partida que deja humo.gd). Los textos de la ruta son provisionales.
- **Dibujos en PNG (13-12, tarde):** una alimaña puede tener `arte/alimanas/<id>.png`; si existe, manda sobre el dibujo de texto. Se prepara con `godot --headless --path . -s herramientas/dibujo_png.gd -- origen.png <id> suave` (ilustración) o `… pixel 8` (pixel art ampliado ×8) y después `godot --headless --path . --import`. Siempre ocupa el mismo cuadro en pantalla (`UI.alimana`). Las nueve iniciales ya van así: seis de la lámina de Javier y la línea de la nutria en pixel art propio.

## Cambios del 13-12, noche: Cáceres y obstáculos

- **Cáceres rehecha** (`MAPAS/caceres.txt`, 24 × 30): tres niveles unidos por cuestas de escalones; plaza más pequeña con soportales, fuente y bancos; callejón con una bolsa al fondo; escalera de la muralla de piedra y puerta del norte con reja. Letras nuevas: `H S V F I d k` (ver `MAPAS/LEEME.md`).
- **Lo que parece sólido lo es:** la piedra que salía sola como adorno sobre la hierba ya no sale (se pisaba); las piedras de verdad son la casilla `Z`. Prueba: `pruebas/obstaculos.gd`.

## Cambios del 13-12, noche: casas en las que se entra y misiones secundarias

- **Regla nueva:** si hay una casa, se entra y dentro hay algo que hacer (`MAPAS/LEEME.md`, «Casas»). Cáceres es la primera ciudad adaptada: se quitan tres casas (ahora hay un huerto, un patio de naranjos con algo escondido y un pozo) y las cinco que quedan tienen puerta e interior propio: `fruteria`, `casa_petra`, `posada` (la posadera cura), `palacio` y `halconera`.
- **Misiones secundarias** (`MISIONES/S1…S5`, `secundaria: si`): aparte de la historia, en cualquier orden. Tipo nuevo `recoger`, y las líneas `necesita_bandera` y `apunte` (`MISIONES/LEEME.md`). En el código, `Misiones.lista()` son las de la historia y `Misiones.todas()`, todas.
- **Cuaderno de campo:** fila «Apuntes» (solo si hay alguno), encima de la primera alimaña.
- **Aviso de misión:** si la persona del siguiente paso está dentro de una casa del mapa, el «!» sale sobre la puerta de esa casa.
- Prueba: `pruebas/casas.gd` (parte de la partida que deja humo.gd): entra y sale andando de las cinco casas y cumple las cinco secundarias.

## Cambios del 14-12: hierba que se mueve, revanchas y sonido

- **Hierba que se mueve** (`codigo/hierba_viva.gd`, `datos/hierba_viva.json`): cada 20 a 40 segundos una mata de hierba alta a la vista se agita 7 segundos; pisarla mientras se mueve da un encuentro seguro de esa zona, con más raras de lo normal (el peso de `encuentros.json` multiplicado por la rareza de `alimanas.csv`). Respeta `solo_noche`, el amuleto del creador y las zonas sin encuentros. Dibujos: `arte/casillas/<hierba>_mueve1.txt` y `_mueve2.txt` (`python3 herramientas/hierba_mueve.py` los rehace desde el dibujo quieto). En las pruebas el reloj está parado salvo que la prueba lo encienda.
- **Revanchas** (`codigo/revanchas.gd`, `datos/revanchas.json`): un entrenador ya vencido vuelve a retar cuando se han andado 300 pasos: bocadillo «¿?» sobre la cabeza (`arte/iconos/revancha.txt`) y pregunta «¿La revancha?» al hablarle o al cruzar su vista. Se puede decir que no; no se acerca ni tapa el paso. Su equipo sube de 3 a 5 niveles (2 más por cada revancha ya ganada) y cambia de etapa si su ficha lo dice. Ganar da la mitad de las perras de la primera vez (20 como poco). No hay revancha de jefes ni de rivales de misión.
- **Música y sonidos** (`codigo/sonido.gd`, `sonido/partituras.json`): todo propio y sintetizado por el juego al vuelo; no hay ficheros de audio. Cinco músicas (ciudad, campo, sierra, combate salvaje, combate de entrenador) escritas como partitura de texto; efectos cortos y un sonido por alimaña. Menú → «Sonido: sí/no» (se guarda en el aparato). En el navegador no suena nada hasta el primer toque. Para oírlo fuera del juego: `godot --headless --path . -- --prueba=res://herramientas/sonidos_muestra.gd --guardado=/dev/null --muestras=<carpeta>`.
- Prueba: `pruebas/tanda1.gd` (parte de la partida que deja humo.gd); capturas: `pruebas/tanda1_fotos.gd`.

## Cambios del 14-12: progresión de alimañas

- **64 ataques y 38 alimañas** (8 nuevas, todas crías o jóvenes de las que ya había, más el Navajero). Tabla de ataques con columna `efecto` (`datos/ataques.csv`); lista y reglas en `ALIMANAS/LEEME.md`, «Efectos».
- **Efectos en combate** (`codigo/alimana.gd`, apartado de efectos; `codigo/combate.gd` los enseña por la caja de texto): bajar ataque, defensa o puntería del rival, subir ataque o defensa propios, golpear antes, curarse la mitad del daño y aturdir. Por pasos, con tope 2, y se borran al acabar el combate o al cambiar de alimaña. Números en `datos/config.json`, apartado `efectos`.
- **El rival** elige al azar entre sus ataques, pero nunca uno de solo efecto dos turnos seguidos ni uno cuyo efecto ya esté al tope (`Alimana.ataque_de_maquina`).
- **Quinto ataque:** el jugador elige cuál olvida o que no aprenda el nuevo (`Combate._quinto_ataque`). Los rivales, como antes.
- **Evoluciones:** iniciales a 14 y 28; Rayón → Hozón 14 → Navajero 28; Gabatín → Varetón 10 → Berreón 22; Crotorín → Crotora 12; Perdigón → Patirroja 9; Rastrojín → Barbona 18; Cuchareta → Charquera 7; Ululín → Granduque 18.
- **Partidas guardadas:** siguen valiendo. Cada alimaña conserva sus ataques; al subir de nivel repasa los ataques nuevos de los niveles que ya había pasado (`sabe_hasta`), y crece si ya está en el nivel nuevo o por encima.
- **Añadir alimañas o ataques** sigue siendo cosa de datos: fila en `datos/ataques.csv`, ficha de la alimaña y, si sale por el campo, `datos/encuentros.json`. El código no lleva nombres de especies ni de ataques.
- Pruebas: `pruebas/progresion.gd` (parte de la partida que deja humo.gd). `pruebas/medir_jefes.gd` no es una prueba: mide cada jefe con 15 combates de verdad por inicial.

## Cambios del 14-12: andar con pasos y muritos que se saltan

- **Andar:** el jugador alterna dos pasos por dirección (pierna y pierna, con los pies juntos entre uno y otro y un punto de balanceo) y al parar vuelve el dibujo quieto. Andar seguido encadena las casillas en el mismo cuadro, sin parón entre una y otra. Las personas que se acercan o se apartan y las ovejas que siguen también andan con sus pasos (`arte/LEEME_ARTE.md`).
- **Saltos:** el bancal (`U`) y los muritos de lado nuevos (`<` y `>`) se saltan con un saltito en arco, con sombra en el suelo y polvillo al caer; si existe el autoload `Sonido`, suena `efecto("salto")`. No se puede cortar a medias. Ver `MAPAS/LEEME.md`, «Mapas con barreras».
- Prueba: `pruebas/andar.gd` (parte de la partida que deja humo.gd; con ventana y `--fotos=<carpeta>` saca tiras de fotogramas).

## Cambios del 14-12: el zorro, el lince legendario y Volar

- **Inicial de fuego nueva: el zorro rojo** (D-POKEHISPANIA-ZORRO-INICIAL). Raposín → Rabascua (14) → Rabolumbre (28), con tres ataques nuevos: Zorrería, Salto del ratón y Hopo de lumbre. La Profesora Encina lo ofrece en la cesta donde estaba Pincelín (`MAPAS/laboratorio.txt`), y la regla del creador usa ya a Raposín. Dibujos de Javier, tal cual, en `arte/alimanas/`. Los textos del Cuaderno del zorro están «Sin contrastar». Quien ya tenga Pincelín, Pardillama o Lincandela los conserva y siguen creciendo igual; las pantallas `{inicial=pincelin}` tienen su versión `{inicial=raposin}` (`misiones.py` lo comprueba).
- **El lince, legendario:** Lincandela pasa a `capturable: no` (y sigue `salvaje: no`). En la Sierra de San Pedro, tras ganar al barquero (misión 29) y solo al amanecer o al atardecer (`datos/config.json`, «crepusculo»), en lo alto del bolo de granito junto al paso escondido espera **el Viejo del Risco**, un Lincandela de nivel 22: uno contra uno, sin red («Al lince no se le captura: se le deja vivir») y sin huir. Si pierdes, despiertas en Alburquerque y vuelve otra tarde; si ganas se va al monte para siempre, queda «visto» en el Cuaderno, te llevas el **pincel del lince** (recuerdo, en la Mochila) y la Dra. Blanco cierra. Líneas nuevas de los mapas: `MAPAS/LEEME.md`, «Un combate único a su hora».
- **Vuelo y Volar** (D-POKEHISPANIA-EQUIPO-PRUEBA-VUELO): ataque Vuelo (aire, 65, 95) que aprenden Zancanegra (24), Crotora y Crotorín (21) y Granduque y Ululín (20). Fuera de combate, Menú → Equipo → la alimaña → «Volar» abre el mapa de la región y lleva a un sitio ya visitado, junto a su punto de curar (Alburquerque, Alcántara) o a su entrada, con fundido y aleteo (`codigo/vuelo.gd`). No se vuela desde casas ni cuevas, con ovejas detrás ni a mitad de un rastro. Vale para cualquier partida.
- **Partida de creador:** una sola vez (bandera `equipo_vuelo_hecho`), `Creador.preparar()` deja el equipo en Lincandela + Zancanegra (nivel 40, sin mote, con Vuelo) y pasa las demás al arca; la regla de «mejor < 25 → iniciales» ya no vuelve a meter nada. Se guarda y sube por la vía normal.
- Pruebas: `pruebas/zorro.gd` y `pruebas/vuelo.gd` (parten de la partida que deja humo.gd). `pruebas/medir_jefes.gd` mide también al Viejo del Risco (con `--nivel_jefe=N` se prueba otro nivel).

## Cambios del 14-12: «Cambiar frase» (solo beta, solo creador)

- **Qué es:** con la marca de creador y sin sala de amigos, cada bocadillo de una persona, un cartel, un científico o un entrenador lleva abajo a la derecha una chapa ocre «Cambiar frase» (en ordenador, también la tecla **F7**). Si el texto llega a esa esquina, la chapa sale justo encima del bocadillo. Tocarla no pasa de página: abre un cuadro con quién habla, mapa, misión y «frase n de m», «Ahora: …» y «Mejor así:» con la frase actual para editarla (en el móvil con navegador, con el cuadro del navegador). «Mandar al Mac» llama a `pkh_nota_enviar` con tipo `frase`; la frase NO cambia en el aparato hasta que el Mac la cambie y publique la beta. La nota sale en Panel de la beta → «Tus notas».
- **Origen de la frase:** la nota lleva en `contexto` el fichero (`MAPAS/<mapa>.txt`, `MISIONES/<n>_….txt` o `datos/tienda.json`…), la línea, la clave (`texto`, `texto_entre`, `texto_inicio`, `al_entrar`…), la página dentro de esa clave, la frase tal cual se ve y tal cual está en el fichero (con su `{inicial=…}`), y `origen`: `completo`, `parcial` o `desconocido` (frases escritas en el código).
- **En el Mac:** `python3 herramientas/frases.py buscar "<frase>"` dice fichero, línea, clave y página; `python3 herramientas/frases.py aplicar <fichero> <linea> "<antigua>" "<nueva>"` cambia solo esa frase y falla si no está exacta (después, `mapas.py aplicar` o `misiones.py aplicar` y publicar la beta).
- Código: `codigo/cambiar_frase.gd`. Prueba: `pruebas/cambiar_frase.gd` (con ventana, `--resolution 540x1170 --tactil=1` o `960x720`; parte de la partida que deja humo.gd).

## Cambios del 14-12: tema común de los paneles (solo beta)

- **Un solo tema** (D-POKEHISPANIA-TEMA-PANELES, maqueta `tema_paneles_2026-12-14`): colores, medidas y piezas de dibujo comunes al final de `codigo/ui.gd` (`caja`, `tarjeta`, `fila`, `pastilla`, `contador`, `hoja`, `velo`, `cabecera`, `seguir`, `pestana_nombre`, `barra_t`, `icono`, `filas`, `pinta_hoja`). `PanelBeta.TEMA` (y con él «Esto está mal» y «Cambiar frase») toma de ahí sus colores de base; el panel táctil también.
- **Menú:** hoja que sube desde abajo con el mapa oscurecido, «Menú» y sitio · hora, las mismas opciones en el mismo orden con su icono redondo, y «Volver al juego» (en el ordenador, tarjeta a la derecha con la misma cabecera).
- **Diálogos:** el nombre de quien habla («Dra. Blanco: …») va en una pestaña oliva y el triángulo de seguir es azul. Respuestas en tarjeta, la elegida en miel con «▸».
- **Mochila y Misiones:** las mismas páginas de siempre, enseñadas como hoja de filas (contadores en pastilla negra; en Misiones, pestañas Historia / Secundarias / Cumplidas); la página que se lee marca su fila.
- **Equipo, Cuaderno, título, nombre y PIN, espera:** fondo claro, tarjetas de borde fino con sombra plana, fila elegida en amarillo claro.
- **Letra:** el proyecto no trae Nunito; se usa la del juego (Open Sans de Godot) engordada con `FontVariation` (`UI.letra(peso)`).
- **Sin cambiar:** la pantalla de combate (y los textos y menús mientras hay un combate abierto) conserva su aspecto; teclas, opciones y textos son los de antes.
- Prueba: `pruebas/tema.gd` (con ventana y `--cap=<carpeta>`) abre cada panel y saca su captura.

## Cambios del 14-12: «Editor de mapas» (solo beta, solo creador)

- **Qué es:** Menú → Creador → «Editor de mapas», solo con la marca de creador y sin sala de amigos (sin la marca no sale la opción y el código no abre nada ni llama al servidor). Pinta una rejilla sobre el mapa en que estás, con la barra «EDITOR · <MAPA> · N cambios», «Deshacer» y «Salir», y la paleta **Arbusto** (`b`), **Quitar**, **Piedra** (granito, `Z`), **Hierba** (la hierba alta del mapa, la de su zona de encuentros), **Cartel** (pide el texto) y **Persona** (pide nombre y frase). Lo puesto lleva un borde ocre de rayas. Si un cambio deja sin llegar andando, desde donde estás, a una salida o a alguien a quien antes se llegaba, avisa «Esto cierra el paso…» (o «Esto te deja encerrado…») y marca con un aro lo que se pierde: es un aviso, no se prohíbe.
- **Manejo:** en el móvil se toca la casilla con el dedo; el mapa se mueve arrastrándolo o con la cruceta pequeña de la paleta, que va donde el panel de botones. En ordenador: clic pone, arrastrar mueve; flechas + espacio/Z/Intro ponen en el recuadro blanco; teclas 1-6 eligen; Retroceso o Ctrl+Z deshacen; P prueba; Esc sale (pregunta si hay cambios sin mandar).
- **Quitar:** lo puesto vuelve a como estaba; un arbusto o una piedra del mapa pasan a hierba; un cartel, una persona o una cosa sueltos se quitan. Lo que tiene id, guion o banderas (misiones) no se quita desde aquí.
- **«▶ Probar andando»:** los cambios solo en memoria; se anda (flechas o cruceta), lo puesto es sólido o se pisa como en el juego y los carteles y personas nuevos se leen con «Hablar · Ver». Ni salidas, ni encuentros, ni misiones. «Volver al editor» devuelve al jugador a su casilla. Al salir del editor el mapa es el de siempre: el editor no cambia ningún fichero.
- **«Mandar al Mac»:** llama a `pkh_nota_enviar(nombre, pin, 'mapa', {mapa, sello_beta, texto, cambios: [{x, y, antes, despues, que, texto?, nombre?, sprite?, quitar?}], contexto})`; `antes` y `despues` son letras de `MAPAS/LEEME.md`. Tope del servidor: 400 cambios por nota (el editor no deja poner el 401). Sale «Enviada al Mac · Nota n.º X» y la nota en Panel de la beta → «Tus notas» («Mapa · Badajoz, N cambios»).
- **En el Mac:** `python3 herramientas/nota_mapa.py ver <nota.json>` y `python3 herramientas/nota_mapa.py aplicar <nota.json> [--seco]` (la fila de `pkh_notas` en JSON). Comprueba casilla a casilla que la letra del fichero es la de `antes` (si no, no toca nada), escribe las letras nuevas, añade las COSAS de carteles y personas, borra las que se quitan, pasa el verificador de `mapas.py` sobre una copia y solo entonces escribe. Después, `python3 herramientas/mapas.py aplicar` y publicar la beta. Con `--carpeta OTRA` trabaja sobre otra carpeta (pruebas).
- Código: `codigo/editor_mapas.gd`, con enganches cortos en `codigo/creador.gd` (la opción), `codigo/mundo.gd` (`desplazo_editor`, para mover la cámara sin mover al jugador) y dos colores en `PanelBeta.TEMA`. Prueba: `pruebas/editor_mapas.gd` (con ventana, `--resolution 540x1170 --tactil=1` o `960x720`; parte de la partida que deja humo.gd; prueba también `nota_mapa.py` sobre una copia de `MAPAS/`).

## Cambios del 14-12: modo creador más claro (solo beta, solo creador)

- **Qué es** (D-POKEHISPANIA-MODO-CREADOR-CLARO, maqueta `maqueta_modo_creador_claro_2026-12-14`): Menú → Creador abre la hoja «Modo creador» («Solo lo ves tú. No cambia el juego de nadie más.») con tres bloques: **Moverte** (Ir a un mapa, Andar rápido, Atravesar paredes), **Probar** (Alimañas salvajes, Entrenadores te retan, Laboratorio de combates, Personajes de este mapa) y **Decidir y corregir** (Panel de la beta, Editor de mapas). Cada opción lleva icono redondo, una línea de ayuda y, a la derecha, «›» si abre otra pantalla o un interruptor que cambia al tocarlo (con teclado o mando: arriba/abajo y aceptar). «Cerrar» abajo.
- **Nombres nuevos, lo mismo por dentro:** «Atravesar paredes» es el `fantasma` de antes; «Alimañas salvajes» es el `amuleto` al revés (encendido = salen); «Entrenadores te retan» es `sin_retos` al revés (encendido = te retan). Lo que se guarda en la partida no cambia.
- **Editor de mapas** sale siempre; cuando no se puede abrir (sala de amigos abierta, sin mapa a la vista) va en gris con «Ábrelo andando por un mapa» y tocarlo no hace nada.
- Código: `Creador.filas_menu()` y `Creador.menu()` (`codigo/creador.gd`); el dibujo, al final de `codigo/ui.gd` (`creador_plan`, `creador_pinta`, `creador_fila`, `interruptor` y los iconos nuevos); lo pintan `Dialogo._pinta_creador` (ordenador; si no caben todas las filas, se corre hasta la elegida) y `PanelTactil._pinta_creador_t` (móvil; en pantallas bajas encoge). Una opción nueva del creador = una fila más en `filas_menu()` y su caso en `menu()`.
- Prueba: `pruebas/creador_menu.gd` (con ventana, `--resolution 540x1170 --tactil=1`, `540x960 --tactil=1` o `960x720`; parte de la partida que deja humo.gd).

## Cambios del 14-12: personajes que entran y salen de escena (solo beta)

- **Norma** (D-POKEHISPANIA-PERSONAJES-EN-ESCENA): nadie habla «desde la nada». En cualquier texto del mapa o de una misión, si la página empieza por un nombre («Dra. Blanco: …») y ese personaje no es con quien se habla ni está a tres casillas o menos, entra andando antes de que se lea: desde su sitio si está en el mapa (lo que se ve andar son las últimas diez casillas), o por la salida, puerta o borde más cercano si no está. Se pone junto al jugador (que se vuelve hacia él), dice lo suyo con su nombre en la pestaña y, al acabar el texto, se va por donde vino. La caja de texto se esconde mientras anda.
- **Órdenes de guion** delante de una pantalla: `{entra=quién [desde col,fila|borde]}`, `{sale}`, `{sale=quién}` y `{voz}` (llamada: no entra, y el nombre lleva un teléfono). Ver `MISIONES/LEEME.md`, «Personajes en escena».
- **Repaso de las misiones 1-29 y S1-S5:** hablaban sin estar la Dra. Blanco tras el Viejo del Risco (ahora sube por la boca de la cueva y se va), el cazador al encontrar a Canelo (misión 4: entra por el camino del jaral) y, apareciendo de golpe, la Dra. Blanco al mirar la cámara y Tomasa al ganar al cabecilla (misión 27: llegan andando a su sitio). En las demás habla la persona con la que se está o alguien que está al lado. No hay ninguna llamada en los textos de hoy.
- **No hay escena** en combate, con otra pantalla abierta, en las hojas de mochila y misiones ni cuando el creador lee «Personajes de este mapa».
- Código: `codigo/escena.gd`; enganches en `Principal.decir()` y `hay_escena()`, `Dialogo` (`escena`, `en_escena`, `_pagina_nueva`), `Mundo` (`sin_escena`; limpia al cargar un mapa) y el panel táctil (sin botones mientras alguien anda). Prueba: `pruebas/escena.gd`.

## Cambios del 14-12: casas con puerta y gente dentro, en extremeño (para todos)

- **Decisión de Javier** (D-POKEHISPANIA-TODOS-HASTA-ALCANTARA): toda casa que se ve tiene puerta y se entra. Las 11 que faltaban (4 en Alburquerque, 4 en Alcántara, 2 en Mérida y el cortijo de la dehesa del norte) tienen interior propio, con una o dos personas que hablan en **extremeño** y cuentan cosas del juego y de Extremadura; tres de ellas regalan algo una vez. Tabla y normas de esa habla en `MAPAS/LEEME.md`.
- La cortijera ya no dice que el cortijo está cerrado.
- **Partidas guardadas:** nada cambia en la partida. Solo si alguien guardó en una casilla donde ahora hay una casa (Alcántara, fila 5), al continuar aparece en la casilla libre más cercana (`Mundo.desatascar()`, llamado al cargar la partida).
- Prueba: `pruebas/casas_extremeno.gd` (todas las casas de todos los mapas tienen puerta a un interior; entra andando en las 11 nuevas, habla con las 19 personas, coge los 3 regalos y sale por el felpudo).

## Cambios del 14-12: al Volar se ve echar a volar (solo beta)

- Añadido de Javier al encargo del vuelo («que parezca que echamos a volar»). En vez del fundido a negro: 1) el ave llega aleteando junto al jugador, él se sube y despegan en diagonal, con la sombra alejándose por el suelo; 2) cielo con nubes que pasan y el ave cruzando (por debajo se cambia de mapa); 3) bajan desde arriba al punto de llegada, la sombra crece, aterrizan con polvillo, el ave se va y el jugador queda **mirando abajo**. Unos 2,6 segundos; suena el aleteo al despegar y al aterrizar. Mientras dura no se puede andar.
- Dibujos propios del aleteo (3 por ave, 48 × 32): `arte/vuelo/ciguena_*.txt` (Crotora y Crotorín), `ciguena_negra_*.txt` (Zancanegra) y `buho_*.txt` (Granduque y Ululín). Los dibuja `herramientas/dibujos_vuelo.py`; otra especie que aprenda Vuelo usa la cigüeña hasta que tenga los suyos (`Vuelo.dibujo_de`).
- Código: `codigo/vuelo.gd` (`volar`, `_animar`, `pintar`) y `Mundo._vuelo` (lo pinta `Mundo._draw` al final). Prueba: `pruebas/vuelo.gd` (fases en orden, jugador subido, cielo, sin poder andar, mira abajo, los 9 dibujos).

## Cambios del 14-12: mirar las cosas (solo beta)

- Decisión de Javier (D-POKEHISPANIA-MIRAR-COSAS): «si me pongo delante del teatro romano y le doy a hablar tiene que decirme: el teatro romano…». «Hablar · Ver» mirando a una casilla notable saca un texto corto. Lo genérico va en el campo `mirar` de cada letra de `datos/casillas.json` (37 letras, 58 frases) y los monumentos en un bloque `MIRAR` por mapa (23 zonas: teatro y puente romano de Mérida, Alcazaba y torre de Espantaperros, torre de Bujaco, campanario, soportales y fuente de Cáceres, puente de Alcántara, castillo de Luna, presa y embalse, ríos, charcas y huertas). Las casillas vacías no dicen nada. Cómo se escribe: `MAPAS/LEEME.md`, «Mirar las cosas».
- Código: `Mundo.texto_mirar()` e `interactuar()`; `herramientas/mapas.py` (bloque MIRAR) y `frases.py` (los encuentra). Prueba: `pruebas/mirar.gd`.

## Cambios del 14-12: Badajoz nuevo, con sus monumentos, y la riada del Puente de Palmas (solo beta)

- **Mapa** (`MAPAS/badajoz.txt`, 40 x 30): el norte arriba, con el Guadiana por encima de la ciudad. Puente de Palmas en vertical (letra nueva `!`) como salida norte, con el hornabeque y la cancela de la misión 20 al otro lado; Puerta de Palmas con dos torreones redondos (letra nueva `@`); paseo del río; Alcazaba con la torre de Espantaperros y la Puerta del Capitel; Plaza Alta con soportales y fuente; Catedral; salida ancha al este. Tu casa, la espartería y el laboratorio son los de antes, recolocados (puertas 3,15 / 17,15 / 4,25). El puente cortado a Elvas ya no está: el obrero está en la Puerta de Palmas. Las misiones de la historia no cambian.
- **Interiores nuevos**: `museo` (en la Alcazaba, con la guía y tres piezas) y `catedral` (regla de la casa: todo edificio con puerta se entra y dentro hay algo que hacer).
- **Hablar · Ver**: los nueve textos del diseño (bloque `MIRAR` del mapa y el cartel del paseo), tal cual.
- **Dos entrenadores que te ven**, solo cuando ya llevas una alimaña: el pescador del paseo (Barbillo 3, Galapozo 4) y la chica de la Plaza Alta (Crotora 4, Charquera 5).
- **Secundarias S6 a S9** (`MISIONES/S6…S9`): la riada (galápagos varados, camalote en los ojos del puente, Vicente y sus Orejarrojas de nivel 5 y 6) y la campana de Espantaperros. Remigio entra andando en escena al acabar la S8. Banderas: `riada_empieza`, `camalote_en_el_puente`, `vicente_en_el_puente`, `riada_palmas`.
- **Partidas guardadas**: quien guardó en una casilla del Badajoz viejo que ahora es agua, muro o un rincón cerrado aparece en la casilla libre más cercana desde la que se llega a una salida (`Mundo.desatascar()`).
- **Motor**: `pretil_lados` en `datos/casillas.json` (pretil del puente vertical); letra `&` (carrizal que no se pisa); `Misiones.al_lograr()` cumple también las secundarias con `sola: si`.
- **Prueba**: `pruebas/badajoz_riada.gd` (todo andado: casas, salidas, los nueve textos, los dos entrenadores, S6 a S9 y diez partidas viejas). Diseño: Drive `POKEHISPANIA/diseno_badajoz_riada_2026-12-14.md`.

## Cambios del 14-12, tarde: carteles de sitio

- **Cartel al entrar en cada sitio** (`codigo/cartel_sitio.gd`, `datos/carteles.json`): al cruzar una salida de un sitio a otro (no al entrar o salir de una casa, un jaral o una cueva del mismo sitio) hay un fundido y, la primera vez, un cartel con el tema del juego: NOMBRE y subtítulo, «¿Sabías que…?» y «Aquí descubrirás…». Se salta tocando o con aceptar (en el móvil, además, «Seguir» en el panel). Las demás veces solo sale una banda con el nombre 1,8 s, sin parar el juego. Lo visto va en la partida (`carteles`, y `sitio` = último sitio con cartel).
- **Un sitio nuevo:** otra entrada en `datos/carteles.json` con sus `mapas` de fuera; mientras no tenga textos, solo sale la banda.
- En las pruebas los carteles están apagados salvo con `--carteles=1`. Prueba: `pruebas/carteles.gd` (parte de la partida que deja humo.gd; con ventana y `--cap=<carpeta>` deja capturas).
- `pruebas/tanda1.gd` falla en «la mata saca raras bastante más a menudo» desde antes de estos cambios (4 de 4 pasadas sobre la fuente 2a13647): pendiente de mirar.
- **Zapatillas y modo lento (14-12, tarde):** con las zapatillas puestas se va al trote (×1,8, como antes) y con ellas quitadas, despacio (desde «andar más cómodo»: 7 y 4 casillas por segundo; `paso_lento` queda en 1). Quien todavía no tiene zapatillas anda al paso de siempre (×1). El botón del panel dice «Al trote» o «Despacio» y al cambiar sale un aviso corto abajo del mapa.
- **Carteles de sitio, corregido el mismo 14-12 (Javier: «demasiada info»):** se quitó el cartel grande con «¿Sabías que…?» y «Aquí descubrirás…». Queda solo la banda con el nombre y el subtítulo (1,8 s, sin parar el juego), también la primera vez. Lo del párrafo anterior sobre el cartel entero ya no vale. Los textos largos siguen en Drive (`carteles_de_sitio_2026-12-14.md`).

## Tramo 5 «Tajo arriba»: mapas (14-12, solo beta)

- 16 mapas nuevos (Riberos del Tajo, Garrovillas, el monte de las jaras `jaraltajo_1…5` y `_centro`, Villarreal de San Carlos, Salto del Gitano y sus interiores) del parche de Drive `POKEHISPANIA/tajo_arriba_2026-12-14`. Se abre el norte de Alcántara. Textos PROVISIONALES: las misiones 30-38 van en otro encargo.
- **Cambiado al meterlo:** la jefa es **Herminia la Buitrera** (antes Petra; ids `herminia_buitrera`, `ayudante_herminia`, `herminia_villarreal`) y la colmenera **la Maruja** (antes la Visi; id `maruja`); el castúo fuerte de los textos se suavizó según las fichas de personajes; las entradas al monte desde Garrovillas y Villarreal pasan a 3 casillas (norma de salidas anchas); Garrovillas va en la celda [12,7] y Monfragüe en la [15,7] del mapa de región (chocaba con la Sierra de San Pedro), con codos en sus rutas; la cría `perdigon` de dos zonas nuevas pasa a `patirroja` (salía pasada de su nivel de crecer); el pescador que tapa el puente baja de 13 a 12; el perfil de creador ya puede viajar a un sitio que no se llama como su mapa.
- Medida de jefes (`pruebas/medir_jefes.gd`, casos nuevos al final de CASOS).

## Andar más cómodo (14-12, tarde; solo beta)

Todo en `codigo/mundo.gd` (la cruceta del panel no se ha tocado). Prueba: `pruebas/andar_comodo.gd`.

1. **Girar sin dar paso:** parado y mirando a otro lado, un toque de menos de `GIRO_MS` (100 ms) solo gira; mantenido, anda. Si ya mira hacia ahí o viene andando, no hay espera.
2. **Chocar se nota:** al empujar contra algo que no se pisa mueve las piernas en el sitio y suena «choque» (`codigo/sonido.gd`), como mucho cada `CHOQUE_CADA` (0,34 s).
3. **Velocidades:** `VEL` = 4 casillas por segundo al paso; con zapatillas 7 (`velocidad` 1,75 en `datos/objetos.json`). Sustituye al «×0,55» del modo lento de las 17:18: sin zapatillas ahora es 4 (antes de hoy era 6). El perfil de creador sigue a 18.
4. **Al cerrarse un texto, menú o combate** con la flecha apretada no se echa a andar hasta soltarla.
5. **Varias flechas apretadas:** manda la última (`dir_apretada()`).

## Tramo 6 «Cerezos y gargantas»: mapas (14-12, solo beta)

- 11 mapas nuevos (Vía de la Plata, Plasencia, Valle del Jerte, Cabezuela, Garganta de los Infiernos y seis interiores) del parche de Drive `POKEHISPANIA/plasencia_jerte_2026-12-14`. Textos PROVISIONALES (misiones 39-46 en otro encargo). El oeste del Salto del Gitano sigue con vallas hasta la bandera `hecha_correo_herminia`, que **todavía no la pone nadie** (la pondrá la misión del correo, encargo de textos de Tajo arriba): hoy solo se entra con el perfil de creador.
- **Cambiado al meterlo:** Cabezuela dejaba en la garganta en 4-6,28 (ya pasado el puzle de los saltos); ahora en 26-28,28, enfrente de su salida. La cría `perdigon` de dos zonas pasa a la forma crecida o a otra común. «El zagal del tío Anselmo». Bandas de sitio nuevas en `datos/carteles.json` (Riberos, Garrovillas, Monfragüe, Vía de la Plata, Plasencia, Valle del Jerte y Garganta), con subtítulos puestos por la máquina.
- Sin hacer: la casilla «piedra en el agua» (las piedras son `H` y los saltos se ven como muritos); medir a los jefes del tramo.

## Nombres y castúo ligero (14-12, solo beta)

- Norma: `fichas_personajes_2026-12-14 (1).md` en Drive `POKEHISPANIA/`. Leerla antes de escribir o cambiar textos de personajes.
- Las 11 casas de Mérida, la dehesa, Alburquerque y Alcántara (y la cortijera de la dehesa) hablan en castúo ligero: fuera «er», «pa», «mu», «jacen», «dicin», «ehto»…; queda como mucho un giro por pantalla. `pruebas/casas_extremeno.gd` ahora comprueba que NO salgan las formas fuertes (lista `PROHIBIDAS`).
- Nombres: «la tía Visita» (cortijo), «Eusebio, el cazador» (jaral de la Siberia y misión 4), «el tío Anselmo» en la sierra y la misión 28 («Las ovejas del tío Anselmo»), y el tío Fabián dice que su hijo Ramiro descorcha ahora en la sierra.

## La instancia del Ayuntamiento y la pestaña «Jugadores» (14-12, solo beta)

- **Para qué:** que cualquier jugador pueda decir qué le gusta, qué falla o qué pide, sin botón: yendo al Ayuntamiento de Badajoz (puerta en la plaza, al lado de la Catedral; mapa `ayuntamiento`) y rellenando una instancia en la ventanilla.
- **Dónde está:** `codigo/instancia.gd` (el papel), guion `instancia` en `codigo/mundo.gd` (el funcionario), `MAPAS/ayuntamiento.txt`. Las frases del funcionario están en `Instancia.FRASES`, en castúo ligero (el encargo las traía en castúo fuerte; mandan las fichas).
- **Qué viaja:** asunto, texto (3 a 500 letras), mapa y sello de la versión; el nombre y el PIN solo si la partida está guardada en internet y no se marca «Anónimo». Ningún dato personal ni clave nueva. Los topes (5 al día por partida, 100 anónimas, 300 en total) los pone el servidor.
- **Servidor:** `supabase/20261214155020_pkh_instancias_ayuntamiento.sql` (copia idéntica de la migración que aplicó el coordinador; md5 comprobado).
- **Panel de la beta:** tercera pestaña «Jugadores · N» (N = sin leer; se pide al abrir el panel). Tarjetas con firma, sitio, hora, versión y chapa de asunto; «Leído» y «Mandar al Mac» (crea una nota de tipo `instancia`, que sale en «Tus notas»). Las leídas, apagadas y sin botones.
- **Prueba:** `pruebas/instancia.gd` (52 comprobaciones con el servidor simulado de `pruebas/panel_beta.gd`).

## «Qué hay y qué falta» (14-12, solo beta)

- **Qué es:** Modo creador > Decidir y corregir > «Qué hay y qué falta»: todo lo pedido para el juego y su estado (para todos, en tu beta, en marcha, pedido, parado). Solo se lee. `codigo/obras.gd`; prueba `pruebas/obras.gd`.
- **De dónde sale:** tabla `pkh_obras` (migración copiada en `supabase/20261214172758_pkh_obras_lista.sql`), leída con `pkh_panel_obras` (nombre + PIN + creador). Sin la marca no hay opción ni llamadas.
- **Quién la mantiene:** el Mac, en cada vuelta, a partir de la cola: DECIDIDO sin empezar = pedido; EN_CURSO = en_marcha; publicado en beta = en_beta; pasado a la estable = para_todos; esperando a Javier = parado, con el motivo. Una fila por encargo que vería un jugador, con título y resumen sin ids ni jerga.

**Tres velocidades y zapatillas regaladas (14-12).** A pie y sin zapatillas se va a 4 casillas por segundo (la de serie); con las zapatillas puestas, a 7; en bici, a 9 (`velocidad_bici` en `datos/config.json`; la bici aún no se consigue en ningún sitio). El creador con «Andar rápido» sigue a 18. Una partida nueva empieza SIN zapatillas: las regala la Fermina en Badajoz (19,22), que llama al jugador al pasar por el cruce (`guion: regalo`, con `objeto`, `bandera`, `texto`, `texto_como` y `texto_despues`; con `vista` y `mira` llama como un entrenador, sin combate). Quien ya las tenía las conserva. Cuando exista la plaza de «La Alimaña Inglesa», la Fermina se muda allí. Prueba: `pruebas/velocidades.gd`.

**Cruceta grande con sensación de joystick y «Colocar mandos» (14-12).** La cruceta mide el 49 % del ancho (antes el 38 %) y se sigue viendo como cruceta. La dirección sale del ángulo del pulgar en un círculo de 0,85 lados alrededor del centro, que sigue contando por encima del borde del panel. Empuje corto (a menos de 0,20 lados del centro) = solo gira, sin dar paso; más allá, anda; para volver a solo girar hay que bajar de 0,15 (que no tiemble). La cruz se ladea hacia el lado empujado: 1,8 % del lado al girar y 4 % al andar, con el brazo más oscuro. Vibra solo al cambiar de dirección. En el Menú, «Colocar mandos»: el centro de la cruceta va donde se apoya el pulgar, acotado para que quepa entera; «Hablar · Ver» pasa al otro lado y la fila de herramientas y Menú se queda debajo o encima según dónde caiga. Se guarda con la partida (`mandos`: x en ancho, y en alto de pantalla). «Volver a como estaba» lo borra. Constantes en `codigo/panel_tactil.gd` (`CRUZ_TAM`, `CRUZ_ALCANCE`, `CRUZ_GIRO`, `LADEO_*`). Prueba con ventana: `pruebas/joystick.gd` (`--tactil=1`).

**Versiones numeradas y Novedades (14-12).** Cada paso a todos es una versión con número: v0.5, v0.6… (sube 0,1 cada vez que Javier dice «pásalo a todos»; no hay fecha fija). `datos/version.txt` lleva dos líneas: el sello de la publicación y el número de la **próxima** versión para todos; la beta enseña «v0.X beta» y, al pasar, ese mismo paquete es la «v0.X». El número sale pequeño en la pantalla de título («PokeHispania v0.5 · sello») y en el Menú («Novedades · v0.5»; en el juego no hay pantalla de Ajustes). `datos/novedades.json`: número → de 3 a 6 líneas «Título corto: detalle», en lenguaje de jugador; hay que rellenarlo ANTES de publicar la beta que se va a pasar, porque el paso no reconstruye el paquete. La hoja «En esta actualización» (debajo, pequeño, «PokeHispania v0.X»; lista numerada 1, 2, 3…; botón «¡A jugar!») sale sola a todos al abrir el juego, antes de entrar en la partida, una vez por versión y por aparato (`user://novedades.json`), y se vuelve a ver en el Menú. `herramientas/pasar_a_todos.sh` comprueba que la beta publicada es la del fuente de ahora, con ese número y con sus novedades; si no, no pasa. Al terminar sube el número del fuente y lo dice. Código: `codigo/version.gd`. Prueba: `pruebas/novedades.gd`.

**Badajoz grande, etapa 1 (14-12).** Según el plano v8: `vivero` (la otra orilla: avenida de Elvas con las cabezas de los puentes Real, de la Universidad y de Palmas; hospital, que cura; autovía de Portugal cortada con vallas y la obrera; calle Luis Chamizo hasta la salida de Alburquerque, donde está ahora la cancela de la misión 20) y `paseo_oeste` (Paseo Fluvial: puentes Real y de la Universidad, pinar con columpios, bares; al oeste el Guadiana gira al sur). Interiores: `hospital`, `vivero_casa`, `bar_ribera`, `discoteca`. El `badajoz` de siempre sale ahora por el norte (9-11,0) a El Vivero y por el oeste (0,8-10) al paseo. En la ciudad nadie reta al verte. Los seis mapas salen de `herramientas/generadores/badajoz_grande_etapa1.py` (se pueden retocar a mano después: el generador no se vuelve a pasar solo). Faltan, por etapas: paseo este con San Fernando y Madrid cortada, Santa Marina con La Alimaña Inglesa, Valdepasillas y Cerro de Reyes, carretera de Olivenza con el Nuevo Vivero y las dehesas, Olivenza, la Alcazaba por dentro, el casco (Plaza de España, Castelar, teatro, cabezudos, recados S10 a S15) y el mapa de la ciudad. Prueba: `pruebas/badajoz_grande.gd`.

**Badajoz grande, etapa 2 (14-12).** `santa_marina` (al sur del casco): entran por arriba la avenida de Santa Marina (desde `paseo_oeste`, sur, 27-29) y la calle San Juan (desde `badajoz`, sur, 18-20). «La Alimaña Inglesa» (parodia inventada, sin logo) tiene cinco plantas: `alimana_inglesa` (redes), `_1` (botica), `_2` (plantas y semillas: solo se mira), `_3` (ropa) y `_azotea` (vistas de la ciudad). Se sube por la escalera de arriba a la derecha (10,1) y se baja por la de la izquierda (1,1). Cada planta que vende lleva `puesto:` y en `datos/tienda.json` un `surtido_<puesto>` (solo esos artículos) y sus `textos_<puesto>`. Dos torres de pisos (`torreN_portal`, `torreN_piso1`, `torreN_piso2`) con el mismo sistema de ascensor. La Fermina (zapatillas) está ahora en la plaza de la tienda, mirando a la avenida; en el casco, la Juani manda allí a quien no las tiene. En Badajoz no se pelea: el pescador del paseo y la chica de la Plaza Alta están en `vegas`. Ojo con los nombres: si dos personajes se llaman igual, las escenas que buscan a quien habla por su nombre se confunden (pasó con un «Eusebio»). Generador: `herramientas/generadores/badajoz_grande_etapa2.py`. Prueba: `pruebas/badajoz_grande2.gd`.

**Badajoz grande, etapa 3a (14-12).** `valdepasillas`: la avenida de Sinforiano Madroñero entra por arriba (desde `paseo_oeste`, sur, 3-5, junto al Puente Real) y baja en diagonal hasta el Cerro de Reyes, de donde se sale al este a `santa_marina` (su avenida de abajo, oeste, 0,12-14). La carretera de Olivenza (sur, 26-28) queda cortada con vallas hasta que exista. Parque con césped alto (`hierba y: valdepasillas_parque` en `datos/encuentros.json`: gazapos, erizos y cigüeñas de nivel 3 a 5, jabalíes de noche) y sin entrenadores. Cuatro casas con interior: `valdepasillas_bloque`, `pena_blanquinegra`, `cerro_casa` y `churreria`. Generador: `herramientas/generadores/badajoz_grande_etapa3a.py`. Prueba: `pruebas/badajoz_grande3.gd`.

**Badajoz grande, etapa 3b (14-12).** `carretera_olivenza` (sale del Cerro de Reyes, sur de `valdepasillas`, 26-28,29, y baja al suroeste junto al Guadiana): estadio Nuevo Vivero con aparcamiento y taquillas (`nuevo_vivero` por dentro: grada y césped; el utillero da la secundaria S16, «El balón del Nuevo Vivero», cuyo balón está en el césped alto del jardincillo de `valdepasillas`, 16,21); dehesas de toros bravos tras cercas cerradas (los toros llevan `adorno: si`, ver `MAPAS/LEEME.md`; dibujo propio `arte/personas/toro.txt`), con el cortijo `cortijo_toros` (ojo: `cortijo` a secas ya existía, es el de la dehesa del norte); hierba `j` con la zona `dehesa_olivenza`. `olivenza` (sur, 12-14): plaza, castillo (se mira), iglesia de la Magdalena (`olivenza_iglesia`), dulcería (`olivenza_dulces`) y la casa de la avó Glória (`olivenza_casa`), que cura; la gente mezcla español y portugués; al oeste, el Puente de Ajuda roto. No está hecho el partido de los domingos del diseño (eran tres combates en la grada, y en la ciudad ya no se pelea). `herramientas/misiones.py` ordena ahora los ficheros con orden natural (S9 antes que S16). Generador: `herramientas/generadores/badajoz_grande_etapa3b.py`. Prueba: `pruebas/badajoz_grande4.gd`.

**Badajoz de la maqueta v6, primera entrega (14-12, D-POKEHISPANIA-BADAJOZ-CIUDAD-V6).** `MAPAS/badajoz_v6.txt`: un solo mapa de 100 × 130 con la ciudad entera según la maqueta de Javier (Guadiana con sus cuatro puentes, Alcazaba, Plaza Alta, Catedral, casco, Castelar, Ronda del Pilar, Santa Marina con sus torres, La Alimaña Inglesa, parque de la Legión, bulevar, Valdepasillas, la otra orilla con San Cristóbal, El Vivero, la Universidad, el estadio y la dehesa de toros, San Roque y las huertas). 83 dibujos nuevos en `arte/` y 64 letras nuevas en `datos/casillas.json`. El juego pinta ahora dibujos de más de una casilla (`MAPAS/LEEME.md`, «Dibujos grandes»). Se entra, de momento, por un paso provisional al sur del Badajoz de siempre (sale al Puente de la Autonomía). **Segunda entrega (14-12):** las 78 casas se entran (`MAPAS/v6_c01.txt` a `v6_c78.txt`, hechas con `herramientas/generadores/badajoz_v6_casas.py`, ya pasado): en cada una vive alguien con su frase y hay dos rincones que mirar; en 9 curan a las alimañas, en 9 te dan algo (ungüento, caldo, redes) y dos son tiendas (ultramarinos y espartería, en `datos/tienda.json`). **Lo que falta:** mudar la historia y los recados del Badajoz viejo, y unirlo con las Vegas, Olivenza y la dehesa del norte. Prueba: `pruebas/badajoz_v6.gd`.

**«Nuevo en tu beta» (14-12, D-POKEHISPANIA-NOVEDADES-BETA).** Cada publicación en beta sube un tercer número (`v0.6.1 beta`, `v0.6.2 beta`…; línea 3 de `datos/version.txt`, vuelve a empezar con cada versión para todos) y lleva sus líneas en `datos/novedades_beta.json`: por cada cosa, `que` (34 letras), `donde` (100), `mirar` (100) y `mapa` opcional («id columna,fila»). `herramientas/publicar_web.sh` **no publica sin ellas** (`herramientas/novedades_beta.py comprobar <número>`). Con la marca de creador y en la beta, al entrar en la partida sale la hoja «Nuevo en tu beta · v0.6.X» una vez por subida y aparato (`user://novedades_beta.json`), con todas las subidas que no se hayan visto, la más nueva arriba, de tres en tres puntos; cada punto con sitio ofrece «Llévame allí»; abajo, «Ver en el Panel» y «¡A probar!». Se vuelve a ver en Modo creador > Decidir y corregir > «Novedades de la beta». Los jugadores no ven nada de esto (siguen con «En esta actualización» al pasar a todos). Código: `codigo/novedades_beta.gd`. Prueba: `pruebas/novedades_beta.gd`. La hoja sale al entrar en la partida y no en la pantalla de título, porque la marca de creador solo la da el servidor al abrir la partida.

**El tiempo se mide en pasos (14-12, D-POKEHISPANIA-TIEMPO-POR-PASOS).** `codigo/tiempo.gd` (autoload «Tiempo») es el único reloj: `Tiempo.ahora()`, `Tiempo.apuntar(marca)`, `Tiempo.pasados(marca)` y `Tiempo.pasar(n)`, sobre los pasos de la partida y apuntando en sus banderas (`rev_<id>` de las revanchas, `mis_<id>` al cumplir una misión). Números y frases en `datos/tiempo.json`. **Misiones que se recargan:** una secundaria que va detrás de otra secundaria no se ofrece hasta 150 pasos después de cumplirse la anterior (`espera_pasos` en la ficha para otro número; en la historia principal, 0); mientras tanto quien la da no lleva aviso amarillo y dice su `texto_espera` (o la frase genérica). Lo cumplido antes de este cambio no espera. **Perder un combate:** texto, el jugador se tambalea, fundido lento con «Un rato después…», y despierta en el sitio que diga el mapa o el combate (`al_perder`) o, si no, junto a quien cura en el mapa ya visitado más cercano (por saltos de mapa), que le dice una de las frases de despertar; equipo curado, sin perder nada, y pasan 100 pasos. **Modo creador > Probar > «Pasar el tiempo (+100 pasos)».** Prueba: `pruebas/tiempo.gd`.

**La mudanza de Badajoz (14-12, tercera entrega de la maqueta v6).** El mapa de la maqueta ya ES `badajoz` (100x130); el Badajoz viejo, El Vivero, el Paseo Fluvial oeste, Santa Marina y Valdepasillas del plano anterior ya no existen, ni `badajoz_v6`. En el mapa nuevo tienen puerta los interiores con historia: tu casa (34,33), el laboratorio (41,37), la espartería (32,37), el Ayuntamiento (43,45), la Catedral (49,37), el museo de la Alcazaba (45,13), el hospital (4,51), La Alimaña Inglesa (45,99), los portales de las dos torres (44,76 y 50,76) y las casas que colgaban de los barrios viejos (bar de la ribera, discoteca, churrería, casa del Vivero, bloque de Valdepasillas, peña y casa del cerro). Siguen Remigio y la riada en el Puente de Palmas (filas 29 a 31, columnas 22 a 28), Vicente, la Fermina (48,100, mirando a la puerta de La Alimaña Inglesa), la frutera, el vecino que no deja salir sin alimaña (98,13) y el balón de la S16 (52,126). Salidas: al este las Vegas (99,12-14), al norte la dehesa por el Puente de la Autonomía (84-86,0, con la cancela de la misión 20) y al sur la carretera de Olivenza (60-62,129). Las partidas guardadas en un mapa que se ha ido amanecen delante de su casa (`Partida._mudar_badajoz`, una vez). Guion de la mudanza (ya pasado, no se repite): `herramientas/generadores/badajoz_v6_mudanza.py`. Pruebas: `pruebas/badajoz_ciudad.gd` y `pruebas/badajoz_riada.gd`. Los carteles de barrio (nombres y refranes guardados en `datos/carteles.json`, `_barrios_de_badajoz_pendientes`) y el plano de la ciudad están por hacer. `pruebas/editor_mapas.gd` está sin adaptar al mapa nuevo.

**El plano A11 de Badajoz (14-12 por la noche, D-POKEHISPANIA-BADAJOZ-A11-SANTA-MARINA-ALIMANA y D-POKEHISPANIA-BADAJOZ-PLAZA-VECINOS).** `badajoz` es ahora el plano A11 de Javier (87x126), que sustituye al de la maqueta v6: solo esta orilla del Guadiana. El casco es el de la v6 corrido (-13, +8); lo de fuera es nuevo: Puente de Palmas de norte a sur (columnas 10 a 14), Puerta de Palmas grande, paseo del río, Alcazaba en alto con escalera desde la Plaza Alta, estatuas de Ibn Marwán y de Morales, Plaza de los Vecinos (casa del campeón, Toño, Pilar, Anselmo, Matilde, los Gómez, Rocío, la tía Remedios y el Bar La Plaza), Santa Marina con dos filas de torres, La Alimaña Inglesa de cinco plantas (`alimana_inglesa` y `_1` a `_4`; se cambia de planta pisando los felpudos de la escalera y del ascensor) y el Parque de la Legión como zona salvaje sin entrenadores. Se monta con tres guiones de `herramientas/generadores/`: `badajoz_a11_mapa.py` (el plano y sus cosas → `badajoz_a11/base.txt`), `badajoz_a11_puertas.py` (de una sola vez, YA PASADO: puertas, salidas, historia; no repetir sobre un `MAPAS/badajoz.txt` retocado a mano) y `badajoz_a11_casas.py` (repetible: las casas de vecinos y las plantas). Salidas: norte por el Puente de la Autonomía (71-73,0) a la dehesa, este por la ronda (86,65-67) a las Vegas, sur por el bulevar (23-25,125) a la carretera de Olivenza; los puentes de Palmas, de la Universidad y Real están cortados con vallas de obra porque aún no hay mapa al otro lado. `Partida._mudar_badajoz()` (marca `badajoz_a11`) deja delante de su casa (21,42) a quien guardó en la calle de Badajoz o en un mapa que ya no existe. Lo prueban `pruebas/badajoz_ciudad.gd` y `pruebas/badajoz_riada.gd`.

**Cuerda de huida (14-12, D-POKEHISPANIA-ALIMANA-CUERDA-HUIDA).** Artículo nuevo de `datos/tienda.json` (15 perras, `solo_surtido`: solo lo vende el puesto que lo lleva en su surtido, la planta baja de La Alimaña Inglesa). Al pasar de un sitio seguro a una zona salvaje (`Mundo.es_salvaje()`: mapas con `encuentros` o `oscuro` que no sean ciudad en `datos/region.json`) se apunta la entrada en `Partida.datos["entrada_salvaje"]`; al abrir la Mochila en zona salvaje, `Principal.usar_cuerda()` pregunta, gasta una y lleva a esa entrada (o, si no hay, al sitio de descanso visitado más cercano). No se ofrece en combate. Precio y efecto: propuesta, sin confirmar por Javier. Lo prueba `pruebas/cuerda_huida.gd`.
