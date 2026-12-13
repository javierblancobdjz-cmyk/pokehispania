# Alimañas de Pokehispania: fichas para cambiar a mano

> **Desde el 13-12-2026 las fichas que mandan son las de Drive** (`Mi unidad/POKEHISPANIA/ALIMANAS`, un documento de Word por alimaña, para poder cambiarlas desde el móvil). Esta carpeta del Mac es una copia que se rehace con `python3 herramientas/alimanas_drive.py traer`: lo que se cambie aquí a mano se pierde en la siguiente traída. Para cambiar una alimaña, cámbiala en Drive.


Cada fichero `NN_nombre.txt` es una alimaña. Se abre con cualquier editor de texto (TextEdit, Bloc de notas).

## Cómo se cambia una

1. Abre su ficha y cambia lo que va **después de los dos puntos**. No cambies el nombre de la característica (lo de antes de los dos puntos).
2. Las líneas que empiezan por `#` son notas de ayuda; el juego no las lee.
3. Cuando acabes (de cambiarlas **en Drive**), hay que traerlas al juego. Desde la carpeta del juego:

   ```
   python3 herramientas/alimanas_drive.py traer
   ```

   Si algo está mal escrito (un tipo que no existe, un ataque inventado, una letra donde va un número) no aplica nada y dice qué ficha y qué línea arreglar. O dile a Claude «aplica las alimañas» y lo hace y lo sube.
4. Para que llegue al móvil hay que publicar: `bash herramientas/publicar_web.sh`.

## Qué es cada característica

| Característica | Qué es |
|---|---|
| `id` | Nombre interno, sin tildes ni espacios. **No lo cambies** en una alimaña que ya exista: las partidas guardadas y el dibujo la buscan por él. |
| `nombre` | El nombre que se ve en el juego. |
| `nombre_comun`, `nombre_latin` | El animal de verdad. Salen en el Cuaderno de campo. |
| `tipo` | fuego, agua, planta, tierra, aire, noche, neutro. |
| `rareza` | comun, rara, muy_rara. Cuanto más rara, más cuesta capturarla (0,55 / 0,38 / 0,18) y más experiencia da (×1 / ×1,4 / ×2). Cuánto sale por el campo lo decide `datos/encuentros.json`. |
| `etapa` | adulto, cría, joven. |
| `evoluciona_a`, `nivel_evolucion` | En qué alimaña se convierte (su `id`) y a qué nivel. Vacío y 0 si no cambia. |
| `vida`, `ataque`, `defensa`, `velocidad` | Números de base. Más alto = más fuerte. Hoy van de unos 35 a 90. |
| `ataques` | Lista `ataque:nivel`, separados por `|`. Tiene que haber alguno de nivel 1. |
| `capturable` | `si` o `no`. |
| `salvaje` | `si` = sale por el campo. `no` = solo la da la Profesora o aparece al crecer otra. |
| `habitat`, `comportamiento`, `dato`, `fuente` | Textos del Cuaderno de campo. `fuente` dice si el dato está contrastado. |

## Las alimañas de hoy

| Ficha | Nombre | Animal | Tipo | Etapa | Vida | Ataque | Defensa | Velocidad | Se convierte en |
|---|---|---|---|---|---|---|---|---|---|
| `01_pincelin.txt` | Pincelín | Lince ibérico (cachorro) | fuego | cría | 44 | 50 | 40 | 56 | pardillama (nivel 16) |
| `02_pardillama.txt` | Pardillama | Lince ibérico (joven) | fuego | joven | 58 | 66 | 52 | 72 | lincandela (nivel 32) |
| `03_lincandela.txt` | Lincandela | Lince ibérico (adulto) | fuego | adulto | 76 | 86 | 66 | 90 | — |
| `04_chapotin.txt` | Chapotín | Nutria (cría) | agua | cría | 48 | 44 | 46 | 50 | nutrio (nivel 16) |
| `05_nutrio.txt` | Nutrío | Nutria (joven) | agua | joven | 64 | 58 | 58 | 64 | lutragua (nivel 32) |
| `06_lutragua.txt` | Lutragua | Nutria (adulta) | agua | adulto | 84 | 76 | 74 | 80 | — |
| `07_ocelin.txt` | Ocelín | Lagarto ocelado (cría) | planta | cría | 46 | 46 | 50 | 46 | jaralagarto (nivel 16) |
| `08_jaralagarto.txt` | Jaralagarto | Lagarto ocelado (joven) | planta | joven | 60 | 62 | 64 | 58 | dragojara (nivel 32) |
| `09_dragojara.txt` | Dragojara | Lagarto ocelado (adulto) | planta | adulto | 80 | 82 | 84 | 70 | — |
| `10_crotora.txt` | Crotora | Cigüeña blanca | aire | adulto | 56 | 50 | 46 | 52 | — |
| `11_bueyerita.txt` | Bueyerita | Garcilla bueyera | aire | adulto | 44 | 44 | 40 | 58 | — |
| `12_galapozo.txt` | Galapozo | Galápago leproso | agua | adulto | 60 | 42 | 78 | 28 | — |
| `13_hozon.txt` | Hozón | Jabalí | tierra | adulto | 66 | 60 | 56 | 44 | — |
| `14_berreon.txt` | Berreón | Ciervo ibérico | planta | adulto | 62 | 58 | 50 | 60 | — |
| `15_patirroja.txt` | Patirroja | Perdiz roja | tierra | adulto | 42 | 44 | 42 | 64 | — |
| `16_granduque.txt` | Granduque | Búho real | noche | adulto | 68 | 72 | 58 | 56 | — |
| `17_barbona.txt` | Barbona | Avutarda | aire | adulto | 78 | 66 | 62 | 48 | — |

Los dibujos están en `dibujos/` (uno por alimaña y `_todas.png`). Son copias para mirar: el dibujo de verdad es el texto de `arte/alimanas/<id>.txt`.

## Ataques que existen (`datos/ataques.csv`)

| id | Nombre | Tipo | Potencia | Precisión |
|---|---|---|---|---|
| `zarpazo` | Zarpazo | neutro | 40 | 100 |
| `embestida` | Embestida | neutro | 38 | 95 |
| `mordisco` | Mordisco | neutro | 50 | 95 |
| `cornada` | Cornada | neutro | 62 | 90 |
| `picotazo` | Picotazo | aire | 40 | 100 |
| `aleteo` | Aleteo | aire | 48 | 95 |
| `picado` | Picado | aire | 72 | 90 |
| `chispa` | Chispa | fuego | 40 | 100 |
| `mirada_ambar` | Mirada ámbar | fuego | 58 | 95 |
| `salto_candela` | Salto candela | fuego | 80 | 85 |
| `chapuzon` | Chapuzón | agua | 40 | 100 |
| `coletazo` | Coletazo | agua | 58 | 95 |
| `remolino` | Remolino | agua | 80 | 85 |
| `hojarasca` | Hojarasca | planta | 40 | 100 |
| `latigo_jara` | Látigo de jara | planta | 58 | 95 |
| `sol_dehesa` | Sol de dehesa | planta | 80 | 85 |
| `hozada` | Hozada | tierra | 45 | 100 |
| `polvareda` | Polvareda | tierra | 60 | 90 |
| `berrea` | Berrea | tierra | 70 | 85 |
| `acecho` | Acecho | noche | 50 | 100 |
| `garra_sigilosa` | Garra sigilosa | noche | 72 | 90 |

## Lo que no está en estas fichas

- **Dónde y cuánto sale cada una, y a qué niveles:** `datos/encuentros.json`.
- **Qué tipo gana a cuál:** `datos/tipos.json`.
- **Los ataques** (potencia, precisión, tipo): `datos/ataques.csv`.
- **Añadir una alimaña nueva:** copia una ficha con el número siguiente y un `id` nuevo. Se hace en Drive: un documento nuevo con un `id` nuevo. Sin dibujo propio sale el genérico; para ponerle uno, un PNG cuadrado con el nombre del id en `dibujos/` de Drive (se pasa solo a dibujo de texto), o se le pide a Claude uno hecho a mano. Una alimaña que desaparece de Drive no se quita sola: `traer` se para y lo dice (`--quitar id` si es a propósito y no está en uso).

## Ojo con las partidas guardadas

Cambiar números, textos o ataques no rompe ninguna partida. Cambiar un `id` o borrar una ficha sí: las alimañas que los jugadores ya tienen se guardan por su `id`.
