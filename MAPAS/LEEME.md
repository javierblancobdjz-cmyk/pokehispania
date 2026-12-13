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

`python3 herramientas/mapas.py leyenda` enseña esta lista al día. Las letras nuevas se añaden en `datos/casillas.json` (eso sí es cosa de Claude: hace falta su dibujo).

## Lo de arriba del dibujo

| Línea | Qué es |
|---|---|
| `nombre` | Nombre del sitio. |
| `rotulo` | Lo que sale en el cartelito de arriba a la izquierda. |
| `interior` | `si` dentro de una casa, `no` al aire libre. |
| `region` | En qué punto del mapa de la región cuenta (badajoz, vegas, merida, siberia). Se puede dejar sin poner. |
| `pesca` | Qué sale al pescar. |
| `hierba j: zona` | Qué alimañas saltan en la hierba alta de letra `j`. Las zonas están en `datos/encuentros.json`. Si el mapa tiene hierba alta, esta línea es obligatoria. |
| `al_entrar` | Texto que sale la primera vez que se entra. Con `al_entrar_bandera` se apunta que ya salió. |

## Salidas: cómo se conecta un mapa con otro

Debajo de `SALIDAS`, una línea por casilla de salida:

```
0,7 -> badajoz 28,10 izquierda
```

«Quien pise la casilla 0,7 aparece en el mapa `badajoz`, casilla 28,10, mirando a la izquierda.» Una salida ancha son varias líneas, una por casilla. Para que se pueda volver, el otro mapa necesita su propia salida hacia este. No dejes al jugador encima de una salida del otro mapa: una casilla más adentro.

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
| `tipo` | `npc` (persona o animal) o `cartel`. |
| `sprite` | Su dibujo, de `arte/` (por ejemplo `personas/pastor`). |
| `id`, `nombre` | Para que las misiones puedan nombrarla (`persona: tio_anselmo`). |
| `texto` | Lo que dice. La barra `|` pasa de pantalla. |
| `si_bandera` / `si_no_bandera` | Solo está si se ha cumplido (o si no se ha cumplido) algo. Las banderas las ponen las misiones. |
| `guion` | Algo especial: `tienda`, `arca`, `combate`… |
| `especie`, `nivel`, `mote`, `perras`, `texto_gana`, `texto_despues`, `aviso_red` | Con `guion: combate`: contra qué alimaña, a qué nivel, cuántas perras da y qué se dice. |

## Añadir un mapa nuevo

1. Copia un mapa parecido con otro nombre, en minúsculas y sin tildes ni espacios: `valle_jerte.txt`.
2. Dibújalo. Rodéalo de algo que no se pise (árboles `E`, pared `x`).
3. Ponle una salida hacia el mapa de al lado, y en el mapa de al lado una salida hacia él.
4. `python3 herramientas/mapas.py aplicar`.

## Qué comprueba

- Que todas las letras existen y todas las filas miden igual.
- Que cada salida lleva a un mapa que existe y a una casilla que se puede pisar.
- Que ninguna puerta se queda sin salida.
- Que desde una salida se llega andando a las demás, a cada persona o cartel y a toda la hierba alta (que no queden zonas cerradas).
- Que a cada mapa se llega desde el principio del juego.
- Que las zonas de hierba existen y sus alimañas también.
- Que los dibujos de las personas existen.

No comprueba que el mapa sea bonito ni que los textos tengan sentido.
