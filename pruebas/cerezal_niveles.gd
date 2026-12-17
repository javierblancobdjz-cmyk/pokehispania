extends Node
## LABERINTO DE LOS CEREZOS POR NIVELES (D-POKEHISPANIA-LABERINTO-NIVELES, 16-12). Uso: godot --headless --path . --
## --prueba=res://pruebas/cerezal_niveles.gd --guardado=<copia> [--cap=<carpeta>]  (con ventana, fotos)
const Cerezal = preload("res://codigo/cerezal.gd")
const Combate = preload("res://codigo/combate.gd")
var P
var M
var fallos := 0
func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c: fallos += 1
func cuadros(n: int) -> void:
	for i in n: await get_tree().process_frame
func foto(n: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless": return
	await cuadros(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(n + ".png"))
func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()
## Casillas a las que se llega andando (las cosas del mapa tapan, salvo las que se quitan).
func alcance(m: Dictionary, de: Vector2i) -> Dictionary:
	var tapan := {}
	for o in m["objetos"]:
		if not o.has("si_bandera") and str(o.get("tipo", "")) != "recoger": tapan[Vector2i(int(o["x"]), int(o["y"]))] = true
	var r := {de: 0}
	var cola: Array = [de]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + d
			if q.y < 0 or q.y >= m["filas"].size() or q.x < 0 or q.x >= str(m["filas"][0]).length() or r.has(q) or tapan.has(q): continue
			if Datos.casillas.get(str(m["filas"][q.y])[q.x], {}).get("solido", false): continue
			r[q] = int(r[p]) + 1
			cola.append(q)
	return r
func dialogos(tope: int = 600) -> String:
	var dicho := ""
	for i in tope:
		if P.pila.is_empty():
			await cuadros(2)
			if P.pila.is_empty() and not M.bloqueado: break
			continue
		var d = P.pila.back()
		if d.has_method("cuerpo"):
			dicho += " " + str(d.paginas)
			if d.opciones.size() > 0 and d._ultima(): return dicho
		P.pulsar("aceptar")
		await cuadros(2)
	return dicho
func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros(6)
	M = P.mundo
	M.sin_encuentros = 99999
	# 1. Los cuatro de antes, encadenados desde Cabezuela, cada vez más largos.
	var antes := 0
	var de := "cabezuela"
	for n in range(1, 6):
		var id := "laberinto_cerezos_%d" % n if n < 5 else "laberinto_cerezos"
		var entra: Array = Datos.mapa(de)["salidas"].filter(func(s): return str(s["a"]) == id)
		var vuelve: Array = Datos.mapa(id)["salidas"].filter(func(s): return str(s["a"]) == de)
		ok(entra.size() == 3 and vuelve.size() == 3, "del %s se pasa al nivel %d, y de vuelta, por salidas de tres" % [de, n])
		if n < 5:
			var m: Dictionary = Datos.mapa(id)
			var a := alcance(m, Vector2i(int(entra[1]["ax"]), int(entra[1]["ay"])))
			var fin: Dictionary = m["salidas"].filter(func(s): return str(s["a"]).begins_with("laberinto") and int(s["x"]) > 5)[1]
			var largo := int(a.get(Vector2i(int(fin["x"]), int(fin["y"])), -1))
			var gente: Array = m["objetos"].filter(func(o): return str(o.get("guion", "")) == "combate")
			var panal: Array = m["objetos"].filter(func(o): return str(o.get("tipo", "")) == "recoger" and str(o.get("objeto_mision", "")) == "panal")
			ok(largo > antes and gente.size() == 2 + n / 2 and panal.size() == 1, "nivel %d: se cruza en %d pasos, %d escondidos y un panal" % [n, largo, gente.size()])
			var bajo := gente.all(func(o): return Cerezal.COPA == str(m["filas"][int(o["y"])])[int(o["x"])])
			var llega := gente.all(func(o): return [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)].any(func(d): return a.has(Vector2i(int(o["x"]), int(o["y"])) + d)))
			ok(bajo and llega, "  los escondidos, debajo de una copa y a mano")
			antes = largo
		de = id
	ok(not Datos.mapa("laberinto_cerezos")["objetos"].any(func(o): return str(o.get("objeto_mision", "")) == "panal"), "en el nivel 5 ya no hay panales")
	# 2. Los sin fin: del 6 al 60, con entrada, salida, gente a mano y siempre iguales.
	var mal: Array = []
	var lento := 0
	for n in range(6, 101):
		var t0 := Time.get_ticks_msec()
		var m: Dictionary = Cerezal.genera(n)
		lento = maxi(lento, Time.get_ticks_msec() - t0)
		var fila: int = Cerezal.medidas(n)["fila"]
		var W := str(m["filas"][0]).length()
		var a := alcance(m, Vector2i(1, fila))
		if not a.has(Vector2i(W - 1, fila)): mal.append("%d: no se llega a la salida" % n)
		for y in m["filas"].size():
			for x in W:
				if not Datos.casillas.get(str(m["filas"][y])[x], {}).get("solido", false) and not a.has(Vector2i(x, y)) and not m["objetos"].any(func(o): return int(o["x"]) == x and int(o["y"]) == y):
					mal.append("%d: rincón cerrado en %d,%d" % [n, x, y])
		var esc: Array = m["objetos"].filter(func(o): return str(o.get("guion", "")) == "combate")
		if esc.size() != mini(12, 2 + n / 2): mal.append("%d: %d escondidos" % [n, esc.size()])
		for o in esc:
			if int(o["nivel"]) != mini(70, 12 + 2 * n) or not Datos.alimanas.has(o["especie"]) or Arte.textura(str(o["sprite"])) == null: mal.append("%d: %s" % [n, o["id"]])
		if Cerezal.es_claro(n) != m.has("claro"): mal.append("%d: claro" % n)
		if str(m["filas"]) != str(Cerezal.genera(n)["filas"]): mal.append("%d: no sale igual dos veces" % n)
		for s in m["salidas"]:
			var b: Dictionary = Datos.mapa(str(s["a"]))
			if Datos.casillas.get(str(b["filas"][int(s["ay"])])[int(s["ax"])], {"solido": true}).get("solido", false): mal.append("%d: la salida a %s cae en %d,%d, que no se pisa" % [n, s["a"], s["ax"], s["ay"]])
	ok(mal.is_empty(), "niveles 6 a 100 bien (el más lento, %d ms) %s" % [lento, str(mal.slice(0, 6))])
	ok(int(Cerezal.genera(6)["camino"]) > 44 and int(Cerezal.genera(20)["camino"]) > int(Cerezal.genera(6)["camino"]), "y cada vez más largos: %d celdas el 6, %d el 20, %d el 40" % [Cerezal.genera(6)["camino"], Cerezal.genera(20)["camino"], Cerezal.genera(40)["camino"]])
	# 3. Quien recorre los mapas no se queda dando vueltas.
	Partida.datos["mapa"] = "cerezal_12"
	ok(Misiones._mapas_desde("cerezal_12").any(func(p): return p[0] == "badajoz" and p[1] == "cerezal_11") and not Misiones._mapas_desde("badajoz").any(func(p): return str(p[0]).begins_with("cerezal_")), "la guía sale hacia atrás y nunca entra en los sin fin")
	# 4. El tío Cereceño abre la vereda (a quien ya había ganado a Farolona, también).
	for b in ["vereda_sin_fin", "cereceno_llega"]: Partida.datos["banderas"].erase(b)
	for k in ["max", "actual", "claro"]: Partida.datos.erase("nivel_cerezal_" + k)
	Partida.poner_bandera("vencido_vieja_cerezo")
	M.cargar_mapa("laberinto_cerezos", 25, 20, "arriba")
	await cuadros(3)
	ok(M.objeto_en(25, 19) != null and not M.transitable(21, 22), "quien ya ganó a Farolona encuentra al tío Cereceño, y la vereda cerrada")
	P.pulsar("aceptar")
	await cuadros(3)
	var t := await dialogos()
	ok(t.contains("¡que has llegado al Cerezo Abuelo!") and t.contains("este cerezal no se acaba nunca") and t.contains("a ver hasta dónde llegas") and t.contains("vereda sin fin"), "dice lo suyo y se abre la vereda")
	ok(range(21, 33).all(func(y): return [20, 21, 22].all(func(x): return M.transitable(x, y))) and M.mira_a == null and not M.bloqueado, "se pasa, a lo ancho de tres, del claro al borde de abajo")
	await foto("niv_vereda")
	# 5. Se entra andando en el 6: banda, récord y guardado.
	M.cargar_mapa("laberinto_cerezos", 21, 31, "abajo")
	M.jy = 32
	await M._al_llegar()
	ok(M.mapa_id == "cerezal_6" and int(Partida.datos["nivel_cerezal_max"]) == 6 and str(M.banda.get("subtitulo", "")).contains("Alimañas aquí: nivel 24"), "nivel 6: «%s · %s»" % [M.banda.get("nombre", ""), M.banda.get("subtitulo", "")])
	await foto("niv_6_entrada")
	ok(M.al_perder_del_mapa() == "laberinto_cerezos 22,18 abajo", "sin haber pisado otro claro, quien cae vuelve al del Cerezo Abuelo")
	var zona := str(M.mapa["encuentros"]["č"])
	ok(range(40).all(func(_i): return absi(int(P.sortear_encuentro(zona)["nivel"]) - 23) <= 1), "en la hierba, alimañas de nivel 22 a 24")
	# 6. Un escondido te ve, se le gana, y al volver a entrar reta otra vez.
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 70
		Partida.Alimana.curar(ind)
	var e: Dictionary = M.mapa["objetos"].filter(func(o): return str(o.get("guion", "")) == "combate")[0]
	Partida.poner_bandera("vencido_" + str(e["id"]))
	Partida.guardar()
	Partida.cargar()
	ok(int(Partida.datos["nivel_cerezal_max"]) == 6 and str(Partida.datos["mapa"]) == "cerezal_6", "se guarda y se carga dentro de un nivel sin fin")
	var s7: Dictionary = M.mapa["salidas"].filter(func(s): return str(s["a"]) == "cerezal_7")[1]
	M.jx = int(s7["x"]); M.jy = int(s7["y"])
	await M._al_llegar()
	ok(M.mapa_id == "cerezal_7" and not Partida.bandera("vencido_" + str(e["id"])), "al pasar de nivel, los de antes vuelven a retar")
	# 7. El claro del 10.
	var sc: Array = Cerezal.sitio_claro(10)
	M.cargar_mapa("cerezal_10", sc[1], sc[2], "arriba")
	Cerezal.al_pisar(M)
	ok(int(Partida.datos.get("nivel_cerezal_claro", 0)) == 10 and M.al_perder_del_mapa().begins_with("cerezal_10 "), "el claro del 10: quien caiga más adelante vuelve aquí (%s)" % M.al_perder_del_mapa())
	await foto("niv_10_claro")
	for ind in Partida.datos["equipo"]: ind["vida"] = 1
	var col: Dictionary = M.mapa["objetos"].filter(func(o): return str(o.get("guion", "")) == "colmena_cura")[0]
	Cerezal.guion(M, col)
	await cuadros(2)
	await dialogos()
	ok(Partida.datos["equipo"].all(func(i): return int(i["vida"]) > 1), "la colmena cura")
	Cerezal.guion(M, M.mapa["objetos"][0])
	await cuadros(3)
	var d = P.pila.back()
	ok(d.opciones == ["Volver a Cabezuela", "Me quedo aquí"], "el tío Cereceño ofrece volver a Cabezuela %s" % str(d.opciones))
	await dialogos()
	P.pulsar("aceptar")
	await cuadros(12)
	ok(M.mapa_id == "cabezuela", "y se vuelve (%s)" % M.mapa_id)
	var ent: Dictionary = Datos.mapa("laberinto_cerezos_1")["objetos"].filter(func(o): return str(o.get("guion", "")) == "cereceno")[0]
	M.cargar_mapa("laberinto_cerezos_1", int(ent["x"]), int(ent["y"]) - 1, "abajo")
	Cerezal.guion(M, ent)
	await cuadros(3)
	ok(P.pila.back().opciones == ["Al Cerezo Abuelo (nivel 5)", "Al claro del nivel 10", "Me quedo aquí"], "en la entrada del nivel 1 te lleva adonde ya llegaste %s" % str(P.pila.back().opciones))
	await foto("niv_1_entrada")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
