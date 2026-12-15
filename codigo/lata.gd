extends RefCounted
## La lata de perrunillas del tío Lucio (15-12, Tajo arriba): un objeto con cuenta («perrunilla», empieza en 12) que
## se lleva a Herminia. Por el camino hay vecinos que piden una: se les puede dar o no. Herminia cuenta las que llegan
## (MISIONES/35_la_guia_herminia.txt, «segun» y «tramos»).
##
## En el mapa, quien pide lleva en su COSA:
##   pide_una: perrunilla              el objeto que pide
##   pide_una_si: <bandera>            (opcional) no pide hasta que esa marca esté puesta
##   texto_pide_una / texto_da_una / texto_no_da_una
## Pide una sola vez (marca «pidio_una_<id>», sin el «_despues» de las fichas dobles), justo después de decir lo suyo.

const OBJETO := "perrunilla"
const PALABRAS := ["ninguna", "una", "dos", "tres", "cuatro", "cinco", "seis", "siete", "ocho", "nueve", "diez", "once", "doce"]

static func palabra(n: int) -> String:
	return PALABRAS[n] if n >= 0 and n < PALABRAS.size() else str(n)

## ¿Se lleva la lata? Desde que Lucio la da hasta que Herminia la recibe.
static func la_lleva() -> bool:
	return Partida.bandera("lata_lucio") and not Partida.bandera("lata_entregada")

## Partidas que recibieron la lata cuando todavía no llevaba cuenta (beta v0.6.32): se les pone ahora con sus doce.
static func poner_al_dia() -> void:
	if Partida.bandera("lata_abierta") or not la_lleva():
		return
	if Partida.cuantos(OBJETO) <= 0:
		Partida.datos["objetos"][OBJETO] = 12
	Partida.poner_bandera("lata_abierta")

static func marca(o: Dictionary) -> String:
	return "pidio_una_" + str(o.get("id", "")).trim_suffix("_despues")

static func pide(o: Dictionary) -> bool:
	if str(o.get("pide_una", "")) != OBJETO or not la_lleva():
		return false
	if str(o.get("pide_una_si", "")) != "" and not Partida.bandera(str(o["pide_una_si"])):
		return false
	poner_al_dia()
	return Partida.cuantos(OBJETO) > 0 and not Partida.bandera(marca(o))

## Después de hablar con alguien: si pide una perrunilla, la pide. Devuelve true si ha pedido.
static func pedir(M, o: Dictionary) -> bool:
	if not pide(o):
		return false
	var P = M.principal
	var n: int = Partida.cuantos(OBJETO)
	await P.decir(Misiones.paginas(str(o.get("texto_pide_una", "¿Me das una perrunilla?"))))
	var k: int = await P.elegir("¿Le das una perrunilla? En la lata quedan %s." % palabra(n), ["Darle una", "No, son de Herminia"], true, 1)
	Partida.poner_bandera(marca(o))
	if k == 0:
		Partida.datos["objetos"][OBJETO] = n - 1   # también en la partida de creador: la lata se gasta siempre
		print("LATA da una a ", str(o.get("id", "")), ": quedan ", n - 1)
		await P.decir(Misiones.paginas(str(o.get("texto_da_una", "¡Gracias!"))) + ["En la lata quedan %s." % palabra(n - 1)])
	else:
		print("LATA no da a ", str(o.get("id", "")), ": quedan ", n)
		await P.decir(Misiones.paginas(str(o.get("texto_no_da_una", "Bueno, otra vez será."))))
	Partida.guardar_solo()
	return true
