extends Node
## Prueba de Badajoz grande, etapa 1 (plano v8 de Javier, 14-12): la otra orilla y el Paseo Fluvial oeste.
##  1. del Badajoz de siempre se sale andando por el oeste al Paseo Fluvial y por el norte a El Vivero;
##  2. los puentes Real y de la Universidad cruzan del paseo a la avenida de Elvas, y se vuelve;
##  3. el hospital cura; Portugal está cortada por obras y no se pasa;
##  4. toda casa que se ve se entra y dentro hay alguien; la gente del paseo dice las tres frases del diseño;
##  5. en estos mapas nadie reta al verte (en los pueblos no se pelea).
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_grande.gd --guardado=<copia de la partida de humo>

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
	for mp in ["vivero", "paseo_oeste", "hospital", "vivero_casa", "bar_ribera", "discoteca"]:
		ok(not Datos.mapa(mp).is_empty() and str(Datos.mapa(mp).get("region", "")) == "badajoz", "existe el mapa «%s», de Badajoz" % mp)

	# 1. Del Badajoz de siempre, por el oeste, al Paseo Fluvial.
	M.cargar_mapa("badajoz", 6, 9, "izquierda")
	await cuadros(3)
	var r: String = await ir_a(0, 9)
	ok(r == "mapa" and aqui("paseo_oeste", 38, 9), "por el oeste de Badajoz se sale andando al Paseo Fluvial (%s, %s)" % [r, donde()])
	await foto("badajoz_grande_1_paseo_bares")
	var marca := vistos.size()
	ok(await hablar_con(23, 8) and dicho("dos estaciones: el horno y la nevera", marca), "la Puri, al sol: «…dos estaciones: el horno y la nevera»")
	ok(await hablar_con(15, 8) and dicho("los dos o tres días que dura", marca), "el tío Julián: «…en primavera… los dos o tres días que dura»")
	ok(await hablar_con(25, 16) and dicho("Una caña con el Guadiana delante", marca), "el Rafa, en la terraza: «Una caña con el Guadiana delante…»")
	# Los bares se entran.
	r = await ir_a(23, 15)
	ok(r == "mapa" and aqui("bar_ribera"), "el bar «La Ribera» se entra (%s, %s)" % [r, donde()])
	ok(await hablar_con(3, 3) and dicho("Mari Carmen:", marca), "y dentro atiende la Mari Carmen")
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("paseo_oeste", 23, 16), "se sale a la calle de los bares (%s, %s)" % [r, donde()])
	r = await ir_a(33, 15)
	ok(r == "mapa" and aqui("discoteca"), "la discoteca «El Camalote» se entra (%s, %s)" % [r, donde()])
	ok(await hablar_con(5, 2) and dicho("El Dani:", marca), "y dentro ensaya el Dani")
	r = await ir_a(6, 8)
	ok(r == "mapa" and aqui("paseo_oeste", 33, 16), "y se sale (%s, %s)" % [r, donde()])
	# El pinar de los columpios.
	r = await ir_a(8, 16)
	ok(r == "llega" and M.letra(6, 14) == "u" and M.letra(10, 15) == "t", "se llega andando al pinar de los columpios y el tobogán (%s)" % donde())
	await foto("badajoz_grande_2_pinar")
	ok(not M.transitable(1, 12) and M.letra(1, 12) == "~", "al oeste, el Guadiana gira y baja al sur: no se pisa")

	# 2. Puente de la Universidad arriba, avenida de Elvas, y Puente Real abajo.
	r = await ir_a(27, 0)
	ok(r == "mapa" and aqui("vivero") and M.jx >= 26 and M.jx <= 28 and M.jy == 16, "por el Puente de la Universidad se cruza a la avenida de Elvas (%s, %s)" % [r, donde()])
	await foto("badajoz_grande_3_vivero")
	r = await ir_a(12, 9)
	ok(r == "llega", "avenida de Elvas adelante se llega a la puerta del hospital (%s, %s)" % [r, donde()])
	await foto("badajoz_grande_4_hospital_fuera")

	# 3. El hospital cura.
	for ind in Partida.datos["equipo"]:
		ind["vida"] = 1
	r = await ir_a(12, 8)
	ok(r == "mapa" and aqui("hospital"), "el hospital se entra (%s, %s)" % [r, donde()])
	marca = vistos.size()
	ok(await hablar_con(5, 2) and dicho("Aquí curamos a personas y a alimañas", marca) and dicho("Ya están como nuevas. Y no corras por los pasillos.", marca), "la enfermera dice lo suyo, antes y después")
	var sanas := true
	for ind in Partida.datos["equipo"]:
		if int(ind["vida"]) <= 1:
			sanas = false
	ok(sanas, "y las alimañas salen curadas")
	await foto("badajoz_grande_5_hospital")
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("vivero", 12, 9), "se sale a la avenida (%s, %s)" % [r, donde()])
	# Portugal, cortada.
	marca = vistos.size()
	ok(await hablar_con(4, 11) and dicho("Hacia Portugal tampoco, cariño.", marca), "la obrera: «Hacia Portugal tampoco, cariño…»")
	ok(camino(1, 11) == null and M.letra(3, 11) == "v", "la autovía de Portugal está cortada con vallas: no se pasa")
	await foto("badajoz_grande_6_portugal")
	# La casa de El Vivero.
	r = await ir_a(34, 8)
	ok(r == "mapa" and aqui("vivero_casa"), "la casa de El Vivero se entra (%s, %s)" % [r, donde()])
	marca = vistos.size()
	ok(await hablar_con(5, 3) and dicho("Nuevo Vivero", marca), "y dentro el tío Paco cuenta lo del campo viejo")
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("vivero", 34, 9), "se sale (%s, %s)" % [r, donde()])
	# Puente Real abajo y de vuelta por el paseo a Badajoz.
	r = await ir_a(7, 17)
	ok(r == "mapa" and aqui("paseo_oeste") and M.jx >= 6 and M.jx <= 8 and M.jy == 1, "por el Puente Real se baja al paseo (%s, %s)" % [r, donde()])
	r = await ir_a(39, 9)
	ok(r == "mapa" and aqui("badajoz", 1, 9), "y paseo adelante se vuelve al Badajoz del Puente de Palmas (%s, %s)" % [r, donde()])
	# Por el Puente de Palmas, a El Vivero.
	M.cargar_mapa("badajoz", 10, 2, "arriba")  # (cruzar el puente andando lo prueban badajoz_riada y alcantara)
	await cuadros(3)
	r = await ir_a(10, 0)
	ok(r == "mapa" and aqui("vivero", 50, 16), "por el Puente de Palmas también se cruza a la avenida de Elvas (%s, %s)" % [r, donde()])
	ok(M.objeto_en(45, 1) != null or Partida.bandera("cancela_norte"), "la cancela de Alburquerque está al final de la calle Luis Chamizo")

	# 5. Nadie reta al verte, y los nombres son inventados y en castúo ligero.
	var retos := 0
	var fuertes := 0
	for mp in ["vivero", "paseo_oeste", "hospital", "vivero_casa", "bar_ribera", "discoteca"]:
		for o in Datos.mapa(mp).get("objetos", []):
			if str(o.get("guion", "")) == "combate" or int(o.get("vista", 0)) > 0:
				retos += 1
			for campo in ["texto", "texto_despues"]:
				for linea in o.get(campo, []):
					for mal in [" pa ", " mu ", " er ", " naide", " asina", " dicin"]:
						if (" " + str(linea).to_lower() + " ").contains(mal):
							fuertes += 1
	ok(retos == 0, "en la ciudad nadie te reta al verte ni hay combates (%d)" % retos)
	ok(fuertes == 0, "la gente habla en castúo ligero, sin las formas fuertes")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
