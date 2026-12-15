extends Node
## Prueba de la cruceta grande con sensación de joystick y de «Colocar mandos» (decisión de Javier, 14-12 18:41).
##  1. un 30 % más grande (49 % del ancho) y nada se pisa;
##  2. la dirección sale del ángulo del pulgar en todo el círculo sensible;
##  3. empuje corto (cerca del centro) gira sin dar paso; más allá, anda;
##  4. la cruz se ladea hacia el lado empujado: poco al girar, del todo al andar;
##  5. «Colocar mandos» (Menú): el centro va donde cae el pulgar, acotado, se guarda y se puede volver a como estaba.
## Uso: godot --path . --resolution 540x1170 -- --prueba=res://pruebas/joystick.gd --tactil=1 --guardado=<copia de partida con equipo> [--cap=<carpeta>]

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const PanelTactil = preload("res://codigo/panel_tactil.gd")

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func punto(a: float, d: float) -> Vector2:
	var m: Dictionary = P.panel.medidas_mundo()
	return m["cruz"] + Vector2.from_angle(deg_to_rad(a)) * d * float(m["lado"])

## Que nada se pise: cruceta, Hablar, las dos herramientas (con su rótulo) y Menú, todo dentro del panel.
func sin_pisarse(que: String) -> void:
	var m: Dictionary = P.panel.medidas_mundo()
	var l: float = m["lado"]
	var cruz := Rect2(m["cruz"] - Vector2.ONE * l / 2.0, Vector2.ONE * l)
	var rh: float = m["d_hablar"] / 2.0
	var hablar := Rect2(m["hablar"] - Vector2.ONE * rh, Vector2.ONE * rh * 2.0)
	var r: float = m["d_herr"] / 2.0
	var h1 := Rect2(m["herr1"] - Vector2.ONE * r, Vector2(2.0 * r, 2.0 * r + 40.0 * P.panel._k))
	var h2 := Rect2(m["herr2"] - Vector2.ONE * r, Vector2(2.0 * r, 2.0 * r + 40.0 * P.panel._k))
	var menu: Rect2 = m["menu"]
	var piezas := {"cruceta": cruz, "Hablar": hablar, "herramienta 1": h1, "Menú": menu, "herramienta 2": h2}
	var mal := []
	var nombres := piezas.keys()
	for i in nombres.size():
		for j in range(i + 1, nombres.size()):
			if piezas[nombres[i]].intersects(piezas[nombres[j]]):
				mal.append("%s con %s" % [nombres[i], nombres[j]])
	var panel := Rect2(Vector2.ZERO, P.panel.size)
	for n in nombres:
		if not panel.encloses(piezas[n]):
			mal.append("%s se sale del panel" % n)
	ok(mal.is_empty(), "%s: nada se pisa y todo cabe en el panel%s" % [que, "" if mal.is_empty() else " (" + ", ".join(mal) + ")"])

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	for i in 40:
		var t = P.pila.back() if not P.pila.is_empty() else null
		if t == null:
			break
		P.pulsar("aceptar")
		await cuadros()
	await cuadros(6)
	Nube.creador = false
	Partida.datos.erase("mandos")
	Partida.datos["corriendo"] = false
	var pan = P.panel
	ok(pan != null and pan.visible and P.pila.is_empty(), "en el mundo, con los mandos en pantalla")
	if pan == null or not pan.visible:
		print("RESULTADO: MAL (sin mandos en pantalla: esta prueba va con ventana y --tactil=1)")
		get_tree().quit(1)
		return
	var w: float = pan.size.x
	var h: float = get_viewport().get_visible_rect().size.y
	var m: Dictionary = pan.medidas_mundo()

	# 1. Tamaño.
	ok(is_equal_approx(PanelTactil.CRUZ_TAM, 0.49) and PanelTactil.CRUZ_TAM / 0.38 > 1.28, "la cruceta mide el 49 %% del ancho: un %d %% más que antes" % int(round((PanelTactil.CRUZ_TAM / 0.38 - 1.0) * 100.0)))
	ok(absf(m["lado"] / w - 0.49 * pan._k) < 0.005, "en esta pantalla, lado %.2f del ancho (encogido x%.2f)" % [m["lado"] / w, pan._k])
	ok(absf(m["cruz"].x / w - 0.32) < 0.012 and absf((m["cruz"].y + pan.position.y) / h - 0.695) < 0.012, "sin colocarla sigue centrada en x 32 %, y 69,5 %")
	ok(m["d_hablar"] / w >= 0.25 * pan._k - 0.005, "Hablar · Ver algo mayor (%.2f del ancho)" % (m["d_hablar"] / w))
	sin_pisarse("de serie")
	await foto("joystick_1_serie")

	# 2. Dirección por ángulo, en todo el círculo.
	var bien := true
	var casos := 0
	for a in range(-180, 180, 15):
		if absi(absi(a) % 90 - 45) <= 15:
			continue  # las diagonales las decide la histéresis (prueba de la cruceta)
		for d in [0.25, 0.45, 0.6]:
			var p := punto(float(a), d)
			if pan._zona_en(p) != pan.zona_id("cruceta"):
				continue  # ahí hay otro botón encima (tiene prioridad)
			var espera := "derecha" if absi(a) < 45 else ("izquierda" if absi(a) > 135 else ("abajo" if a > 0 else "arriba"))
			pan.dedo_pulsa(0, p)
			if pan.direccion() != espera:
				bien = false
				print("  a %d° y %.2f lados sale «%s» y se esperaba «%s»" % [a, d, pan.direccion(), espera])
			pan.dedo_suelta(0, p)
			casos += 1
	ok(bien and casos >= 30, "la dirección sale del ángulo del pulgar en todo el círculo (%d toques)" % casos)
	ok(PanelTactil.CRUZ_ALCANCE >= 0.85, "el círculo sensible llega a %.2f lados del centro (el dibujo acaba en 0,50)" % PanelTactil.CRUZ_ALCANCE)
	ok(Input.is_action_pressed("derecha") == false and pan.direccion() == "", "al soltar no queda nada apretado")

	# 3. Empuje corto: gira sin dar paso.
	M.cargar_mapa("badajoz", 71, 101, "abajo")  # la explanada del sureste, ancha y despejada
	await cuadros(6)
	var libre := ""
	for d in ["derecha", "izquierda", "arriba"]:
		var v: Vector2i = M.VEC[d]
		if M.transitable(M.jx + v.x, M.jy + v.y) and M.transitable(M.jx + 2 * v.x, M.jy + 2 * v.y) and M.objeto_en(M.jx + v.x, M.jy + v.y) == null:
			libre = d
			break
	ok(libre != "", "hay sitio para andar (%s)" % libre)
	var desde := Vector2i(M.jx, M.jy)
	var ang: float = PanelTactil.ANGULO[libre]
	pan.dedo_pulsa(0, punto(ang, 0.12))
	ok(pan.solo_gira() and pan.direccion() == libre, "empuje corto (0,12 lados del centro): la cruceta marca «%s» y solo gira" % libre)
	await get_tree().create_timer(0.5).timeout
	ok(M.dir == libre and Vector2i(M.jx, M.jy) == desde and not M.moviendo, "medio segundo empujando poco: mira a %s y no ha dado ni un paso" % M.dir)
	await foto("joystick_2_gira")
	pan.queue_redraw()
	await cuadros(2)
	var ladeo_gira: Vector2 = pan._cruz_c
	# ...y sin levantar, empuja más: anda.
	pan.dedo_mueve(0, punto(ang, 0.32))
	ok(not pan.solo_gira(), "empujando más allá (0,32 lados) deja de solo girar")
	await get_tree().create_timer(0.45).timeout
	var andadas: int = absi(M.jx - desde.x) + absi(M.jy - desde.y)
	ok(andadas >= 1, "y echa a andar (%d casillas en 0,45 s)" % andadas)
	await foto("joystick_3_anda")
	# Vuelve hacia el centro: se para y solo gira.
	pan.dedo_mueve(0, punto(ang, 0.17))
	ok(not pan.solo_gira(), "al aflojar hasta 0,17 lados sigue andando (no tiembla en la raya)")
	pan.dedo_mueve(0, punto(ang, 0.10))
	ok(pan.solo_gira(), "al volver cerca del centro (0,10) se queda solo girando")
	await get_tree().create_timer(0.4).timeout
	var parado := Vector2i(M.jx, M.jy)
	await get_tree().create_timer(0.3).timeout
	ok(Vector2i(M.jx, M.jy) == parado and not M.moviendo, "y se para")
	pan.dedo_suelta(0, punto(ang, 0.10))
	ok(not M.solo_girar and not pan.solo_gira() and pan.direccion() == "", "al soltar, todo como estaba")
	# Un toque en la flecha dibujada anda, como siempre.
	ok(not PanelTactil.solo_gira_a(0.345 * 100.0, false, 100.0), "tocar encima de una flecha del dibujo (0,35 lados) es andar")
	# Con el teclado no cambia nada.
	ok(not M.solo_girar, "el teclado no se entera: el empuje corto es solo del pulgar")

	# 4. Ladeo.
	ok(PanelTactil.LADEO_GIRO > 0.0 and PanelTactil.LADEO_ANDA > PanelTactil.LADEO_GIRO, "la cruz se ladea %.1f %% del lado al girar y %.1f %% al andar" % [PanelTactil.LADEO_GIRO * 100.0, PanelTactil.LADEO_ANDA * 100.0])
	var vib0: int = pan.vibraciones
	pan.dedo_pulsa(0, punto(0.0, 0.12))
	pan.dedo_mueve(0, punto(0.0, 0.3))
	pan.dedo_mueve(0, punto(0.0, 0.12))
	pan.dedo_mueve(0, punto(0.0, 0.3))
	ok(pan.vibraciones - vib0 == 1, "vibra solo al cambiar de dirección, no al empujar más o menos (%d)" % (pan.vibraciones - vib0))
	pan.dedo_suelta(0, punto(0.0, 0.3))
	await cuadros(20)
	while not P.pila.is_empty():
		P.pulsar("aceptar")
		await cuadros()

	# 5. Colocar mandos, desde el Menú.
	P.pulsar("menu")
	await cuadros(6)
	var menu = P.pila.back() if not P.pila.is_empty() else null
	ok((menu is Dialogo or menu is MenuPausa) and menu.opciones.has("Colocar mandos"), "en el Menú está «Colocar mandos»")
	await foto("joystick_4_menu")
	if (menu is Dialogo or menu is MenuPausa):
		menu.sel = menu.opciones.find("Colocar mandos")
		P.pulsar("aceptar")
		await cuadros(6)
	ok(pan.colocando and P.pila.is_empty(), "se abre la pantalla de colocar")
	ok(pan.zona_id("mandos_serie") >= 0 and pan.zona_id("mandos_listo") >= 0 and pan.zona_id("cruceta") < 0, "con «Volver a como estaba» y «Listo»; los mandos no funcionan mientras tanto")
	await foto("joystick_5_colocar")
	# Pulgar abajo a la derecha (zurdo): la cruceta va ahí y Hablar pasa al otro lado.
	var destino := Vector2(w * 0.70, pan.size.y * 0.72)
	pan.dedo_pulsa(0, destino)
	pan.dedo_suelta(0, destino)
	await cuadros(4)
	m = pan.medidas_mundo()
	ok(Partida.datos.has("mandos") and m["cruz"].distance_to(destino) < m["lado"] * 0.35, "pulgar a la derecha y abajo: el centro de la cruceta va ahí (%.0f,%.0f; pedido %.0f,%.0f)" % [m["cruz"].x, m["cruz"].y, destino.x, destino.y])
	ok(m["hablar"].x < m["cruz"].x, "y Hablar · Ver pasa al otro lado")
	sin_pisarse("cruceta a la derecha y abajo")
	await foto("joystick_6_derecha")
	# Arrastrando sin levantar la sigue; en una esquina queda acotada.
	pan.dedo_pulsa(0, Vector2(w * 0.3, pan.size.y * 0.3))
	pan.dedo_mueve(0, Vector2(2.0, 2.0))
	pan.dedo_suelta(0, Vector2(2.0, 2.0))
	await cuadros(4)
	m = pan.medidas_mundo()
	ok(m["cruz"].x - m["lado"] / 2.0 >= 0.0 and m["cruz"].y - m["lado"] / 2.0 >= 0.0, "en la esquina de arriba queda acotada: cabe entera (%.0f,%.0f)" % [m["cruz"].x, m["cruz"].y])
	sin_pisarse("cruceta en la esquina de arriba")
	for lugar in [Vector2(0.5, 0.5), Vector2(0.98, 0.98), Vector2(0.02, 0.98), Vector2(0.5, 0.05), Vector2(0.9, 0.4)]:
		var p := Vector2(w * lugar.x, pan.size.y * lugar.y)
		pan.dedo_pulsa(0, p)
		pan.dedo_suelta(0, p)
		sin_pisarse("pulgar en %.0f %%, %.0f %% del panel" % [lugar.x * 100.0, lugar.y * 100.0])
	# Listo: se guarda y los mandos funcionan en el sitio nuevo.
	var p_izq := Vector2(w * 0.36, pan.size.y * 0.30)
	pan.dedo_pulsa(0, p_izq)
	pan.dedo_suelta(0, p_izq)
	var guardado: Dictionary = Partida.datos["mandos"].duplicate()
	pan.tocar(pan.zona_id("mandos_listo"))
	await cuadros(8)
	ok(not pan.colocando, "«Listo» cierra la pantalla")
	while not P.pila.is_empty():
		P.pulsar("cancelar")
		await cuadros(4)
	await cuadros(6)
	m = pan.medidas_mundo()
	pan.dedo_pulsa(0, m["cruz"] + Vector2(m["lado"] * 0.3, 0))
	ok(pan.direccion() == "derecha", "la cruceta funciona en su sitio nuevo")
	pan.dedo_suelta(0, m["cruz"])
	await foto("joystick_7_colocada")
	# Se guarda con la partida y vuelve al cargar.
	Partida.guardar_solo()
	Partida.datos.erase("mandos")
	Partida.cargar()
	ok(Partida.datos.has("mandos") and is_equal_approx(float(Partida.datos["mandos"]["x"]), float(guardado["x"])) and is_equal_approx(float(Partida.datos["mandos"]["y"]), float(guardado["y"])), "la posición se guarda con la partida y vuelve al cargarla (%s)" % str(Partida.datos.get("mandos")))
	# Volver a como estaba.
	pan.colocando = true
	pan.queue_redraw()
	await cuadros(4)
	pan.tocar(pan.zona_id("mandos_serie"))
	await cuadros(4)
	m = pan.medidas_mundo()
	ok(not Partida.datos.has("mandos") and absf(m["cruz"].x / w - 0.32) < 0.012, "«Volver a como estaba» la devuelve a su sitio de serie")
	pan.colocado.emit()
	pan.colocando = false
	await cuadros(4)
	Partida.guardar_solo()
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
