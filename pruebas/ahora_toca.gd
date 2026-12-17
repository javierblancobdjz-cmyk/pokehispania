extends Node
## «AHORA TOCA» (D-POKEHISPANIA-AHORA-TOCA, 16-12): la línea dice qué y dónde de la misión principal en marcha, sin secundarias;
## sin ninguna abierta, «explora» y la más cercana; se quita en Ajustes, se guarda con la partida y sale arriba del diario.
## Uso: godot [--headless] --path . -- --prueba=res://pruebas/ahora_toca.gd --guardado=<copia> [--cap=<carpeta>]   (con ventana, fotos)
const Hoja = preload("res://codigo/hoja_misiones.gd")
var P
var fallos := 0
func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c: fallos += 1
func cuadros(n: int) -> void:
	for i in n: await get_tree().process_frame
func foto(n: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless": return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(n + ".png"))
func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()
func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros(6)
	var M = P.mundo
	var base: Dictionary = Partida.datos["misiones"].duplicate()
	# 1. Cada misión de la historia, en marcha ella sola y las anteriores hechas.
	var mal: Array = []
	var larga := ""
	for m in Misiones.lista():
		Partida.datos["misiones"] = {}
		for a in Misiones.lista():
			if a["id"] == m["id"]: break
			Partida.datos["misiones"][a["id"]] = "hecha"
		Partida.datos["misiones"][m["id"]] = "activa"
		var t: String = Misiones.linea_ahora_toca("badajoz")
		print("  %-28s %s" % [m["id"], t])
		if not t.begins_with("Ahora toca: ") or str(m.get("toca", "")) == "" or t.contains("explora"): mal.append(m["id"])
		if t.length() > larga.length(): larga = t
		if M.UI.ancho_t(t, int(round(10.0 * 960.0 / 372.0)), 800) > 960.0 - 32.0 - 22.0 * 960.0 / 372.0: mal.append("no cabe: " + t)
	ok(mal.is_empty(), "las %d misiones de la historia tienen su línea y cabe en el móvil %s" % [Misiones.lista().size(), str(mal)])
	# 2. El ejemplo de Javier: la carta a Lucio, en Alcántara.
	Partida.datos["misiones"] = {}
	for a in Misiones.lista(): Partida.datos["misiones"][a["id"]] = "hecha"
	Partida.datos["misiones"]["correo_herminia"] = "activa"
	ok(Misiones.linea_ahora_toca("badajoz").begins_with("Ahora toca: lleva la carta al tío Lucio, "), "la carta: «%s»" % Misiones.linea_ahora_toca("badajoz"))
	# 3. Las secundarias no salen.
	for s in Misiones.secundarias(): Partida.datos["misiones"][s["id"]] = "activa"
	ok(Misiones.linea_ahora_toca("badajoz").contains("carta"), "con todas las secundarias en marcha, sigue la principal")
	Partida.datos["misiones"]["correo_herminia"] = "hecha"
	ok(Misiones.linea_ahora_toca("badajoz") == "Ahora toca: explora", "con la historia acabada, solo «explora» (%s)" % Misiones.linea_ahora_toca("badajoz"))
	# 4. Sin principal abierta, explora y la más cercana.
	Partida.datos["misiones"] = {}
	var ex: String = Misiones.linea_ahora_toca("badajoz")
	ok(ex.begins_with("Ahora toca: explora y habla con ") and ex.contains("Badajoz"), "sin ninguna abierta: «%s»" % ex)
	Partida.datos["misiones"] = base
	# 5. En pantalla y en Ajustes.
	M.cargar_mapa("badajoz", 35, 60, "arriba")
	await cuadros(3)
	var r: Rect2 = M.rect_ahora_toca()
	ok(r.size.x > 0.0 and r.end.x <= M.pantalla.x * M.scale.x and r.position.y < 130.0, "se pinta arriba y cabe %s" % str(r))
	await foto("toca_mapa")
	Partida.datos["ahora_toca"] = false
	ok(M.rect_ahora_toca().size.x == 0.0, "quitada en Ajustes, no se pinta")
	Partida.guardar()
	Partida.datos["ahora_toca"] = true
	Partida.cargar()
	ok(not Partida.ahora_toca_activa(), "y se queda quitada al volver a abrir la partida")
	var h = Hoja.abrir(P)
	await cuadros(3)
	ok(h.toca() == Misiones.linea_ahora_toca() and h._rect_pest(0).position.y >= h.hoja_r.position.y + 70.0 + h._alto_toca(), "el diario la lleva arriba aunque esté quitada del mapa: «%s»" % h.toca())
	await foto("toca_diario")
	h.quitar()
	Partida.datos["ahora_toca"] = true
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
