extends Node
## Badajoz, paso 1 de la maqueta de Javier (D-POKEHISPANIA-BADAJOZ-PASO1 y PASO1-TIENDA): se entra y se sale por todas sus
## puertas, se llega a la dehesa y a las Vegas, las partidas de antes no se quedan encerradas, las misiones de la calle se
## pueden hacer y lo que se ha quedado sin puerta se dice.
const Diario = preload("res://codigo/diario.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
var P
var M
var fallos := 0

func ok(c: bool, t: String) -> void:
	print("OK   " if c else "FALLO ", t)
	if not c: fallos += 1
func cuadros(n: int = 4) -> void:
	for i in n: await get_tree().process_frame
func foto(n: String) -> void:
	if not Partida.args.has("cap"): return
	M.rotulo_t = 0.0
	await cuadros(10)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(n + ".png"))
func lee() -> void:
	for i in 400:
		if P.pila.is_empty():
			await cuadros(3)
			if P.pila.is_empty(): return
		P.pulsar("aceptar")
		await cuadros(2)
func pon(mapa: String, x: int, y: int, d: String = "abajo") -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await lee()
func aqui(m: String, x: int, y: int) -> bool:
	return M.mapa_id == m and M.jx == x and M.jy == y
func pasa(d: String) -> void:
	M.mover(d)
	for i in 400:
		await get_tree().process_frame
		if i > 12 and not M.moviendo and not M.bloqueado and M._fundido <= 0.0: break
## Se llega andando, con la gente y las cosas puestas, desde tu puerta.
func llega(desde: Vector2i) -> Dictionary:
	var v := {desde: true}
	var q: Array = [desde]
	while not q.is_empty():
		var c: Vector2i = q.pop_front()
		for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n: Vector2i = c + d
			if n.x < 0 or n.y < 0 or n.x >= M.ancho or n.y >= M.alto or v.has(n) or not M.transitable(n.x, n.y): continue
			v[n] = true
			q.append(n)
	return v
func junto(v: Dictionary, x: int, y: int) -> bool:
	return [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT].any(func(d): return v.has(Vector2i(x, y) + d))

func _ready() -> void:
	P = get_tree().current_scene
	_correr()

func _correr() -> void:
	await cuadros(8)
	for i in 60:
		if P.mundo.visible and P.pila.is_empty(): break
		if not P.pila.is_empty(): P.pulsar("aceptar")
		await cuadros(2)
	M = P.mundo
	M.sin_encuentros = 99999
	M.sin_escena = true
	Partida.poner_bandera("cancela_norte")
	Partida.poner_bandera("riada_palmas")
	await pon("badajoz", 51, 21)
	ok(M.ancho == 78 and M.alto == 70, "el mapa es el de la maqueta: %dx%d" % [M.ancho, M.alto])
	var v := llega(Vector2i(51, 21))
	# puertas
	for s in Datos.mapa("badajoz")["salidas"]:
		var de := Vector2i(int(s["x"]), int(s["y"]))
		ok(v.has(de) or junto(v, de.x, de.y), "se llega andando a la salida hacia %s" % s["a"])
	for par in [["casa_campeon", 51, 21], ["laboratorio", 64, 28], ["tienda", 63, 21], ["museo", 31, 25], ["catedral", 39, 50], ["ayuntamiento", 30, 50]]:
		await pon("badajoz", par[1], par[2], "arriba")
		await pasa("arriba")
		var dentro: bool = M.mapa_id == par[0]
		await lee()
		for s in Datos.mapa(par[0])["salidas"]:
			if str(s["a"]) == "badajoz":
				ok(dentro and int(s["ax"]) == par[1] and int(s["ay"]) == par[2], "%s: se entra por su puerta y se sale delante (%s)" % [par[0], M.mapa_id])
				break
	for par in [["dehesa_norte", 72, 1, "arriba"], ["vegas", 76, 61, "derecha"]]:
		await pon("badajoz", par[1], par[2], par[3])
		await pasa(par[3])
		var fue: bool = M.mapa_id == par[0]
		await lee()
		var vuelta: Array = Datos.mapa(par[0])["salidas"].filter(func(s): return str(s["a"]) == "badajoz")
		ok(fue and vuelta.all(func(s): return not Datos.casillas[Datos.mapa("badajoz")["filas"][int(s["ay"])][int(s["ax"])]].get("solido", false)), "a %s se va y se vuelve a suelo firme" % par[0])
	# todas las vueltas de todos los mapas dan a suelo al que se llega
	var mal := []
	for f in DirAccess.get_files_at("res://datos/mapas"):
		var id := f.get_basename()
		if id == "badajoz": continue
		for s in Datos.mapa(id).get("salidas", []):
			if str(s["a"]) == "badajoz" and not v.has(Vector2i(int(s["ax"]), int(s["ay"]))): mal.append([id, s["ax"], s["ay"]])
	ok(mal.is_empty(), "de cualquier sitio cerrado se sale a una calle de la que se puede ir a todas partes %s" % str(mal))
	# partidas de antes
	for caso in [["badajoz", 60, 94, "badajoz", 51, 21], ["badajoz", 30, 30, "badajoz", 51, 21], ["olivenza", 20, 20, "olivenza", 20, 20]]:
		var g: Dictionary = Partida.datos.duplicate(true)
		g["banderas"].erase("badajoz_paso1")
		g["mapa"] = caso[0]; g["x"] = caso[1]; g["y"] = caso[2]
		ok(Partida.aplicar(g) and Partida.datos["mapa"] == caso[3] and int(Partida.datos["x"]) == caso[4] and int(Partida.datos["y"]) == caso[5] and Partida.datos["equipo"].size() == g["equipo"].size(), "partida guardada en %s %d,%d: aparece en %s %d,%d" % [caso[0], caso[1], caso[2], Partida.datos["mapa"], Partida.datos["x"], Partida.datos["y"]])
	Partida.datos["mapa"] = "badajoz"; Partida.datos["x"] = 20; Partida.datos["y"] = 40
	var g2: Dictionary = Partida.datos.duplicate(true)
	Partida.aplicar(g2)
	ok(int(Partida.datos["x"]) == 20 and int(Partida.datos["y"]) == 40, "la mudanza se hace una sola vez")
	# gente y cosas de las misiones de la calle
	for b in ["palomas_morales", "pavos_buscados", "campo_florida_dada", "riada_empieza", "camalote_en_el_puente"]: Partida.poner_bandera(b)
	await pon("badajoz", 51, 21)
	v = llega(Vector2i(51, 21))
	mal = []
	var n := {}
	for o in M.mapa["objetos"]:
		var que := str(o.get("id", o.get("objeto_mision", o.get("mision", ""))))
		if o["tipo"] in ["npc", "prueba", "recoger"] or que in ["florida", "basura_orilla"]:
			n[que] = int(n.get(que, 0)) + 1
			if not junto(v, int(o["x"]), int(o["y"])): mal.append([que, o["x"], o["y"]])
	ok(mal.is_empty(), "a toda la gente y a todo lo que se recoge se llega %s" % str(mal))
	ok(n.get("cagada_paloma") == 3 and n.get("pavo_castelar") == 3 and n.get("florida") == 3 and n.get("camalote") == 4 and n.get("galapago_varado") == 3 and not n.has("vecina_zapatillas") and n.has("jardinero_castelar"), "está todo lo de las misiones de la calle: %s" % str(n))
	# lo cerrado se dice
	var dice := []
	for id in Datos.cfg("misiones_cerradas"):
		Partida.datos["misiones"][id] = "activa"
		if not str(Diario.de_mision(Misiones._por_id(id))["donde"]).begins_with("Cerrado por obras"): dice.append(id)
		Partida.datos["misiones"].erase(id)
	ok(dice.is_empty(), "el diario dice «Cerrado por obras» en las %d misiones paradas %s" % [(Datos.cfg("misiones_cerradas") as Array).size(), str(dice)])
	# ninguna misión abierta manda a un sitio cerrado
	var cer: Array = Datos.cfg("cerrados")
	mal = []
	for m in Misiones.todas():
		if (Datos.cfg("misiones_cerradas") as Array).has(m["id"]): continue
		for e in ["activa", "vuelta"]:
			Partida.datos["misiones"][m["id"]] = e
			if str(Diario.de_mision(m)["donde"]).begins_with("Cerrado"): mal.append([m["id"], e])
		Partida.datos["misiones"].erase(m["id"])
	ok(mal.is_empty(), "ninguna otra misión manda a un sitio cerrado %s" % str(mal))
	# los patos no se salen del agua
	var fuera := 0
	for i in 600: await get_tree().process_frame
	for o in M.mapa["objetos"]:
		if o.has("nada") and not M.casilla(int(o["x"]), int(o["y"])).get("agua", false): fuera += 1
	ok(fuera == 0, "los patos siguen en el agua")
	for f in [["tu_casa", 55, 23], ["plaza_alta", 28, 36], ["espana", 34, 51], ["castelar", 64, 43], ["puente", 12, 19], ["laboratorio", 64, 29]]:
		await pon("badajoz", f[1], f[2])
		await foto(f[0])
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
