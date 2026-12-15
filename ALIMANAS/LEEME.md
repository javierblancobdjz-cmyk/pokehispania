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
| `ataques` | Lista `ataque:nivel`, separados por `|`. Tiene que haber alguno de nivel 1. Lo que hace cada ataque (potencia, precisión, efecto) está en `datos/ataques.csv`, no en la ficha. |
| `capturable` | `si` o `no`. |
| `salvaje` | `si` = sale por el campo. `no` = solo la da la Profesora o aparece al crecer otra. |
| `habitat`, `comportamiento`, `dato`, `fuente` | Textos del Cuaderno de campo. `fuente` dice si el dato está contrastado. |

## Las alimañas de hoy

| Ficha | Nombre | Animal | Tipo | Etapa | Vida | Ataque | Defensa | Velocidad | Se convierte en |
|---|---|---|---|---|---|---|---|---|---|
| `01_pincelin.txt` | Pincelín | Lince ibérico (cachorro) | fuego | cría | 44 | 50 | 40 | 56 | pardillama (nivel 14) |
| `02_pardillama.txt` | Pardillama | Lince ibérico (joven) | fuego | joven | 58 | 66 | 52 | 72 | lincandela (nivel 28) |
| `03_lincandela.txt` | Lincandela | Lince ibérico (adulto) | fuego | adulto | 76 | 86 | 66 | 90 | — |
| `04_chapotin.txt` | Chapotín | Nutria (cría) | agua | cría | 48 | 44 | 46 | 50 | nutrio (nivel 14) |
| `05_nutrio.txt` | Nutrío | Nutria (joven) | agua | joven | 64 | 58 | 58 | 64 | lutragua (nivel 28) |
| `06_lutragua.txt` | Lutragua | Nutria (adulta) | agua | adulto | 84 | 76 | 74 | 80 | — |
| `07_ocelin.txt` | Ocelín | Lagarto ocelado (cría) | planta | cría | 46 | 46 | 50 | 46 | jaralagarto (nivel 14) |
| `08_jaralagarto.txt` | Jaralagarto | Lagarto ocelado (joven) | planta | joven | 60 | 62 | 64 | 58 | dragojara (nivel 28) |
| `09_dragojara.txt` | Dragojara | Lagarto ocelado (adulto) | planta | adulto | 80 | 82 | 84 | 70 | — |
| `10_crotora.txt` | Crotora | Cigüeña blanca | aire | adulto | 56 | 50 | 46 | 52 | — |
| `11_bueyerita.txt` | Bueyerita | Garcilla bueyera | aire | adulto | 44 | 44 | 40 | 58 | — |
| `12_galapozo.txt` | Galapozo | Galápago leproso | agua | adulto | 60 | 42 | 78 | 28 | — |
| `13_hozon.txt` | Hozón | Jabalí | tierra | adulto | 66 | 60 | 56 | 44 | navajero (nivel 28) |
| `14_berreon.txt` | Berreón | Ciervo ibérico | planta | adulto | 74 | 72 | 60 | 64 | — |
| `15_patirroja.txt` | Patirroja | Perdiz roja | tierra | adulto | 42 | 44 | 42 | 64 | — |
| `16_granduque.txt` | Granduque | Búho real | noche | adulto | 68 | 72 | 58 | 56 | — |
| `17_barbona.txt` | Barbona | Avutarda | aire | adulto | 78 | 66 | 62 | 48 | — |
| `18_gazapin.txt` | Gazapín | Conejo | tierra | adulto | 40 | 38 | 38 | 70 | — |
| `19_charquera.txt` | Charquera | Rana común | agua | adulto | 42 | 42 | 40 | 56 | — |
| `20_pinchurro.txt` | Pinchurro | Erizo europeo | noche | adulto | 52 | 48 | 72 | 36 | — |
| `21_garzona.txt` | Garzona | Garza real | aire | adulto | 58 | 56 | 46 | 50 | — |
| `22_pescadin.txt` | Pescadín | Martín pescador | agua | adulto | 40 | 58 | 38 | 78 | — |
| `23_barbillo.txt` | Barbillo | Barbo comizo | agua | adulto | 54 | 50 | 52 | 48 | — |
| `24_orejarroja.txt` | Orejarroja | Galápago de Florida | agua | adulto | 62 | 48 | 74 | 30 | — |
| `25_pedorrin.txt` | Pedorrín | Sisón común | aire | adulto | 46 | 46 | 44 | 68 | — |
| `26_uniblanca.txt` | Uñiblanca | Cernícalo primilla | aire | adulto | 46 | 60 | 40 | 76 | — |
| `27_rayon.txt` | Rayón | Jabalí (cría) | tierra | cría | 46 | 44 | 42 | 52 | hozon (nivel 14) |
| `28_rabonegro.txt` | Rabonegro | Meloncillo | tierra | adulto | 52 | 56 | 46 | 62 | — |
| `29_anillona.txt` | Anillona | Gineta | noche | adulto | 46 | 54 | 42 | 72 | — |
| `30_zancanegra.txt` | Zancanegra | Cigüeña negra | aire | adulto | 60 | 58 | 50 | 56 | — |
| `31_navajero.txt` | Navajero | Jabalí (macho viejo) | tierra | adulto | 84 | 84 | 68 | 46 | — |
| `32_gabatin.txt` | Gabatín | Ciervo ibérico (cría) | planta | cría | 44 | 40 | 36 | 52 | vareton (nivel 10) |
| `33_vareton.txt` | Varetón | Ciervo ibérico (joven) | planta | joven | 56 | 54 | 46 | 58 | berreon (nivel 22) |
| `34_crotorin.txt` | Crotorín | Cigüeña blanca (pollo) | aire | cría | 40 | 36 | 34 | 38 | crotora (nivel 12) |
| `35_perdigon.txt` | Perdigón | Perdiz roja (pollo) | tierra | cría | 32 | 32 | 32 | 52 | patirroja (nivel 9) |
| `36_rastrojin.txt` | Rastrojín | Avutarda (pollo) | aire | cría | 54 | 44 | 44 | 36 | barbona (nivel 18) |
| `37_cuchareta.txt` | Cuchareta | Rana común (renacuajo) | agua | cría | 32 | 30 | 32 | 46 | charquera (nivel 7) |
| `38_ululin.txt` | Ululín | Búho real (pollo) | noche | cría | 46 | 46 | 42 | 40 | granduque (nivel 18) |
| `39_raposin.txt` | Raposín | Zorro rojo (cachorro) | fuego | cría | 44 | 48 | 40 | 58 | rabascua (nivel 14) |
| `40_rabascua.txt` | Rabascua | Zorro rojo (joven) | fuego | joven | 58 | 64 | 52 | 74 | rabolumbre (nivel 28) |
| `41_rabolumbre.txt` | Rabolumbre | Zorro rojo (adulto) | fuego | adulto | 76 | 82 | 64 | 96 | — |

Desde el 14-12 la inicial de fuego es el zorro (Raposín); el lince deja de ser inicial: Lincandela es `capturable: no` (legendario: el Viejo del Risco de la Sierra de San Pedro). Quien ya tenga Pincelín, Pardillama o Lincandela los conserva y siguen creciendo igual.

Los dibujos están en `dibujos/` (uno por alimaña y `_todas.png`). Son copias para mirar: el dibujo de verdad es el texto de `arte/alimanas/<id>.txt`.

## Ataques que existen (`datos/ataques.csv`)

| id | Nombre | Tipo | Potencia | Precisión | Efecto |
|---|---|---|---|---|---|
| `zarpazo` | Zarpazo | neutro | 40 | 100 |  |
| `embestida` | Embestida | neutro | 38 | 95 |  |
| `carrera` | Carrera | neutro | 40 | 100 | `primero`: golpea antes que el rival |
| `mordisco` | Mordisco | neutro | 50 | 95 |  |
| `bufido` | Bufido | neutro | 0 | 100 | `baja_ataque`: baja el ataque del rival |
| `marca_territorio` | Marca de territorio | neutro | 0 | 100 | `baja_defensa`: baja la defensa del rival |
| `zorreria` | Zorrería | neutro | 0 | 100 | `baja_precision`: el rival falla más |
| `cornada` | Cornada | neutro | 62 | 90 |  |
| `topetazo` | Topetazo | neutro | 70 | 90 |  |
| `chispa` | Chispa | fuego | 40 | 100 |  |
| `mirada_ambar` | Mirada ámbar | fuego | 58 | 95 | `baja_ataque`: baja el ataque del rival |
| `pincel_fuego` | Pinceles de fuego | fuego | 65 | 95 |  |
| `salto_candela` | Salto candela | fuego | 80 | 85 |  |
| `emboscada` | Emboscada candente | fuego | 90 | 90 | `aturde`: 3 de cada 10 veces el rival pierde el turno |
| `salto_raton` | Salto del ratón | fuego | 65 | 95 |  |
| `hopo_lumbre` | Hopo de lumbre | fuego | 90 | 90 | `baja_defensa`: baja la defensa del rival |
| `chapuzon` | Chapuzón | agua | 40 | 100 |  |
| `lenguetazo` | Lengüetazo | agua | 45 | 100 |  |
| `croar` | Croar | agua | 0 | 100 | `baja_precision`: el rival falla más |
| `caparazon` | Caparazón | agua | 0 | 100 | `sube_defensa`: sube su defensa |
| `tobogan` | Tobogán de barro | agua | 55 | 100 | `primero`: golpea antes que el rival |
| `coletazo` | Coletazo | agua | 58 | 95 |  |
| `cangrejo` | Caza de cangrejos | agua | 70 | 95 | `cura_mitad`: se cura la mitad del daño que hace |
| `zambullida` | Zambullida | agua | 75 | 90 |  |
| `remolino` | Remolino | agua | 80 | 85 |  |
| `riada` | Riada | agua | 90 | 85 |  |
| `hojarasca` | Hojarasca | planta | 40 | 100 |  |
| `jara_pringosa` | Jara pringosa | planta | 50 | 95 | `baja_precision`: el rival falla más |
| `bellotazo` | Bellotazo | planta | 55 | 100 |  |
| `latigo_jara` | Látigo de jara | planta | 58 | 95 |  |
| `ramoneo` | Ramoneo | planta | 60 | 100 | `cura_mitad`: se cura la mitad del daño que hace |
| `cola_suelta` | Cola suelta | planta | 0 | 100 | `sube_defensa`: sube su defensa |
| `sol_dehesa` | Sol de dehesa | planta | 80 | 85 |  |
| `cuerna_nueva` | Cuerna nueva | planta | 80 | 90 | `sube_ataque`: sube su ataque |
| `fauces_jara` | Fauces de jara | planta | 90 | 90 |  |
| `hozada` | Hozada | tierra | 45 | 100 |  |
| `escarbar` | Escarbar | tierra | 55 | 95 |  |
| `madriguera` | Madriguera | tierra | 50 | 100 | `primero`: golpea antes que el rival |
| `polvareda` | Polvareda | tierra | 60 | 90 | `baja_precision`: el rival falla más |
| `revolcadero` | Revolcadero | tierra | 0 | 100 | `sube_defensa`: sube su defensa |
| `berrea` | Berrea | tierra | 70 | 85 | `baja_ataque`: baja el ataque del rival |
| `piara` | Piara | tierra | 75 | 90 |  |
| `mata_viboras` | Matavíboras | tierra | 80 | 90 | `aturde`: 3 de cada 10 veces el rival pierde el turno |
| `navajazo` | Navajazo | tierra | 95 | 85 |  |
| `picotazo` | Picotazo | aire | 40 | 100 |  |
| `pedorreta` | Pedorreta | aire | 45 | 100 | `baja_precision`: el rival falla más |
| `aleteo` | Aleteo | aire | 48 | 95 |  |
| `espulgo` | Espulgo | aire | 50 | 100 | `cura_mitad`: se cura la mitad del daño que hace |
| `crotoreo` | Crotoreo | aire | 0 | 100 | `baja_defensa`: baja la defensa del rival |
| `termica` | Térmica | aire | 0 | 100 | `sube_ataque`: sube su ataque |
| `rueda` | Rueda | aire | 0 | 100 | `sube_defensa`: sube su defensa |
| `siseo` | Siseo de ala | aire | 55 | 100 | `primero`: golpea antes que el rival |
| `cernido` | Cernido | aire | 65 | 95 |  |
| `arpon` | Arpón | aire | 70 | 95 |  |
| `picado` | Picado | aire | 72 | 90 |  |
| `arranque` | Arranque | aire | 75 | 95 |  |
| `ventolera` | Ventolera | aire | 85 | 85 |  |
| `vuelo` | Vuelo | aire | 65 | 95 | fuera de combate, «Volar» (Menú > Equipo) lleva a un sitio ya visitado |
| `acecho` | Acecho | noche | 50 | 100 |  |
| `ululato` | Ululato | noche | 0 | 100 | `baja_ataque`: baja el ataque del rival |
| `letrina` | Letrina | noche | 0 | 100 | `baja_precision`: el rival falla más |
| `bola_puas` | Bola de púas | noche | 0 | 100 | `sube_defensa`: sube su defensa |
| `puas` | Púas | noche | 55 | 100 |  |
| `vuelo_silencioso` | Vuelo silencioso | noche | 60 | 100 | `primero`: golpea antes que el rival |
| `trepa` | Trepa nocturna | noche | 65 | 95 |  |
| `garra_sigilosa` | Garra sigilosa | noche | 72 | 90 |  |
| `noche_cerrada` | Noche cerrada | noche | 85 | 85 |  |
| `presa_nocturna` | Presa nocturna | noche | 90 | 90 | `aturde`: 3 de cada 10 veces el rival pierde el turno |

### Efectos (columna `efecto` de `datos/ataques.csv`)

Hay ocho, siempre los mismos: `baja_ataque`, `baja_defensa`, `baja_precision` (al rival), `sube_ataque`, `sube_defensa` (a quien lo usa), `primero` (golpea antes aunque sea más lenta), `cura_mitad` (recupera la mitad del daño que hace) y `aturde` (3 de cada 10 veces el rival pierde su turno). Vacío = solo quita vida.

- Un ataque de **potencia 0** no quita vida: solo hace su efecto (tiene que ser uno de los cinco que suben o bajan algo). Puede fallar por precisión.
- Lo que se sube o se baja va por pasos: un paso es x1,5 (subir) o x0,67 (bajar); dos pasos, x2 o x0,5. No hay más de dos pasos, y todo se borra al acabar el combate o al cambiar de alimaña. Los números están en `datos/config.json`, apartado `efectos`.
- Para añadir un ataque: una fila nueva en `datos/ataques.csv` (con o sin efecto) y ponerlo en la línea `ataques` de las fichas que lo aprendan. No hay que tocar el código. Un efecto que no sea de esta lista no se aplica: `comprobar` lo dice.
- Una alimaña sabe cuatro ataques como mucho. Al aprender el quinto, el jugador elige cuál olvida (o que no aprenda el nuevo); las alimañas salvajes y las de los rivales llevan los cuatro últimos de su lista para su nivel.
- Los ataques son de la familia: la cría, el joven y el adulto llevan la misma línea `ataques`.

## Lo que no está en estas fichas

- **Dónde y cuánto sale cada una, y a qué niveles:** `datos/encuentros.json`.
- **Qué tipo gana a cuál:** `datos/tipos.json`.
- **Los ataques** (potencia, precisión, tipo): `datos/ataques.csv`.
- **Añadir una alimaña nueva:** copia una ficha con el número siguiente y un `id` nuevo. Se hace en Drive: un documento nuevo con un `id` nuevo. Sin dibujo propio sale el genérico; para ponerle uno, un PNG cuadrado con el nombre del id en `dibujos/` de Drive (se pasa solo a dibujo de texto), o se le pide a Claude uno hecho a mano. Una alimaña que desaparece de Drive no se quita sola: `traer` se para y lo dice (`--quitar id` si es a propósito y no está en uso).

## Ojo con las partidas guardadas

Cambiar números, textos o ataques no rompe ninguna partida. Cambiar un `id` o borrar una ficha sí: las alimañas que los jugadores ya tienen se guardan por su `id`.

## La alimaña que te sigue (15-12-2026)

La primera del equipo va detrás del jugador. Al mirarla con Hablar·Ver hace un gesto, suena su grito y sale una frase
de lo que hace. El gesto (`salto`, `sacudida` o `ladeo`) y la frase de cada especie están en `datos/companera.json`
(`{n}` es su nombre o su mote). **Al añadir una alimaña nueva hay que ponerle ahí su gesto y su frase**: lo comprueba
`pruebas/companera.gd`. Las frases de hoy son provisionales (escritas por Claude), por revisar con la revisión biológica.
