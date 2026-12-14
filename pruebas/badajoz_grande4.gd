extends Node
## Prueba de Badajoz grande, etapa 3b (plano v8 de Javier, 14-12): carretera de Olivenza, Nuevo Vivero, dehesas de toros y Olivenza.
##  1. del Cerro de Reyes se baja por la carretera de Olivenza; el Nuevo Vivero se entra;
##  2. el recado del balón (S16): lo da el utillero, el balón está en Valdepasillas y al volver paga;
##  3. los toros bravos se ven tras la cerca y su cercado no se pisa;
##  4. Olivenza: la avó Glória cura, la iglesia y la dulcería se entran, y la gente mezcla español y portugués;
##  5. ninguna persona reta ni pelea.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_grande4.gd --guardado=<copia de la partida de humo>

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
	var mapas := ["carretera_olivenza", "nuevo_vivero", "cortijo_toros", "olivenza", "olivenza_iglesia", "olivenza_dulces", "olivenza_casa"]

	# 1. Del Cerro de Reyes, carretera abajo.
	M.cargar_mapa("valdepasillas", 27, 24, "abajo")
	await cuadros(3)
	var r: String = await ir_a(27, 29)
	ok(r == "mapa" and aqui("carretera_olivenza") and M.jx >= 22 and M.jx <= 24 and M.jy == 1, "del Cerro de Reyes se sale al sur por la carretera de Olivenza (%s, %s)" % [r, donde()])
	ok(M.letra(1, 10) == "~" and M.letra(1, 30) == "~", "el Guadiana baja al sur junto a la carretera")
	r = await ir_a(12, 10)
	ok(r == "llega", "se llega al aparcamiento del Nuevo Vivero (%s, %s)" % [r, donde()])
	await foto("badajoz_grande4_1_nuevo_vivero")
	var marca := vistos.size()
	ok(await hablar_con(10, 10) and dicho("Hoy no hay partido", marca), "la taquillera atiende en las taquillas")
	r = await ir_a(12, 9)
	ok(r == "mapa" and aqui("nuevo_vivero"), "el estadio se entra (%s, %s)" % [r, donde()])
	await foto("badajoz_grande4_2_estadio")
	ok(M.letra(8, 5) == "." and M.letra(8, 1) == "g", "dentro hay césped y grada")

	# 2. El recado del balón.
	marca = vistos.size()
	var perras: int = Partida.cuantos("perras")
	var ung: int = Partida.cuantos("unguento")
	ok(await hablar_con(4, 9) and Misiones.estado("el_balon_del_vivero") == "activa" and dicho("ha salido por encima de la grada", marca), "el utillero da el recado del balón (%s)" % Misiones.estado("el_balon_del_vivero"))
	r = await ir_a(8, 11)
	M.cargar_mapa("valdepasillas", 12, 21, "derecha")
	await cuadros(3)
	marca = vistos.size()
	ok(await hablar_con(16, 21) and dicho("Un balón blanco y negro entre la hierba alta", marca), "el balón está entre el césped alto de Valdepasillas y se recoge")
	var sigue := false
	for o in M.mapa.get("objetos", []):
		if str(o.get("objeto_mision", "")) == "balon_vivero" and M.objeto_visible(o):
			sigue = true
	ok(not sigue, "recogido, el balón ya no está en la hierba")
	M.cargar_mapa("nuevo_vivero", 8, 10, "arriba")
	await cuadros(3)
	marca = vistos.size()
	ok(await hablar_con(4, 9) and Misiones.estado("el_balon_del_vivero") == "hecha" and dicho("¡El bueno!", marca), "al llevárselo, el utillero da el recado por cumplido (%s)" % Misiones.estado("el_balon_del_vivero"))
	ok(Partida.cuantos("perras") == perras + 40 and Partida.cuantos("unguento") == ung + 1, "y paga: 40 perras y un ungüento (+%d, +%d)" % [Partida.cuantos("perras") - perras, Partida.cuantos("unguento") - ung])
	r = await ir_a(8, 11)
	ok(r == "mapa" and aqui("carretera_olivenza", 12, 10), "se sale al aparcamiento (%s, %s)" % [r, donde()])

	# 3. Las dehesas de toros bravos.
	r = await ir_a(16, 29)
	ok(r == "llega", "carretera abajo se llega a las dehesas (%s, %s)" % [r, donde()])
	await foto("badajoz_grande4_3_toros")
	var toros := 0
	var dentro_cerca := true
	for o in M.mapa.get("objetos", []):
		if str(o.get("sprite", "")) == "personas/toro":
			toros += 1
			if camino(int(o["x"]) + 1, int(o["y"])) != null or camino(int(o["x"]), int(o["y"]) + 1) != null:
				dentro_cerca = false
	ok(toros == 6 and dentro_cerca and camino(25, 30) == null and camino(29, 6) == null, "hay seis toros bravos tras las cercas y a su cercado no se puede entrar (%d)" % toros)
	marca = vistos.size()
	ok(await hablar_con(16, 30) and dicho("es para que no entres tú", marca), "el mayoral lo explica")
	r = await ir_a(7, 29)
	ok(r == "mapa" and aqui("cortijo_toros"), "el cortijo se entra (%s, %s)" % [r, donde()])
	marca = vistos.size()
	ok(await hablar_con(6, 2) and dicho("Casera:", marca), "y dentro está la casera")
	r = await ir_a(5, 8)

	# 4. Olivenza.
	r = await ir_a(13, 37)
	ok(r == "mapa" and aqui("olivenza") and M.jx >= 16 and M.jx <= 18 and M.jy == 1, "al final de la carretera está Olivenza (%s, %s)" % [r, donde()])
	r = await ir_a(17, 14)
	await foto("badajoz_grande4_4_olivenza")
	marca = vistos.size()
	ok(await hablar_con(15, 13) and dicho("Bom dia, criatura", marca) and dicho("portuguesa hasta 1801", marca), "el tío Joaquim saluda en portugués y cuenta que fue portuguesa hasta 1801")
	ok(await hablar_con(21, 14) and dicho("el oliventino", marca), "la Conceição habla del portugués oliventino")
	for ind in Partida.datos["equipo"]:
		ind["vida"] = 1
	r = await ir_a(24, 19)
	ok(r == "mapa" and aqui("olivenza_casa"), "la casa de la avó Glória se entra (%s, %s)" % [r, donde()])
	marca = vistos.size()
	var habla: bool = await hablar_con(6, 3)
	var sanas := true
	for ind in Partida.datos["equipo"]:
		if int(ind["vida"]) <= 1:
			sanas = false
	ok(habla and sanas and dicho("Entra, menino, entra", marca) and dicho("Ya están como nuevos", marca), "la avó Glória cura a las alimañas, medio en portugués")
	r = await ir_a(5, 8)
	for casa in [["olivenza_iglesia", Vector2i(8, 10), Vector2i(4, 4), "La Rosário:"], ["olivenza_dulces", Vector2i(7, 19), Vector2i(3, 3), "La Fátima:"]]:
		var puerta: Vector2i = casa[1]
		var quien: Vector2i = casa[2]
		r = await ir_a(puerta.x, puerta.y)
		var bien: bool = r == "mapa" and aqui(str(casa[0]))
		marca = vistos.size()
		bien = bien and await hablar_con(quien.x, quien.y) and dicho(str(casa[3]), marca)
		if str(casa[0]) == "olivenza_iglesia":
			await foto("badajoz_grande4_5_iglesia")
		r = await ir_a(5, 8)
		bien = bien and r == "mapa" and aqui("olivenza", puerta.x, puerta.y + 1)
		ok(bien, "«%s» se entra, dentro hay con quien hablar y se sale a su puerta (%s)" % [str(Datos.mapa(str(casa[0])).get("nombre", "")), donde()])
	r = await ir_a(5, 21)
	ok(r == "llega" and M.letra(3, 22) == "B" and M.letra(1, 22) == "~" and camino(1, 22) == null, "al oeste queda el Puente de Ajuda, roto: no cruza el río (%s)" % donde())

	var retos := 0
	var fuertes := 0
	for mp in mapas:
		for o in Datos.mapa(mp).get("objetos", []):
			if str(o.get("guion", "")) == "combate" or int(o.get("vista", 0)) > 0:
				retos += 1
			for campo in ["texto", "texto_despues"]:
				for linea in o.get(campo, []):
					for mal in [" pa ", " mu ", " er ", " naide", " asina", " dicin"]:
						if (" " + str(linea).to_lower() + " ").contains(mal):
							fuertes += 1
	ok(retos == 0, "en la carretera y en Olivenza ninguna persona reta ni pelea (%d)" % retos)
	ok(fuertes == 0, "castúo ligero, sin las formas fuertes")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
