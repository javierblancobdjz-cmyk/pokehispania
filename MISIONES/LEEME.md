# Misiones de Pokehispania: fichas para escribir a mano

Cada fichero `NN_nombre.txt` de esta carpeta es una misión. Se abre con cualquier editor de texto. El número de delante solo sirve para ordenarlas.

## Cómo se añade o se cambia una

1. Copia una ficha parecida a la que quieres, cámbiale el nombre al fichero y cambia lo que va **después de los dos puntos**. No cambies lo de antes de los dos puntos.
2. Las líneas que empiezan por `#` son notas de ayuda; el juego no las lee.
3. Aplica las fichas al juego, desde la carpeta del juego:

   ```
   python3 herramientas/misiones.py aplicar
   ```

   Si algo está mal (una persona que no existe, un tipo inventado, una recompensa sin cantidad) **no aplica nada** y dice qué ficha y qué arreglar. O dile a Claude «aplica las misiones» y lo hace y lo sube.
4. Para que llegue al móvil hay que publicar: `bash herramientas/publicar_web.sh`.

Para ver qué personas, sitios, combates, alimañas y objetos se pueden nombrar:

```
python3 herramientas/misiones.py lista
```

## Los tipos de misión

| `tipo` | Qué hay que hacer | Qué necesita la ficha |
|---|---|---|
| `hablar` | Ir a hablar con alguien | `persona` |
| `llevar` | Llevarle algo a alguien | `persona` y `objeto` (el nombre que quieras) |
| `llegar` | Llegar a un sitio; se cumple sola al pisarlo | `lugar`: `mapa` o `mapa columna,fila` |
| `capturar` | Tener capturada una alimaña y volver a quien dio la misión | `alimana` |
| `vencer` | Ganar un combate fijo del mapa y volver a quien dio la misión | `rival` |
| `prueba` | Cumplir una prueba del mapa (alguien que tapa el paso y pide cosas: las panas, las ovejas) | `prueba`: el `id` de esa cosa del mapa (`tipo: prueba`) |
| `recoger` | Reunir cosas de misión del mapa y volver a quien dio la misión | `pide`: `pista x3 \| lazo x1` (la clase de `objeto_mision` y cuántas) |

**Misión que se da al ganar un combate** (30): si quien pierde un combate del mapa tiene una misión que dar y ya está disponible (por su `necesita_bandera: vencido_<id>`), la da en el acto, detrás de lo que dice al perder.

**Misiones «de frente»** (21, 24, 28 y 29): en `vencer` y en `prueba`, si `la_da` es el propio rival o la propia prueba, la misión empieza al topárselo (lo que dice antes es `texto_inicio`), el combate o la prueba siguen como siempre y la misión se cumple sola al ganar o al llevarle lo que pide (lo que dice entonces es `texto_fin`): no hay que volver a nadie. En el mapa, ese combate no lleva `texto`, `texto_gana` ni `perras`: lo dice y lo paga la misión.

**`hablar` con quien la da** (20): si `persona` es la misma que `la_da` (y sin `vuelve`), la misión empieza y se cumple en la misma conversación.
| `recoger` | Reunir (o mirar) cosas de los mapas y volver a quien dio la misión | `cosa` (el `objeto_mision` de las cosas con `tipo: recoger`) y `cuantas` |

## Qué es cada línea

| Línea | Qué es |
|---|---|
| `id` | Nombre interno, en minúsculas, sin tildes ni espacios. **No lo cambies** en una misión que ya exista: las partidas guardadas la buscan por él. |
| `titulo` | El nombre que se ve en el juego. |
| `la_da` | Quién da la misión (lleva un aviso amarillo sobre la cabeza). Vacío = empieza sola. |
| `empieza_en` | Solo si empieza sola: el mapa (o `mapa columna,fila`) donde arranca. Vacío = en cuanto se pueda. |
| `despues_de` | `id` de otra misión que tiene que estar cumplida antes. |
| `vuelve` | `si` = en `hablar` y `llevar`, después hay que volver a quien dio la misión. |
| `resumen` | Lo que sale en el diario (Menú → Misiones). Vacío = lo escribe el juego. |
| `toca` | **Obligatorio en las de la historia.** Qué hay que hacer, en cuatro palabras y en minúscula («lleva la carta al tío Lucio»), para la línea «Ahora toca: …» de arriba del mapa y del diario. 38 letras como mucho. El sitio lo pone el juego solo; para decir otro (un laberinto), detrás de una barra: «busca el cencerro \| el jaral de la Siberia». Si solo se puede de noche, dilo. |
| `texto_inicio` | Lo que dice quien la da. La barra `|` separa una pantalla de la siguiente. |
| `texto_pendiente` | Lo que dice si vuelves sin haberla cumplido. |
| `texto_persona` | Con `vuelve: si`: lo que pasa al encontrar a la persona. |
| `texto_fin` | Lo que se dice al cumplirla (lo dice la persona con la que se cumple). |
| `recompensa` | `objeto:cantidad`, separados por `|`. Objetos: `perras`, `red`, `red_fina`, `unguento`, `caldo`. |
| `suelta` | Solo en `capturar`: `si` = al cumplirla la alimaña se suelta (sale del equipo), pero el Cuaderno la deja como capturada. |
| `marca` | Con `suelta: si`: la marca que queda en el Cuaderno (por ejemplo `anillado`). |
| `secundaria` | `si` = misión secundaria (ver abajo). |
| `necesita_bandera` | La misión no se ofrece hasta que esa marca esté puesta (por ejemplo `vencido_cetrera_aldonza`: haber ganado ya ese combate). |
| `caduca_bandera` | Al revés que `necesita_bandera`: la misión ya no se ofrece si esa marca está puesta (la lata de Lucio no se da a quien ya ganó a Herminia). |
| `segun`, `tramos` | Lo que se dice y se paga al cumplirla depende de cuántos de un objeto se llevan (la lata de perrunillas): `segun: perrunilla` y `tramos: 12 > texto > caldo:3 \|\| 8 > texto > caldo:2 \|\| 0 > texto > unguento:1`. En el texto, `[n]` es el número en letra y `[N]` con mayúscula. Quien recibe se queda con todos. |
| `cosa`, `cuantas` | Solo en `recoger`: qué clase de cosa y cuántas. Cuentan también las recogidas antes de tener la misión. |
| `apunte` | Una línea que queda escrita en el Cuaderno de campo (fila «Apuntes», encima de la primera alimaña) al cumplirla. |
| `bandera_inicio` | Marca que queda puesta ya al EMPEZAR la misión (no al cumplirla). Sirve para abrir la puerta por la que hay que pasar para cumplirla: la llave del Parque del Príncipe en la misión 14. |
| `sola` | `si` = en `vencer` y `prueba`, se cumple sola al ganar o al cumplir la prueba, sin volver a quien la dio (la 27: la da la cámara y se cumple al ganar al cabecilla). |
| `fundido` | Un letrero (por ejemplo `Al día siguiente`): al empezar la misión la pantalla se va a negro con ese letrero y vuelve, antes de `texto_inicio`. |
| `espera_pasos` | Pasos que hay que andar desde que se cumple la misión de `despues_de` para que esta se ofrezca (de 0 a 2000). Si no se pone: 150 entre dos secundarias seguidas (`datos/tiempo.json`) y 0 en la historia principal. Mientras espera, quien la da no lleva aviso amarillo. |
| `texto_espera` | Lo que dice quien da la misión mientras se espera («vuelve luego»). Si falta, una frase genérica de `datos/tiempo.json`. |
| `{inicial=pincelin}` | Delante de una pantalla de un texto: esa pantalla solo sale a quien eligió esa inicial. Desde el 14-12 la Profesora da Raposín (zorro) en vez de Pincelín (lince): cada pantalla `{inicial=pincelin}` (para las partidas de antes) va con su versión `{inicial=raposin}`; `misiones.py` lo comprueba. |
| `{entra=…}`, `{sale}`, `{voz}` | Órdenes de escena, delante de una pantalla de un texto (no se ven). Ver abajo, «Personajes en escena». |
| `bandera` | Marca que queda puesta al cumplirla. En los mapas, una cosa con `si_no_bandera` desaparece al ponerse esa marca y una con `si_bandera` aparece (así se van las ovejas de la calzada y se quita la cadena del jaral). `cuaderno` da el Cuaderno de campo. |

Una misión `vencer` se cumple con la bandera `vencido_<id del combate>` y volviendo a quien la dio. Si el combate del mapa lleva `captura: si` (Barrigón), esa bandera solo se pone al CAPTURARLO con la red, no al debilitarlo. Quien da la misión no puede ser el propio combate: tienen que ser dos cosas del mapa con distinto `id`.

En `recompensa` la cantidad va de 1 a 999 por objeto.

Las casillas se cuentan desde 0, por la izquierda y por arriba.

## Personajes en escena (14-12)

Nadie habla «desde la nada». Si una pantalla empieza por un nombre (`Dra. Blanco: …`) y ese personaje no es con quien se está hablando ni está a tres casillas o menos, **entra andando** antes de que se lea (desde su sitio si está en el mapa; por la salida, la puerta o el borde más cercano si no), habla junto al jugador y al acabar el texto **se va por donde vino**. Lo hace el juego solo, con cualquier texto de misiones y de mapas; no hay que escribir nada.

Para afinar, se pone una orden delante de la pantalla (como `{inicial=…}`):

| Orden | Qué hace |
|---|---|
| `{entra=Dra. Blanco}` | Entra ya, antes de esta pantalla, aunque sea de narrador («Al rato sube la Dra. Blanco…»). Vale el nombre con que habla o el `id` de la cosa del mapa. |
| `{entra=tomasa desde 20,29}` | Lo mismo, apareciendo en esa casilla (`desde borde`: por el borde del mapa). |
| `{sale}` · `{sale=Dra. Blanco}` | Se va antes de esta pantalla (todos los que entraron, o solo ese). |
| `{voz}` | Esta pantalla es una llamada (teléfono, emisora): quien habla no entra y su nombre lleva un teléfono. Úsalo solo si el texto dice que es una llamada. |

Si quien entra con `{entra=…}` es una cosa del mapa cuyo sitio queda al lado (acaba de aparecer por una bandera, como Tomasa al ganar al cabecilla), llega andando a **su sitio** y se queda. `misiones.py` y `mapas.py` comprueban que la orden esté bien escrita y que la persona exista. Hoy llevan orden: el cierre del Viejo del Risco (`MAPAS/sierra_san_pedro.txt`) y la misión 27 (la Dra. Blanco y Tomasa). Código: `codigo/escena.gd`.

## Misiones secundarias

Una ficha con `secundaria: si` es una misión **aparte de la historia**: no bloquea nada y se hace cuando se quiera. Sus ficheros se llaman `S1_…`, `S2_…` (la letra solo sirve para que vayan detrás de las de la historia).

- No cuentan en el total de misiones de la historia ni en su página de «Cumplidas» del diario: en Menú → Misiones salen en páginas propias («Secundaria en marcha», «Secundarias cumplidas»), delante de la última.
- No mueven el aviso de misión «!» ni la marca del mapa de la región: esos siguen señalando solo la historia. Quien da una secundaria lleva, eso sí, su aviso amarillo sobre la cabeza, como cualquiera que tenga algo que pedir.
- Necesitan a alguien que las dé (`la_da`). Ninguna misión de la historia puede ir `despues_de` una secundaria (`misiones.py` no lo deja).
- Si una persona tiene a la vez algo de la historia y algo de una secundaria, primero atiende lo que se le trae (un encargo de `hablar` o `llevar`) y luego lo demás: a veces hay que hablarle dos veces.

| Ficha | Misión | Quién la da (S1 a S5 en Cáceres; S6 a S9 en Badajoz) | Premio |
|---|---|---|---|
| `S1_el_melon_del_campanero.txt` | El melón del campanero (`llevar`, con vuelta) | La frutera, en su frutería | 40 perras y 1 red fina |
| `S2_por_san_blas.txt` | Por San Blas (`capturar` una Crotora) | La abuela Petra, en su casa | 2 redes finas |
| `S3_el_campeon_del_barrio.txt` | El campeón del barrio (`vencer`) | El campeón, en la posada | 150 perras |
| `S4_visita_guiada.txt` | Visita guiada (`recoger`: mirar tres cuadros) | La guía del palacio | 1 red fina, 2 ungüentos y un apunte en el Cuaderno |
| `S5_la_revancha.txt` | La revancha (`vencer`; solo tras ganar a la cetrera) | Aldonza, en su halconera | 300 perras |
| `S6_crece_el_guadiana.txt` | Crece el Guadiana (`recoger` tres galápagos varados; empieza con el fundido «Tres días lloviendo») | Remigio, el barquero, junto a la Puerta de Palmas | 50 perras y un apunte |
| `S7_los_ojos_del_puente.txt` | Los ojos del puente (`recoger` cuatro matas de camalote desde el puente; después de la S6) | Remigio | 2 ungüentos y un apunte |
| `S8_el_que_suelta_tortugas.txt` | El que suelta tortugas (`vencer` a Vicente en el puente, `sola: si`; después de la S7) | Remigio | 2 redes finas y 150 perras; deja `riada_palmas` (se van los charcos) |
| `S9_la_campana_de_espantaperros.txt` | La campana de Espantaperros (`recoger`: mirar tres piezas) | La guía del museo de la Alcazaba | 2 ungüentos |
| `S10_de_espaldas_al_ayuntamiento.txt` | De espaldas al Ayuntamiento (`recoger`: limpiar tres manchas de paloma de la estatua de Morales) | La conserje del Ayuntamiento de Badajoz | 30 perras |
| `S12_la_murga_sin_bombo.txt` | La murga sin bombo (`recoger`: bombo, caja y pito en tres casas del casco; al final, una copla) | El Chano, en la Plaza de España | 40 perras y un ungüento |
| `S13_lo_que_guarda_la_tierra.txt` | Lo que guarda la tierra (`recoger`: cerámica, moneda y azulejo en la Alcazaba) | La arqueóloga de la Alcazaba | 1 red fina, 30 perras y un apunte |
| `S18_el_buho_de_aldonza.txt` | El búho de Aldonza (`prueba` de frente, `sola: si`; la 36 del guion de Tajo arriba) | Aldonza, en el castillo de Monfragüe | 2 caldos |
| `S19_la_zancanegra_sana.txt` | Una Zancanegra sana (`capturar` y soltar; tras `nido_a_salvo`) | La ornitóloga de los Riberos | 2 redes finas |
| `S20_el_censo_de_nidos.txt` | El censo de nidos (`recoger`: mirar seis nidos por los mapas de Tajo arriba; tras ganarle su pelea amistosa) | Ulpiano, en el Salto del Gitano | 2 redes finas, 100 perras y un apunte |
| `S21_los_enjambres_de_la_maruja.txt` | Los enjambres de la Maruja (`recoger` cuatro enjambres; tras encontrar a Canelo) | La Maruja, a la entrada del monte de las jaras | 3 tarros de miel |
| `S22_los_tres_puentes_romanos.txt` | Los tres puentes romanos (`recoger`: sellar en Mérida, Alconétar y Alcántara; tras el correo de Herminia) | El tío Lucio, en los Riberos | 150 perras, 1 red fina y un apunte |
| `S23_la_anilla_viajera.txt` | La anilla viajera (`recoger`: tres perchas en los Llanos, la Sierra de San Pedro y Villarreal; después de la S20) | Ulpiano | 2 redes finas, 1 caldo y un apunte |
| `S24_los_tres_hermanos_del_agua.txt` | Los tres hermanos del agua (`llevar`, con vuelta, a Remigio en Badajoz; tras el correo de Herminia) | Herminia la Buitrera | 200 perras y 1 tarro de miel |
| `S25_la_excursion_de_dona_rufina.txt` | La excursión de doña Rufina (`recoger`: apuntar las placas del teatro, el anfiteatro, la Alcazaba y el templo de Diana) | La vecina de Mérida, junto a la casa de la maestra | 2 ungüentos, 40 perras y un apunte |

Las S6 a S8 son «La riada del Puente de Palmas» (diseño aprobado por Javier el 14-12). Una secundaria puede ir `despues_de` otra secundaria (nunca de una de la historia, ni al revés) y poner una `bandera` que solo usen los mapas. Una secundaria de `vencer` solo se cumple sola al ganar si su ficha dice `sola: si`; las demás siguen volviendo a quien las dio. Quien da varias seguidas (Remigio) ofrece la siguiente en la misma conversación en que se cumple la anterior.

## Las misiones de hoy

| Ficha | Misión | Quién la da | Qué abre |
|---|---|---|---|
| `01_el_cuaderno_de_la_dra_blanco.txt` | El cuaderno de la Dra. Blanco | Profesora Encina, al dar la inicial | El Cuaderno, y que la tía Paca venda redes |
| `02_ovejas_en_la_calzada.txt` | Ovejas en la calzada | Empieza sola al entrar en Mérida | La entrada al jaral de la Siberia |
| `03_el_cencerro_del_manso.txt` | El cencerro del manso | Tío Anselmo | La calzada del norte de Mérida |
| `04_el_perro_del_cazador.txt` | El perro del cazador | El cazador perdido del jaral | — |
| `05_calzada_arriba.txt` | Calzada arriba | Empieza sola al pisar la calzada del norte de Mérida, tras el cencerro | Llegar a los Llanos de Cáceres (bandera `llanos_visitados`) |
| `06_pedorreta_del_llano.txt` | La pedorreta del llano | Ulpiano, el anillador (Llanos) | El camino a Cáceres (quita el cartel de Ulpiano); el sisón se anilla y se suelta |
| `07_nido_por_los_suelos.txt` | Nido por los suelos | Empieza sola al entrar en Cáceres | La cadena de las ramas del campanero (bandera `caceres_visitado`) |
| `08_ramas_de_higuera.txt` | Ramas de higuera | El campanero | — (la siguiente rama) |
| `09_sarmientos_del_banco.txt` | Sarmientos del banco | El campanero | — (la siguiente rama) |
| `10_nino_del_tirachinas.txt` | El niño del tirachinas | El campanero | El nido puesto: la Crotora en el campanario, y la Dra. Blanco y el combate de Barrigón en la charca de los Llanos |
| `11_el_revolcadero.txt` | El revolcadero | La Dra. Blanco, en la charca de los Llanos | La escalera de la muralla de Cáceres (se va el vigilante) |
| `12_cetrera_de_la_muralla.txt` | La cetrera de la muralla | La cetrera Aldonza, en lo alto de la muralla | La tercera parte: la agente municipal corta la puerta del norte de Cáceres y la Dra. Blanco vuelve a las Vegas (bandera `muralla_ganada`) |
| `13_camino_cortado.txt` | Camino cortado | Empieza sola en la puerta del norte de Cáceres, tras la cetrera | La Dra. Blanco deja las Vegas y espera en la puerta del Parque del Príncipe (`dra_en_caceres`) |
| `14_plan_periurbano.txt` | El Plan Periurbano | La Dra. Blanco, en la puerta del parque (plaza de Cáceres) | La cadena del parque al empezarla (`llave_parque`); al entrar, la Dra. Blanco pasa dentro (`parque_abierto`) |
| `15_senora_de_las_migas.txt` | La señora de las migas | La Dra. Blanco, en el parque | El cartel de «Prohibido dar de comer» (`migas_quitadas`) |
| `16_mesa_puesta.txt` | Mesa puesta (la frutera está dentro de su frutería) | La Dra. Blanco, en el parque | Contenedores con tapa en el parque y en la plaza (`mesa_quitada`) |
| `17_rayones_en_el_tobogan.txt` | Rayones en el tobogán | La Dra. Blanco, en el parque | Barrigón en la entrada del arroyo (`rayones_contados`); el Rayón solo sale de noche |
| `18_barrigon_otra_vez.txt` | Barrigón, otra vez | La Dra. Blanco, en el parque | La valla del arroyo, la matriarca y el capturadero (`arroyo_cerrado`) |
| `19_matriarca_del_parque.txt` | La matriarca del parque | La Dra. Blanco, en el parque | Se van la agente y su valla de la puerta del norte; la gente vuelve a sus frases (`parque_limpio`) |
| `20_la_cancela_del_norte.txt` | La cancela del norte | Profesora Encina, acabada la matriarca | La cancela del norte de Badajoz (`cancela_norte`); la Dra. Blanco pasa al castillo de Alburquerque |
| `21_el_paso_canadiense.txt` | El paso canadiense | Cipriano, el vaquero (su propio combate, en la dehesa) | El paso del bancal de la dehesa (`vencido_vaquero_cipriano`) |
| `22_el_castillo_de_alburquerque.txt` | El castillo de Alburquerque | Empieza sola tras ganar a Cipriano | `alburquerque` |
| `23_sin_conejos_no_hay_lince.txt` | Sin conejos no hay lince | La Dra. Blanco, en el castillo | Ramiro ya atiende (`conejos_sanos`) |
| `24_el_descorche.txt` | El descorche | Ramiro, el corchero (su propia prueba, en la sierra) | Las panas al empezarla (`descorche_pedido`); el paso al campo de granito y la Dra. Blanco en el alcornocal (`descorche`) |
| `25_pistas_y_lazos.txt` | Pistas y lazos | La Dra. Blanco, en el alcornocal | Las pistas al empezarla (`pistas_buscadas`); `pistas_lince` |
| `26_siguiendo_las_huellas.txt` | Siguiendo las huellas | La Dra. Blanco, en el alcornocal | El rastro de huellas al empezarla (`rastro_lince`); la cámara en el arroyo (`camara_puesta`) |
| `27_la_foto.txt` | La foto | La cámara trampa del arroyo | Al empezarla (`foto_vista`), la Dra. Blanco en el arroyo y el cabecilla en el paso del norte; al cumplirla (`foto_lince`), Anselmo ya atiende |
| `28_las_ovejas_de_anselmo.txt` | Las ovejas de Anselmo | Anselmo, el pastor (su propia prueba) | Las ovejas al empezarla (`ovejas_buscadas`); la cancela final de la sierra (`ovejas_anselmo`) |
| `29_el_barquero_del_tajo.txt` | El barquero del Tajo | El tío Lucio (su propio combate, en Alcántara) | El puente de Alcántara (`vencido_barquero_lucio`) |
| `30_la_lata_de_lucio.txt` | La lata de Lucio (`hablar` con quien la da) | El tío Lucio, nada más ganarle | `lata_lucio` |
| `31_los_del_selfi.txt` | Los del selfi (`vencer` de frente) | Iker, que tapa el sendero del nido en los Riberos | `nido_a_salvo`; la ornitóloga da la secundaria S19 |
| `32_la_montanera.txt` | La montanera de Fulgencio (`prueba` de frente) | Fulgencio, en la cancela de Garrovillas | `montanera` |
| `33_el_puente_que_se_mudo.txt` | El puente que se mudó (`vencer` de frente) | El pescador del puente, en la entrada del monte de las jaras | `vencido_pescador_alconetar` |
| `34_canelo_en_el_jaral.txt` | Canelo en el jaral (`llegar` al claro del centro) | La Maruja, la colmenera | `canelo_encontrado` |
| `35_la_guia_herminia.txt` | La guía Herminia (`hablar` con quien la da; necesita `lata_lucio`) | Herminia, en Villarreal de San Carlos | `lata_entregada` |
| `37_la_anilla_del_buitre.txt` | La anilla del buitre (`prueba` de frente) | Ulpiano, en el camino del mirador | `anilla_leida` |
| `38_herminia_la_buitrera.txt` | Herminia la Buitrera (`vencer` de frente, jefa del tramo) | Herminia, en el mirador del Salto del Gitano | `vencido_herminia_buitrera` |
| `39_el_correo_de_herminia.txt` | El correo de Herminia (`llevar` con vuelta; no va `despues_de` ninguna: solo `necesita_bandera: vencido_herminia_buitrera`) | Herminia la Buitrera, nada más ganarle (o al volver a hablarle si ya se le ganó) | Las tres vallas del camino a Plasencia (`hecha_correo_herminia`) |

Los diálogos, la historia del cencerro, la tía Paca, las «perras» y los precios son propuesta (del chat coordinador y de la máquina): están aquí y en `datos/tienda.json` para que Javier los cambie. Lo de las flores de jara con y sin lunares y lo de la trashumancia por la calzada no está contrastado: vale para el juego, no como dato.

## Dónde está lo demás

- Lo que dice la gente que no es de una misión, los combates fijos (guardas, el venado) y los carteles: en cada mapa, `datos/mapas/<mapa>.json`, lista `objetos`.
- La tienda (artículos, precios, frases de la tía Paca): `datos/tienda.json`.
- El laberinto del jaral: `datos/mapas/jaral_1.json` a `jaral_4.json`, `jaral_perro.json` y `claro.json`. En cada sala, la salida buena es la que tiene a los lados la letra `X` (flores con lunares); las de `O` (flores lisas) devuelven a la entrada.
- El mapa de la región: `datos/region.json`.
