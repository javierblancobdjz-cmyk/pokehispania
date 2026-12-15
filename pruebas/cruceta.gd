extends Node
## Prueba de la cruceta sensible y del panel del mapa (maqueta v3): ángulos, deslizar, mantener,
## dos dedos, hundido, selector de herramienta, vibración y posiciones en proporción de la pantalla.
## Uso (con ventana): godot --path . --resolution 540x1170 -- --prueba=res://pruebas/cruceta.gd --tactil=1 --guardado=<copia de partida con equipo> [--cap=<carpeta de capturas>]
## Los toques van como InputEventScreenTouch/Drag de verdad (Input.parse_input_event), con su índice de dedo.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const PanelTactil = preload("res://codigo/panel_tactil.gd")

var P
var fallos := 0
var cap := ""
var etiqueta := ""

func _ready() -> void:
	P = get_parent()
	cap = str(Partida.args.get("cap", ""))
	_correr.call_deferred()

func cuadros(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	await cuadros(3)
	if cap == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(cap.path_join("%s_%s.png" % [etiqueta, nombre]))

func ok(cond: bool, texto: String) -> void:
	print(("OK     " if cond else "FALLO  ") + texto)
	if not cond:
		fallos += 1

## Un dedo de verdad: p en coordenadas del panel → píxeles de la ventana → evento de toque.
func dedo(idx: int, que: String, p: Vector2) -> void:
	var lienzo: Vector2 = P.panel.get_global_transform_with_canvas() * p
	var ventana: Vector2 = get_viewport().get_stretch_transform() * lienzo
	var ev: InputEvent
	if que == "mueve":
		ev = InputEventScreenDrag.new()
		ev.index = idx
		ev.position = ventana
	else:
		ev = InputEventScreenTouch.new()
		ev.index = idx
		ev.pressed = que == "pulsa"
		ev.position = ventana
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await cuadros(2)

func centro(id: String) -> Vector2:
	var k: int = P.panel.zona_id(id)
	return P.panel.zonas[k]["c"] if k >= 0 and P.panel.zonas[k].has("c") else (P.panel.zonas[k]["r"].get_center() if k >= 0 else Vector2(-1, -1))

## Punto a distancia d (en lados de cruceta) y ángulo a (grados; 0 = derecha, 90 = abajo) del centro de la cruceta.
func punto(a: float, d: float) -> Vector2:
	var m: Dictionary = P.panel.medidas_mundo()
	return m["cruz"] + Vector2.from_angle(deg_to_rad(a)) * d * float(m["lado"])

func pulsadas() -> Array:
	var r := []
	for a in ["arriba", "abajo", "izquierda", "derecha"]:
		if Input.is_action_pressed(a):
			r.append(a)
	return r

func color_en(p_panel: Vector2) -> Color:
	var img := get_viewport().get_texture().get_image()
	var px: Vector2 = get_viewport().get_stretch_transform() * (P.panel.get_global_transform_with_canvas() * p_panel)
	return img.get_pixelv(Vector2i(px))

func _correr() -> void:
	await cuadros(8)
	var v: Vector2 = get_viewport().get_visible_rect().size
	var ventana := DisplayServer.window_get_size()
	etiqueta = "%dx%d" % [ventana.x, ventana.y]
	print("Ventana %s, lienzo %.0f x %.0f" % [etiqueta, v.x, v.y])
	P.panel.tocar(3)  # título: Aceptar = Continuar
	await cuadros(8)
	ok(P.pila.is_empty() and P.mundo.visible and P.panel.visible, "partida cargada, en el mapa, con el panel táctil")
	P.mundo.sin_encuentros = 9999  # que no salte ninguna alimaña mientras se prueba la cruceta
	await foto("mapa")

	# ---------------------------------------------------------------- posiciones (proporción de la pantalla)
	var m: Dictionary = P.panel.medidas_mundo()
	var y0: float = P.panel.position.y
	var x0: float = P.panel.position.x
	var prop := func(p: Vector2) -> Vector2: return Vector2((p.x + x0 - (v.x - 960.0) / 2.0) / 960.0, (p.y + y0) / v.y)
	var tol := 0.012
	ok(absf(y0 / v.y - PanelTactil.ALTO_MAPA) < tol, "el panel empieza al %.1f %% del alto (maqueta: 58 %%)" % (100.0 * y0 / v.y))
	var pc: Vector2 = prop.call(m["cruz"])
	var ph: Vector2 = prop.call(m["hablar"])
	var p1: Vector2 = prop.call(m["herr1"])
	var p2: Vector2 = prop.call(m["herr2"])
	var pm: Vector2 = prop.call(m["menu"].get_center())
	print("  cruceta (%.3f, %.3f) lado %.3f W · hablar (%.3f, %.3f) diámetro %.3f W · herr1 (%.3f, %.3f) · menú (%.3f, %.3f) · herr2 (%.3f, %.3f) · encogido %.2f" % [pc.x, pc.y, m["lado"] / 960.0, ph.x, ph.y, m["d_hablar"] / 960.0, p1.x, p1.y, pm.x, pm.y, p2.x, p2.y, P.panel._k])
	ok(absf(pc.x - 0.32) < tol and absf(pc.y - 0.695) < tol, "cruceta centrada en x 32 %, y 69,5 %")
	ok(absf(ph.x - 0.77) < tol and absf(ph.y - pc.y) < 0.001, "Hablar · Ver en x 77 %, a la misma altura que la cruceta")
	ok(absf(p1.x - 0.22) < tol and absf(p2.x - 0.78) < tol and absf(pm.x - 0.5) < tol, "fila de abajo: herramienta 1 en 22 %, Menú en el centro, herramienta 2 en 78 %")
	ok(absf(p1.y - 0.88) < tol and absf(pm.y - 0.88) < tol and absf(p2.y - 0.88) < tol, "fila de abajo a la altura del 88 %")
	var alto_ancho := v.y / 960.0
	if alto_ancho >= 2.1:
		ok(absf(m["lado"] / 960.0 - 0.49) < 0.005 and absf(m["d_hablar"] / 960.0 - 0.25) < 0.005, "pantalla alta: cruceta del 49 % del ancho y Hablar del 25 %")
	else:
		var k: float = P.panel._k
		ok(k < 1.0 and absf(m["lado"] / 960.0 - 0.49 * k) < 0.005 and absf(m["d_hablar"] / 960.0 - 0.25 * k) < 0.005, "pantalla baja: botones encogidos x%.2f, mismas proporciones" % k)
	var cruz_r: Rect2 = Rect2(m["cruz"] - Vector2.ONE * m["lado"] / 2.0, Vector2.ONE * m["lado"])
	ok(cruz_r.position.y > 8.0 and m["herr1"].y + m["d_herr"] / 2.0 + 40.0 < P.panel.size.y, "todo cabe dentro del panel (cruceta desde y=%.0f; herramientas hasta y=%.0f de %.0f)" % [cruz_r.position.y, m["herr1"].y + m["d_herr"] / 2.0, P.panel.size.y])
	ok(P.get("boton_menu") == null and P.panel.zona_id("menu") >= 0, "el botón Menú ya no está arriba a la derecha: va en el panel")
	# La cámara centra al jugador en lo que se ve encima del panel.
	var vista_mapa: float = (P.marco.size.y - P.solape)
	var jug_y: float = (P.mundo.pos_visual.y + 24.0 - P.mundo.camara().y) * P.mundo.scale.y
	print("  jugador a %.0f de %.0f de alto de mapa visible (centro %.0f)" % [jug_y, vista_mapa, vista_mapa / 2.0])

	# ---------------------------------------------------------------- ángulos
	var casos := [
		[0.0, 0.3, "derecha"], [90.0, 0.3, "abajo"], [180.0, 0.3, "izquierda"], [-90.0, 0.3, "arriba"],
		[30.0, 0.4, "derecha"], [60.0, 0.4, "abajo"], [-120.0, 0.45, "arriba"], [160.0, 0.2, "izquierda"],
		[-90.0, 0.62, "arriba"], [180.0, 0.6, "izquierda"], [135.0 + 10.0, 0.6, "izquierda"],  # fuera del dibujo, dentro del margen
		[20.0, 0.12, "derecha"],  # cerca del centro, fuera de la zona muerta
	]
	for c in casos:
		await dedo(0, "pulsa", punto(c[0], c[1]))
		var d: String = P.panel.direccion()
		ok(d == c[2] and pulsadas() == [c[2]], "toque a %d° y %.2f lados del centro: %s (sale %s)" % [c[0], c[1], c[2], d])
		await dedo(0, "suelta", punto(c[0], c[1]))
	ok(pulsadas().is_empty(), "al soltar no queda ninguna dirección apretada")
	# Fuera del margen no cuenta (pero el toque sí es del panel).
	await dedo(0, "pulsa", punto(-90.0, 0.95))
	ok(P.panel.direccion() == "", "a 0,95 lados del centro ya no es la cruceta")
	await dedo(0, "suelta", punto(-90.0, 0.95))
	# Zona muerta: al apoyar justo en el centro no anda.
	await dedo(0, "pulsa", punto(0.0, 0.02))
	ok(P.panel.direccion() == "", "zona muerta en el centro: sin dirección")
	await dedo(0, "suelta", punto(0.0, 0.02))

	# ---------------------------------------------------------------- diagonales con histéresis
	await dedo(0, "pulsa", punto(0.0, 0.35))
	await dedo(0, "mueve", punto(50.0, 0.35))
	ok(P.panel.direccion() == "derecha", "de derecha a 50° (diagonal, cerca de abajo): sigue a la derecha (histéresis)")
	await dedo(0, "mueve", punto(56.0, 0.35))
	ok(P.panel.direccion() == "derecha", "a 56°: sigue a la derecha")
	await dedo(0, "mueve", punto(60.0, 0.35))
	ok(P.panel.direccion() == "abajo", "a 60°: pasa a abajo")
	await dedo(0, "mueve", punto(40.0, 0.35))
	ok(P.panel.direccion() == "abajo", "de vuelta a 40°: sigue abajo (no tiembla)")
	await dedo(0, "mueve", punto(30.0, 0.35))
	ok(P.panel.direccion() == "derecha", "a 30°: vuelve a la derecha")
	await dedo(0, "mueve", punto(30.0, 0.03))
	ok(P.panel.direccion() == "derecha", "al pasar por el centro (zona muerta) no cambia")
	await dedo(0, "suelta", punto(30.0, 0.03))

	# ---------------------------------------------------------------- deslizar sin levantar, y salirse
	var vib0: int = P.panel.vibraciones
	await dedo(0, "pulsa", punto(-90.0, 0.3))
	var seq := [P.panel.direccion()]
	for a in [-45.0 + 20.0, 0.0, 90.0, 180.0, -90.0]:
		await dedo(0, "mueve", punto(a, 0.3))
		seq.append(P.panel.direccion())
	ok(seq == ["arriba", "derecha", "derecha", "abajo", "izquierda", "arriba"], "deslizando el dedo sin levantarlo cambia de dirección: %s" % ", ".join(seq))
	ok(P.panel.vibraciones - vib0 == 5, "una vibración por cada cambio de dirección (%d)" % (P.panel.vibraciones - vib0))
	await dedo(0, "mueve", punto(180.0, 1.3))  # el dedo se sale del área de la cruceta
	ok(P.panel.direccion() == "izquierda", "con el dedo fuera del área sigue valiendo hasta soltar")
	await dedo(0, "mueve", Vector2(m["hablar"]))  # incluso encima de Hablar: el dedo es de la cruceta
	ok(P.panel.direccion() == "derecha", "el dedo de la cruceta no pulsa otros botones al pasar por encima")
	await dedo(0, "suelta", Vector2(m["hablar"]))
	ok(pulsadas().is_empty() and P.pila.is_empty(), "al soltarlo, nada apretado y Hablar no se ha pulsado")

	# ---------------------------------------------------------------- mantener: anda sin cortes
	var dir_libre := ""
	for d in ["derecha", "izquierda", "abajo", "arriba"]:
		var vv: Vector2i = P.mundo.VEC[d]
		var libre := true
		for n in range(1, 4):
			if not P.mundo.transitable(P.mundo.jx + vv.x * n, P.mundo.jy + vv.y * n):
				libre = false
		if libre:
			dir_libre = d
			break
	ok(dir_libre != "", "hay sitio para andar 3 casillas seguidas (%s)" % dir_libre)
	if dir_libre != "":
		Partida.datos["corriendo"] = false
		var desde := Vector2i(P.mundo.jx, P.mundo.jy)
		var vib1: int = P.panel.vibraciones
		await dedo(0, "pulsa", punto(P.panel.ANGULO[dir_libre], 0.3))
		var cuadros_quieto := 0
		var cuadros_suelto := 0
		var empezado := false
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 600 and absi(P.mundo.jx - desde.x) + absi(P.mundo.jy - desde.y) < 3:
			await get_tree().process_frame
			if not Input.is_action_pressed(dir_libre):
				cuadros_suelto += 1
			if P.mundo.moviendo:
				empezado = true
			elif empezado:
				cuadros_quieto += 1
		var andadas := absi(P.mundo.jx - desde.x) + absi(P.mundo.jy - desde.y)
		# Que no cuente la última llegada (a la 3.ª casilla se para porque se acaba el bucle).
		ok(cuadros_suelto == 0, "manteniendo el dedo, la dirección sigue apretada todos los cuadros")
		ok(andadas >= 2, "manteniendo el dedo anda casilla tras casilla (%d casillas en %d ms)" % [andadas, Time.get_ticks_msec() - t0])
		print("  cuadros parado entre casillas mientras se mantiene: %d (andar es de mundo.gd)" % cuadros_quieto)
		ok(P.panel.vibraciones - vib1 == 1, "una sola vibración al empezar, ninguna por casilla (%d)" % (P.panel.vibraciones - vib1))

		# ---------------------------------------------------------------- segundo dedo en Hablar sin cortar
		await dedo(1, "pulsa", Vector2(m["hablar"]))
		ok(P.panel.direccion() == dir_libre and Input.is_action_pressed(dir_libre), "otro dedo en Hablar · Ver no corta la dirección")
		ok(P.panel._apretada(P.panel.zona_id("hablar")), "Hablar · Ver se ve hundido mientras lo aprieta el segundo dedo")
		await dedo(1, "suelta", Vector2(m["hablar"]))
		ok(P.panel.direccion() == dir_libre and Input.is_action_pressed(dir_libre), "al soltar el segundo dedo la dirección sigue")
		await cuadros(10)
		await dedo(0, "suelta", punto(P.panel.ANGULO[dir_libre], 0.3))
		await cuadros(30)
		ok(pulsadas().is_empty(), "al soltar el primer dedo se para")
		# Al revés: el dedo de Hablar primero y luego la cruceta.
		while not P.pila.is_empty():
			P.pulsar("aceptar")
			await cuadros(3)
	await cuadros(20)

	# ---------------------------------------------------------------- hundido, vibración y clic al pulsar
	m = P.panel.medidas_mundo()
	var c_menu: Vector2 = m["menu"].get_center() + Vector2(0, m["menu"].size.y * 0.3)
	await cuadros(4)
	var antes: Color = color_en(c_menu)
	var vib2: int = P.panel.vibraciones
	await dedo(2, "pulsa", c_menu)
	await RenderingServer.frame_post_draw
	var durante: Color = color_en(c_menu)
	ok(P.panel._apretada(P.panel.zona_id("menu")) and durante.get_luminance() < antes.get_luminance() - 0.03, "Menú se hunde y se oscurece mientras se aprieta (luminancia %.2f → %.2f)" % [antes.get_luminance(), durante.get_luminance()])
	ok(P.panel.vibraciones == vib2 + 1 and P.panel.ultima_vibracion >= 15 and P.panel.ultima_vibracion <= 25, "una vibración corta al apretar (%d ms)" % P.panel.ultima_vibracion)
	await foto("boton_hundido")
	ok(P.pila.is_empty(), "el botón no actúa hasta soltar")
	await dedo(2, "mueve", c_menu + Vector2(0, -600))  # se sale arrastrando: se cancela
	await dedo(2, "suelta", c_menu + Vector2(0, -600))
	ok(P.pila.is_empty(), "arrastrar fuera y soltar no abre el menú")

	# ---------------------------------------------------------------- herramienta mantenida: selector
	var c2: Vector2 = centro("herr2")
	await dedo(3, "pulsa", c2)
	await get_tree().create_timer(0.7).timeout
	await cuadros(4)
	ok(not P.pila.is_empty() and (P.pila.back() is Dialogo or P.pila.back() is MenuPausa) and P.pila.back().opciones.size() >= 2, "mantener pulsada la herramienta 2 abre el selector para cambiarla")
	await foto("selector_herramienta")
	await dedo(3, "suelta", c2)
	await cuadros(4)
	ok(not P.pila.is_empty() and (P.pila.back() is Dialogo or P.pila.back() is MenuPausa), "al soltar, el selector sigue abierto (no se usa la herramienta)")
	var atajo_antes := str(Partida.datos.get("atajo", ""))
	var otra: int = 1 - maxi(0, Partida.especiales().find(atajo_antes))
	P.panel.tocar(otra)
	await cuadros(6)
	ok(P.pila.is_empty() and str(Partida.datos.get("atajo", "")) != atajo_antes, "elegida otra herramienta: %s → %s" % [atajo_antes, Partida.datos.get("atajo", "")])
	var c1: Vector2 = centro("herr1")
	var corriendo := bool(Partida.datos.get("corriendo", false))
	await dedo(3, "pulsa", c1)
	await dedo(3, "suelta", c1)
	ok(bool(Partida.datos.get("corriendo", false)) != corriendo, "un toque corto en la herramienta 1 la usa (zapatillas %s)" % ("puestas" if not corriendo else "quitadas"))
	await foto("mapa_zapatillas")

	# ---------------------------------------------------------------- menú: interruptor Vibración
	await dedo(4, "pulsa", m["menu"].get_center())
	await dedo(4, "suelta", m["menu"].get_center())
	await cuadros(4)
	var d = P.pila.back() if not P.pila.is_empty() else null
	var kv := -1
	if (d is Dialogo or d is MenuPausa):
		for i in d.opciones.size():
			if str(d.opciones[i]).begins_with("Vibración"):
				kv = i
	ok(kv >= 0 and str(d.opciones[kv]) == "Vibración: sí", "el menú trae «Vibración: sí» (encendida por defecto)")
	await foto("menu")
	if kv >= 0:
		for clave in ["Ajustes", "Vibración"]:  # con el dedo de verdad: Menú > Ajustes > Vibración
			d = P.pila.back()
			var c: Vector2 = d.get_global_transform_with_canvas() * ((d.boton(clave)["r"] as Rect2).get_center() * d.S)
			for baja in [true, false]:
				var t := InputEventScreenTouch.new()
				t.index = 5
				t.position = c
				t.pressed = baja
				get_viewport().push_input(t, true)
				await cuadros(2)
			await cuadros(4)
		d = P.pila.back()
		var guardado = JSON.parse_string(FileAccess.get_file_as_string(Partida.ruta_guardado))
		ok(Partida.datos.get("vibracion", true) == false and (d is Dialogo or d is MenuPausa) and str(d.opciones[kv]) == "Vibración: no", "al tocarlo pasa a «Vibración: no»")
		ok(typeof(guardado) == TYPE_DICTIONARY and guardado.get("vibracion", true) == false, "queda guardado en la partida (vibracion: false)")
		var vib3: int = P.panel.vibraciones
		P.pulsar("cancelar")
		await cuadros(4)
		P.pulsar("cancelar")
		await cuadros(6)
		await dedo(0, "pulsa", punto(0.0, 0.3))
		await dedo(0, "suelta", punto(0.0, 0.3))
		ok(P.panel.vibraciones == vib3, "con la vibración apagada no se pide vibrar")
		Partida.aplicar(guardado)
		ok(Partida.datos.get("vibracion", true) == false, "al cargar la partida sigue apagada")
		Partida.datos["vibracion"] = true
		Partida.guardar_solo()
	await cuadros(10)

	# ---------------------------------------------------------------- otras pantallas con el panel nuevo
	P.decir("La Profesora Encina te espera en su laboratorio, al este de tu casa.")
	await cuadros(4)
	await foto("dialogo")
	P.pulsar("aceptar")
	await cuadros(6)
	P.mundo._guion_tienda()
	for i in 200:   # la tía Paca habla sin estar delante (aquí se llama al guion a mano): entra andando y se va (escena.gd)
		await cuadros(2)
		if (P.pila.back() is Dialogo or P.pila.back() is MenuPausa) and not P.pila.back().opciones.is_empty():
			print("       (la lista de la tienda sale a la vuelta %d)" % i)
			break
		P.pulsar("aceptar")
	await foto("tienda")
	ok((P.pila.back() is Dialogo or P.pila.back() is MenuPausa) and P.pila.back().opciones.size() >= 2 and P.panel.zonas.size() >= 2, "la tienda enseña sus artículos como botones del panel")
	while not P.pila.is_empty():
		P.pulsar("cancelar")
		await cuadros(3)
	P.ver_region()
	await cuadros(6)
	await foto("region")
	ok(P.panel.zonas.size() == 4, "el mapa de la región se maneja con las flechas, Volver y Aceptar del panel")
	P.panel.tocar(2)  # Volver
	await cuadros(6)
	ok(P.pila.is_empty(), "Volver cierra el mapa de la región")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
