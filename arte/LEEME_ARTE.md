# Cómo se dibuja en Pokehispania

Todo el arte es propio y está pintado con texto: cada fichero `.txt` es una rejilla de caracteres y cada carácter es un color de `arte/paleta.txt` (el punto `.` es transparente). El juego lee los `.txt` directamente. Las líneas que empiezan por `//` son comentarios.

- Casillas del mapa: `arte/casillas/<nombre>.txt`, 16 × 16, sin transparencias (salvo objetos que van encima de la hierba, como la encina o el cartel).
- Personas: `arte/personas/<nombre>.txt`, 16 × 16, fondo transparente.
- Pasos al andar: el jugador tiene dos por dirección (`jugador_abajo_paso1.txt`, `_paso2.txt`, y lo mismo `arriba` y `lado`): una pierna y la otra. Cualquier persona o animal que ande por el mapa puede tener los suyos (`<nombre>_paso1.txt` y `_paso2.txt`, y `<nombre>_pie.txt` para cuando va detrás del jugador y se para: así la oveja); si no los tiene, el juego los saca solo de su dibujo quieto recogiendo media parte de las tres filas de abajo (piernas o patas) en cada paso.
- Alimañas: `arte/alimanas/<id>.txt`, 32 × 32, fondo transparente, vistas de lado o de tres cuartos mirando a la IZQUIERDA.

Estilo: píxel grande y limpio, contorno oscuro (`k`) de un píxel, dos o tres tonos por zona, sombras sencillas. Animales reales reconocibles por su silueta y sus rasgos de verdad, no monstruos de fantasía. Ambiente de dehesa extremeña: verdes apagados, ocres, crema.

Prohibido: copiar o imitar sprites, criaturas o casillas de Pokémon o de cualquier otro juego. Nada de material ajeno.

Para mirar un dibujo: `python3 herramientas/pintar.py arte/alimanas/berreon.txt` deja un PNG ampliado en `capturas/arte/`. Con varios ficheros hace además una hoja `_hoja.png`.
