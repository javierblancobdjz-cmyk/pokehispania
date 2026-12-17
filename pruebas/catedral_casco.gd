extends Node
## La Catedral por dentro sin tropiezos y las casas del casco con puerta (hilo «Mejorar la Catedral y las casas del casco»):
## se entra a la Catedral por su puerta, no hay nada invisible que estorbe en el suelo, ninguna cosa dice «x», la lámpara se
## pasa por debajo, la visita de Rosario se puede hacer entera, y por cada puerta del casco se entra y se sale delante.
const Diario = preload("res://codigo/diario.gd")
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
func lee() -> Array:
	var dicho: Array = []
	for i in 400:
		if P.pila.is_empty():
			await cuadros(3)
			if P.pila.is_empty(): return dicho
		P.pulsar("aceptar")
		await cuadros(2)
	return dicho
func pon(mapa: String, x: int, y: int, d: String = "abajo") -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await lee()
func pasa(d: String) -> void:
	M.mover(d)
	for i in 400:
		await get_tree().process_frame
		if i > 12 and not M.moviendo and not M.bloqueado and M._fundido <= 0.0: break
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
func junto(v: Dictionary, x: int, y: int) -> Vector2i:
	for d in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP]:
		if v.has(Vector2i(x, y) + d): return Vector2i(x, y) + d
	return Vector2i(-1, -1)
## Se pone al lado de la cosa, mirándola, y habla.
func habla_con(v: Dictionary, x: int, y: int) -> bool:
	var j := junto(v, x, y)
	if j.x < 0: return false
	var d := "arriba"
	if j.y < y: d = "abajo"
	elif j.x < x: d = "derecha"
	elif j.x > x: d = "izquierda"
	M.jx = j.x; M.jy = j.y; M.dir = d
	M.interactuar()
	await cuadros(3)
	await lee()
	return true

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
	# entrar a la Catedral por su puerta
	await pon("badajoz", 39, 50, "arriba")
	await pasa("arriba")
	await lee()
	ok(M.mapa_id == "catedral" and M.jx == 10 and M.jy == 27, "se entra a la Catedral por la puerta, mirando al altar (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	await foto("catedral_entrada")
	for id in ["catedral", "catedral_claustro"]:
		await pon(id, 10 if id == "catedral" else 1, 27 if id == "catedral" else 6)
		var v := llega(Vector2i(M.jx, M.jy))
		var malos := []
		for o in M.mapa["objetos"]:
			var x := int(o["x"]); var y := int(o["y"])
			if str(o["tipo"]) == "invisible" and not M.casilla(x, y).get("solido", false): malos.append(["invisible en el suelo", x, y])
			if o.get("texto", []) == ["x"]: malos.append(["dice x", x, y])
			if str(o["tipo"]) in ["npc", "prueba", "recoger"] and junto(v, x, y).x < 0 and not v.has(Vector2i(x, y)): malos.append(["no se llega", o.get("id", o["tipo"]), x, y])
		for s in M.mapa["salidas"]:
			if not v.has(Vector2i(int(s["x"]), int(s["y"]))) and junto(v, int(s["x"]), int(s["y"])).x < 0: malos.append(["salida sin llegar", s["a"]])
		ok(malos.is_empty(), "%s: nada estorba sin verse, nada dice «x» y se llega a todo %s" % [id, str(malos)])
	await pon("catedral", 10, 27)
	ok(M.transitable(9, 8) and M.transitable(10, 6), "la lámpara del crucero se pasa por debajo")
	# la visita de Rosario
	var v2 := llega(Vector2i(10, 27))
	ok(await habla_con(v2, 12, 7), "se llega a Rosario")
	var rincones := 0
	for o in M.mapa["objetos"].duplicate():
		if str(o.get("objeto_mision", "")) == "rincon_catedral":
			if await habla_con(v2, int(o["x"]), int(o["y"])): rincones += 1
	await pon("catedral_claustro", 1, 6)
	var v3 := llega(Vector2i(1, 6))
	for o in M.mapa["objetos"].duplicate():
		if str(o.get("objeto_mision", "")) == "rincon_catedral":
			if await habla_con(v3, int(o["x"]), int(o["y"])): rincones += 1
	ok(rincones == 6 and M.cuenta("rincon_catedral") == 6, "los 6 rincones se miran (%d, cuenta %d)" % [rincones, M.cuenta("rincon_catedral")])
	await pon("catedral", 10, 27)
	await habla_con(llega(Vector2i(10, 27)), 12, 7)
	ok(Partida.bandera("hecha_visita_catedral"), "Rosario da por hecha la visita")
	var quien = M.objeto_en(12, 7)
	ok(quien != null and str(quien.get("id", "")) == "guia_catedral", "y Rosario se queda en su sitio")
	await foto("catedral_rosario")
	# las casas del casco
	var b: Dictionary = Datos.mapa("badajoz")
	var malas := []
	var n := 0
	for s in b["salidas"]:
		var dest := str(s["a"])
		if dest in ["dehesa_norte", "vegas"]: continue
		var x := int(s["x"]); var y := int(s["y"])
		var desde := Vector2i(x, y + 1)
		var d := "arriba"
		if dest == "espantaperros_bajo": desde = Vector2i(x + 1, y); d = "izquierda"
		await pon("badajoz", desde.x, desde.y, d)
		await pasa(d)
		await lee()
		if M.mapa_id != dest: malas.append([dest, "no entra", M.mapa_id]); continue
		var dentro := llega(Vector2i(M.jx, M.jy))
		for o in M.mapa["objetos"]:
			if str(o["tipo"]) in ["npc", "prueba", "recoger"] and junto(dentro, int(o["x"]), int(o["y"])).x < 0: malas.append([dest, "no se llega a", o.get("id", "")])
		var vuelta: Array = M.mapa["salidas"].filter(func(q): return str(q["a"]) == "badajoz")
		if vuelta.is_empty() or int(vuelta[0]["ax"]) != desde.x or int(vuelta[0]["ay"]) != desde.y: malas.append([dest, "no sale delante de su puerta"])
		n += 1
	ok(malas.is_empty(), "%d puertas del casco: se entra, se llega a toda su gente y se sale delante %s" % [n, str(malas)])
	ok(not (Datos.cfg("cerrados") as Array).has("casa_gomez") and not (Datos.cfg("misiones_cerradas") as Array).has("garbanzo"), "Garbanzo y su ferretería ya no están «cerrados por obras»")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
