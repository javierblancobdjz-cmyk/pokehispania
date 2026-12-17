extends Node
## LA BARRACA DEL TÍO SATURIO (D-POKEHISPANIA-FERIA-SATURIO). No toca el servidor: contesta un servidor de mentira con sus mismas reglas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/feria.gd --guardado=<copia> [--cap=<carpeta>] (con ventana, fotos)
const Feria = preload("res://codigo/feria.gd")
const Minijuegos = preload("res://codigo/minijuegos.gd")
var P
var M
var F
var fallos := 0
var llamadas: Array = []
var modo := "ok"
var marcas := {"puente": [["Encina", 31, 21], ["Jara", 12, 5]], "cerezas": [["Jara", 40, 3]]}
func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c: fallos += 1
func cuadros(n: int) -> void:
	for i in n: await get_tree().process_frame
func foto(n: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless": return
	await cuadros(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join("feria_" + n + ".png"))
func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()
func tabla(j: String, yo: String) -> Dictionary:
	var l: Array = marcas.get(j, []).duplicate()
	l.sort_custom(func(a, b): return a[1] > b[1])
	var top: Array = []
	var mia = null
	for i in l.size():
		var f := {"puesto": i + 1, "nombre": l[i][0], "mejor": l[i][1], "partidas": l[i][2], "media": l[i][1]}
		top.append(f)
		if l[i][0] == yo: mia = f
	return {"estado": "ok", "juego": j, "top": top, "yo": mia, "total": l.size()}
func servidor(f: String, c: Dictionary) -> Variant:
	llamadas.append([f, c])
	await get_tree().process_frame
	if modo == "corte": return null
	match f:
		"pkh_feria_marca":
			if modo != "ok":
				var e := modo
				if modo == "espera": modo = "ok"
				return {"estado": e}
			if not marcas.has(c["p_juego"]): marcas[c["p_juego"]] = []
			var mio: Array = marcas[c["p_juego"]].filter(func(x): return x[0] == c["p_nombre"])
			if mio.is_empty(): marcas[c["p_juego"]].append([c["p_nombre"], c["p_puntos"], 1])
			else:
				mio[0][1] = maxi(mio[0][1], c["p_puntos"])
				mio[0][2] += 1
			var r := tabla(c["p_juego"], c["p_nombre"])
			r["record"] = true
			return JSON.parse_string(JSON.stringify(r))  # los números llegan con decimales, como de verdad
		"pkh_feria_ranking": return JSON.parse_string(JSON.stringify(tabla(c["p_juego"], c["p_nombre"])))
		"pkh_feria_medallero": return JSON.parse_string('[{"nombre":"Encina","oro":1,"plata":0,"bronce":0,"puntos":10,"juegos":1},{"nombre":"Jara","oro":1,"plata":0,"bronce":1,"puntos":18,"juegos":2}]')
		"pkh_feria_stats":
			var js := {}
			for j in marcas:
				var y = tabla(j, c["p_nombre"])["yo"]
				if y != null: js[j] = {"mejor": y["mejor"], "media": y["media"], "partidas": y["partidas"], "segundos": 60, "puesto": y["puesto"], "de": marcas[j].size()}
			if js.is_empty(): return {"estado": "nadie"}
			return JSON.parse_string(JSON.stringify({"estado": "ok", "nombre": c["p_nombre"], "juegos": js, "total": {"partidas": 9, "segundos": 300, "medallas": 2, "juegos": js.size()}, "ultimas": [{"juego": "puente", "puntos": 12, "cuando": ""}], "general": 2}))
	return null
func zona(a: Array) -> Rect2:
	for z in F.zonas:
		if z["a"] == a: return z["r"]
	return Rect2()
func tocar(p: Vector2) -> void:
	F.dedo_baja(p)
	F.dedo_sube(p)
## Un toque como los del móvil: entra por la ventana y pasa por _input.
func toque_real(p: Vector2) -> void:
	var q: Vector2 = F.get_global_transform_with_canvas() * Vector2(F.ox + p.x * F.S, p.y * F.S)
	for b in [true, false]:
		var e := InputEventScreenTouch.new()
		e.index = 0
		e.pressed = b
		e.position = q
		get_viewport().push_input(e, true)
		await cuadros(2)
func pasa(seg: float) -> void:
	for i in int(seg / 0.02):
		if F.vista == "juego" and F.estado == "jugando": F.avanzar(0.02)
func fin_listo() -> void:
	F.avanzar(0.5)
	await cuadros(6)
func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros(6)
	M = P.mundo
	M.sin_encuentros = 99999
	Partida.datos.erase("feria")
	Partida.datos.erase("nube")
	# 1. Está en las seis plazas, con su carromato, y se llega a hablarle.
	for f in Feria.FERIA:
		var gente: Array = Datos.mapa(f["mapa"])["objetos"].filter(func(o): return str(o.get("guion", "")) == "feria")
		var s: Dictionary = gente[0] if gente.size() == 1 else {}
		var hueco := Vector2i(-1, -1)
		if not s.is_empty():
			M.cargar_mapa(f["mapa"], int(s["x"]), int(s["y"]) + 1, "arriba")
			for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
				if M.transitable(int(s["x"]) + d.x, int(s["y"]) + d.y): hueco = d; break
		ok(hueco.x > -1 or hueco.y > -1 and hueco != Vector2i(-1, -1), "%s: el tío Saturio está en la plaza y se le puede hablar" % f["ciudad"])
		if not s.is_empty():
			M.cargar_mapa(f["mapa"], int(s["x"]) + hueco.x, int(s["y"]) + hueco.y, {Vector2i(0, 1): "arriba", Vector2i(1, 0): "izquierda", Vector2i(-1, 0): "derecha", Vector2i(0, -1): "abajo"}[hueco])
			await cuadros(12)
			await foto("plaza_" + f["mapa"])
			P.pulsar("aceptar")
			await cuadros(3)
			F = P.pila.back() if not P.pila.is_empty() else null
			var bien: bool = F != null and F.has_method("jugar_a") and F.ciudad == f["mapa"]
			ok(bien, "  al hablarle se abre la Barraca")
			if bien:
				F.manual = true
				var abiertos: Array = F.zonas.filter(func(z): return z["a"][0] == "jugar")
				ok(abiertos.size() == 1 and abiertos[0]["a"][1] == f["id"] and F.zonas.filter(func(z): return z["a"][0] == "ranking").size() == 6, "  solo se juega «%s» y se ven las seis pizarras" % f["nom"])
				if f["id"] == "puente":
					await foto("barraca")
					F.bajar(9999)
					await foto("barraca_abajo")
				tocar(zona(["salir"]).get_center()) if f["id"] != "puente" else F.entrada("cancelar")
				await cuadros(3)
				ok(P.pila.is_empty(), "  y se cierra")
	# 2. Sin cuenta: se juega y se dice cómo salir en la pizarra.
	var perras := Partida.cuantos("perras") if Partida.has_method("cuantos") else int(Partida.datos["objetos"].get("perras", 0))
	F = Feria.montar(P, "badajoz", false, 7)
	F.manual = true
	await cuadros(2)
	await toque_real(zona(["jugar", "puente"]).get_center())
	ok(F.vista == "juego" and F.id == "puente" and F.estado == "jugando", "con un toque de pantalla de verdad se empieza a jugar")
	for i in 16:
		var top: Dictionary = F.g["pila"].back()
		F.g["mov"]["x"] = top["x"] + (2.0 if i % 4 != 3 else 12.0)
		pasa(0.3)
		F.g["mov"]["x"] = top["x"] + (2.0 if i % 4 != 3 else 12.0)
		F.soltar()
	ok(F.g["pts"] == 16 and is_equal_approx(F.g["pila"].back()["w"], 140.0 - 4 * 12.0), "puente: 16 tramos; casi perfecto se queda entero, lo demás se recorta (%s)" % F.g["pila"].back()["w"])
	await foto("puente")
	F.g["mov"]["x"] = -500.0
	F.soltar()
	ok(F.estado == "fin" and F.fin["nota"] == Feria.SUBE and F.fin["record"], "si no pisa nada, se acaba; sin cuenta: «%s»" % F.fin["nota"])
	await fin_listo()
	await foto("fin_sin_cuenta")
	ok(Feria.mio("puente")["mejor"] == 16 and Partida.datos["feria"]["pendientes"].size() == 1, "la marca se queda en la partida, para mandarla luego")
	Partida.guardar()
	Partida.cargar()
	ok(Feria.mio("puente")["mejor"] == 16 and Partida.datos["feria"]["pendientes"].size() == 1, "y se guarda y se vuelve a cargar")
	F.ir("stats", "")
	await cuadros(4)
	await foto("mias_sin_cuenta")
	# 3. Con cuenta: la marca pendiente se manda al abrir; puesto, a quién se tiene delante y sin conexión.
	Partida.args["nube"] = "1"
	Nube.simulado = servidor
	Partida.datos["nube"] = {"nombre": "Prueba", "pin": "0000"}
	F.salir()
	await cuadros(3)
	F = Feria.montar(P, "badajoz", false, 7)
	F.manual = true
	await cuadros(12)
	ok(Partida.datos["feria"]["pendientes"].is_empty() and marcas["puente"].size() == 3 and F.mejor_de("puente")["puesto"] == 2, "al abrir con cuenta se manda lo pendiente: puesto %d de %d" % [F.mejor_de("puente")["puesto"], F.mejor_de("puente")["de"]])
	await foto("barraca_con_puesto")
	F.jugar_a("puente")
	for i in 20:
		F.g["mov"]["x"] = F.g["pila"].back()["x"]
		pasa(0.3)
		F.g["mov"]["x"] = F.g["pila"].back()["x"]
		F.soltar()
	F.dejar()
	await fin_listo()
	ok(F.fin["puesto"] == 2 and F.fin["de"] == 3 and F.fin["falta"] == "Te faltan 12 para pasar a Encina.", "«Salir» con puntos cuenta: puesto %d de %d. %s" % [F.fin["puesto"], F.fin["de"], F.fin["falta"]])
	await foto("fin_puesto")
	for caso in [["corte", "Sin conexión: la apunto en cuanto vuelva.", 1], ["rara", "Esta marca no vale para la pizarra.", 0], ["cupo", "Por hoy no caben más en la pizarra.", 1]]:
		Partida.datos["feria"]["pendientes"] = []
		modo = caso[0]
		F.jugar_a("puente")
		pasa(4.0)
		F.g["pts"] = 5
		F.acabar()
		await fin_listo()
		ok(F.fin["nota"] == caso[1] and Partida.datos["feria"]["pendientes"].size() == caso[2], "%s: «%s», quedan %d por mandar" % [caso[0], F.fin["nota"], Partida.datos["feria"]["pendientes"].size()])
	modo = "ok"
	Nube.feria_mandar()
	await cuadros(8)
	ok(Partida.datos["feria"]["pendientes"].is_empty(), "al volver la conexión se manda")
	var antes := llamadas.size()
	F.jugar_a("puente")
	F.g["pts"] = 3
	F.acabar()
	await fin_listo()
	ok(Partida.datos["feria"]["pendientes"].is_empty() and not llamadas.slice(antes).any(func(l): return l[0] == "pkh_feria_marca"), "menos de 3 segundos no se manda: «%s»" % F.fin["nota"])
	# 4. Pizarras.
	F.ir("ranking", "puente")
	await cuadros(5)
	ok(F.zonas.any(func(z): return z["a"] == ["stats", "Encina"]), "en el ranking, tocar un nombre abre sus estadísticas")
	await foto("ranking")
	tocar(zona(["stats", "Encina"]).get_center())
	await cuadros(5)
	ok(F.vista == "stats" and F.quien == "Encina" and F.datos["estado"] == "ok", "estadísticas de Encina")
	await foto("stats_otra")
	F.ir("stats", "Prueba")
	await cuadros(5)
	await foto("stats_mias")
	F.ir("medallero")
	await cuadros(5)
	ok(F.zonas.size() == 3, "medallero general con sus dos filas")
	await foto("medallero")
	modo = "corte"
	F.ir("ranking", "cerezas")
	await cuadros(5)
	ok(F.datos == {}, "sin conexión, se dice y no se rompe")
	modo = "ok"
	F.entrada("cancelar")
	ok(F.vista == "barraca", "con «atrás» se vuelve a la Barraca")
	F.salir()
	await cuadros(2)
	# 5. El creador los abre todos, pero fuera de su ciudad no cuentan.
	F = Feria.montar(P, "casa", true, 11)
	F.manual = true
	await cuadros(3)
	ok(F.zonas.filter(func(z): return z["a"][0] == "jugar").size() == 6, "desde el laboratorio, los seis")
	antes = llamadas.size()
	# teselas
	F.jugar_a("teselas")
	for r in 4:
		pasa(0.02)
		for i in 400:
			if F.g["fase"] == "turno": break
			F.avanzar(0.02)
		if r == 2: await foto("teselas")
		for c in F.g["sec"].duplicate():
			var p := Vector2(45.0 + 45.0 + (int(c) % 3) * 90.0, F.H / 2.0 - 115.0 + 45.0 + floorf(int(c) / 3.0) * 90.0)
			if F._celda(p) != int(c): ok(false, "celda %d" % c)
			tocar(p)
	ok(F.g["pts"] == 4 and F.g["fase"] == "bien", "teselas: cuatro rondas repetidas bien")
	for i in 400:
		if F.g["fase"] == "turno": break
		F.avanzar(0.02)
	F.tesela((int(F.g["sec"][0]) + 1) % 9)
	pasa(1.5)
	ok(F.estado == "fin" and F.fin["nota"].begins_with("De prueba") and F.fin["puntos"] == 4, "al fallar se acaba; de prueba: «%s»" % F.fin["nota"])
	# cigüeña
	F.jugar_a("ciguena")
	for i in 3000:
		if F.estado != "jugando" or F.g["t"] > 25.0: break
		var x: float = F.g["x"]
		for c in F.g["cosas"]:
			if not c["mala"] and c["y"] > 100.0: x = c["x"]; break
		F.dedo_mueve(Vector2(x, 400)) if F._baja != null else F.dedo_baja(Vector2(x, 400))
		F.avanzar(0.02)
		if i == 500: await foto("ciguena")
	ok(F.g["pts"] >= 8, "cigüeña: %d ramitas con el dedo, %d vidas" % [F.g["pts"], F.g["vidas"]])
	F._baja = null
	F.g["vidas"] = 1
	F.g["cosas"] = [{"x": F.g["x"], "y": F.H - 145.0, "mala": true, "r": 0.0, "fuera": false}]
	F.avanzar(0.02)
	ok(F.estado == "fin", "y a la tercera bolsa se acaba")
	# escudero
	F.jugar_a("escudero")
	var rojas := 0
	var v := {"arriba": Vector2(0, -60), "abajo": Vector2(0, 60), "izq": Vector2(-60, 0), "der": Vector2(60, 0)}
	F.avanzar(0.02)
	for i in 60:
		var d: Vector2 = v[F.g["fl"]]
		if F.g["trampa"]:
			rojas += 1
			d = -d
			if rojas == 1: await foto("escudero_roja")
		if i == 3: await foto("escudero")
		F.dedo_baja(Vector2(180, 300))
		F.dedo_mueve(Vector2(180, 300) + d)
		F.dedo_sube(Vector2(180, 300) + d)
	ok(F.g["pts"] == 60 and rojas > 3 and F.g["vidas"] == 3, "escudero: 60 seguidas, %d rojas al revés" % rojas)
	pasa(4.0)
	ok(F.estado == "fin", "si se acaba la barra tres veces, fin")
	# patitos
	F.jugar_a("patitos")
	for n in 5:
		for i in 400:
			if F.g["fase"] == "ang" and absf(F.g["a"] - 0.3) < 0.03: break
			F.avanzar(0.02)
		tocar(Vector2(180, 300))
		for i in 400:
			if F.g["f"] > 0.95: break
			F.avanzar(0.02)
		tocar(Vector2(180, 300))
		pasa(1.0)
		if n == 1: await foto("patitos")
		for i in 900:
			if F.estado != "jugando" or F.g["fase"] == "ang": break
			F.avanzar(0.02)
	ok(F.estado == "fin" and F.fin["puntos"] > 45 and F.fin["puntos"] <= 80, "patitos: cinco piedras, %d saltos" % F.fin["puntos"])
	# cerezas
	F.jugar_a("cerezas")
	F.g["cosas"] = []
	for i in 3: F.g["cosas"].append({"x": 100.0 + i * 70.0, "y": 300.0, "vx": 0.0, "vy": -50.0, "par": i == 1, "avispa": false, "rot": 0.0, "fuera": false})
	F.dedo_baja(Vector2(40, 300))
	for i in 7: F.dedo_mueve(Vector2(40 + i * 45, 300))
	ok(F.g["pts"] == 4 + 2 + 1 or F.g["pts"] == 4 + 2 or F.g["pts"] >= 6, "cerezas: tres de un trazo, con racimo (%d)" % F.g["pts"])
	await foto("cerezas_racimo")
	F.dedo_sube(Vector2(310, 300))
	ok(F.g["combo"] == 0 and F.estado == "jugando", "al levantar el dedo se acaba el racimo")
	F.g["cosas"] = [{"x": 180.0, "y": 300.0, "vx": 0.0, "vy": 0.0, "par": false, "avispa": true, "rot": 0.0, "fuera": false}]
	F.dedo_baja(Vector2(100, 300))
	F.dedo_mueve(Vector2(260, 300))
	F.dedo_sube(Vector2(260, 300))
	ok(F.g["vidas"] == 2, "cortar una avispa quita vida")
	pasa(2.2)
	await foto("cerezas")
	pasa(30.0)
	ok(F.estado == "fin", "y las cerezas que caen, también: sin cortar se acaba en %.0f s" % F.g["t"])
	ok(not llamadas.slice(antes).any(func(l): return l[0] == "pkh_feria_marca") and Feria.mio("teselas")["partidas"] == 0, "nada de esto se manda ni se guarda")
	ok(Minijuegos.record("tajo") == 0 and int(Partida.datos["objetos"].get("perras", 0)) == perras, "ni perras ni récords de los otros minijuegos")
	await fin_listo()
	F.accion(["barraca"])
	F.salir()
	await cuadros(3)
	ok(P.pila.is_empty(), "se cierra y se vuelve al mapa")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
