extends Node
## Prueba de las salidas anchas entre zonas exteriores (norma de diseño del 14-12).
## Uso: godot --headless --path . -- --prueba=res://pruebas/salidas.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
##  - cada salida exterior (pegada al borde) es un camino de 3 o 4 casillas seguidas en el borde, todas al mismo mapa;
##  - cada casilla deja en la casilla de enfrente del camino ancho del otro lado, una más adentro, mirando hacia dentro;
##  - ninguna llegada cae en algo que no se pisa ni encima de otra salida;
##  - volver por la casilla de al lado del borde devuelve a la misma casilla de la que se salió;
##  - se cruza de verdad cada casilla de cada salida, ida y vuelta.
## El laberinto del jaral (jaral_1…4 y jaral_perro) va aparte a propósito: sus salidas son de una casilla
## y las flores de cada una son la pista. Las que entran en él o salen del claro son de un solo sentido: se mira solo el ancho y la llegada.

const Dialogo = preload("res://codigo/dialogo.gd")
const LABERINTO := ["jaral_1", "jaral_2", "jaral_3", "jaral_4", "jaral_perro",
	"jaraltajo_1", "jaraltajo_2", "jaraltajo_3", "jaraltajo_4", "jaraltajo_5", "jaraltajo_centro"]  # el monte de las jaras (Tajo arriba) funciona igual
const DENTRO := {"arriba": Vector2i(0, 1), "abajo": Vector2i(0, -1), "izquierda": Vector2i(1, 0), "derecha": Vector2i(-1, 0)}
const FUERA := {"arriba": "arriba", "abajo": "abajo", "izquierda": "izquierda", "derecha": "derecha"}
const VEC := {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}
const OPUESTO := {"arriba": "abajo", "abajo": "arriba", "izquierda": "derecha", "derecha": "izquierda"}

var P
var M
var fallos := 0

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func pasar_textos() -> void:
	for i in 600:
		await cuadros(2)
		var t = P.pila.back() if not P.pila.is_empty() else null
		if t is Dialogo and not t.opciones.is_empty() and t._ultima():
			t.cerrado.emit(t.opciones.size() - 1)  # si algo pregunta (una revancha), se dice que no
			continue
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

## Lado del borde en el que está la casilla ("" si no está en el borde).
func lado(m: Dictionary, x: int, y: int) -> String:
	var alto: int = m["filas"].size()
	var ancho: int = str(m["filas"][0]).length()
	if y >= alto - 1: return "abajo"
	if y <= 0: return "arriba"
	if x <= 0: return "izquierda"
	if x >= ancho - 1: return "derecha"
	return ""

func pisable(m: Dictionary, x: int, y: int) -> bool:
	if y < 0 or y >= m["filas"].size() or x < 0 or x >= str(m["filas"][y]).length():
		return false
	var l := str(m["filas"][y])[x]
	if not Datos.casillas.has(l) or bool(Datos.casillas[l].get("solido", false)):
		return false
	for o in m.get("objetos", []):
		if int(o["x"]) == x and int(o["y"]) == y and not o.has("si_bandera") and not o.has("si_no_bandera"):
			return false  # una cosa fija (cartel, persona): tapa la casilla con cualquier bandera
	return true

func salida_en(m: Dictionary, x: int, y: int) -> Dictionary:
	for s in m.get("salidas", []):
		if int(s["x"]) == x and int(s["y"]) == y:
			return s
	return {}

func _correr() -> void:
	for i in 5:
		await cuadros()
	P.pulsar("aceptar")  # Continuar
	for i in 5:
		await cuadros()
	M = P.mundo
	var ids: Array = []
	for f in DirAccess.open("res://datos/mapas").get_files():
		if f.ends_with(".json"):
			ids.append(f.get_basename())
	ids.sort()
	# ---- grupos: mapa, lado y destino
	var grupos: Array = []
	for id in ids:
		var m: Dictionary = Datos.mapa(id)
		if bool(m.get("interior", false)) or LABERINTO.has(id):
			continue
		var por := {}
		for s in m.get("salidas", []):
			var l := lado(m, int(s["x"]), int(s["y"]))
			if l == "" or Datos.mapa(str(s["a"])).get("interior", false):
				continue  # puertas de casas y bocas de cueva: se quedan como estaban
			var k := "%s>%s" % [l, s["a"]]
			if not por.has(k):
				por[k] = []
			por[k].append(s)
		for k in por:
			# Dos pasos distintos al mismo mapa por el mismo lado (los puentes Real y de la Universidad, del Paseo Fluvial a
			# El Vivero) son dos salidas: se parte por los huecos del borde.
			var hor: bool = k.split(">")[0] in ["arriba", "abajo"]
			var orden: Array = por[k].duplicate()
			orden.sort_custom(func(a, b): return (int(a["x"]) if hor else int(a["y"])) < (int(b["x"]) if hor else int(b["y"])))
			var tramo: Array = []
			for s in orden:
				if not tramo.is_empty() and (int(s["x"]) if hor else int(s["y"])) - (int(tramo[-1]["x"]) if hor else int(tramo[-1]["y"])) > 1:
					grupos.append({"mapa": id, "lado": k.split(">")[0], "a": k.split(">")[1], "salidas": tramo})
					tramo = []
				tramo.append(s)
			grupos.append({"mapa": id, "lado": k.split(">")[0], "a": k.split(">")[1], "salidas": tramo})
	ok(grupos.size() >= 20, "hay salidas exteriores que mirar (%d)" % grupos.size())
	var casillas_total := 0
	for g in grupos:
		var m: Dictionary = Datos.mapa(g["mapa"])
		var b: Dictionary = Datos.mapa(g["a"])
		var ss: Array = g["salidas"]
		var nombre := "%s → %s (%s)" % [g["mapa"], g["a"], g["lado"]]
		# ancho y casillas seguidas
		var horizontal: bool = g["lado"] == "arriba" or g["lado"] == "abajo"
		var pos: Array = []
		for s in ss:
			pos.append(int(s["x"]) if horizontal else int(s["y"]))
		pos.sort()
		var seguidas: bool = pos[pos.size() - 1] - pos[0] == pos.size() - 1
		ok(ss.size() >= 3 and ss.size() <= 4 and seguidas, "%s: %d casillas seguidas en el borde %s" % [nombre, ss.size(), str(pos)])
		var vuelta_hay := false
		for t in b.get("salidas", []):
			if str(t["a"]) == g["mapa"] and lado(b, int(t["x"]), int(t["y"])) != "":
				vuelta_hay = true
		var mal: Array = []
		for s in ss:
			casillas_total += 1
			var llega := Vector2i(int(s["ax"]), int(s["ay"]))
			var d := str(s.get("dir", ""))
			if not pisable(b, llega.x, llega.y):
				mal.append("%d,%d deja en %d,%d, que no se pisa" % [s["x"], s["y"], llega.x, llega.y])
			if not salida_en(b, llega.x, llega.y).is_empty():
				mal.append("%d,%d deja encima de otra salida" % [s["x"], s["y"]])
			if LABERINTO.has(str(g["a"])) or not vuelta_hay:
				continue  # de un solo sentido: entrada al laberinto o salida del claro
			# la casilla del borde de enfrente: la de la llegada, un paso hacia fuera
			var v: Vector2i = VEC.get(d, Vector2i.ZERO)
			var borde := llega - v
			var lb := lado(b, borde.x, borde.y)
			if v == Vector2i.ZERO or lb == "" or DENTRO[lb] != v:
				mal.append("%d,%d llega mirando «%s», que no es hacia dentro desde el borde" % [s["x"], s["y"], d])
				continue
			var t := salida_en(b, borde.x, borde.y)
			var aqui: Vector2i = Vector2i(int(s["x"]), int(s["y"])) + DENTRO[g["lado"]]
			if t.is_empty() or str(t["a"]) != g["mapa"]:
				mal.append("%d,%d: enfrente (%s %d,%d) no hay salida de vuelta" % [s["x"], s["y"], g["a"], borde.x, borde.y])
			elif Vector2i(int(t["ax"]), int(t["ay"])) != aqui:
				mal.append("%d,%d: volver por %s %d,%d deja en %d,%d, no en %d,%d" % [s["x"], s["y"], g["a"], borde.x, borde.y, t["ax"], t["ay"], aqui.x, aqui.y])
		ok(mal.is_empty(), "%s: cada casilla llega a la de enfrente (pisable, una más adentro, mirando hacia dentro) y la vuelta devuelve a la misma %s" % [nombre, str(mal)])
	# ---- de verdad: ida y vuelta por cada casilla (con las cancelas, cadenas y vallas de las salidas ya abiertas,
	# para que no estorben en las casillas de llegada; que cierran todo el ancho lo mira mapas.py por etapas)
	for b in ["inicial_elegido", "cancela_norte", "llave_parque", "jaral_abierto", "calzada_abierta", "sison_anillado", "vereda_sin_fin"]:
		Partida.poner_bandera(b)
	var andadas := 0
	var mal_andar: Array = []
	for g in grupos:
		for s in g["salidas"]:
			var desde: Vector2i = Vector2i(int(s["x"]), int(s["y"])) + DENTRO[g["lado"]]
			M.cargar_mapa(g["mapa"], desde.x, desde.y, FUERA[g["lado"]])
			await cuadros(2)
			M.sin_encuentros = 9
			M.mover(FUERA[g["lado"]])
			await pasar_textos()
			if M.mapa_id != str(g["a"]) or M.jx != int(s["ax"]) or M.jy != int(s["ay"]) or M.dir != str(s.get("dir", M.dir)):
				mal_andar.append("%s %d,%d: acaba en %s %d,%d mirando %s" % [g["mapa"], s["x"], s["y"], M.mapa_id, M.jx, M.jy, M.dir])
				continue
			var vuelta_hay := false
			for t in Datos.mapa(g["a"]).get("salidas", []):
				if str(t["a"]) == g["mapa"]:
					vuelta_hay = true
			if LABERINTO.has(str(g["a"])) or not vuelta_hay:
				andadas += 1
				continue
			M.sin_encuentros = 9
			M.mover(OPUESTO[M.dir])
			await pasar_textos()
			if M.mapa_id != str(g["mapa"]) or Vector2i(M.jx, M.jy) != desde:
				mal_andar.append("%s %d,%d: al volver acaba en %s %d,%d" % [g["mapa"], s["x"], s["y"], M.mapa_id, M.jx, M.jy])
				continue
			andadas += 1
	ok(mal_andar.is_empty() and andadas == casillas_total, "andando: se cruzan las %d casillas de salida, y de cada una se vuelve a la misma casilla (%d bien) %s" % [casillas_total, andadas, str(mal_andar)])
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
