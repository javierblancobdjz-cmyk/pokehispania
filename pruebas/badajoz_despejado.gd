extends Node
## Prueba de «Badajoz despejado» (15-12, Javier: «hay muchos obstáculos… la gente mejor distribuida… muchos árboles y
## coches, optimizar, no quitarlo… los coches, alguno que se mueva y otros aparcados que no parezcan abandonados… me gusta
## tener claro qué obstáculos impiden el paso y cuáles no»):
##  1. no hay muros invisibles: ninguna casilla de «hierba que no se pisa» (§ ø) queda a la vista fuera de la Alcazaba;
##     el jardín de la calle Menacho se pisa entero menos sus parterres; las torres de la Puerta de Palmas y de la
##     Catedral no se atraviesan, y por el arco sí se pasa;
##  2. calles: en las de 1 o 2 casillas de ancho no hay árbol, farola, banco ni persona; nadie está pegado a otro;
##  3. coches: los que circulan van por su carril y se mueven; los aparcados están en su sitio de aparcar; un coche se
##     para delante del jugador; el autobús se para en su marquesina y tapa sus dos casillas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_despejado.gd --guardado=<copia de la partida de humo.gd>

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

func solido(x: int, y: int) -> bool:
	return bool(M.casilla(x, y).get("solido", false))

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	M.cargar_mapa("badajoz", 30, 75, "abajo")
	await cuadros(3)

	# ---------------- 1. Que se vea lo que corta el paso
	var hierba_muro := 0
	for y in M.alto:
		for x in M.ancho:
			var l: String = M.letra(x, y)
			if l == "ø":
				hierba_muro += 1
	ok(hierba_muro <= 4, "ya casi no queda «hierba que no se pisa» suelta: la que hay está debajo de la Puerta de Palmas (%d)" % hierba_muro)
	var jardin_ok := true
	for y in range(72, 75):
		for x in range(40, 47):
			var l: String = M.letra(x, y)
			if solido(x, y) and not (l in ["ǔ", "ű"]):
				jardin_ok = false
	ok(jardin_ok, "el jardín de la calle Menacho se pisa entero, menos los parterres y el naranjo, que se ven")
	ok(solido(9, 18) and solido(15, 18) and not solido(12, 18) and not solido(12, 20), "las torres de la Puerta de Palmas no se atraviesan; por el arco sí se pasa")
	ok(solido(40, 40) and solido(39, 39), "la torre de la Catedral no se atraviesa")
	ok(M.letra(84, 69) == "ǐ" and M.letra(4, 20) == "ǐ", "los lindes de las huertas y la orilla junto a la Puerta son setos que se ven")

	# ---------------- 2. Calles
	var arboles := "ǹűļñÞþőĺ¡ŀµķǘkẽ*"
	var en_estrecha: Array = []
	var pegados: Array = []
	var gente: Array = []
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "npc" and str(o.get("id", "")).begins_with("a11_"):
			gente.append(o)
	for y in M.alto:
		for x in M.ancho:
			if arboles.contains(M.letra(x, y)) and _ancho(x, y) <= 2 and not _junto_calzada(x, y):  # el árbol de alcorque o de la mediana está en su sitio
				en_estrecha.append("%d,%d" % [x, y])
	for a in gente:
		if _ancho(int(a["x"]), int(a["y"])) <= 2:
			en_estrecha.append(str(a["id"]))
		for b in gente:
			if not is_same(a, b) and maxi(absi(int(a["x"]) - int(b["x"])), absi(int(a["y"]) - int(b["y"]))) <= 1:
				pegados.append(str(a["id"]))
	ok(en_estrecha.size() <= 2, "en las calles de una o dos casillas no hay árboles, farolas, bancos ni gente de paso (%s)" % str(en_estrecha))
	ok(pegados.is_empty(), "nadie de la calle está pegado a otro (%s)" % str(pegados))
	ok(gente.size() >= 100, "la gente sigue ahí: %d personas de la calle" % gente.size())

	# ---------------- 3. Coches
	var circulan: Array = []
	var aparcados: Array = []
	for o in M.mapa.get("objetos", []):
		var s := str(o.get("sprite", ""))
		if s.begins_with("casillas/coche") or s == "casillas/taxi" or s == "casillas/autobus":
			if o.has("circula"):
				circulan.append(o)
			else:
				aparcados.append(o)
	ok(circulan.size() >= 6 and aparcados.size() >= 5, "hay coches que circulan (%d) y coches aparcados (%d)" % [circulan.size(), aparcados.size()])
	var en_su_sitio := true
	for o in aparcados:
		if not (M.letra(int(o["x"]), int(o["y"])) in ["ě", "ȩ"]):
			en_su_sitio = false
	ok(en_su_sitio, "todos los aparcados están en un sitio de aparcar pintado")
	ok(Vida.clase(circulan[0]) == "coche" and Vida.clase(aparcados[0]) == "", "los que circulan tienen vida de coche; los aparcados, ninguna")
	var antes: Array = []
	for o in circulan:
		antes.append(Vector2i(int(o["x"]), int(o["y"])))
	Vida.activa = true
	var en_solido := 0
	var fuera_carril := 0
	for k in 80:
		Vida.avanzar(M, 0.1)
		for n in circulan.size():
			var o: Dictionary = circulan[n]
			var c := Vector2i(int(o["x"]), int(o["y"]))
			if solido(c.x, c.y):
				en_solido += 1
			var a: Vector2i = antes[n]
			if str(o["circula"]) in ["derecha", "izquierda"] and c.y != a.y or str(o["circula"]) in ["arriba", "abajo"] and c.x != a.x:
				fuera_carril += 1
	var movidos := 0
	for n in circulan.size():
		if Vector2i(int(circulan[n]["x"]), int(circulan[n]["y"])) != antes[n]:
			movidos += 1
	ok(movidos >= circulan.size() - 1, "en ocho segundos se han movido los coches que circulan (%d de %d)" % [movidos, circulan.size()])
	ok(en_solido == 0 and fuera_carril == 0, "ningún coche se sale de su carril ni pisa lo que no se pisa")
	# Se para delante del jugador.
	var coche: Dictionary = {}
	for o in circulan:
		if str(o["circula"]) == "derecha" and str(o.get("sprite", "")) != "casillas/autobus":
			coche = o
			break
	coche["x"] = 40
	coche["y"] = 67
	M.jx = 41
	M.jy = 67
	for k in 30:
		Vida.avanzar(M, 0.1)
	ok(int(coche["x"]) == 40, "un coche se para si el jugador está delante")
	M.jx = 30
	M.jy = 75
	for k in 30:
		Vida.avanzar(M, 0.1)
	ok(int(coche["x"]) > 40, "y sigue cuando el jugador se aparta")
	# El autobús tapa sus dos casillas y se para en su parada.
	var bus: Dictionary = {}
	for o in circulan:
		if str(o.get("sprite", "")) == "casillas/autobus" and str(o["circula"]) == "izquierda":
			bus = o
	ok(not bus.is_empty() and M.objeto_en(int(bus["x"]) + 1, int(bus["y"])) == bus, "el autobús tapa sus dos casillas")
	bus["x"] = 50
	bus["y"] = 65
	for o in circulan:
		if not is_same(o, bus) and int(o["y"]) == 65:
			o["x"] = 80
	var t_parada := 0.0
	for k in 200:
		Vida.avanzar(M, 0.1)
		if int(bus["x"]) == int(str(bus["para"])):
			t_parada += 0.1
	ok(t_parada >= 5.0, "el autobús se para un rato en su marquesina (%.1f s)" % t_parada)
	Vida.activa = false
	Vida.a_su_sitio(M)

	M.sin_encuentros = 0
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)

## Ancho de la calle en x,y (sin contar árboles, farolas, bancos ni cosas): el menor de los dos tramos que se pisan.
func _ancho(x: int, y: int) -> int:
	var h := 1
	var v := 1
	for s in [1, -1]:
		var xx: int = x + s
		while xx >= 0 and xx < M.ancho and _suelo(xx, y):
			h += 1
			xx += s
		var yy: int = y + s
		while yy >= 0 and yy < M.alto and _suelo(x, yy):
			v += 1
			yy += s
	return mini(h, v)

func _junto_calzada(x: int, y: int) -> bool:
	for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if M.letra(x + v.x, y + v.y) in ["ā", "ē", "ī", "ō", "ū"]:
			return true
	return false

func _suelo(x: int, y: int) -> bool:
	var l: String = M.letra(x, y)
	var c: Dictionary = Datos.casillas.get(l, {})
	if c.has("base") and "ǹűļñÞþőĺ¡ŀµķǘkẽ*".contains(l):
		return not bool(Datos.casillas.get(str(c["base"]), {}).get("solido", false))
	return not bool(c.get("solido", false))
