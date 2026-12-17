# Mapas de Pokehispania: dibujados con letras

Cada fichero `nombre.txt` de esta carpeta es un mapa. Se abre con cualquier editor de texto. **Los que mandan son estos**: el juego se rehace a partir de ellos.

## Cómo es un fichero

```
// Las líneas que empiezan por // son notas: el juego no las lee.
nombre: Espartería de la tía Paca
rotulo: ESPARTERÍA
interior: si

MAPA
   0123456789
00 xxxxxxxxxx
01 xLLLLLLLLx
02 xssssssssx
03 xxxxaaxxxx
FIN

SALIDAS
4,3 -> badajoz 13,16 abajo

COSAS
COSA 4,1
tipo: npc
texto: Buenas. | ¿Qué va a ser?
```

Entre `MAPA` y `FIN` está el dibujo: **una letra por casilla**. Los números de la izquierda (fila) y la regla de arriba (columna) son solo para contar: da igual si se descolocan o si faltan. `FIN` va solo en su línea.

## Cómo se cambia uno

1. Abre el fichero y cambia letras del dibujo. Todas las filas tienen que medir lo mismo.
2. Pásalo al juego, desde la carpeta del juego:

   ```
   python3 herramientas/mapas.py aplicar
   ```

   Si algo está mal **no aplica nada** y dice qué mapa, qué línea y qué casilla. `comprobar` hace lo mismo sin tocar nada. O dile a Claude «aplica los mapas».
3. Para que llegue al móvil: `bash herramientas/publicar_web.sh`.

Las casillas se cuentan desde 0: primero la columna (de izquierda a derecha), luego la fila (de arriba abajo). `12,6` es la columna 12 de la fila 6.

## Las letras

| Letra | Qué es | |
|---|---|---|
| `.` | hierba |  |
| `,` | camino |  |
| `f` | flores |  |
| `j` | jara | hierba alta: saltan alimañas |
| `r` | carrizo | hierba alta: saltan alimañas |
| `E` | encina | no se pisa |
| `~` | agua | no se pisa, agua: se pesca |
| `p` | puente |  |
| `#` | muro | no se pisa |
| `T` | tejado | no se pisa |
| `P` | puerta |  |
| `v` | valla | no se pisa |
| `m` | muralla | no se pisa |
| `s` | suelo |  |
| `x` | pared | no se pisa |
| `a` | alfombra |  |
| `M` | mesa | no se pisa |
| `L` | estanteria | no se pisa |
| `C` | cama | no se pisa |
| `W` | ventana | no se pisa |
| `b` | arbusto | no se pisa |
| `J` | jara alta | no se pisa |
| `X` | flor manchada | no se pisa |
| `O` | flor lisa | no se pisa |
| `R` | calzada |  |
| `h` | huerta | no se pisa |
| `B` | puente de piedra | el agua de debajo enseña sus arcos |
| `K` | torre de muralla | no se pisa |
| `A` | muralla con almenas | no se pisa |
| `N` | torre con nido de cigüeña | no se pisa |
| `Q` | torre ochavada (Alcazaba de Badajoz) | no se pisa |
| `c` | columnas del teatro romano | no se pisa |
| `e` | escena del teatro | no se pisa |
| `g` | gradas del teatro | no se pisa |
| `D` | presa del embalse | no se pisa |
| `i` | pino | no se pisa |
| `y` | césped alto del parque | hierba alta: saltan alimañas |
| `G` | césped hozado por los jabalíes |  |
| `n` | banco | no se pisa |
| `t` | tobogán | no se pisa |
| `u` | columpio | no se pisa |
| `Y` | alcornoque | no se pisa |
| `Z` | granito | no se pisa |
| `U` | bancal | solo se cruza bajando (ver «Mapas con barreras») |
| `o` | boca de cueva |  |
| `q` | pared de cueva | no se pisa |
| `w` | suelo de cueva |  |
| `z` | pedregal de cueva | hierba alta: saltan alimañas |
| `l` | salida de la cueva (la luz de fuera) |  |
| `H` | escalera de piedra (la de la muralla de Cáceres) |  |
| `S` | cuesta: calle en escalones |  |
| `V` | puerta de muralla con reja de hierro, cerrada | no se pisa |
| `F` | fuente (va sobre calzada) | no se pisa |
| `I` | soportal: arco de la plaza, bajo un tejado | no se pisa |
| `d` | tapia: muro bajo entre dos niveles de calle | no se pisa |
| `k` | banco sobre calzada (el `n` va sobre hierba) | no se pisa |
| `<` | murito de lado | solo se cruza saltando hacia la izquierda (ver «Mapas con barreras») |
| `>` | murito de lado | solo se cruza saltando hacia la derecha |
| `!` | puente de piedra en vertical | se pisa; el juego le pinta el pretil en los lados donde el puente se acaba (Puente de Palmas) |
| `@` | torreón redondo | no se pisa (los dos de la Puerta de Palmas) |
| `&` | carrizal espeso | no se pisa: solo para islas y orillas a las que no se llega (no es hierba alta: no saltan alimañas) |

`python3 herramientas/mapas.py leyenda` enseña esta lista al día. Las letras nuevas se añaden en `datos/casillas.json` (eso sí es cosa de Claude: hace falta su dibujo).

## Lo de arriba del dibujo

| Línea | Qué es |
|---|---|
| `nombre` | Nombre del sitio. |
| `rotulo` | Lo que sale en el cartelito de arriba a la izquierda. |
| `interior` | `si` dentro de una casa, `no` al aire libre. |
| `region` | En qué punto del mapa de la región cuenta (badajoz, vegas, merida, siberia, llanos, caceres, dehesa_norte, alburquerque, sierra_san_pedro, alcantara). Se puede dejar sin poner. |
| `pesca` | Qué sale al pescar. |
| `hierba j: zona` | Qué alimañas saltan en la hierba alta de letra `j`. Las zonas están en `datos/encuentros.json`. Si el mapa tiene hierba alta, esta línea es obligatoria. |
| `oscuro` | `si` = cueva: solo se ve un círculo alrededor del jugador. |
| `al_perder` | Dónde despierta quien pierde un combate en este mapa (`al_perder: alburquerque 4,4 arriba`), si el combate no dice otra cosa. Solo vale cuando ya se ha estado en ese sitio; si no, en casa. |
| `al_entrar` | Texto que sale la primera vez que se entra. Con `al_entrar_bandera` se apunta que ya salió. |

## Salidas: cómo se conecta un mapa con otro

Debajo de `SALIDAS`, una línea por casilla de salida:

```
0,7 -> badajoz 28,10 izquierda
```

«Quien pise la casilla 0,7 aparece en el mapa `badajoz`, casilla 28,10, mirando a la izquierda.» Una salida ancha son varias líneas, una por casilla. Para que se pueda volver, el otro mapa necesita su propia salida hacia este (una salida de un solo sentido vale si desde donde deja se puede seguir hasta el resto del juego, como en el laberinto del jaral). No dejes al jugador encima de una salida del otro mapa: una casilla más adentro.

Las puertas de las casas (letra `P`) tienen que tener su línea en SALIDAS.

## Cosas: personas, carteles, animales

Debajo de `COSAS`, cada una empieza con `COSA columna,fila` y sigue con líneas `clave: valor`:

```
COSA 14,6
tipo: cartel
texto: Puesto de campo. | No tocar las muestras.
```

| Clave | Qué es |
|---|---|
| `tipo` | `npc` (persona o animal), `cartel`, `cosa` (un objeto que se mira: una cesta, una cadena) o `invisible` (no se ve, pero al mirar esa casilla sale su texto). |
| `sprite` | Su dibujo, de `arte/` (por ejemplo `personas/pastor`). |
| `rotulo` | En un cartel: un nombre corto que se ve siempre encima, sin tener que leerlo (`rotulo: Al jaral`). |
| `id`, `nombre` | Para que las misiones puedan nombrarla (`persona: tio_anselmo`). |
| `texto` | Lo que dice. La barra `|` pasa de pantalla. |
| `si_bandera` / `si_no_bandera` | Solo está si se ha cumplido (o si no se ha cumplido) algo. Las banderas las ponen las misiones. |
| `guion` | Algo especial: `tienda`, `arca`, `combate`… |
| `escena: abre_paso`, `escena_posa`, `texto_escena`, `escena_fin` | Con `guion: combate`: al ganar, una escena con cartelitos en la que se apartan los `paso_oculto` que piden `vencido_<id>` (la del Laberinto de los cerezos). `escena_posa: 22,10` es la casilla a la que vuela quien ha perdido; `texto_escena`, los cinco cartelitos separados con `|`; `escena_fin`, el último. Sirve para cualquier otro atajo: `codigo/abre_paso.gd`. |
| `especie`, `nivel`, `mote`, `perras`, `texto_gana`, `texto_despues`, `aviso_red` | Con `guion: combate`: contra qué alimaña, a qué nivel, cuántas perras da y qué se dice. |
| `ataques` | Con `guion: combate`: los ataques que usan todas las del combate (también las de `equipo`), separados por `|` (si no se pone, los de su ficha a ese nivel). |
| `al_perder` | Con `guion: combate`: dónde despierta el jugador si pierde, `mapa columna,fila dirección` (si no se pone, en casa). |
| `texto` | Con `guion: combate`: lo que se dice antes de empezar (si ya se ganó, sale `texto_despues` y no hay combate). |
| `equipo` | Con `guion: combate`: las alimañas que salen DETRÁS de la primera, `especie:nivel:Mote \| especie:nivel:Mote` (la primera sigue siendo `especie`/`nivel`/`mote`). Así pelea la cetrera de Cáceres. |
| `texto_entre` | Con `equipo`: lo que dice su dueño al caer cada una, `frase tras caer la 1.ª \| frase tras caer la 2.ª`. |
| `captura` | Con `guion: combate`: `si` = en ese combate la red funciona y el combate solo cuenta (bandera `vencido_<id>`) si se la CAPTURA; no entra en el equipo. Así es Barrigón, en los Llanos. |
| `texto_debilitado` | Con `captura: si`: lo que se dice si se la debilita en vez de capturarla (entonces no cuenta y se puede repetir). |
| `marca` | Con `captura: si`: la marca que queda en el Cuaderno al capturarla (por ejemplo `con collar`). |
| `entrada` | Con `guion: combate`: `jefe` = entra en combate como los grandes (ver abajo). |

## Mapas con barreras: entrenadores que te ven, pruebas, cosas que se recogen, bancales y cuevas

Sirven para cualquier mapa (se estrenaron en la ruta de Alcántara: `dehesa_norte.txt`, `sierra_san_pedro.txt`, `cueva_san_pedro.txt`). Todo son líneas de una COSA, menos el bancal (una letra) y `oscuro` (arriba del dibujo).

| Línea | Qué hace |
|---|---|
| `vista: 4` y `mira: abajo` | Con `guion: combate`: el entrenador vigila cuatro casillas en línea recta hacia donde mira (`arriba`, `abajo`, `izquierda`, `derecha`). Si el jugador pisa una, le sale un «!», se acerca andando y hay combate sin pulsar nada. Lo que no se pisa (y otras cosas) le tapa la vista. Vencido, ya no llama. Se le esquiva no pisando su línea. |
| `bloquea: si` | Tapa el paso: chocar con ella es como hablarle (no hace falta pulsar). |
| `se_aparta: 9,14` | Con `bloquea: si`: al perder el combate (o al cumplirse la prueba) se va andando a esa casilla y se queda allí para siempre. No puede ser una casilla pegada a su puesto en línea recta (ahí puede estar el jugador): en diagonal o más lejos. Sin esta línea, se queda donde está. |
| `tipo: recoger` y `objeto_mision: pana` | Algo que se coge al chocar con ello (una pana de corcho, una oveja, una huella). Desaparece y suma uno a la cuenta de `pana`. `texto` es lo que se dice al cogerlo. |
| `tipo: prueba` y `pide: pana x3` | Alguien que no deja pasar hasta que se le lleven tres `pana`. Mientras faltan dice `texto` y «Llevas 1 de 3.». Al cumplir dice `texto_cumple`, da el `premio` y, si lleva `se_aparta`, se aparta. Después dice `texto_despues`. Deja la bandera `hecha_<id>`. |
| `premio: unguento:2` | Con `tipo: prueba`: lo que regala al cumplirla (un artículo de `datos/tienda.json` o de `datos/objetos.json` y cuántos). |
| `tipo: paso_oculto` y `pide: huella x3` | Algo que tapa una casilla (una mata de jara) hasta reunir lo que pide; entonces desaparece sola y, quien recoge la última, lee `texto_abre`. Puede estar encima de una salida. Mientras tanto, al mirarla dice `texto`. |
| `tipo: objeto`, `objeto: red_fina`, `cantidad: 2` | Un objeto en el suelo (una bolsa): se coge una vez, al chocar con él. Sin `cantidad` es uno. Sin `sprite` se pinta la bolsa. |
| `oculto: si` | Con `tipo: objeto`: no se ve ni estorba; se encuentra al pisar su casilla o al mirarla. |
| `equipo` | Como en cualquier combate: las que salen detrás de la primera (dos o tres alimañas por entrenador). |
| `puesto: alburquerque` | Con `guion: tienda`: vende lo mismo que la tía Paca, pero dice los textos de `textos_alburquerque` de `datos/tienda.json`. |
| `rastro: lince` | En una `tipo: cosa` (una huella): forma parte de un rastro que se sigue por el orden en que están escritas en el fichero. Se sigue yendo a menos de tres casillas de cada huella, sin saltarse ninguna (no se pisan: estorban). Quien se sale lo pierde y vuelve al último bolo de granito (`Z`) por el que pasó; a la segunda sin avanzar se le deja ir. Al llegar junto a la última queda la bandera `seguido_lince`: un `paso_oculto` con `pide: seguido_lince` se abre, y las huellas con `si_no_bandera: seguido_lince` se quitan. |
| `sigue: si` | Con `tipo: recoger` (una oveja): una vez recogida va detrás del jugador (solo se pinta), hasta que se cumple la prueba que la pide. |
| combate sin `texto` | Un combate cuya misión es «de frente» (`MISIONES/LEEME.md`) no lleva `texto`, `texto_gana` ni `perras`: lo de antes y lo de después lo dice su misión, y la paga ella. |

- **Bancal (`U`)**: un escalón. Desde arriba se baja de un salto (el jugador cae dos casillas más abajo); desde abajo es un muro. Debajo de cada `U` tiene que haber una casilla que se pise.
- **Muritos de lado (`<` y `>`)**: como el bancal, pero de lado. El `>` se salta hacia la derecha (de la casilla de su izquierda a la de su derecha) y el `<` hacia la izquierda; desde el otro lado, desde arriba y desde abajo son un muro. Nunca hay salto hacia arriba. A cada lado tiene que haber una casilla que se pise. Su dibujo lleva hierba: van sobre hierba, no sobre calzada. El salto (también el del bancal) es un saltito en arco que no se puede cortar; lo que haya al caer (salida, entrenador que ve, alimaña) pasa ya en el suelo. Sirven de atajo de vuelta: en `dehesa_norte.txt` (del prado del oeste al cercado de setos, hacia el sur), en `sierra_san_pedro.txt` (del campo del sur al pie del pasillo de jara, y del corral de granito hacia el paso) y, con bancal, en `alcantara.txt` (del pueblo a la salida del sur). Las letras son signos porque ya no quedaban letras libres.
- **Cueva**: `oscuro: si` e `interior: si` arriba del dibujo, paredes `q`, suelo `w`, pedregal `z` (con su línea `hierba z: zona`) y salidas `l`. Fuera, la boca es la letra `o` con su salida.
- Lo recogido, las pruebas cumplidas y los que se han apartado se guardan en la partida (banderas `cogido_<mapa>_<x>_<y>`, `hecha_<id>`, `vencido_<id>` y la cuenta `cuenta_<clase>`).
- Una persona puede estar escrita dos veces en la misma casilla, con el mismo `id`: una con `si_no_bandera` (antes: solo dice algo) y otra con `si_bandera` (después: la prueba). Así están Ramiro y Anselmo en la sierra.
- `mapas.py` comprueba todo esto jugando el mapa entero: que lo que pide cada prueba existe y se puede reunir ANTES de necesitarlo (una pana no puede estar detrás de Ramiro, el corchero), que nadie se queda encerrado al bajar un bancal, al saltar un murito o al salir de una cueva, y que quien se aparta no cae pegado a su puesto.

## Un combate único a su hora: el Viejo del Risco (14-12)

En `sierra_san_pedro.txt`, en lo alto del bolo de granito de 2,10 (junto al paso escondido de 3,12), está el lince legendario. Usa las líneas de siempre de un combate (`guion: combate`, `especie`, `nivel`, `mote`, `ataques`, `aviso_red`, `entrada: jefe`, `si_bandera`, `si_no_bandera: vencido_<id>` para que no vuelva al ganarle) y cinco nuevas, que valen para cualquier cosa del mapa:

| Línea | Qué hace |
|---|---|
| `hora: crepusculo` | Solo está al amanecer o al atardecer (horas del aparato; los tramos, en `datos/config.json`, «crepusculo»: hoy de 6 a 9 y de 18 a 21). `hora: no_crepusculo` = solo a las demás horas (así está el bolo vacío, con huellas, a mediodía). |
| `cuaderno: visto` | Al ganarle se dice que queda apuntado en el Cuaderno como visto (el combate ya lo apunta al empezar; no se captura). |
| `recuerdo: pincel_lince` | Al ganarle se lleva ese objeto de `datos/objetos.json` (clase `recuerdo`: no se usa, no se reparte al empezar, sale en la Mochila). Una sola vez. |
| `texto_cierre` | Lo que se dice después del recuerdo (la Dra. Blanco). |
| `texto_pierde` | Lo que se dice si se pierde (después de despertar donde diga `al_perder`). |

El nivel (22) salió de medirlo con `pruebas/medir_jefes.gd` (caso `viejo_risco`).

## Que las salidas se vean

Cada salida lleva su camino (`,` o calzada `R`) hasta el borde y, al lado, un cartel con flecha: un `cartel` con `sprite: casillas/cartel_arriba` (o `cartel_abajo`, `cartel_izquierda`, `cartel_derecha`) y su `rotulo` con el sitio al que lleva. El cartel va a un lado del camino, nunca encima, y no en una casilla donde luego aparezca otra cosa por una bandera.

```
COSA 9,21
tipo: cartel
sprite: casillas/cartel_abajo
rotulo: Al jaral
texto: Al sur, el jaral.
```

**Salidas anchas (norma del 14-12):** el paso entre dos zonas de fuera es un camino de 3 casillas de ancho (3 o 4) que llega al borde; cada casilla del borde lleva su línea en SALIDAS y deja en la casilla de enfrente del camino ancho del otro mapa, una más adentro y mirando hacia dentro (los dos mapas, mismo ancho y alineados). Si una barrera (cancela, cadena, ovejas, el vecino) cierra el camino, cierra todo su ancho: se pone una cosa igual en cada casilla, con la misma `si_no_bandera`. Las puertas de las casas, las bocas de cueva y el laberinto del jaral (sus flores son la pista) siguen con una casilla. `pruebas/salidas.gd` lo comprueba cruzando cada casilla, ida y vuelta.

En las casas no hace falta: el felpudo de la salida lleva su flecha solo. Fuera del mapa, el camino de la salida sigue pintado hasta el borde de la pantalla.

## Casas: si hay una casa, se entra

Regla desde el 13-12 por la noche, para los mapas nuevos: **si hay una casa, se entra y dentro hay algo que hacer**. Mejor pocas casas con contenido que muchas vacías. Los mapas viejos se irán adaptando uno a uno. La primera adaptada es Cáceres (`caceres.txt`): cinco casas, cada una con su interior y una misión secundaria (`MISIONES/S1…S5`).

- La casa lleva una puerta `P` en la fachada y su línea en SALIDAS hacia el interior (`2,11 -> fruteria 4,6 arriba`). El interior es otro mapa (`interior: si`, unos 10 × 8, paredes `x`, suelo `s`), con su `region` (la de la ciudad) y su felpudo `a` de salida, que deja al jugador en la casilla de debajo de la puerta (`4,7 -> caceres 2,12 abajo`).
- El **rótulo al entrar** es el `rotulo` del interior (`rotulo: FRUTERÍA`): sale arriba a la izquierda. No hay etiquetas flotantes.
- Cada interior, distinto de los demás. Los muebles que no tienen letra son **cosas** (`tipo: cosa` con su `sprite` y su `texto`): un cajón de fruta, un barril, una chimenea, una mecedora, una percha. Tapan su casilla, como todo lo que parece sólido, y se pueden mirar. Así no hace falta gastar letras (ya no queda ninguna libre). En la calle pasa lo mismo con el naranjo y el pozo de Cáceres.
- Para que el mapa de la región sepa que dentro de la casa se sigue en esa ciudad, el interior va también en la lista `mapas` de su sitio en `datos/region.json`.
- **Algo que se mira y cuenta para una misión, pero no se va** (los cuadros de `palacio.txt`): va dos veces en la misma casilla. Una con `tipo: recoger` y su `objeto_mision` (la primera vez que se mira suma uno y deja la bandera `cogido_<mapa>_<x>_<y>`), y otra con `tipo: cosa`, el mismo dibujo y `si_bandera: cogido_<mapa>_<x>_<y>`, que es la que se queda. Una cosa puede colgar de la pared (fila 0 de un interior): se mira desde la casilla de debajo.

## Añadir un mapa nuevo

1. Copia un mapa parecido con otro nombre, en minúsculas y sin tildes ni espacios: `valle_jerte.txt`.
2. Dibújalo. Rodéalo de algo que no se pise (árboles `E`, pared `x`).
3. Ponle una salida hacia el mapa de al lado, y en el mapa de al lado una salida hacia él. Con su camino y su cartel con flecha (arriba, «Que las salidas se vean»).
4. `python3 herramientas/mapas.py aplicar`.

## Qué comprueba

- Que todas las letras existen y todas las filas miden igual.
- Que cada salida lleva a un mapa que existe y a una casilla que se puede pisar.
- Que ninguna puerta se queda sin salida.
- Que desde una salida se llega andando a las demás, a cada persona o cartel y a toda la hierba alta (que no queden zonas cerradas).
- Que donde otro mapa deja al jugador no se queda encerrado, y que de cada mapa se puede volver andando al resto.
- Que a cada mapa se llega desde el principio del juego.
- Que las zonas de hierba existen y sus alimañas también.
- Que los dibujos de las personas existen.

- Que los combates fijos están bien escritos: la especie, las de `equipo`, los `ataques`, `captura` (si o no) y la casilla de `al_perder`.

No comprueba que el mapa sea bonito ni que los textos tengan sentido.

## Lo que parece sólido lo es

Regla de todo el juego: un contenedor, una piedra, una fuente, un banco, un poste o un cartel no se atraviesan. Cualquier persona, cartel o cosa de `COSAS` tapa su casilla mientras se ve (menos un `objeto` con `oculto: si`). Los adornos que salen solos sobre la hierba (`adornos` en `datos/casillas.json`) son solo matas y flores: nada con bulto. Una piedra de verdad es la casilla `Z`. `pruebas/obstaculos.gd` lo comprueba en todos los mapas.

- `entrada: jefe` en una cosa con guion `combate`: entra en combate como los grandes (cencerro, temblor y entrada despacio). Sin esa línea, entra como los guardas, con el cartel de COTO. Lo que dura cada entrada está en `datos/config.json`, en `entrada_combate` (0 la quita).
- Una misma casilla puede tener varias cosas si no coinciden a la vez: cada una con su `si_bandera` / `si_no_bandera` (una cosa puede llevar las dos líneas). Así está Barrigón en `llanos.txt`: se le mira antes del nido, es combate después y vuelve a su barro con el collar puesto.
- Una zona de hierba puede dar encuentros solo de noche: en `datos/encuentros.json`, todas sus alimañas con `"solo_noche": true` (así es la zona `parque` del Parque del Príncipe: de día el césped alto no da nada).
- Una puerta que solo se abre al EMPEZAR una misión: se cierra con una cosa con `si_no_bandera: <marca>` y la ficha de la misión lleva `bandera_inicio: <marca>` (así es la cadena del Parque del Príncipe en `caceres.txt`, con la misión 14).
- Una persona que dice otra cosa durante un tramo de la historia va varias veces en la misma casilla, con el mismo `id`: antes (`si_no_bandera: A`), mientras (`si_bandera: A` y `si_no_bandera: B`) y después (`si_bandera: B`). Así están el campanero, el abuelo y el niño de Cáceres y el hortelano de las Vegas en la tercera parte.
- Quien da una misión de `vencer` no puede ser a la vez el combate: al hablarle diría lo de la misión y no se llegaría a pelear. Por eso en `caceres.txt` la cetrera Aldonza (`aldonza`) da la misión y el combate (`cetrera_aldonza`) está en la casilla de al lado.

## Personajes en escena (14-12)

En los textos de las cosas (`texto`, `texto_gana`, `texto_cierre`…) vale lo mismo que en las misiones: quien habla sin estar junto al jugador entra andando y luego se va, y delante de una pantalla se pueden poner las órdenes `{entra=quién [desde columna,fila|borde]}`, `{sale}` y `{voz}`. Está explicado en `MISIONES/LEEME.md`, «Personajes en escena». `mapas.py` comprueba que estén bien escritas.

## Casas con puerta y gente que habla en extremeño (14-12)

Desde el 14-12 **no queda ninguna casa sin puerta** en los mapas de fuera (lo comprueba `pruebas/casas_extremeno.gd` en todos los mapas). Las 11 que faltaban tienen interior propio de 10 × 8, como los de Cáceres:

| Fuera | Puerta | Interior | Quién hay |
|---|---|---|---|
| Alburquerque | 15,3 | `casa_corchero` | el tío Fabián (corchero) y la tía Ramona |
| Alburquerque | 12,7 | `casa_cuesta` | el abuelo Celedonio y su nieto |
| Alburquerque | 22,10 | `casa_sabina` | la tía Sabina (regalo: un ungüento) |
| Alburquerque | 2,11 | `casa_pastores` | el tío Goro y la Chelo |
| Alcántara | 7,8 | `casa_cantero` | el tío Quico (cantero) |
| Alcántara | 21,7 | `casa_benita` | la tía Benita y el Lolo |
| Alcántara | 24,12 | `casa_nicasio` | el tío Nicasio (regalo: una red fina) |
| Alcántara | 7,15 | `casa_lucrecia` | la tía Lucrecia y el Chiqui |
| Mérida | 9,15 | `casa_marcial` | el tío Marcial y la tía Olalla |
| Mérida | 21,15 | `casa_maestra` | doña Rufina (maestra) y el Tito |
| Dehesa del norte | 3,14 | `cortijo` | el tío Ventura y la agüela Visita (regalo: un caldo) |

- **Cómo hablan:** en extremeño (castúo) suave y legible: `er` (el), `der`, `pa`, `mu`, `ondi`, `jacel`/`jizo`, `ehtá`/`fehtival` (la s aspirada dentro de palabra), `-ao`, `poquino`, `dicin`, `mia tú`, `mejol`/`cogel`. Una idea por pantalla, de una a tres pantallas por persona. Cada persona cuenta algo del juego (tipos, redes, dónde y cuándo salen alimañas, el cuaderno, la caña) y algo de Extremadura (datos verdaderos). La prueba exige que cada pantalla lleve al menos un rasgo de esa habla.
- **Regalos:** son `tipo: objeto` dentro de la casa (se cogen una vez, bandera `cogido_<mapa>_<x>_<y>`); el texto dice quién lo regala.
- En Alcántara la casa del nordeste estaba pegada a la muralla y no cabía la puerta: **sube una fila** (ahora filas 5 a 7). Si alguien guardó la partida justo ahí, al continuar aparece en la casilla libre de al lado (`Mundo.desatascar()`).
- Los interiores están en la lista `mapas` de su sitio en `datos/region.json`.

## Mirar las cosas (14-12)

Con «Hablar · Ver» delante de una casilla notable sale un texto corto, aunque no haya ninguna COSA puesta. Hay dos sitios donde escribirlo:

1. **Por tipo de casilla**, en `datos/casillas.json`: el campo `mirar` de cada letra (una encina, un alcornoque, un bolo de granito, la jara, una fuente, la muralla, una torre con nido, la huerta, el agua, la pared de una cueva, un banco…). Puede ser una frase o una lista: si hay varias, a cada casilla le toca siempre la misma. `mirar_dentro` es lo que dice esa letra dentro de una casa (la ventana). Una letra sin `mirar` no dice nada: así se quedan la hierba, el camino, el suelo y la calzada.
2. **Por mapa**, para un monumento concreto, en un bloque `MIRAR` al final del fichero del mapa. Manda sobre lo de la letra:

```
MIRAR
// columna,fila-columna,fila [letras]: texto | otra pantalla
17,3-23,7: El teatro romano de Mérida. Lo mandó levantar Agripa… | Cada verano vuelve a llenarse…
19,1: La torre de Espantaperros…
1,1-38,6 ~: El embalse…
```

- La zona es un rectángulo (o una sola casilla). Si lleva letras detrás (`~`, `KAm`), solo vale para las casillas de esas letras dentro del rectángulo.
- Si dos zonas se pisan, gana **la que está escrita antes** (por eso la torre de Espantaperros va antes que la Alcazaba).
- De una a tres pantallas, de 200 letras como mucho cada una. `mapas.py` lo comprueba.
- Una COSA puesta en esa casilla (un cartel, una persona, un `invisible`) sigue mandando sobre todo esto.
- «Cambiar frase» y `frases.py buscar` encuentran estos textos en su fichero y línea.
- Los datos de verdad (fechas, medidas, nombres) se contrastan antes de escribirlos; la lista de lo contrastado y lo que no está en Drive: `POKEHISPANIA/mirar_cosas_textos_2026-12-14.md`.

- **Alguien que dice una cosa la primera vez y otra después** (el tío Ceferino, en `badajoz.txt`): una persona corriente con `id`, `texto` y `texto_despues`. La primera vez dice `texto` y queda la bandera `hablado_<id>`; desde entonces dice `texto_despues`.
- **Alguien que regala algo una sola vez** (la Fermina y las zapatillas, en `badajoz.txt`): `guion: regalo`, `objeto: <id de datos/objetos.json>`, `bandera: <marca>`, `texto` (lo que dice antes de darlo), `texto_como` (cómo se usa, una línea) y `texto_despues` (lo que dice las demás veces). Si además lleva `vista` y `mira`, llama al jugador al pasar, como un entrenador pero sin combate. Nunca se dan dos.

**Adornos (14-12).** Una cosa con `adorno: si` se ve pero no hace falta poder llegar hasta ella (los toros bravos detrás de la cerca, en `carretera_olivenza.txt`). Sin eso, el comprobador exige que a toda cosa se pueda llegar andando. Lo que haya que decir de un adorno va en `MIRAR`, sobre la cerca.

**Dibujos grandes y Badajoz v6 (14-12).** Una cosa puede llevar un dibujo de más de una casilla (una farola de 16 × 32, una torre de pisos, la Catedral): se pinta a su tamaño, 16 puntos por casilla, apoyada en su casilla y centrada. Con `ancla: esquina` se apoya por su esquina de abajo a la izquierda (los edificios). Se pintan por filas, así que el jugador pasa por detrás. Con `plano: si` se pinta en el suelo, debajo de todo (las rotondas). El sitio que ocupa un edificio grande se cierra en el dibujo del mapa con las letras de «hueco de un edificio grande» (`ȁ` sobre acera, `ȅ` sobre césped, `ǅ` sobre asfalto, `ǥ` sobre losa): no pintan nada y no se pisan. Las letras de la ciudad (asfalto, acera, césped, setos, casas de colores, puertas cerradas `ƥ ƈ ƙ Ƥ`…) están en `datos/casillas.json` y salen en `python3 herramientas/mapas.py leyenda`. `badajoz_v6.txt` salió de la maqueta de Javier con `herramientas/generadores/badajoz_v6_arte.py` (dibujos y letras) y `badajoz_v6_mapa.py` (mapa, cosas y arreglos de paso); ya está pasado: desde ahora el mapa se retoca a mano.

**La mudanza de Badajoz (14-12, tercera entrega de la maqueta v6).** El mapa de la maqueta ya ES `badajoz` (100x130); el Badajoz viejo, El Vivero, el Paseo Fluvial oeste, Santa Marina y Valdepasillas del plano anterior ya no existen, ni `badajoz_v6`. En el mapa nuevo tienen puerta los interiores con historia: tu casa (34,33), el laboratorio (41,37), la espartería (32,37), el Ayuntamiento (43,45), la Catedral (49,37), el museo de la Alcazaba (45,13), el hospital (4,51), La Alimaña Inglesa (45,99), los portales de las dos torres (44,76 y 50,76) y las casas que colgaban de los barrios viejos (bar de la ribera, discoteca, churrería, casa del Vivero, bloque de Valdepasillas, peña y casa del cerro). Siguen Remigio y la riada en el Puente de Palmas (filas 29 a 31, columnas 22 a 28), Vicente, la Fermina (48,100, mirando a la puerta de La Alimaña Inglesa), la frutera, el vecino que no deja salir sin alimaña (98,13) y el balón de la S16 (52,126). Salidas: al este las Vegas (99,12-14), al norte la dehesa por el Puente de la Autonomía (84-86,0, con la cancela de la misión 20) y al sur la carretera de Olivenza (60-62,129). Las partidas guardadas en un mapa que se ha ido amanecen delante de su casa (`Partida._mudar_badajoz`, una vez). Guion de la mudanza (ya pasado, no se repite): `herramientas/generadores/badajoz_v6_mudanza.py`. Pruebas: `pruebas/badajoz_ciudad.gd` y `pruebas/badajoz_riada.gd`. Los carteles de barrio (nombres y refranes guardados en `datos/carteles.json`, `_barrios_de_badajoz_pendientes`) y el plano de la ciudad están por hacer. `pruebas/editor_mapas.gd` está sin adaptar al mapa nuevo.

**El plano A11 de Badajoz (14-12 por la noche, D-POKEHISPANIA-BADAJOZ-A11-SANTA-MARINA-ALIMANA y D-POKEHISPANIA-BADAJOZ-PLAZA-VECINOS).** `badajoz` es ahora el plano A11 de Javier (87x126), que sustituye al de la maqueta v6: solo esta orilla del Guadiana. El casco es el de la v6 corrido (-13, +8); lo de fuera es nuevo: Puente de Palmas de norte a sur (columnas 10 a 14), Puerta de Palmas grande, paseo del río, Alcazaba en alto con escalera desde la Plaza Alta, estatuas de Ibn Marwán y de Morales, Plaza de los Vecinos (casa del campeón, Toño, Pilar, Anselmo, Matilde, los Gómez, Rocío, la tía Remedios y el Bar La Plaza), Santa Marina con dos filas de torres, La Alimaña Inglesa de cinco plantas (`alimana_inglesa` y `_1` a `_4`; se cambia de planta pisando los felpudos de la escalera y del ascensor) y el Parque de la Legión como zona salvaje sin entrenadores. Se monta con tres guiones de `herramientas/generadores/`: `badajoz_a11_mapa.py` (el plano y sus cosas → `badajoz_a11/base.txt`), `badajoz_a11_puertas.py` (de una sola vez, YA PASADO: puertas, salidas, historia; no repetir sobre un `MAPAS/badajoz.txt` retocado a mano) y `badajoz_a11_casas.py` (repetible: las casas de vecinos y las plantas). Salidas: norte por el Puente de la Autonomía (71-73,0) a la dehesa, este por la ronda (86,65-67) a las Vegas, sur por el bulevar (23-25,125) a la carretera de Olivenza; los puentes de Palmas, de la Universidad y Real están cortados con vallas de obra porque aún no hay mapa al otro lado. `Partida._mudar_badajoz()` (marca `badajoz_a11`) deja delante de su casa (21,42) a quien guardó en la calle de Badajoz o en un mapa que ya no existe. Lo prueban `pruebas/badajoz_ciudad.gd` y `pruebas/badajoz_riada.gd`.

## Laberinto de los cerezos (15-12, solo beta)

`laberinto_cerezos.txt` (42x33, Valle del Jerte), al este de Cabezuela (salida de tres casillas, 31,14-16). Casillas nuevas en `datos/casillas.json`: `Ć` cerezo en flor (alto; con `variantes`, tres dibujos mezclados, siempre el mismo en cada sitio), `ć` copa que SE PISA y hace de techo (`techo: true`, `copa_de: "Ć"`) y `č` hierba alta con pétalos (zona `cerezal` de `datos/encuentros.json`).

**Techo de copas** (`codigo/mundo.gd`, `_pintar_techo`): las casillas con `techo` se pintan en el suelo como su `base`, y al final, por encima del jugador y de la gente, se pinta la copa del árbol de `copa_de` centrada en cada una, más la copa (la parte de arriba) de los árboles altos vecinos: un techo seguido. A quien va debajo se le adivina medio transparente; los entrenadores escondidos debajo no se ven hasta su «!». Vale para cualquier mapa que use una casilla con `techo`.

**Pasadizo**: 20 cosas `paso_oculto` con el dibujo del cerezo y `pide: vencido_vieja_cerezo` tapan x7-16, filas 17-18. Al ganar a la Vieja del Cerezo desaparecen a la vez (`pide` admite una bandera).

**La Vieja del Cerezo** (granduque, `entrada: jefe`, sin red, recuerdo `pluma_vieja_cerezo`): nivel 22, salido de `pruebas/medir_jefes.gd` (casos `vieja_cerezo`; el encargo traía 24 como provisional). Los textos del mapa son PROVISIONALES. Prueba: `pruebas/laberinto_cerezos.gd`.

## Ideas de Pilar: nido, catalejo, Leyendas y Farolona (15-12, solo beta)

- **`fotogramas: 2`** en una cosa: alterna su dibujo con `<sprite>_b` cada 0,9 s (`FOTOGRAMA_MS` en `codigo/mundo.gd`). Lo usa el nido de buitre negro de `salto_gitano.txt` (24,2): el adulto agacha la cabeza hacia el pollo.
- **`adorno: si`** vale para lo que se ve y no se toca (el nido y el buitre anillado de la peña): `mapas.py` no exige poder llegar.
- **`sigue_hasta: <bandera>`** junto a `sigue: si` (Canelo): el acompañante sigue al jugador de mapa en mapa hasta que se pone esa bandera.
- **Leyendas del cuaderno**: `datos/leyendas.json` (`id`, `titulo`, `sitio`, `bandera`, `texto`, `dibujo`). Cada leyenda sale al ponerse su bandera, venga de donde venga (la `bandera:` de una misión, el `vencido_<id>` de un combate, la `bandera:` de una cosa `recoger`). El cuaderno las enseña en la primera fila, «Leyendas (n de N)», una página por leyenda (izquierda y derecha); la que falta sale como «???» con su sitio. El mapa avisa una vez, «Nueva leyenda en el cuaderno»: la apunta `Partida.poner_bandera()` al ganarla y el aviso no escribe nada en la partida. Para añadir una leyenda basta una entrada más en el fichero y que algo ponga su bandera. Siempre contadas como «cuentan que».
- **El tío Juanillo** (`salto_gitano.txt`, 10,10; secundaria `MISIONES/S17_un_salto_de_leyenda.txt`): está donde lo puso Pilar, que en este plano es el Tajo; se le habla desde la orilla (10,9). El catalejo del mirador (31,15) va dos veces (`recoger` con `bandera: visto_guardia_piedra` y `cosa`), para que se quede.
- **La anilla de Ulpiano** se lee ahora en los prismáticos de la orilla (22,13, también dos veces); el buitre anillado está junto al nido (25,3), como en la versión de Pilar.
- **Farolona** es el búho real de la Vieja del Cerezo (`laberinto_cerezos.txt`): el combate y la bandera siguen siendo `vieja_cerezo`; a la Vieja no se la ve, solo se le oye la voz desde lo alto del árbol al ganar.
- **Pendiente de estas ideas** (no se puede hacer todavía): el dato de Monfragüe en la ficha de Capuchón (el buitre negro aún no existe como alimaña: «Monfragüe tiene una de las colonias de buitre negro más grandes del mundo: 327 parejas en el último censo. Anida en lo alto de encinas y alcornoques.», fuente elDiario.es, censo SEO/BirdLife) y el recado del censo de nidos de buitre negro («Si el buitre se levanta del nido, estás demasiado cerca.»), que es del encargo TAJO-ARRIBA-TEXTOS, sin hacer. El «Refugio de Umbraal» es solo una idea: no se hace.

## Puertas suaves (15-12, solo beta)

Al pisar una salida que lleva de la calle a un mapa `interior: si`, o al revés, la pantalla se va a negro y vuelve (`PUERTA_FUNDE` = 0,17 s cada mitad, en `codigo/mundo.gd`, `_al_llegar`) y suena `puerta_abre` al entrar o `puerta_cierra` al salir (recetas propias en `codigo/sonido.gd`, `EFECTOS`). Si la casilla de fuera es una boca de cueva (`o`), funde sin sonido. De un interior a otro (plantas, escaleras) no cambia nada. Si además se cambia de sitio (cartel de presentación), manda el fundido del cartel. No hay que escribir nada en los mapas. Prueba: `pruebas/puertas_suaves.gd` (con `--ritmo=1` mide el tiempo de verdad).

## La Alcazaba de Badajoz por dentro (15-12, Badajoz grande)

- **Mapas:** `alcazaba` (40×30), `galera`, `espantaperros_bajo` y `espantaperros_alto`. El museo (`museo`) sale ahora a la Alcazaba. En `badajoz` la Alcazaba se ve por fuera (arbolada tras la muralla, no se pisa); se entra por la escalera de la Plaza Alta (38,27, Puerta del Capitel) y por la ladera (fila 16) hasta la Puerta del Alpéndiz (31,18).
- **Recado S14 «La campana nueva»:** `MISIONES/S14_la_campana_nueva.txt`. Cada catalejo va tres veces en su casilla (antes, durante y después del recado). Al acabar queda `campana_tocada` y la campana suena.
- **Clave nueva `sonido: <efecto>`:** una cosa o persona que suena al hablarle o tocarla (efectos de `codigo/sonido.gd`).
- **El guarda del adarve** reta sin combate: es una `prueba` que pide `torre_adarve x3` (las tres torres del lienzo este). En la ciudad no pelea nadie.
- **Jardines:** hierba `y` con la zona `alcazaba_jardines` (gazapín, pinchurro y crotora, niveles 3 a 5).
- **Textos:** los de monumentos son los aprobados por Javier el 14-12; los del campanero, el guarda, la conserje, las torres y los catalejos son provisionales.
- **Mercadillo de la Plaza Alta (15-12):** tres puestos en `badajoz` (fila 34) con dibujo propio (`casillas/puesto_plantas`, `puesto_cacharros`, `puesto_pesca`) y tendero con `guion: tienda`; surtidos `mercadillo_*` en `datos/tienda.json`. No hay aparejos de pesca en el juego: el de pesca vende la red fina.
- **Paseo de murallas (15-12):** mapa `murallas` (46×11), al que se sube por la escalera de `badajoz` 52,63. Dos baluartes en punta con hierba `y` (zona `murallas_huecos`: gazapín, pinchurro, crotorín y crotora, niveles 3 a 5), dos cestas con un ungüento y una red, y nadie que pelee.
- **Mundo vivo, fase 1 (15-12; `codigo/vida.gd`, `datos/vida.json`):** personas y animales se giran solos y respiran; no hay que poner nada en el mapa. Claves nuevas de una cosa: `vida: no` (se queda quieta: una estatua con dibujo de persona) y, en entrenadores con `vista`, `gira: izquierda, derecha` (lista de direcciones por las que va mirando) o `gira: no`. Sin `gira`, el que mira a un lado alterna los dos lados y el que mira arriba o abajo no gira. Un pájaro nuevo se apunta en `pajaros` de `datos/vida.json` y necesita su dibujo `<nombre>_b` con las alas abiertas.
- **Mundo vivo, fase 2 (15-12): paseos cortos.** Animales sueltos y gente de la calle dan un paso cada pocos segundos alrededor de su casilla, solo en exteriores. Clave nueva de una cosa: `pasea: N` (0 a 3 casillas; `no` o 0 = quieta; vale también dentro de una casa). Sin `pasea`: 2 los animales y 1 la gente. No pasea quien tiene `vista`, `guion`, es `prueba` o `recoger`, tapa un paso, comparte casilla con otra cosa o tiene una misión que dar. Quien deba estar siempre en su casilla exacta (junto a algo que señala su texto), que lleve `pasea: no`.
- **La Barraca del tío Saturio (17-12, `codigo/feria.gd`, solo beta).** Una persona con `guion: feria` abre la Barraca a pantalla completa: seis juegos, uno por ciudad (`badajoz` puente, `merida` teselas, `caceres` ciguena, `alburquerque` escudero, `alcantara` patitos, `cabezuela` cerezas). Solo se juega el del mapa donde está; las pizarras, el medallero y las estadísticas se ven desde todas y salen del servidor (`pkh_feria_*`). Las marcas las manda `Nube.feria_mandar`; sin conexión se quedan en la partida (`feria.pendientes`) y van después. No da perras ni objetos. El creador los abre todos en Laboratorio, Minijuegos, sin que cuenten fuera de su ciudad. Lo vigila `pruebas/feria.gd`.
- **Minijuegos a pantalla completa (15-12, `codigo/minijuegos.gd`).** Una persona con `guion: minijuego` y `juego: tajo` (o `termicas`, `escobazos`, `cueva`) dice su `texto`, mira si el equipo lleva lo que hace falta (Vuelo, tipo fuego o tipo noche; si no, lo dice, o dice `texto_falta` si la lleva) y ofrece jugar. Están en `alcantara` (el guarda del mirador), `sierra_san_pedro` (el anillador del collado y la guía de la cueva) y `plasencia` (el verato). Lo vigila `pruebas/minijuegos.gd`.
- **Alcántara con mapas mejores (15-12, maqueta v3 de Javier; piloto).** `alcantara.txt` mide 30x22. Letras nuevas: `Ċ` valla fina (un poste por casilla; los travesaños hacia las vecinas que también sean valla fina o cancela se pintan solos, como el perfilado de las casas), `ċ` cancela cerrada, `Đ` puesto del mercadillo, `đ` portada de granito (puerta de iglesia: lleva salida), `Ĉ` tinaja sobre camino y `ĉ` parra sobre camino. Los dibujos grandes van como COSA con `ancla: esquina`: el Arco de Trajano (48x48; sus pies tapan las casillas de los lados con una COSA `invisible` y se pasa por la del centro), el templete (32x32, sobre `§`) y el camión (48x32, con dos `invisible` para que sus tres casillas sean sólidas y dejen de serlo cuando se va). Los rincones a los que no se llega van con `§` (hierba que no se pisa), para que una partida guardada ahí con el mapa viejo salga sola. Lo vigila `pruebas/alcantara_v3.gd`.
- **Combates solo en zona salvaje (15-12, decisión de Javier del 14-12).** En un mapa de pueblo, de ciudad o `interior: si` no se pone ninguna COSA con `guion: combate` ni con `vista`: la gente habla, da recados o cura. Quien pelea va en la zona salvaje de al lado (los de Cáceres, en `llanos`; los de Plasencia y Cabezuela, en `via_plata`, `valle_jerte` y `garganta_infiernos`; los de Garrovillas, en `riberos_tajo` y `jaraltajo_1`; Eusebio, en `salto_gitano`; Vicente, en `vegas`). Lo vigila `pruebas/combates_fuera.gd`. El barquero de Alcántara se mudó el mismo día a `riberos_tajo` (nada más cruzar el puente), con los mapas nuevos.
- **Juegos de moverse dentro del mapa (15-12): la cañada y la montanera.** Mapas `canada_real` (se entra por el este de la Sierra de San Pedro) y `montanera` (por el este de la Dehesa del norte). Las ovejas, las bellotas y los jabalíes NO son cosas del mapa: los mueve `codigo/juegos.gd` con `datos/juegos_mapa.json` (filas y velocidad de las ovejas, casillas de las bellotas, líneas de los jabalíes, tiempos y premios). Si se cambia el dibujo de uno de esos dos mapas hay que mirar ese fichero (las filas de camino de la cañada; que ninguna encina caiga en una bellota o en la línea de un jabalí) y pasar `pruebas/canada.gd` y `pruebas/montanera.gd`. Quien lleva cada juego tiene `guion: canada` o `guion: montanera`.
- **Mundo vivo, fase 3 (15-12): alimañas a la vista.** No se ponen en el mapa: para que un mapa las tenga se apunta en `a_la_vista` de `datos/vida.json` (`min` y `max`). Salen en su hierba alta, de las especies de su zona de `encuentros.json`; las de la lista `persigue` van a por el jugador y las demás huyen. Hoy: `sierra_san_pedro` y `dehesa_norte`.
- **Misiones cortas de la Plaza de los Vecinos (15-12; `MISIONES/V1` a `V8`):** una por casa, sin combates. Sus cosas (el gato Garbanzo, tres banderines, tres corchos y tres matas de poleo) están en `badajoz` y solo salen con la misión empezada (`si_bandera`). El gato sigue de mapa en mapa (`sigue_hasta: garbanzo_en_casa`). «La vuelta de Toño» no lleva reloj: el juego no cronometra.
- **Teatro López de Ayala (15-12):** fachada de dibujo propio (`casillas/teatro`, 48×48, tres casillas por tres) en `badajoz` 60-62,32-34, junto al quiosco; puerta en 61,34 al mapa `teatro`, donde ensaya una murga (sus textos no dependen del recado S12).
- **Trozos de ciudad con hierba:** `"de_ciudad"` en `datos/region.json` (hoy `alcazaba` y `murallas`): tienen alimañas en la hierba pero no son zona salvaje (no vale la cuerda de huida). Los mapas nuevos de una ciudad se apuntan además en `sitios.<ciudad>.mapas`.
- **Cabezudos FUERA del juego (16-12, Javier: «elimínalo por completo del juego»).** No hay cabezudos ni cabezudas en ningún mapa, texto ni dibujo, y no se vuelven a poner (tampoco en el Carnaval ni en la Feria). Se borraron la Casa del cabezudo (`v6_c50`, que ya no tenía puerta), los dibujos `cabezudo_alcalde` y `cabezuda_abuela` y sus frases en los generadores. Lo vigila `pruebas/sin_cabezudos.gd`.
- **Sin hacer de Badajoz grande (esperan decisión de Javier):** el partido de los domingos (tres combates en la grada) y S15 «Noche de Carnaval»: los dos llevan combates con gente dentro de la ciudad. El plano de la ciudad en el menú va en el encargo PLANO-CIUDADES.
