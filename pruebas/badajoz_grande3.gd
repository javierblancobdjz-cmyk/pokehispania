extends Node
## Prueba de Badajoz grande, etapa 3 (plano v8 de Javier, 14-12): Valdepasillas y el Cerro de Reyes.
##  1. del Paseo Fluvial, junto al Puente Real, se baja por Sinforiano Madroñero, que cruza Valdepasillas en diagonal;
##  2. del Cerro de Reyes se sale al este a Santa Marina, y se vuelve;
##  3. las cuatro casas se entran y dentro hay alguien;
##  4. en el parque hay césped alto con alimañas, de niveles bajos, y ningún combate con personas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_grande3.gd --guardado=<copia de la partida de humo>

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
	var mapas := ["valdepasillas", "valdepasillas_bloque", "pena_blanquinegra", "cerro_casa", "churreria"]

	# 1. Del Paseo Fluvial, por Sinforiano Madroñero.
	M.cargar_mapa("paseo_oeste", 7, 9, "abajo")
	await cuadros(3)
	var r: String = await ir_a(4, 21)
	ok(r == "mapa" and aqui("valdepasillas") and M.jx >= 3 and M.jx <= 5 and M.jy == 1, "junto al Puente Real, Sinforiano Madroñero baja a Valdepasillas (%s, %s)" % [r, donde()])
	await foto("badajoz_grande3_1_avenida")
	# La avenida es una diagonal: cada fila, una casilla más a la derecha.
	var diagonal := true
	for y in range(3, 23):
		for dx in 3:
			if M.letra(y + 1 + dx, y) != "R":
				diagonal = false
	ok(diagonal and M.letra(3, 1) == "R" and M.letra(24, 22) == "R", "la avenida cruza el barrio en diagonal, de arriba a la izquierda a abajo a la derecha")
	r = await ir_a(30, 24)
	ok(r == "llega", "avenida abajo se llega andando al Cerro de Reyes (%s, %s)" % [r, donde()])
	await foto("badajoz_grande3_2_cerro")
	var marca := vistos.size()
	ok(await hablar_con(34, 22) and dicho("Desde el Cerro de Reyes se ve toda la vega", marca), "el tío Baldomero cuenta lo del cerro, como leyenda")

	# 2. Al este, Santa Marina, y vuelta.
	r = await ir_a(41, 24)
	ok(r == "mapa" and aqui("santa_marina", 1, 13), "del Cerro de Reyes se sale al este a Santa Marina (%s, %s)" % [r, donde()])
	r = await ir_a(0, 13)
	ok(r == "mapa" and aqui("valdepasillas", 40, 24), "y de Santa Marina se vuelve al Cerro de Reyes (%s, %s)" % [r, donde()])
	ok(camino(27, 29) == null and M.letra(27, 28) == "v", "la carretera de Olivenza está cortada con vallas hasta la etapa siguiente")

	# 3. Las cuatro casas.
	var casas := {"churreria": [Vector2i(33, 19), Vector2i(3, 3), "La Loli:"], "cerro_casa": [Vector2i(7, 23), Vector2i(6, 2), "La Chelo:"], "pena_blanquinegra": [Vector2i(4, 16), Vector2i(5, 2), "Presidente:"], "valdepasillas_bloque": [Vector2i(16, 6), Vector2i(6, 3), "Tía Remedios:"]}
	for c in casas:
		var puerta: Vector2i = casas[c][0]
		var quien: Vector2i = casas[c][1]
		r = await ir_a(puerta.x, puerta.y)
		var bien: bool = r == "mapa" and aqui(c)
		marca = vistos.size()
		bien = bien and await hablar_con(quien.x, quien.y) and dicho(str(casas[c][2]), marca)
		if c == "pena_blanquinegra":
			await foto("badajoz_grande3_3_pena")
		r = await ir_a(5, 8)
		bien = bien and r == "mapa" and aqui("valdepasillas", puerta.x, puerta.y + 1)
		ok(bien, "«%s» se entra, dentro hay con quien hablar y se sale a su puerta (%s)" % [str(Datos.mapa(c).get("nombre", c)), donde()])

	# 4. El parque.
	r = await ir_a(30, 7)
	ok(r == "llega" and M.letra(25, 5) == "y" and M.letra(34, 4) == "~", "se llega andando al parque: césped alto y estanque (%s)" % donde())
	await foto("badajoz_grande3_4_parque")
	var zona: Array = Datos.encuentros.get("valdepasillas_parque", [])
	var ids: Array = []
	var nivel_max := 0
	for z in zona:
		ids.append(z["id"])
		nivel_max = max(nivel_max, int(z["nivel_max"]))
		if not Datos.alimanas.has(z["id"]):
			ids.append("¿" + str(z["id"]) + "?")
	ok(str(M.mapa.get("encuentros", {}).get("y", "")) == "valdepasillas_parque" and ids == ["gazapin", "pinchurro", "crotora", "rayon", "hozon"] and nivel_max <= 6, "en el césped alto saltan gazapos, erizos y cigüeñas, y de noche jabalíes, todos de nivel bajo (%s, hasta %d)" % [str(ids), nivel_max])
	# Un encuentro de verdad en el césped.
	M.sin_encuentros = 0
	var salto := false
	for vuelta in 60:
		for d in ["izquierda", "izquierda", "izquierda", "derecha", "derecha", "derecha"]:
			if arriba() != null:
				break
			if vuelta == 0 and d == "izquierda" and M.jx > 28:
				pass
			M.paso(d)
			for i in 30:
				await cuadros(1)
				if not M.moviendo:
					break
		if arriba() != null:
			salto = true
			break
		if vuelta == 0:
			M.cargar_mapa("valdepasillas", 28, 5, "izquierda")
			await cuadros(2)
	ok(salto, "andando por el césped alto del parque salta una alimaña")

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
	ok(retos == 0, "en Valdepasillas ninguna persona reta ni pelea (%d)" % retos)
	ok(fuertes == 0, "la gente habla en castúo ligero, sin las formas fuertes")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
