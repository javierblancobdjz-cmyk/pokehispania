extends Node
## La primera alimaña del equipo te sigue (15-12-2026, D-POKEHISPANIA-ALIMANA-TE-SIGUE).
## Va una casilla detrás del jugador, como Canelo en el monte de las jaras: la pinta mundo.gd con lo mismo que pinta a
## los acompañantes de misión (_pintar_seguidores), con su dibujo de 32x32 a tamaño de casilla. No estorba: no es una
## cosa del mapa y se puede volver sobre ella.
## Al girarse hacia ella y pulsar Hablar·Ver: un gesto (salto, sacudida o ladeo), su grito (el sonido generado de su
## especie, codigo/sonido.gd) y una frase corta de lo que hace. Gestos y frases, por especie, en datos/companera.json.
## No sale: sin alimañas; mientras sigue un acompañante de misión (Canelo, las ovejas); en las casas pequeñas (se queda
## en la puerta y reaparece al salir); si se quita en el menú («Alimaña detrás: no», queda guardado con la partida).
## En las pruebas está apagada (las de antes no cuentan con ella): la suya la enciende con «en_pruebas».

const T := 48

var cfg := {}
var en_pruebas := false
var reacciones := 0          ## veces que ha reaccionado (lo miran las pruebas)
var ultima := ""             ## especie de la última reacción
var gesto := ""
var gesto_t := -1.0          ## por dónde va el gesto, de 0 a 1 (-1 = no hay)
var _cosa := {}

func _ready() -> void:
	var d = Datos.leer_json("companera.json")
	cfg = d if d is Dictionary else {}

func _mundo():
	var P = get_tree().current_scene
	return P.get("mundo") if P != null else null

## ¿La quiere el jugador? (menú: «Alimaña detrás»)
func puesta() -> bool:
	return bool(Partida.datos.get("companera", true))

func de_especie(especie: String) -> Dictionary:
	var e: Dictionary = cfg.get("especies", {})
	return e[especie] if e.has(especie) else cfg.get("por_defecto", {})

## La «cosa» que mundo pinta detrás del jugador, o null si ahora no toca.
func cosa(M) -> Variant:
	if Partida.args.has("prueba") and not en_pruebas:
		return null
	if not puesta():
		return null
	var eq: Array = Partida.datos.get("equipo", [])
	if eq.is_empty():
		return null
	if bool(M.mapa.get("interior", false)) and mini(int(M.ancho), int(M.alto)) <= int(cfg.get("casa_pequena_lado", 9)):
		return null  # casa pequeña: se queda en la puerta
	var esp := str(eq[0].get("especie", ""))
	if str(_cosa.get("especie", "")) != esp:
		_cosa = {"sprite": "alimanas/" + esp, "especie": esp, "_companera": true}
	return _cosa

## La casilla donde está ahora (la última que dejó el jugador), o null si no está a la vista o no está al lado.
func casilla(M) -> Variant:
	if cosa(M) == null or M._estela.is_empty() or not M._seguidores().is_empty():
		return null
	var c: Vector2i = M._estela.back()
	if absi(c.x - int(M.jx)) + absi(c.y - int(M.jy)) != 1:
		return null
	return c

## Hablar·Ver mirándola: gesto, grito y frase.
func reaccionar(M) -> void:
	var a: Dictionary = Partida.datos["equipo"][0]
	var esp := str(a.get("especie", ""))
	var d := de_especie(esp)
	gesto = str(d.get("gesto", "salto"))
	gesto_t = 0.0
	reacciones += 1
	ultima = esp
	print("COMPANERA ", esp, " ", gesto)
	Sonido.grito(esp)
	M.queue_redraw()
	if not Partida.args.has("prueba"):
		await get_tree().create_timer(float(cfg.get("gesto_s", 0.8)) * 0.75).timeout
	else:
		await get_tree().process_frame
	await M.principal.decir([str(d.get("frase", "...")).replace("{n}", Partida.Alimana.nombre(a))])

func _process(delta: float) -> void:
	if gesto_t < 0.0:
		return
	gesto_t += delta / maxf(0.1, float(cfg.get("gesto_s", 0.8)))
	if gesto_t >= 1.0:
		gesto_t = -1.0
	var M = _mundo()
	if M != null:
		M.queue_redraw()

## Cuánto se mueve su dibujo con el gesto: dos saltitos, o una sacudida a los lados.
func desplazo() -> Vector2:
	if gesto_t < 0.0:
		return Vector2.ZERO
	var px := T / 16.0
	if gesto == "salto":
		return Vector2(0.0, -roundf(absf(sin(gesto_t * TAU)) * T * 0.3 / px) * px)
	if gesto == "sacudida":
		return Vector2(roundf(sin(gesto_t * TAU * 5.0) * 2.0) * px, 0.0)
	return Vector2.ZERO

## Ladeo: mira a un lado y a otro (dos veces).
func vuelta() -> bool:
	return gesto_t >= 0.0 and gesto == "ladeo" and int(gesto_t * 4.0) % 2 == 0
