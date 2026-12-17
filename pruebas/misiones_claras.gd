extends Node
## Misiones que se entienden (D-POKEHISPANIA-MISIONES-CLARAS): qué, dónde y cuántas; recados de los mapas en el diario;
## aviso al recoger; ficha de misión nueva. Y el chiste de las picotas.
const Diario = preload("res://codigo/diario.gd")
const Hoja = preload("res://codigo/hoja_misiones.gd")
const Ficha = preload("res://codigo/ficha_mision.gd")
const MenuPausa = preload("res://codigo/menu.gd")
var P
var M
var fallos := 0
var dicho: Array = []

func ok(c: bool, t: String) -> void:
	print("OK   " if c else "FALLO ", t)
	if not c: fallos += 1
func cuadros(n: int = 4) -> void:
	for i in n: await get_tree().process_frame
func arriba():
	return P.pila.back() if not P.pila.is_empty() else null
func foto(nombre: String) -> void:
	if not Partida.args.has("cap"): return
	await cuadros(8)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func lee(foto_ficha: String = "") -> Array:
	var fichas: Array = []
	for i in 400:
		if P.pila.is_empty():
			await cuadros(3)
			if P.pila.is_empty(): break
		var d = arriba()
		if d is Ficha:
			fichas.append(d.f)
			if foto_ficha != "": await foto(foto_ficha)
		elif not (d is Hoja or d is MenuPausa):
			dicho.append(str(d.paginas[d.i]) if not d.paginas.is_empty() else "")
		P.pulsar("aceptar")
		await cuadros(2)
	return fichas

func ve(mapa: String, id: String) -> Dictionary:
	M.cargar_mapa(mapa, 1, 1, "abajo")
	await cuadros(2)
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == id: return o
	return {}

func coge(mapa: String, clase: String) -> void:
	M.cargar_mapa(mapa, 1, 1, "abajo")
	await cuadros(2)
	for o in M.mapa["objetos"]:
		if str(o.get("objeto_mision", "")) == clase and not Partida.bandera(str(o["bandera"])):
			M._guion_de_ruta(o)
			await cuadros(2)
			return

func de(id: String) -> Dictionary:
	for l in Diario.todo()["marcha"]:
		for f in l:
			if f["id"] == id: return f
	return {}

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
	M.sin_escena = true
	var t0 := Time.get_ticks_msec()
	Diario.todo()
	print("INDICE ", Time.get_ticks_msec() - t0, " ms")
	# 1. Ninguna ficha sin qué ni dónde
	var antes: Dictionary = Partida.datos.duplicate(true)
	var mal := []
	for m in Misiones.todas():
		Partida.datos["misiones"][str(m["id"])] = "activa"
		var f: Dictionary = Diario.de_mision(m)
		if str(f["que"]).length() < 15 or str(f["donde"]) == "": mal.append([m["id"], f["que"], f["donde"]])
		print("FICHA ", m["id"], " | ", f["que"], " | ", f["donde"], " | ", f["llevas"], "/", f["de"], " | ", f["premio"], " | ", f["pastilla"])
		Partida.datos["misiones"][str(m["id"])] = "vuelta"
		f = Diario.de_mision(m)
		if str(m.get("la_da", "")) != "" and str(f["donde"]) == "": mal.append([m["id"], "vuelta"])
		Partida.datos["misiones"].erase(str(m["id"]))
	ok(mal.is_empty(), "las %d fichas dicen qué y dónde %s" % [Misiones.todas().size(), str(mal)])
	mal = []
	for m in load("res://codigo/campo.gd").misiones():
		var f: Dictionary = Diario.de_campo(m)
		print("CAMPO ", f["id"], " | ", f["que"], " | ", f["donde"], " | ", f["llevas"], "/", f["de"], " | ", f["premio"])
		if f["donde"] == "" or f["que"] == "": mal.append(f["id"])
	ok(mal.is_empty(), "las de naturalista también %s" % str(mal))
	mal = []
	for p in Diario.recados_de_mapa():
		var f: Dictionary = Diario.de_recado(p)
		print("RECADO ", f["id"], " | ", f["titulo"], " | ", f["que"], " | ", f["donde"], " | ", f["de"], " | ", f["premio"])
		if not Diario.textos()["recados"].has(str(p["o"]["id"])) or f["donde"] == "": mal.append(f["id"])
	ok(mal.is_empty() and Diario.recados_de_mapa().size() == 10, "los %d recados de mapa sin ficha tienen su texto %s" % [Diario.recados_de_mapa().size(), str(mal)])
	mal = []
	for c in Diario._cosas:
		if not Diario.textos()["cosas"].has(str(c["o"]["objeto_mision"])): mal.append(c["o"]["objeto_mision"])
	ok(mal.is_empty(), "cada cosa que se recoge tiene nombre %s" % str(mal))
	Partida.datos = antes
	# 2. Recoger antes de hablar: aviso y recado apuntado
	var n0: int = Misiones.sin_ver().size()
	await coge("valle_jerte", "cesta")
	ok(get_tree().get_nodes_in_group("aviso_recogida").size() == 1 and Diario.aviso["cuenta"] == "1 de 3" and str(Diario.aviso["para"]).contains("cooperativa") and str(Diario.aviso["para"]).contains("Cabezuela"), "aviso al recoger: %s" % str(Diario.aviso))
	var av = get_tree().get_first_node_in_group("aviso_recogida")
	ok(av.visible and av.r.position.x >= 0.0 and av.r.end.x <= av.size.x / av.S, "el aviso cabe en la pantalla")
	await foto("aviso")
	await lee()
	ok(not M.bloqueado or P.pila.is_empty(), "y no para el juego")
	var f := de("recado:cooperativa")
	ok(not f.is_empty() and f["llevas"] == 1 and f["de"] == 3 and str(f["donde"]).contains("Valle del Jerte") and f["pastilla"] == "Aquí", "el recado sale sin haber hablado, 1 de 3, en %s, «%s»" % [f.get("donde"), f.get("pastilla")])
	ok(Misiones.sin_ver().size() == n0 + 1, "y pone globito")
	await coge("valle_jerte", "cesta"); await lee()
	await coge("valle_jerte", "cesta"); await lee()
	f = de("recado:cooperativa")
	ok(f["pastilla"] == "¡Ya las tienes!" and f["listo"] and str(f["donde"]).contains("Cabezuela"), "con las tres: %s, en %s" % [f["pastilla"], f["donde"]])
	# 3. Entregarlas: chiste y a cumplidas
	var o := await ve("cooperativa", "cooperativa")
	dicho = []
	M._guion_de_ruta(o); await cuadros(2); await lee()
	ok(de("recado:cooperativa").is_empty() and Diario.todo()["hechas"].any(func(h): return h[0] == "Las cestas de picotas"), "entregadas, pasa a Cumplidas")
	dicho = []
	M._guion_de_ruta(o); await cuadros(2); await lee()
	ok(" ".join(dicho).contains("se llama comérselas"), "y después cuenta el chiste de las picotas")
	# 4. Hablar con quien pide: ficha de misión nueva, una sola vez
	o = await ve("plasencia", "quincallera")
	dicho = []
	M._guion_de_ruta(o); await cuadros(2)
	var fs := await lee("ficha")
	ok(fs.size() == 1 and fs[0]["titulo"] == "Lo que se llevó la urraca", "la quincallera apunta su recado con ficha")
	M._guion_de_ruta(o); await cuadros(2)
	fs = await lee()
	ok(fs.is_empty(), "la segunda vez ya no sale la ficha")
	await coge("plasencia", "brillo"); await lee()
	ok(de("recado:quincallera")["llevas"] == 1 and str(de("recado:quincallera")["premio"]).contains("red"), "lleva 1 de 3 y dice el premio: %s" % de("recado:quincallera")["premio"])
	o = await ve("laberinto_cerezos", "tia_remedios")
	M._guion_de_ruta(o); await cuadros(2); await lee()
	# 5. Las ovejas las piden dos: las de la Vía de la Plata son para el de la Vía de la Plata
	await coge("via_plata", "oveja")
	ok(str(Diario.aviso["para"]).contains("Vía de la Plata"), "la oveja de la Vía: %s" % Diario.aviso["para"])
	await lee()
	# 6. Una de MISIONES/ y una de naturalista
	Misiones._empezar(P, Misiones._por_id("pistas_y_lazos")); await cuadros(2)
	dicho = []
	fs = await lee("ficha_larga")
	ok(fs.size() == 1 and str(fs[0]["donde"]).contains("San Pedro"), "misión nueva en su ficha: «%s», en %s" % [fs[0]["que"], fs[0]["donde"]])
	Misiones._poner("ramas_de_higuera", "vuelta")
	ok(de("ramas_de_higuera")["pastilla"].begins_with("Vuelve con"), "de vuelta: «%s»" % de("ramas_de_higuera")["pastilla"])
	Partida.poner_bandera("campo_pinzas_dada"); Partida.poner_bandera("campo_pinzas_c_c1")
	ok(de("campo:pinzas")["llevas"] == 1 and de("campo:pinzas")["de"] == 3, "los cangrejos: 1 de 3")
	# 7. La hoja: pestañas, dedo, teclado y bajar
	M.cargar_mapa("plasencia", 22, 13, "abajo")
	P.abrir_menu(); await cuadros()
	arriba().pulsa(arriba().boton("Misiones")); await cuadros()
	var h = arriba()
	ok(h is Hoja and h.pest == 0, "Menú > Misiones abre la hoja en Historia")
	await foto("historia")
	P.pulsar("derecha"); await cuadros()
	ok(h.pest == 1 and h._tarjetas.size() >= 4, "derecha: Recados (%d)" % h._tarjetas.size())
	ok(h._tarjetas[0]["f"]["pastilla"] in ["Aquí", "¡Ya las tienes!"], "delante, lo de aquí")
	await foto("recados")
	if h.tope() > 0.0:
		h.dedo_baja(h.lista_r.get_center()); h.dedo_mueve(h.lista_r.get_center() - Vector2(0, 60)); h.dedo_mueve(h.lista_r.get_center() - Vector2(0, 120)); h.dedo_sube(h.lista_r.get_center() - Vector2(0, 120))
		ok(h.corre > 0.0 and arriba() == h, "arrastrando se baja la lista")
	for i in 30: P.pulsar("abajo")
	ok(h.sel == h._tarjetas.size() - 1 and is_equal_approx(h.corre, h.tope()), "con «abajo» se llega a la última y se ve entera")
	var malas := []
	for t in h._tarjetas:
		if t["f"]["titulo"] == "": malas.append(t)
	ok(malas.is_empty() and h.hoja_r.position.y >= 0.0 and h.volver_r.end.y <= h.H, "la hoja cabe en la pantalla")
	h.dedo_baja(h._rect_pest(2).get_center()); h.dedo_sube(h._rect_pest(2).get_center()); await cuadros()
	ok(h.pest == 2, "tocando, Cumplidas")
	await foto("cumplidas")
	h.dedo_baja(h.volver_r.get_center()); h.dedo_sube(h.volver_r.get_center()); await cuadros()
	ok(arriba() is MenuPausa and str(arriba().boton("Misiones").get("globo", "")) == "", "«Volver» vuelve al menú y ya no hay globito")
	P.pulsar("cancelar"); await cuadros()
	ok(P.pila.is_empty() and not M.bloqueado, "y al juego")
	# 8. Con los guardianes abiertos
	Partida.poner_bandera("guardianes_abierta")
	ok(de("guardian:umbraal")["de"] == 55, "los guardianes salen en Recados con la reputación que piden")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
