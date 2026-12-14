extends Node
## Prueba de Badajoz grande, etapa 2 (plano v8 de Javier, 14-12): Santa Marina, La Alimaña Inglesa y las torres de pisos.
##  1. del casco se baja por la calle San Juan a Santa Marina, y del Paseo Fluvial por la avenida de Santa Marina;
##  2. La Alimaña Inglesa: cinco plantas que se suben y se bajan; en la baja se venden redes y en la primera, botica;
##  3. las dos torres de pisos se entran: portal, ascensor y un vecino en cada piso;
##  4. la Fermina está en la plaza; en el casco, la Juani manda allí a quien no tiene zapatillas;
##  5. no hay combates.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_grande2.gd --guardado=<copia de la partida de humo>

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
	var mapas := ["santa_marina", "alimana_inglesa", "alimana_inglesa_1", "alimana_inglesa_2", "alimana_inglesa_3", "alimana_inglesa_azotea", "torre1_portal", "torre1_piso1", "torre1_piso2", "torre2_portal", "torre2_piso1", "torre2_piso2"]
	var estan := true
	for mp in mapas:
		if Datos.mapa(mp).is_empty() or str(Datos.mapa(mp).get("region", "")) != "badajoz":
			estan = false
	ok(estan, "existen los doce mapas de Santa Marina, todos de Badajoz")

	# 1. Del casco, por la calle San Juan. La Juani avisa a quien no tiene zapatillas.
	Partida.datos["objetos"].erase("zapatillas")
	Partida.datos["banderas"].erase("zapatillas_regaladas")
	Partida.datos["corriendo"] = false
	M.cargar_mapa("badajoz", 19, 24, "arriba")
	await cuadros(3)
	var marca := vistos.size()
	ok(await hablar_con(19, 22) and dicho("Baja por la calle San Juan", marca) and dicho("La Alimaña Inglesa", marca), "en el casco, la Juani manda a por las zapatillas a Santa Marina")
	var r: String = await ir_a(19, 29)
	ok(r == "mapa" and aqui("santa_marina") and M.jx >= 30 and M.jx <= 32 and M.jy == 1, "calle San Juan abajo se sale andando a Santa Marina (%s, %s)" % [r, donde()])
	await foto("badajoz_grande2_1_san_juan")
	marca = vistos.size()
	r = await ir_a(27, 13)
	r = await ir_a(19, 13)  # por la avenida, por delante de la plaza
	for i in 60:
		await cuadros(2)
		await pasar_textos()
		if not M.bloqueado and P.pila.is_empty():
			break
	ok(dicho("Me he comprado estas zapatillas y me quedan chicas", marca) and Partida.cuantos("zapatillas") == 1, "al pasar por la avenida, la Fermina llama desde la plaza y regala las zapatillas")
	Partida.datos["corriendo"] = true
	r = await ir_a(20, 9)
	ok(r == "llega" and M.letra(20, 7) == "P" and M.letra(16, 9) == "F", "se llega a la plaza de La Alimaña Inglesa, con su fuente (%s, %s)" % [r, donde()])
	await foto("badajoz_grande2_2_plaza")

	# 2. La Alimaña Inglesa, planta a planta.
	r = await ir_a(20, 7)
	ok(r == "mapa" and aqui("alimana_inglesa"), "La Alimaña Inglesa se entra (%s, %s)" % [r, donde()])
	await foto("badajoz_grande2_3_planta_baja")
	marca = vistos.size()
	ok(await hablar_con(8, 7) and dicho("Planta baja, redes", marca) and dicho("la azotea", marca), "la de información dice qué hay en cada planta")
	ok(Datos.tienda.get("surtido_alimana_redes", []) == ["red", "red_fina"] and Datos.tienda.get("surtido_alimana_botica", []) == ["unguento", "caldo"], "la planta baja vende redes y la primera, ungüentos y caldos")
	var plantas := ["alimana_inglesa", "alimana_inglesa_1", "alimana_inglesa_2", "alimana_inglesa_3", "alimana_inglesa_azotea"]
	r = await ir_a(10, 1)
	ok(r == "mapa" and aqui("alimana_inglesa_1", 1, 2), "por la escalera se sube a la primera planta (%s, %s)" % [r, donde()])
	# Comprar un ungüento en la botica: la lista solo trae ungüento, caldo y «Nada más».
	Partida.datos["objetos"]["perras"] = 50
	var antes: int = Partida.cuantos("unguento")
	await ir_a(5, 5)
	M.dir = "arriba"
	P.pulsar("aceptar")
	await cuadros(3)
	var comprado := false
	var lista: Array = []
	for i in 200:
		var t = arriba()
		if t == null and not M.bloqueado:
			break
		if t is Dialogo:
			if not (t.opciones as Array).is_empty():
				lista = t.opciones
				if comprado:
					P.pulsar("abajo")
					await cuadros(2)
					P.pulsar("abajo")
					await cuadros(2)
				comprado = true
			P.pulsar("aceptar")
		await cuadros(2)
	ok(lista.size() == 3 and str(lista[0]).begins_with("Ungüento") and str(lista[1]).begins_with("Caldo"), "la boticaria solo ofrece ungüento y caldo (%s)" % str(lista))
	ok(Partida.cuantos("unguento") == antes + 1 and Partida.cuantos("perras") == 42, "se compra un ungüento por 8 perras (ungüentos %d → %d, perras %d)" % [antes, Partida.cuantos("unguento"), Partida.cuantos("perras")])
	var subidas := true
	for i in [2, 3, 4]:
		r = await ir_a(10, 1)
		if not (r == "mapa" and aqui(plantas[i], 1, 2)):
			subidas = false
			print("       no se sube a %s (%s, %s)" % [plantas[i], r, donde()])
	ok(subidas and aqui("alimana_inglesa_azotea"), "y planta a planta se sube hasta la azotea (%s)" % donde())
	await foto("badajoz_grande2_4_azotea")
	marca = vistos.size()
	await ir_a(5, 2)  # sin pisar la escalera de bajar
	await ir_a(5, 1)
	M.dir = "arriba"
	P.pulsar("aceptar")
	await cuadros(3)
	await pasar_textos()
	ok(dicho("el Real, el de la Universidad, el de Palmas y el de la Autonomía", marca) and dicho("El Vivero y la avenida de Elvas", marca), "desde la azotea se ven los cuatro puentes, de oeste a este")
	var bajadas := true
	for i in [3, 2, 1, 0]:
		r = await ir_a(1, 1)
		if not (r == "mapa" and aqui(plantas[i], 10, 2)):
			bajadas = false
			print("       no se baja a %s (%s, %s)" % [plantas[i], r, donde()])
	ok(bajadas and aqui("alimana_inglesa", 10, 2), "y se baja planta a planta hasta la baja (%s)" % donde())
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("santa_marina", 20, 8), "se sale a la plaza (%s, %s)" % [r, donde()])

	# 3. Las dos torres.
	for n in [1, 2]:
		var puerta := Vector2i(7, 21) if n == 1 else Vector2i(18, 21)
		r = await ir_a(puerta.x, puerta.y)
		var bien: bool = r == "mapa" and aqui("torre%d_portal" % n)
		r = await ir_a(10, 1)
		bien = bien and r == "mapa" and aqui("torre%d_piso1" % n, 1, 2)
		var gente := 0
		for o in M.mapa.get("objetos", []):
			if str(o.get("tipo", "")) == "npc":
				gente += 1
		r = await ir_a(10, 1)
		bien = bien and r == "mapa" and aqui("torre%d_piso2" % n, 1, 2)
		for o in M.mapa.get("objetos", []):
			if str(o.get("tipo", "")) == "npc":
				gente += 1
		if n == 1:
			await foto("badajoz_grande2_5_piso")
		r = await ir_a(1, 1)
		bien = bien and r == "mapa" and aqui("torre%d_piso1" % n, 10, 2)
		r = await ir_a(1, 1)
		bien = bien and r == "mapa" and aqui("torre%d_portal" % n, 10, 2)
		r = await ir_a(5, 8)
		bien = bien and r == "mapa" and aqui("santa_marina", puerta.x, puerta.y + 1)
		ok(bien and gente == 2, "la torre %d se entra: portal, ascensor al primero y al segundo, un vecino en cada piso, y se vuelve a la calle (%s, %d vecinos)" % [n, donde(), gente])
	await foto("badajoz_grande2_6_torres")

	r = await ir_a(9, 0)
	ok(r == "mapa" and aqui("paseo_oeste") and M.jx >= 27 and M.jx <= 29 and M.jy == 20, "avenida de Santa Marina arriba se sale al Paseo Fluvial, junto al Puente de la Universidad (%s, %s)" % [r, donde()])
	r = await ir_a(28, 21)
	ok(r == "mapa" and aqui("santa_marina") and M.jx >= 8 and M.jx <= 10 and M.jy == 1, "y se vuelve (%s, %s)" % [r, donde()])
	r = await ir_a(31, 0)
	ok(r == "mapa" and aqui("badajoz") and M.jx >= 18 and M.jx <= 20 and M.jy == 28, "y por la calle San Juan arriba, al casco (%s, %s)" % [r, donde()])

	var retos := 0
	var fuertes := 0
	for mp in mapas:
		for o in Datos.mapa(mp).get("objetos", []):
			if str(o.get("guion", "")) == "combate":
				retos += 1
			for campo in ["texto", "texto_despues"]:
				for linea in o.get(campo, []):
					for mal in [" pa ", " mu ", " er ", " naide", " asina", " dicin"]:
						if (" " + str(linea).to_lower() + " ").contains(mal):
							fuertes += 1
	ok(retos == 0, "en Santa Marina no hay combates (%d)" % retos)
	ok(fuertes == 0, "la gente habla en castúo ligero, sin las formas fuertes")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
