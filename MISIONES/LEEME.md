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
| `texto_inicio` | Lo que dice quien la da. La barra `|` separa una pantalla de la siguiente. |
| `texto_pendiente` | Lo que dice si vuelves sin haberla cumplido. |
| `texto_persona` | Con `vuelve: si`: lo que pasa al encontrar a la persona. |
| `texto_fin` | Lo que se dice al cumplirla (lo dice la persona con la que se cumple). |
| `recompensa` | `objeto:cantidad`, separados por `|`. Objetos: `perras`, `red`, `red_fina`, `unguento`, `caldo`. |
| `bandera` | Marca que queda puesta al cumplirla. En los mapas, una cosa con `si_no_bandera` desaparece al ponerse esa marca y una con `si_bandera` aparece (así se van las ovejas de la calzada y se quita la cadena del jaral). `cuaderno` da el Cuaderno de campo. |

Las casillas se cuentan desde 0, por la izquierda y por arriba.

## Las misiones de hoy

| Ficha | Misión | Quién la da | Qué abre |
|---|---|---|---|
| `01_el_cuaderno_de_la_dra_blanco.txt` | El cuaderno de la Dra. Blanco | Profesora Encina, al dar la inicial | El Cuaderno, y que la tía Paca venda redes |
| `02_ovejas_en_la_calzada.txt` | Ovejas en la calzada | Empieza sola al entrar en Mérida | La entrada al jaral de la Siberia |
| `03_el_cencerro_del_manso.txt` | El cencerro del manso | Tío Anselmo | La calzada del norte de Mérida |
| `04_el_perro_del_cazador.txt` | El perro del cazador | El cazador perdido del jaral | — |

Los diálogos, la historia del cencerro, la tía Paca, las «perras» y los precios son propuesta (del chat coordinador y de la máquina): están aquí y en `datos/tienda.json` para que Javier los cambie. Lo de las flores de jara con y sin lunares y lo de la trashumancia por la calzada no está contrastado: vale para el juego, no como dato.

## Dónde está lo demás

- Lo que dice la gente que no es de una misión, los combates fijos (guardas, el venado) y los carteles: en cada mapa, `datos/mapas/<mapa>.json`, lista `objetos`.
- La tienda (artículos, precios, frases de la tía Paca): `datos/tienda.json`.
- El laberinto del jaral: `datos/mapas/jaral_1.json` a `jaral_4.json`, `jaral_perro.json` y `claro.json`. En cada sala, la salida buena es la que tiene a los lados la letra `X` (flores con lunares); las de `O` (flores lisas) devuelven a la entrada.
- El mapa de la región: `datos/region.json`.
