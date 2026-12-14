extends Node
## Hierba que se mueve (autoload «HierbaViva»). De vez en cuando una mata de hierba alta a la vista se agita unos
## segundos; pisarla mientras se mueve da un encuentro seguro con una alimaña de esa zona, con preferencia por las
## raras (rareza de alimanas.csv). Respeta «solo_noche», el amuleto del creador y las zonas sin encuentros.
## Tiempos y pesos: datos/hierba_viva.json. Dibujos: arte/casillas/<hierba>_mueve1.txt y _mueve2.txt.
## Mundo solo la llama en dos sitios: al_pisar() al llegar a una casilla y pintar() al dibujar.
## Tiene su propio azar (sale de --semilla): no gasta el de la partida, así los encuentros normales no cambian.
## En las pruebas (--prueba) el reloj está parado salvo que la prueba ponga activa = true.

const T := 48
const PASO_DIBUJO := 0.14   ## segundos por dibujo
const ORDEN := [1, 0, 2, 0]  ## 0 = la hierba quieta; 1 y 2 = sus dos dibujos moviéndose

var activa := true
var cfg := {}
var rng := RandomNumberGenerator.new()
var espera := 0.0             ## segundos hasta la próxima mata
var mata := Vector2i(-1, -1)  ## casilla que se agita ((-1,-1) = ninguna)
var mata_mapa := ""
var mata_t := 0.0             ## segundos que le quedan
var dibujo_fijo := -1         ## para las capturas: deja la animación en un dibujo
var _mapa_visto := ""

func _ready() -> void:
	var d = Datos.leer_json("hierba_viva.json")
	cfg = d if d is Dictionary else {}
	if Partida.args.has("semilla"):
		rng.seed = hash("hierba:" + str(Partida.args["semilla"]))
	else:
		rng.randomize()
	activa = not Partida.args.has("prueba")
	espera = _nueva_espera()

func _mundo():
	var P = get_tree().current_scene
	return P.get("mundo") if P != null else null

func _nueva_espera() -> float:
	return rng.randf_range(float(cfg.get("espera_min", 20)), float(cfg.get("espera_max", 40)))

func agitandose(M) -> bool:
	return mata.x >= 0 and mata_t > 0.0 and M != null and mata_mapa == str(M.mapa_id)

func quitar() -> void:
	mata = Vector2i(-1, -1)
	mata_t = 0.0

## ¿Puede haber ahora encuentros de hierba? (ni con el amuleto del creador ni sin alimañas en pie)
func permitido() -> bool:
	if Nube.creador and bool(Partida.datos.get("amuleto", true)):
		return false
	return Partida.primera_en_pie() >= 0

func _process(delta: float) -> void:
	var M = _mundo()
	if M == null or not M.visible:
		return
	if _mapa_visto != str(M.mapa_id):
		_mapa_visto = str(M.mapa_id)
		quitar()
		espera = _nueva_espera()
	if not activa or M.bloqueado or not M.principal.pila.is_empty():
		return  # con un texto, un menú o un combate abierto, el reloj no corre
	avanzar(M, delta)

## Hace correr el reloj (las pruebas lo llaman a mano).
func avanzar(M, delta: float) -> void:
	if agitandose(M):
		mata_t -= delta
		if mata_t <= 0.0:
			quitar()
			espera = _nueva_espera()
		M.queue_redraw()
		return
	espera -= delta
	if espera > 0.0:
		return
	if permitido() and agitar(M):
		return
	espera = 4.0  # no hay ninguna mata a la vista (o no toca): se vuelve a mirar pronto

## Lo que puede saltar ahora en una zona, con su peso ya multiplicado por la rareza: [[entrada, peso], ...]
func candidatas(zona: String) -> Array:
	var r: Array = []
	var pesos: Dictionary = cfg.get("pesos", {})
	for e in Datos.encuentros.get(zona, []):
		if not e is Dictionary or (e.get("solo_noche", false) and not Datos.es_de_noche()):
			continue
		var id := str(e.get("id", ""))
		if not Datos.alimanas.has(id):
			continue
		var rareza := str(Datos.alimanas[id].get("rareza", "comun"))
		r.append([e, float(e.get("peso", 1)) * float(pesos.get(rareza, 1.0))])
	return r

## La alimaña que sale de una mata que se mueve ({} si en esa zona no puede salir ninguna ahora).
func sortear(zona: String) -> Dictionary:
	var lista := candidatas(zona)
	if lista.is_empty():
		return {}
	var total := 0.0
	for c in lista:
		total += float(c[1])
	var tirada := rng.randf() * total
	var elegida: Dictionary = lista[-1][0]
	for c in lista:
		tirada -= float(c[1])
		if tirada < 0.0:
			elegida = c[0]
			break
	return _crear(str(elegida["id"]), rng.randi_range(int(elegida.get("nivel_min", 2)), int(elegida.get("nivel_max", 4))))

func _crear(especie: String, nivel: int) -> Dictionary:
	return Partida.Alimana.crear(especie, nivel)

## Zona de encuentros de una casilla ("" si no es hierba alta o ahí no salta nada).
func zona_en(M, x: int, y: int) -> String:
	if not M.casilla(x, y).get("encuentro", false):
		return ""
	return str(M.mapa.get("encuentros", {}).get(M.letra(x, y), ""))

## Matas que se pueden agitar: hierba alta a la vista, con algo que pueda saltar ahora, sin nada encima y que no
## sea la casilla del jugador.
func matas_a_la_vista(M) -> Array:
	var r: Array = []
	var medio: Vector2 = M.pantalla / T / 2.0
	var ax := int(medio.x) - 1
	var ay := int(medio.y) - 1
	var con_algo := {}
	for y in range(maxi(0, M.jy - ay), mini(M.alto, M.jy + ay + 1)):
		for x in range(maxi(0, M.jx - ax), mini(M.ancho, M.jx + ax + 1)):
			if x == M.jx and y == M.jy:
				continue
			var zona := zona_en(M, x, y)
			if zona == "" or M.objeto_en(x, y) != null:
				continue
			if not con_algo.has(zona):
				con_algo[zona] = not candidatas(zona).is_empty()
			if con_algo[zona]:
				r.append(Vector2i(x, y))
	return r

## Pone a agitarse una mata al azar de las que hay a la vista (o la que se le diga). Devuelve si lo ha hecho.
func agitar(M, donde: Vector2i = Vector2i(-1, -1)) -> bool:
	if donde.x < 0:
		var lista := matas_a_la_vista(M)
		if lista.is_empty():
			return false
		donde = lista[rng.randi() % lista.size()]
	elif zona_en(M, donde.x, donde.y) == "" or candidatas(zona_en(M, donde.x, donde.y)).is_empty():
		return false
	mata = donde
	mata_mapa = str(M.mapa_id)
	mata_t = float(cfg.get("dura", 7))
	print("HIERBA se mueve ", mata_mapa, " ", mata.x, ",", mata.y)
	Sonido.efecto("hierba")
	M.queue_redraw()
	return true

## Mundo lo llama al llegar a una casilla. Si es la mata que se mueve: encuentro seguro. Devuelve si lo ha habido.
func al_pisar(M) -> bool:
	if not agitandose(M) or mata != Vector2i(M.jx, M.jy):
		return false
	var zona := zona_en(M, M.jx, M.jy)
	quitar()
	espera = _nueva_espera()
	if not permitido():
		return false
	var rival := sortear(zona)
	if rival.is_empty():
		return false
	print("HIERBA encuentro ", rival["especie"], " nivel ", rival["nivel"])
	M.sin_encuentros = 3
	var antes: bool = M.bloqueado
	M.bloqueado = true
	await M.principal.decir("¡Algo se revuelve entre la hierba!")
	await M.principal.combatir(rival, true)
	M.bloqueado = antes
	return true

## Dibujo que toca ahora: 0 quieta, 1 o 2 moviéndose.
func dibujo() -> int:
	if dibujo_fijo >= 0:
		return dibujo_fijo
	return ORDEN[int(Time.get_ticks_msec() / (PASO_DIBUJO * 1000.0)) % ORDEN.size()]

## Mundo lo llama al pintar, después de las casillas: pinta la mata que se mueve con el dibujo que toque.
func pintar(M, cam: Vector2, cual: int = -1) -> void:
	if not agitandose(M):
		return
	var k := cual if cual >= 0 else dibujo()
	if k == 0:
		return
	var c: Dictionary = M.casilla(mata.x, mata.y)
	var p := Vector2(mata) * T - cam
	var tex: Texture2D = Arte.textura("%s_mueve%d" % [str(c.get("sprite", "")), k])
	if c.has("base"):
		M._pintar_casilla(str(c["base"]), p)
	if tex != null:
		M.draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
	else:
		# Hierba sin dibujos de movimiento: el suyo, corrido un punto a cada lado.
		var quieta: Texture2D = Arte.textura(str(c.get("sprite", "")))
		if quieta != null:
			M.draw_texture_rect(quieta, Rect2(p + Vector2((3.0 if k == 1 else -3.0), 0), Vector2(T, T)), false)
