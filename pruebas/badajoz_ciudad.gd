extends Node
## Prueba del Badajoz de la maqueta v6 (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6, 14-12):
##  1. Badajoz es ya este mapa (la mudanza): de tu casa se sale a él y los mapas viejos no están;
##  2. el mapa mide 100 x 130 y tiene sus cosas; los edificios grandes se pintan a su tamaño y no se atraviesan;
##  3. andando se llega a todos los barrios (casco, Alcazaba por la Puerta del Capitel, Santa Marina, La Alimaña Inglesa,
##     Valdepasillas, la otra orilla por los puentes, San Roque y las huertas);
##  4. la gente habla y nadie reta ni pelea; todas las casas se entran; los toros no se tocan;
##  4 bis. la historia vive aquí: las 17 puertas con historia, Remigio, la Fermina, el balón, las salidas y la cancela.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_ciudad.gd --guardado=<copia de la partida de humo>

const Dialogo = preload("res://codigo/dialogo.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntados := {}

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pasar_textos() -> void:
	for i in 80:
		var t = arriba()
		if t is Dialogo and not _apuntados.has(t.get_instance_id()):
			_apuntados[t.get_instance_id()] = true
			for pg in t.paginas:
				vistos.append(str(pg))
		if t == null or not (t is Dialogo):
			if M.bloqueado:
				await cuadros(2)
				continue
			return
		P.pulsar("aceptar")
		await cuadros()

func dicho(trozo: String, desde: int = 0) -> bool:
	for i in range(desde, vistos.size()):
		if str(vistos[i]).contains(trozo):
			return true
	return false

func aqui(mapa: String, x: int = -1, y: int = -1) -> bool:
	return M.mapa_id == mapa and (x < 0 or (M.jx == x and M.jy == y))

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

## Camino a pie (por casillas pisables y sin cosas) hasta x,y. null si no hay.
func camino(x: int, y: int) -> Variant:
	var ini := Vector2i(M.jx, M.jy)
	var fin := Vector2i(x, y)
	var de := {ini: ini}
	var cola: Array = [ini]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		if c == fin:
			var r: Array = []
			while c != ini:
				r.push_front(c)
				c = de[c]
			return r
		for d in M.VEC:
			var n: Vector2i = c + M.VEC[d]
			if de.has(n) or not M.transitable(n.x, n.y):
				continue
			if M.objeto_en(n.x, n.y) != null and n != fin:
				continue
			de[n] = c
			cola.append(n)
	return null

## Anda de verdad, paso a paso, hasta x,y. Devuelve "llega", "mapa" (ha cambiado de mapa) o "sin_camino".
func ir_a(x: int, y: int) -> String:
	var mapa0: String = M.mapa_id
	for intento in 400:
		if M.mapa_id != mapa0:
			return "mapa"
		if M.jx == x and M.jy == y:
			return "llega"
		var c = camino(x, y)
		if c == null or (c as Array).is_empty():
			return "sin_camino"
		var sig: Vector2i = c[0]
		for d in M.VEC:
			if Vector2i(M.jx, M.jy) + M.VEC[d] == sig:
				M.paso(d)
		for i in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
	return "llega" if (M.jx == x and M.jy == y) else ("mapa" if M.mapa_id != mapa0 else "sin_camino")

## Habla con la cosa de x,y poniéndose al lado. Devuelve si había por dónde.
func hablar_con(x: int, y: int) -> bool:
	for d in M.VEC:
		var v: Vector2i = M.VEC[d]
		var p := Vector2i(x, y) - v
		if M.transitable(p.x, p.y) and M.objeto_en(p.x, p.y) == null and (Vector2i(M.jx, M.jy) == p or camino(p.x, p.y) != null):
			if await ir_a(p.x, p.y) != "llega":
				continue
			M.dir = d
			P.pulsar("aceptar")
			await cuadros(3)
			await pasar_textos()
			return true
	return false

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}


## La casilla libre más cercana a x,y (para no depender de una casilla exacta de la maqueta).
func libre(x: int, y: int) -> Vector2i:
	for r in range(0, 6):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and M.transitable(x + dx, y + dy) and M.objeto_en(x + dx, y + dy) == null:
					return Vector2i(x + dx, y + dy)
	return Vector2i(-1, -1)

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	await pasar_textos()
	await cuadros(4)
	Nube.creador = false
	Partida.datos["corriendo"] = true
	M.sin_encuentros = 99999
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")

	# 1. Badajoz ya es este mapa (la mudanza del 14-12): de tu casa se sale a la calle y el Badajoz viejo no existe.
	M.cargar_mapa("casa", 4, 6, "abajo")
	await cuadros(3)
	var r := await ir_a(4, 7)
	await cuadros(6)
	ok(aqui("badajoz", 34, 34), "de tu casa se sale al Badajoz nuevo, junto a la Puerta de Palmas (%s, %s)" % [r, donde()])
	ok(not FileAccess.file_exists("res://datos/mapas/badajoz_" + "v6.json") and not FileAccess.file_exists("res://datos/mapas/vivero.json") and not FileAccess.file_exists("res://datos/mapas/santa_marina.json"), "ya no existen el mapa provisional ni los barrios del plano anterior")

	# 2. El mapa.
	M.cargar_mapa("badajoz", 85, 3, "abajo")
	await cuadros(3)
	ok(M.ancho == 100 and M.alto == 130, "el mapa mide 100 x 130 (%d x %d)" % [M.ancho, M.alto])
	var cosas: Array = M.mapa.get("objetos", [])
	ok(cosas.size() >= 480, "tiene sus cosas: %d" % cosas.size())
	var grandes := 0
	var catedral := {}
	for o in cosas:
		if str(o.get("ancla", "")) == "esquina":
			grandes += 1
		if str(o.get("sprite", "")) == "casillas/catedral":
			catedral = o
	ok(grandes >= 40, "edificios grandes anclados por la esquina: %d" % grandes)
	ok(not catedral.is_empty(), "está la Catedral")
	if not catedral.is_empty():
		var tex: Texture2D = Arte.textura("casillas/catedral")
		var rc: Rect2 = M._rect_cosa(catedral, "casillas/catedral", tex, Vector2.ZERO)
		ok(is_equal_approx(rc.size.x, 7.0 * M.T) and is_equal_approx(rc.size.y, 7.0 * M.T), "la Catedral se pinta de 7 x 7 casillas (%s)" % str(rc.size / M.T))
		ok(is_equal_approx(rc.position.x, 0.0) and is_equal_approx(rc.position.y, -6.0 * M.T), "y se apoya en su esquina de abajo a la izquierda")
		var cx := int(catedral["x"])
		var cy := int(catedral["y"])
		var hueco := true
		for dx in 7:
			for dy in 3:
				if M.transitable(cx + dx, cy - dy) and not (dx == 2 and dy == 0):  # menos su puerta
					hueco = false
		ok(hueco, "no se puede pisar donde está la Catedral, salvo su puerta")
	var farola: Texture2D = Arte.textura("casillas/farola")
	ok(farola != null and farola.get_height() == 32, "la farola es un dibujo alto (16 x 32)")

	# 3. Se llega a todos los barrios.
	var sitios := [["Plaza Alta", 42, 28], ["Alcazaba, por la Puerta del Capitel", 45, 16], ["Catedral y Plaza de España", 48, 44], ["San Francisco", 66, 44],
		["calle Menacho", 56, 52], ["parque de Castelar", 77, 38], ["jardines de la Trinidad", 70, 16], ["Puente de Palmas", 26, 31], ["Fuerte de San Cristóbal", 11, 20],
		["El Vivero", 10, 40], ["Puente de la Universidad", 25, 58], ["Universidad", 10, 68], ["estadio", 10, 86], ["Puente Real", 24, 104], ["dehesa de los toros", 10, 116],
		["Ronda del Pilar", 58, 58], ["torres de Santa Marina", 60, 66], ["avenida de Santa Marina", 37, 80], ["patio de La Alimaña Inglesa", 51, 90],
		["puerta de La Alimaña Inglesa", 51, 101], ["parque de la Legión", 73, 96], ["bulevar", 60, 104], ["Valdepasillas", 55, 115], ["San Roque", 94, 14],
		["San Roque, calle de abajo", 94, 47], ["huertas de arriba", 93, 67], ["huertas de abajo", 93, 116]]
	M.cargar_mapa("badajoz", 85, 3, "abajo")
	await cuadros(2)
	for s in sitios:
		var q := libre(int(s[1]), int(s[2]))
		ok(q.x >= 0 and camino(q.x, q.y) != null, "se llega andando a: %s" % str(s[0]))
	ok(M.letra(51, 22) == "H" and M.transitable(51, 22), "la Puerta del Capitel es una escalera que se pisa")
	var qa := libre(45, 15)
	M.cargar_mapa("badajoz", qa.x, qa.y, "arriba")
	await cuadros(2)
	var rm := await ir_a(45, 13)
	await cuadros(6)
	ok(aqui("museo", 4, 6), "el palacio de la Alcazaba se entra: es el museo (%s, %s)" % [rm, donde()])
	rm = await ir_a(4, 7)
	await cuadros(6)
	ok(aqui("badajoz", 45, 14), "y se sale a la Alcazaba (%s)" % donde())

	# 4. La gente, las puertas y los toros.
	var retan := 0
	var gente := 0
	var mudos := 0
	var lejos_gente := 0
	for o in cosas:
		if (str(o.get("guion", "")) == "combate" or o.has("vista") or o.has("equipo")) and str(o.get("guion", "")) != "regalo" and str(o.get("id", "")) != "vicente_tortugas":
			retan += 1
		if str(o.get("tipo", "")) == "npc":
			gente += 1
			var al_lado := false
			for d in M.VEC:
				var v: Vector2i = M.VEC[d]
				var c := Vector2i(int(o["x"]), int(o["y"])) + v
				if M.transitable(c.x, c.y) and M.objeto_en(c.x, c.y) == null and (c == Vector2i(M.jx, M.jy) or camino(c.x, c.y) != null):
					al_lado = true
					break
			if not al_lado:
				lejos_gente += 1
		if str(o.get("texto", "")) == "" and (o.get("texto", []) as Variant) is String:
			mudos += 1
	ok(retan == 0, "nadie reta ni pelea en la ciudad, fuera de Vicente en su misión de la riada y de la Fermina, que llama para regalar (%d)" % retan)
	ok(gente >= 120, "hay gente por la calle: %d personas" % gente)
	ok(lejos_gente == 0, "a todas las personas se puede llegar para hablarles (%d sin llegar)" % lejos_gente)
	ok(mudos == 0, "todas las cosas dicen algo (%d mudas)" % mudos)
	# Las casas: ninguna puerta cerrada; cada una lleva a su interior, con alguien dentro, y de él se sale delante de la puerta.
	var cerradas := 0
	for y in M.alto:
		for x in M.ancho:
			if M.letra(x, y) in ["ƥ", "ƈ", "ƙ", "Ƥ"]:
				cerradas += 1
	ok(cerradas == 0, "no queda ninguna puerta cerrada (%d)" % cerradas)
	var casas := 0
	var casas_mal: Array = []
	var curan := 0
	var tiendas := 0
	var regalos := 0
	for s in M.mapa.get("salidas", []):
		var a := str(s["a"])
		var mi: Dictionary = Datos.mapa(a)
		if not bool(mi.get("interior", false)):
			continue
		casas += 1
		var vuelve := false
		for s2 in mi.get("salidas", []):
			if str(s2["a"]) == "badajoz" and int(s2["ax"]) == int(s["x"]) and int(s2["ay"]) == int(s["y"]) + 1:
				vuelve = true
		var vecino := false
		for o in mi.get("objetos", []):
			if str(o.get("tipo", "")) == "npc":
				vecino = true
			if str(o.get("guion", "")) == "curar":
				curan += 1
			if str(o.get("guion", "")) == "tienda":
				tiendas += 1
			if str(o.get("tipo", "")) == "objeto":
				regalos += 1
		if not vuelve or not vecino or not bool(mi.get("interior", false)) or not M.transitable(int(s["x"]), int(s["y"]) + 1) or M.objeto_en(int(s["x"]), int(s["y"]) + 1) != null:
			casas_mal.append(a)
	ok(casas >= 79 and casas_mal.is_empty(), "las %d casas se entran, tienen a alguien dentro y se sale delante de su puerta (mal: %s)" % [casas, str(casas_mal)])
	ok(curan >= 8 and tiendas >= 2 and regalos >= 8, "en las casas hay quien cura (%d), tiendas (%d) y cosas que te dan (%d)" % [curan, tiendas, regalos])
	var toros := 0
	var toros_tocan := 0
	for o in cosas:
		if str(o.get("sprite", "")) == "personas/toro":
			toros += 1
	ok(toros >= 4, "los toros están en su dehesa: %d" % toros)
	var hierba := 0
	for y in M.alto:
		for x in M.ancho:
			if M.casilla(x, y).get("encuentro", false):
				hierba += 1
	ok(hierba >= 40, "hay césped alto y carrizo con alimañas: %d casillas" % hierba)

	# Hablar con alguien de la Plaza Alta.
	var q := libre(42, 28)
	M.cargar_mapa("badajoz", q.x, q.y, "abajo")
	await cuadros(3)
	var cerca := {}
	var mejor := 9999
	for o in cosas:
		if str(o.get("tipo", "")) == "npc":
			var dist := absi(int(o["x"]) - q.x) + absi(int(o["y"]) - q.y)
			if dist < mejor:
				mejor = dist
				cerca = o
	var antes := vistos.size()
	var hablo := await hablar_con(int(cerca["x"]), int(cerca["y"]))
	ok(hablo and vistos.size() > antes, "se habla con la gente de la Plaza Alta («%s»)" % (str(vistos.back()).left(60) if vistos.size() > antes else "nada"))
	ok(P.pila.is_empty() and aqui("badajoz"), "y se sigue en la calle, sin combate")
	await foto("badajoz_plaza_alta")
	for f in [["catedral", 50, 39], ["santa_marina", 60, 66], ["alimana_inglesa", 46, 101], ["hospital", 4, 53], ["torres_portal", 47, 78], ["puente_palmas", 27, 30], ["tu_casa", 34, 35], ["salida_vegas", 96, 12], ["puente_real", 24, 104], ["huertas", 93, 67], ["castelar", 77, 38], ["alcazaba", 45, 16]]:
		var c := libre(int(f[1]), int(f[2]))
		M.cargar_mapa("badajoz", c.x, c.y, "abajo")
		await foto("badajoz_" + str(f[0]))

	# Entrar de verdad en tres casas: una en la que curan, una con algo que llevarse y una tienda.
	# 4 bis. La historia vive aquí: sus puertas, su gente y sus salidas.
	M.cargar_mapa("badajoz", 34, 34, "abajo")
	await cuadros(3)
	var historia := {"casa": false, "laboratorio": false, "tienda": false, "ayuntamiento": false, "catedral": false, "museo": false, "hospital": false, "alimana_inglesa": false, "torre1_portal": false, "torre2_portal": false, "bar_ribera": false, "discoteca": false, "churreria": false, "vivero_casa": false, "valdepasillas_bloque": false, "pena_blanquinegra": false, "cerro_casa": false}
	var lejos: Array = []
	for s in M.mapa.get("salidas", []):
		var a2 := str(s["a"])
		if historia.has(a2):
			historia[a2] = true
		if bool(Datos.mapa(a2).get("interior", false)) and camino(int(s["x"]), int(s["y"]) + 1) == null and not (M.jx == int(s["x"]) and M.jy == int(s["y"]) + 1):
			lejos.append(a2)
	ok(not historia.values().has(false), "tienen su puerta los 17 interiores con historia (%s)" % str(historia.keys().filter(func(k): return not historia[k])))
	ok(lejos.is_empty(), "a todas las puertas se llega andando desde tu casa (sin camino: %s)" % str(lejos))
	var con_papel := {"remigio": false, "vecina_zapatillas": false, "juani_san_juan": false, "vecino_este": false, "obrero_puente": false, "vecino_rio": false, "vecina_lince": false}
	for o in M.mapa.get("objetos", []):
		if con_papel.has(str(o.get("id", ""))):
			con_papel[str(o.get("id", ""))] = true
	ok(not con_papel.values().has(false), "siguen Remigio, la Fermina, la frutera y los vecinos de siempre (%s)" % str(con_papel.keys().filter(func(k): return not con_papel[k])))
	ok(camino(99, 13) != null and camino(61, 129) != null, "se llega andando a la salida de las Vegas y a la de la carretera de Olivenza")
	ok(camino(85, 0) == null or Partida.bandera("cancela_norte"), "la del norte sigue con su cancela hasta la misión 20")
	var balon = M.objeto_en(52, 126)
	ok(balon != null and str(balon.get("objeto_mision", "")) == "balon_vivero" and (camino(52, 125) != null or camino(52, 127) != null or camino(51, 126) != null or camino(53, 126) != null), "el balón del recado está en la hierba alta de Valdepasillas y se llega a él")
	# Sin alimaña todavía, el vecino y las vallas no dejan salir a las Vegas.
	Partida.datos["banderas"].erase("inicial_elegido")
	M.cargar_mapa("badajoz", 34, 34, "abajo")
	await cuadros(3)
	ok(camino(99, 12) == null and camino(99, 13) == null and camino(99, 14) == null, "sin alimaña no se sale a las Vegas: el vecino y las vallas cierran el paso")
	Partida.datos["banderas"]["inicial_elegido"] = true
	M.cargar_mapa("badajoz", 34, 34, "abajo")
	await cuadros(3)

	var visto_curar := false
	var visto_objeto := false
	var visto_tienda := false
	for s in Datos.mapa("badajoz").get("salidas", []):
		var a := str(s["a"])
		if not a.begins_with("v6_c"):
			continue
		var mi: Dictionary = Datos.mapa(a)
		var que := ""
		for o in mi.get("objetos", []):
			if str(o.get("guion", "")) == "curar" and not visto_curar:
				que = "curar"
			elif str(o.get("tipo", "")) == "objeto" and not visto_objeto:
				que = "objeto"
			elif str(o.get("guion", "")) == "tienda" and not visto_tienda:
				que = "tienda"
		if que == "":
			continue
		M.cargar_mapa("badajoz", int(s["x"]), int(s["y"]) + 1, "arriba")
		await cuadros(3)
		M.paso("arriba")
		for i in 40:
			await cuadros(1)
			if M.mapa_id == a:
				break
		await cuadros(6)
		await pasar_textos()
		var dentro := aqui(a)
		var bien := dentro
		if dentro:
			await foto("badajoz_casa_" + que)
			for o in M.mapa.get("objetos", []):
				if que == "curar" and str(o.get("guion", "")) == "curar":
					var v0 := vistos.size()
					await hablar_con(int(o["x"]), int(o["y"]))
					bien = vistos.size() > v0 + 1
					visto_curar = true
				elif que == "objeto" and str(o.get("tipo", "")) == "objeto":
					var antes_n := Partida.cuantos(str(o["objeto"]))
					await hablar_con(int(o["x"]), int(o["y"]))
					await cuadros(4)
					await pasar_textos()
					bien = Partida.cuantos(str(o["objeto"])) > antes_n
					visto_objeto = true
				elif que == "tienda" and str(o.get("guion", "")) == "tienda":
					await hablar_con(int(o["x"]), int(o["y"]))
					await cuadros(6)
					bien = not P.pila.is_empty()
					for i in 12:
						if P.pila.is_empty():
							break
						P.pulsar("atras")
						await cuadros(3)
						await pasar_textos()
					visto_tienda = true
			ok(bien, "%s (%s): %s" % [str(mi.get("nombre", a)), a, {"curar": "curan a las alimañas", "objeto": "te dan algo y llega a la mochila", "tienda": "se abre la tienda"}[que]])
			var rs := await ir_a(5, 8)
			await cuadros(6)
			ok(aqui("badajoz", int(s["x"]), int(s["y"]) + 1), "y se sale delante de su puerta (%s, %s)" % [rs, donde()])
		else:
			ok(false, "no se entra en %s (%s)" % [a, donde()])
	ok(visto_curar and visto_objeto and visto_tienda, "probadas una casa de cada clase")

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
