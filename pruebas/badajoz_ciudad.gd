extends Node
## Prueba del Badajoz del plano A11 de Javier (D-POKEHISPANIA-BADAJOZ-A11-SANTA-MARINA-ALIMANA, 14-12; antes, maqueta v6):
##  1. Badajoz es este mapa: de tu casa se sale a él y los mapas viejos no están;
##  2. el mapa mide 87 x 126 y tiene sus cosas; los edificios grandes se pintan a su tamaño y no se atraviesan;
##  3. andando se llega a todos los barrios (Puente y Puerta de Palmas, paseo, casco, Alcazaba por la escalera de la
##     Plaza Alta, Castelar, San Roque, la ronda, la Plaza de los Vecinos, Santa Marina, La Alimaña Inglesa, la Legión,
##     el bulevar y las huertas);
##  4. la gente habla y nadie reta ni pelea; todas las casas se entran;
##  4 bis. la historia vive aquí: sus puertas, Remigio, la Fermina, el balón, las salidas y la cancela;
##  5. la Plaza de los Vecinos y las cinco plantas de La Alimaña Inglesa.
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

## En el cuadro del ascensor (15-12), elige la planta cuyo rótulo empieza así.
func planta_ascensor(empieza: String) -> void:
	for i in 60:
		var d = P.pila.back() if not P.pila.is_empty() else null
		if d is Dialogo and not d.opciones.is_empty() and d._ultima():
			for k in d.opciones.size():
				if str(d.opciones[k]).begins_with(empieza):
					d.sel = k
					await cuadros(2)
					P.pulsar("aceptar")
					await cuadros(3)
					return
		await cuadros(1)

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
	ok(aqui("badajoz", 21, 42), "de tu casa se sale al Badajoz nuevo, junto a la Puerta de Palmas (%s, %s)" % [r, donde()])
	ok(not FileAccess.file_exists("res://datos/mapas/badajoz_" + "v6.json") and not FileAccess.file_exists("res://datos/mapas/vivero.json") and not FileAccess.file_exists("res://datos/mapas/santa_marina.json"), "ya no existen el mapa provisional ni los barrios del plano anterior")

	# 2. El mapa.
	M.cargar_mapa("badajoz", 72, 3, "abajo")
	await cuadros(3)
	ok(M.ancho == 87 and M.alto == 126, "el mapa mide 87 x 126 (%d x %d)" % [M.ancho, M.alto])
	var cosas: Array = M.mapa.get("objetos", [])
	ok(cosas.size() >= 350, "tiene sus cosas: %d" % cosas.size())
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
	var sitios := [["Plaza Alta", 27, 35], ["Alcazaba, por la escalera de la Plaza Alta", 30, 23], ["Catedral y Plaza de España", 35, 48], ["San Francisco", 53, 52],
		["calle Menacho", 43, 60], ["parque de Castelar", 64, 46], ["jardines de la Trinidad", 57, 24], ["Puente de Palmas", 12, 9], ["Puerta de Palmas", 12, 25],
		["paseo fluvial", 12, 50], ["estatua de Ibn Marwán", 17, 40], ["Ronda del Pilar", 45, 66], ["Plaza de los Vecinos", 50, 76], ["jardín de la casa del campeón", 43, 72],
		["torres de Santa Marina", 40, 103], ["Plaza de la Alimaña", 58, 98], ["Parque de la Legión", 49, 110], ["bulevar", 23, 90], ["carrizal del río", 14, 86],
		["San Roque", 81, 22], ["San Roque, calle de abajo", 81, 56], ["huertas de arriba", 78, 72], ["huertas de abajo", 83, 116]]
	M.cargar_mapa("badajoz", 72, 3, "abajo")
	await cuadros(2)
	for s in sitios:
		var q := libre(int(s[1]), int(s[2]))
		ok(q.x >= 0 and camino(q.x, q.y) != null, "se llega andando a: %s" % str(s[0]))
	ok(M.letra(38, 30) == "H" and M.transitable(38, 30), "a la Alcazaba se sube por una escalera que se pisa, desde la Plaza Alta")
	M.cargar_mapa("badajoz", 38, 30, "arriba")
	await cuadros(2)
	var rm := await ir_a(38, 27)
	await cuadros(6)
	ok(aqui("alcazaba", 19, 27), "por la Puerta del Capitel se entra en la Alcazaba, que desde el 15-12 tiene su mapa (%s, %s)" % [rm, donde()])
	rm = await ir_a(33, 5)
	await cuadros(6)
	ok(aqui("museo", 4, 6), "el palacio de la Alcazaba se entra: es el museo (%s, %s)" % [rm, donde()])
	rm = await ir_a(4, 7)
	await cuadros(6)
	ok(aqui("alcazaba", 33, 6), "y se sale a la Alcazaba (%s)" % donde())
	rm = await ir_a(19, 28)
	await cuadros(6)
	ok(aqui("badajoz", 38, 28), "y por la Puerta del Capitel se vuelve a la ciudad (%s)" % donde())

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
		# delante de la puerta: la casilla de abajo, salvo el Ayuntamiento, al que se entra por su costado desde la plaza
		var fx := int(s["x"]) + (1 if a == "ayuntamiento" else 0)
		var fy := int(s["y"]) + (0 if a == "ayuntamiento" else 1)
		var vuelve := false
		for s2 in mi.get("salidas", []):
			if str(s2["a"]) == "badajoz" and int(s2["ax"]) == fx and int(s2["ay"]) == fy:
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
		if not vuelve or not vecino or not bool(mi.get("interior", false)) or not M.transitable(fx, fy) or M.objeto_en(fx, fy) != null:
			casas_mal.append(a)
	ok(casas >= 79 and casas_mal.is_empty(), "las %d casas se entran, tienen a alguien dentro y se sale delante de su puerta (mal: %s)" % [casas, str(casas_mal)])
	ok(curan >= 8 and tiendas >= 2 and regalos >= 8, "en las casas hay quien cura (%d), tiendas (%d) y cosas que te dan (%d)" % [curan, tiendas, regalos])
	var toros := 0
	var toros_tocan := 0
	for o in cosas:
		if str(o.get("sprite", "")) == "personas/toro":
			toros += 1
	ok(toros == 0, "en este plano no hay dehesa de toros, que quedaba en la otra orilla: %d" % toros)
	var hierba := 0
	for y in M.alto:
		for x in M.ancho:
			if M.casilla(x, y).get("encuentro", false):
				hierba += 1
	ok(hierba >= 40, "hay césped alto y carrizo con alimañas: %d casillas" % hierba)

	# Hablar con alguien de la Plaza Alta.
	var q := libre(27, 35)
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
	for f in [["catedral", 36, 48], ["plaza_vecinos", 50, 76], ["alimana_inglesa", 58, 97], ["torres", 40, 103], ["puente_palmas", 12, 9], ["puerta_palmas", 12, 25], ["tu_casa", 21, 43], ["salida_vegas", 82, 66], ["huertas", 80, 82], ["castelar", 64, 46], ["alcazaba", 30, 23], ["marwan", 17, 40], ["legion", 49, 110], ["san_roque", 81, 22]]:
		var c := libre(int(f[1]), int(f[2]))
		M.cargar_mapa("badajoz", c.x, c.y, "abajo")
		await foto("badajoz_" + str(f[0]))

	# Entrar de verdad en tres casas: una en la que curan, una con algo que llevarse y una tienda.
	# 4 bis. La historia vive aquí: sus puertas, su gente y sus salidas.
	M.cargar_mapa("badajoz", 21, 42, "abajo")
	await cuadros(3)
	var historia := {"casa": false, "laboratorio": false, "tienda": false, "ayuntamiento": false, "catedral": false, "museo": false, "hospital": false, "alimana_inglesa": false, "torre1_portal": false, "torre2_portal": false, "bar_ribera": false, "discoteca": false, "churreria": false, "vivero_casa": false, "valdepasillas_bloque": false, "pena_blanquinegra": false, "cerro_casa": false}
	var lejos: Array = []
	for s in Datos.mapa("alcazaba").get("salidas", []):  # el museo cuelga ahora del mapa de la Alcazaba
		if str(s["a"]) == "museo":
			historia["museo"] = true
	for s in M.mapa.get("salidas", []):
		var a2 := str(s["a"])
		if historia.has(a2):
			historia[a2] = true
		var px := int(s["x"]) + (1 if a2 == "ayuntamiento" else 0)
		var py := int(s["y"]) + (0 if a2 == "ayuntamiento" else 1)
		if bool(Datos.mapa(a2).get("interior", false)) and camino(px, py) == null and not (M.jx == px and M.jy == py):
			lejos.append(a2)
	ok(not historia.values().has(false), "tienen su puerta los 17 interiores con historia (%s)" % str(historia.keys().filter(func(k): return not historia[k])))
	ok(lejos.is_empty(), "a todas las puertas se llega andando desde tu casa (sin camino: %s)" % str(lejos))
	var con_papel := {"remigio": false, "vecina_zapatillas": false, "juani_san_juan": false, "vecino_este": false, "obrero_puente": false, "vecino_rio": false, "vecina_lince": false}
	for o in M.mapa.get("objetos", []):
		if con_papel.has(str(o.get("id", ""))):
			con_papel[str(o.get("id", ""))] = true
	ok(not con_papel.values().has(false), "siguen Remigio, la Fermina, la frutera y los vecinos de siempre (%s)" % str(con_papel.keys().filter(func(k): return not con_papel[k])))
	ok(camino(86, 66) != null and camino(24, 125) != null, "se llega andando a la salida de las Vegas y a la de la carretera de Olivenza")
	ok(camino(72, 0) == null or Partida.bandera("cancela_norte"), "la del norte sigue con su cancela hasta la misión 20")
	var balon = M.objeto_en(49, 110)
	ok(balon != null and str(balon.get("objeto_mision", "")) == "balon_vivero" and (camino(49, 109) != null or camino(49, 111) != null or camino(48, 110) != null or camino(50, 110) != null), "el balón del recado está en el Parque de la Legión y se llega a él")
	# Sin alimaña todavía, el vecino y las vallas no dejan salir a las Vegas.
	Partida.datos["banderas"].erase("inicial_elegido")
	M.cargar_mapa("badajoz", 21, 42, "abajo")
	await cuadros(3)
	ok(camino(86, 65) == null and camino(86, 66) == null and camino(86, 67) == null, "sin alimaña no se sale a las Vegas: el vecino y las vallas cierran el paso")
	Partida.datos["banderas"]["inicial_elegido"] = true
	M.cargar_mapa("badajoz", 21, 42, "abajo")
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

	# 5. La Plaza de los Vecinos y La Alimaña Inglesa (plano A11).
	# (lo que quedara abierto de la última casa, una tienda o una pregunta, se cierra antes de seguir)
	for i in 20:
		if P.pila.is_empty():
			break
		P.pulsar("cancelar")
		await cuadros(4)
		await pasar_textos()
	M.cargar_mapa("badajoz", 21, 42, "abajo")
	await cuadros(4)
	await pasar_textos()
	var vecinos := {"casa_campeon": "casera_campeon", "casa_tono": "tono_amigo", "casa_pilar": "maestra_pilar", "casa_anselmo": "anselmo_pescador", "casa_matilde": "matilde_costurera",
		"casa_gomez": "senora_gomez", "casa_rocio": "rocio_amiga", "valdepasillas_bloque": "tia_remedios_vecina", "bar_ribera": "camarera_ribera"}
	var faltan: Array = []
	for casa in vecinos:
		var puerta := false
		for s in Datos.mapa("badajoz").get("salidas", []):
			if str(s["a"]) == casa and int(s["y"]) in [71, 80]:
				puerta = true
		var esta := false
		for o in Datos.mapa(casa).get("objetos", []):
			if str(o.get("id", "")) == vecinos[casa] and str(o.get("texto", o.get("guion", ""))) != "":
				esta = true
		if not puerta or not esta:
			faltan.append(casa)
	ok(faltan.is_empty(), "en la Plaza de los Vecinos tienen puerta y a su vecino dentro las nueve casas con nombre (faltan: %s)" % str(faltan))
	var cura := false
	for o in Datos.mapa("casa_campeon").get("objetos", []):
		if str(o.get("guion", "")) == "curar":
			cura = true
	ok(cura, "en la casa del campeón se descansa y se curan las alimañas")
	var cabezudos := 0
	for o in Datos.mapa("badajoz").get("objetos", []):
		if str(o.get("sprite", "")).contains("cabezud"):
			cabezudos += 1
	ok(cabezudos == 0, "no hay cabezudos en Badajoz (%d)" % cabezudos)
	var marwan := false
	for o in Datos.mapa("badajoz").get("objetos", []):
		if str(o.get("sprite", "")) == "casillas/estatua_marwan" and str(o.get("texto", "")).contains("Ibn Marwán"):
			marwan = true
	ok(marwan and M.letra(31, 45) == "ŧ", "están la estatua de Ibn Marwán en la entrada del casco y la de Morales delante del Ayuntamiento")
	# La Alimaña: se entra por la puerta grande y se suben las cinco plantas por la escalera mecánica.
	var plantas := ["alimana_inglesa", "alimana_inglesa_1", "alimana_inglesa_2", "alimana_inglesa_3", "alimana_inglesa_4"]
	M.cargar_mapa("badajoz", 57, 94, "arriba")
	await cuadros(3)
	await pasar_textos()
	M.paso("arriba")
	for i in 40:
		await cuadros(1)
		if M.mapa_id == plantas[0]:
			break
	await cuadros(6)
	await pasar_textos()
	ok(aqui(plantas[0]), "por la puerta grande se entra en la planta baja de La Alimaña Inglesa (%s)" % donde())
	var subidas := 0
	var con_tienda := 0
	var con_gente := 0
	for k in 5:
		if not aqui(plantas[k]):
			break
		var despacha := false
		for o in M.mapa.get("objetos", []):
			if str(o.get("guion", "")) == "tienda":
				despacha = true
		if despacha:
			con_tienda += 1
		var personas := 0
		for o in M.mapa.get("objetos", []):
			if str(o.get("tipo", "")) == "npc":
				personas += 1
		if personas >= 3:
			con_gente += 1
		await foto("alimana_planta_%d" % k)
		if k < 4:
			var rs2 := await ir_a(1, 5)
			await cuadros(6)
			await pasar_textos()
			if aqui(plantas[k + 1], 1, 6):
				subidas += 1
	ok(subidas == 4 and aqui(plantas[4]), "por la escalera mecánica se suben las cuatro plantas, una a una (%d; %s)" % [subidas, donde()])
	ok(con_gente == 5, "en las cinco plantas hay quien atiende y clientela (%d)" % con_gente)
	ok(con_tienda == 3, "despachan de verdad tres plantas: objetos, plantas y caldos; ataques y cosas de Extremadura esperan género (%d)" % con_tienda)
	var rb := await ir_a(2, 5)
	await cuadros(6)
	await pasar_textos()
	ok(aqui(plantas[3], 2, 6), "y se baja por el otro lado de la escalera (%s)" % donde())
	rb = await ir_a(5, 6)   # rodeando los felpudos de la escalera
	rb = await ir_a(3, 4)
	await cuadros(20)
	M.paso("arriba")
	await planta_ascensor("Planta baja")
	for i in 40:
		await cuadros(1)
		if M.mapa_id == plantas[0]:
			break
	await cuadros(6)
	await pasar_textos()
	ok(aqui(plantas[0], 3, 4), "el ascensor baja a la calle si se elige la planta baja (%s)" % donde())
	await cuadros(20)
	M.paso("arriba")
	await planta_ascensor("4.ª")
	for i in 40:
		await cuadros(1)
		if M.mapa_id == plantas[4]:
			break
	await cuadros(6)
	await pasar_textos()
	ok(aqui(plantas[4]), "y desde la calle sube a la cafetería eligiendo la cuarta (%s)" % donde())
	M.cargar_mapa(plantas[0], 9, 10, "abajo")
	await cuadros(3)
	rb = await ir_a(9, 11)
	await cuadros(6)
	ok(aqui("badajoz", 57, 94), "de la planta baja se sale a la Plaza de la Alimaña (%s)" % donde())

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
