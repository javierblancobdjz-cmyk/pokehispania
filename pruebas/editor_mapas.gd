extends Node
## Prueba del editor de mapas (codigo/editor_mapas.gd), de su nota en «Tus notas» y de herramientas/nota_mapa.py.
## NO toca la red ni el servidor de verdad: usa el servidor simulado de pruebas/panel_beta.gd (clase Servidor), que hace
## lo mismo que supabase/20261213231933_pkh_notas_creador.sql. La cuenta «de creador» solo existe en ese servidor de mentira.
## Necesita VENTANA (toca casillas y botones con el «dedo» en píxeles de la ventana). Parte de una partida con equipo
## (la que deja humo.gd); lleva al jugador a Badajoz, 17,10.
## Uso: godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/editor_mapas.gd --tactil=1 --guardado=<copia>
##      (o --resolution 960x720 sin --tactil, para el ordenador). Con --cap=<carpeta> [--pref=<prefijo>] deja capturas.
## La herramienta del Mac se prueba sobre una copia de MAPAS/ en pruebas/_tmp/ (se borra al acabar).

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const EditorMapas = preload("res://codigo/editor_mapas.gd")
const Creador = preload("res://codigo/creador.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const EntradaTexto = preload("res://codigo/entrada_texto.gd")

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"
const MAPA := "badajoz"
const INICIO := Vector2i(10, 14)
const CARTEL := "Al río por el camino de abajo."
const PERSONA := ["Rosa", "¡Qué calor hace hoy en la plaza!"]
const AL_MAC := "Arbustos y piedra para cortar la calle recta."

var P
var M
var S
var fallos := 0
var movil := false
var tmp_creados: Array = []

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func en_lista() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func opciones() -> Array:
	return arriba().opciones if en_lista() else []

func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
			return
		await pulsar("aceptar")

func elige(empieza: String) -> bool:
	await pasar_textos()
	if not en_lista():
		return false
	var t = arriba()
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(empieza):
			t.sel = k
			await pulsar("aceptar")
			await cuadros(3)
			return true
	return false

func editor() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == EditorMapas else null

func panel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == PanelBeta else null

func a_ventana(n: CanvasItem, p: Vector2) -> Vector2:
	return n.get_viewport().get_final_transform() * (n.get_global_transform_with_canvas() * p)

func clic(donde: Vector2) -> void:
	for apretar in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = apretar
		ev.position = donde
		ev.global_position = donde
		Input.parse_input_event(ev)
		await cuadros(2)

## Un dedo de verdad (toque de pantalla, como en el móvil; Godot lo convierte además en ratón imitado).
func dedo(donde: Vector2) -> void:
	for apretar in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = apretar
		ev.position = donde
		Input.parse_input_event(ev)
		await cuadros(2)

## En el móvil, toques de pantalla; en el ordenador, clics de ratón.
func tocar(donde: Vector2) -> void:
	if movil:
		await dedo(donde)
	else:
		await clic(donde)

## Arrastra el dedo (o el ratón) de a hasta b en unos pasos.
func arrastrar(a: Vector2, b: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = a
	ev.global_position = a
	Input.parse_input_event(ev)
	await cuadros(1)
	for i in range(1, 7):
		var m := InputEventMouseMotion.new()
		m.position = a.lerp(b, i / 6.0)
		m.global_position = m.position
		m.button_mask = MOUSE_BUTTON_MASK_LEFT
		m.relative = (b - a) / 6.0
		Input.parse_input_event(m)
		await cuadros(1)
	var s := InputEventMouseButton.new()
	s.button_index = MOUSE_BUTTON_LEFT
	s.pressed = false
	s.position = b
	s.global_position = b
	Input.parse_input_event(s)
	await cuadros(2)

func tecla(k: Key) -> void:
	for apretar in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = apretar
		Input.parse_input_event(ev)
		await cuadros(2)

func esperar(cond: Callable, n: int = 90) -> bool:
	for i in n:
		if cond.call():
			return true
		await cuadros(1)
	return false

## Toca con el dedo la casilla c del mapa (en píxeles de la ventana).
func tocar_casilla(ed, c: Vector2i) -> void:
	await tocar(ed.centro_en_ventana(c))
	await cuadros(2)

## Toca un botón por su id: de la franja del móvil o de la pantalla del editor.
func tocar_boton(ed, id: String) -> bool:
	if ed._pie != null and ed._pie.visible:
		for z in ed.zonas_pie(ed._pie.size):
			if str(z["id"]) == id:
				await tocar(a_ventana(ed._pie, (z["r"] as Rect2).get_center()))
				await cuadros(2)
				return true
	for z in ed.zonas():
		if str(z["id"]) == id:
			await tocar(a_ventana(ed, (z["r"] as Rect2).get_center()))
			await cuadros(2)
			return true
	return false

## Contesta la pregunta de texto que haya abierta (Cartel, Persona): en ordenador y en estas pruebas, EntradaTexto.
func contestar(t: String) -> bool:
	if not await esperar(func(): return arriba() is EntradaTexto, 60):
		return false
	var e = arriba()
	e.linea.text = t
	e.linea.text_submitted.emit(t)
	await cuadros(3)
	return true

## Las letras de MAPAS/<mapa>.txt (lo que el Mac tiene en el fichero).
func letras_del_fichero(id: String) -> Array:
	var r: Array = []
	var dentro := false
	for l in FileAccess.get_file_as_string("res://MAPAS/%s.txt" % id).split("\n"):
		var s := l.strip_edges(false, true)
		if s.strip_edges() == "MAPA":
			dentro = true
			continue
		if not dentro:
			continue
		if s.strip_edges() == "FIN":
			break
		if s.strip_edges() == "" or RegEx.create_from_string("^\\s+[\\d\\s]*$").search(s) != null:
			continue
		var m := RegEx.create_from_string("^\\d+ ").search(s)
		r.append(s.substr(m.get_end()) if m != null else s)
	return r

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	await cuadros(4)
	movil = P.panel != null and P.panel.visible
	comprobar(P.pila.is_empty() and M.visible, "partida cargada, en el mundo (%s)" % ("móvil en vertical, con panel" if movil else "ordenador"))
	comprobar(not Nube.activa(), "la prueba no tiene red: Nube.activa() es falso")
	comprobar(DisplayServer.get_name() != "headless", "la prueba va con ventana")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	M.cargar_mapa(MAPA, INICIO.x, INICIO.y, "abajo")
	await cuadros(4)
	var md5_txt := FileAccess.get_md5("res://MAPAS/%s.txt" % MAPA)
	var md5_json := FileAccess.get_md5("res://datos/mapas/%s.json" % MAPA)
	var filas_antes: Array = (Datos.mapa(MAPA)["filas"] as Array).duplicate()
	await _sin_marca()
	await _con_marca(filas_antes)
	await _tus_notas()
	await _herramienta_mac()
	comprobar(FileAccess.get_md5("res://MAPAS/%s.txt" % MAPA) == md5_txt and FileAccess.get_md5("res://datos/mapas/%s.json" % MAPA) == md5_json,
		"el juego no ha tocado ni MAPAS/%s.txt ni datos/mapas/%s.json" % [MAPA, MAPA])
	for d in tmp_creados:
		_borrar(d)
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	Red.activo = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- sin la marca: ni opción, ni editor, ni llamadas

func _sin_marca() -> void:
	Nube.creador = false
	P.abrir_menu()
	await cuadros(4)
	var ops: Array = opciones()
	comprobar(not ops.is_empty() and not ops.has("Creador"), "sin la marca, el menú no tiene «Creador»")
	await pulsar("cancelar")
	await cuadros(3)
	var r: bool = await Creador.menu(P)
	comprobar(not r and P.pila.is_empty(), "sin la marca, el menú del creador no se abre aunque se le llame")
	comprobar(not EditorMapas.se_puede_abrir(P), "sin la marca, EditorMapas.se_puede_abrir() es falso")
	await EditorMapas.empezar(P)
	await EditorMapas.empezar_luego(P)
	comprobar(editor() == null and P.pila.is_empty() and not M.bloqueado, "sin la marca, empezar() no abre nada aunque se le llame")
	var r1: Dictionary = await PanelBeta.enviar_nota("mapa", {"texto": "", "mapa": MAPA, "cambios": [{"x": 1, "y": 1, "antes": ".", "despues": "b"}]})
	comprobar(r1["estado"] == "apagado" and S.llamadas.size() == 0, "sin la marca, una nota de mapa contesta «apagado» y no se llama al servidor")
	# Con la marca, pero con una sala de amigos abierta: tampoco.
	Nube.creador = true
	Red.activo = true
	comprobar(not EditorMapas.se_puede_abrir(P), "con una sala de amigos abierta, tampoco")
	await EditorMapas.empezar(P)
	comprobar(editor() == null and P.pila.is_empty(), "con una sala abierta, empezar() no abre nada")
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	var ops2: Array = opciones()
	var gris := false
	for f in arriba().extra.get("creador", {}).get("filas", []):
		if str(f["id"]) == "editor":
			gris = bool(f.get("gris", false)) and str(f["ayuda"]) == "Ábrelo andando por un mapa"
	comprobar(not ops2.is_empty() and gris, "con una sala abierta, «Editor de mapas» sale en gris con «Ábrelo andando por un mapa»")
	await elige("Editor de mapas")
	await cuadros(6)
	comprobar(editor() == null and (arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("creador"), "y tocarlo en gris no abre nada: se sigue en el menú del creador")
	for i in 6:
		if P.pila.is_empty():
			break
		await pulsar("cancelar")
		await cuadros(2)
	Red.activo = false
	comprobar(S.llamadas.size() == 0, "nada de eso ha llamado al servidor")

# ---------------------------------------------------------------- con la marca: editar, avisar, probar y mandar

func _con_marca(filas_antes: Array) -> void:
	Nube.creador = true
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	var ops: Array = opciones()
	comprobar(ops.has("Editor de mapas") and ops.find("Editor de mapas") == ops.find("Panel de la beta") + 2, "con la marca, el menú del creador lleva «Editor de mapas» (después del Panel de la beta y de «Qué hay y qué falta»)")
	await foto("0_menu_creador")
	await elige("Editor de mapas")
	await esperar(func(): return editor() != null, 90)
	var ed = editor()
	comprobar(ed != null, "«Editor de mapas» abre el editor sobre el mapa en que se está")
	if ed == null:
		return
	await cuadros(4)
	comprobar(M.bloqueado and ed.fase == "editar" and ed.mapa_id == MAPA and ed.cambios.is_empty(), "el juego queda parado y el editor, en %s y sin cambios" % ed.mapa_id)
	var pl: Dictionary = ed.plan()
	var barra: Rect2 = pl["barra"]
	var vista: Rect2 = pl["vista"]
	comprobar(barra.size.y <= 0.12 * (vista.end.y) + 1.0, "la barra de arriba tapa poco: %d de %d de alto" % [int(barra.size.y), int(vista.end.y)])
	if movil:
		comprobar(ed._pie != null and ed._pie.visible and ed._pie.position == P.panel.position and ed._pie.size == P.panel.size, "en el móvil la paleta va donde el panel de botones, no encima del mapa")
		comprobar(not pl.has("tira") and is_equal_approx(vista.end.y, P.marco.size.y - P.solape), "y el mapa se ve entero entre la barra y el panel")
	else:
		var tira: Rect2 = pl["tira"]
		comprobar(tira.size.y <= 0.22 * 720.0, "en ordenador la paleta es una tira de abajo de %d de alto (de 720)" % int(tira.size.y))
	var ids: Array = ed.zonas().map(func(z): return str(z["id"]))
	if movil:
		ids += ed.zonas_pie(ed._pie.size).map(func(z): return str(z["id"]))
	var faltan: Array = ["deshacer", "salir", "probar", "mandar_abrir", "herramienta:arbusto", "herramienta:quitar", "herramienta:piedra", "herramienta:hierba", "herramienta:cartel", "herramienta:persona"].filter(func(i): return not ids.has(i))
	comprobar(faltan.is_empty(), "barra con Deshacer y Salir; paleta Arbusto, Quitar, Piedra, Hierba, Cartel y Persona; Probar andando y Mandar al Mac (faltan: %s)" % str(faltan))
	await foto("1_editor_abierto")

	# --- poner con el dedo
	comprobar(ed.herramienta == "arbusto", "empieza con Arbusto elegido")
	await tocar_casilla(ed, Vector2i(11, 13))
	await tocar_casilla(ed, Vector2i(12, 13))
	comprobar(ed.cambios.has(Vector2i(11, 13)) and ed.cambios.has(Vector2i(12, 13)) and M.letra(11, 13) == "b" and M.letra(12, 13) == "b", "tocar dos casillas con Arbusto las pone (y el mapa las pinta)")
	comprobar(str(Datos.mapa(MAPA)["filas"][13]) == str(filas_antes[13]), "el mapa de verdad (el de Datos) sigue igual: solo cambia la copia en memoria")
	await tocar_boton(ed, "herramienta:piedra")
	comprobar(ed.herramienta == "piedra", "tocar «Piedra» en la paleta la elige")
	await tocar_casilla(ed, Vector2i(13, 15))
	await tocar_boton(ed, "herramienta:hierba")
	await tocar_casilla(ed, Vector2i(9, 15))
	comprobar(M.letra(13, 15) == "Z" and M.letra(9, 15) == ed.letra_hierba and ed.letra_hierba == "r", "Piedra pone granito (Z) y Hierba la hierba alta del mapa (%s)" % ed.letra_hierba)
	await foto("2_paleta_y_cambios")
	# Quitar: lo puesto vuelve a como estaba; un arbusto de antes se quita; un cartel suelto, también.
	await tocar_boton(ed, "herramienta:quitar")
	await tocar_casilla(ed, Vector2i(13, 15))
	comprobar(not ed.cambios.has(Vector2i(13, 15)) and M.letra(13, 15) == str(filas_antes[15])[13], "Quitar sobre lo puesto lo deshace (la casilla vuelve a «%s»)" % str(filas_antes[15])[13])
	await ed.poner(Vector2i(15, 15))
	comprobar(ed.cambios.has(Vector2i(15, 15)) and ed.cambios[Vector2i(15, 15)]["antes"] == "b" and ed.cambios[Vector2i(15, 15)]["despues"] == ".", "Quitar sobre un arbusto del mapa deja hierba (b -> .)")
	var cartel_viejo = M.objeto_en(12, 12)
	await ed.poner(Vector2i(12, 12))
	comprobar(cartel_viejo != null and M.objeto_en(12, 12) == null and ed.cambios[Vector2i(12, 12)].has("quitar"), "Quitar sobre un cartel suelto lo quita (en la copia)")
	var vecino = M.objeto_en(8, 12)
	var r_v: String = await ed.poner(Vector2i(8, 12))
	comprobar(vecino != null and r_v == EditorMapas.TEXTOS["no_se_quita"] and M.objeto_en(8, 12) != null, "una persona de misión no se quita: «%s»" % r_v)
	var r_n: String = await ed.poner(Vector2i(10, 14))
	comprobar(r_n == EditorMapas.TEXTOS["nada_que_quitar"], "Quitar en el camino: «%s»" % r_n)
	# Deshacer: el botón de la barra.
	var n_antes: int = ed.cambios.size()
	await tocar_boton(ed, "deshacer")
	comprobar(ed.cambios.size() == n_antes - 1 and not ed.cambios.has(Vector2i(12, 12)) and M.objeto_en(12, 12) != null, "«Deshacer» devuelve el cartel quitado")
	await ed.poner(Vector2i(12, 12))
	await tocar_boton(ed, "deshacer")
	await tocar_boton(ed, "deshacer")   # y el quitar de 9,3
	await tocar_boton(ed, "deshacer")   # y el quitar de 20,11 (vuelve la piedra)
	comprobar(not ed.cambios.has(Vector2i(15, 15)) and ed.cambios.has(Vector2i(13, 15)) and M.letra(13, 15) == "Z", "«Deshacer» va hacia atrás paso a paso (vuelve la piedra que se había quitado)")
	await ed.poner(Vector2i(15, 15))
	await ed.poner(Vector2i(12, 12))
	# Cartel y Persona: piden su texto.
	await tocar_boton(ed, "herramienta:cartel")
	ed.poner(Vector2i(11, 15))
	var ok_c := await contestar(CARTEL)
	await esperar(func(): return editor() != null, 30)
	comprobar(ok_c and ed.cambios.has(Vector2i(11, 15)) and ed.cambios[Vector2i(11, 15)].get("texto") == CARTEL and M.objeto_en(11, 15) != null, "Cartel pide el texto y lo pone: «%s»" % CARTEL)
	ed.elegir_herramienta("persona")
	ed.poner(Vector2i(13, 16))
	var ok_n := await contestar(PERSONA[0])
	var ok_f := await contestar(PERSONA[1])
	await esperar(func(): return editor() != null, 30)
	var cp: Dictionary = ed.cambios.get(Vector2i(13, 16), {})
	comprobar(ok_n and ok_f and cp.get("nombre") == PERSONA[0] and cp.get("texto") == PERSONA[1] and M.objeto_en(13, 16) != null, "Persona pide nombre y frase y la pone: %s, «%s»" % PERSONA)
	ed.elegir_herramienta("cartel")
	ed.poner(Vector2i(7, 13))
	var cancelado := await contestar("")
	await esperar(func(): return editor() != null, 30)
	comprobar(cancelado and not ed.cambios.has(Vector2i(7, 13)), "si se cancela el texto, no se pone nada")
	var r_o: String = await ed.poner(Vector2i(10, 14))
	comprobar(r_o == EditorMapas.TEXTOS["ahi_estas"], "encima del jugador no: «%s»" % r_o)
	ed.elegir_herramienta("arbusto")
	var r_e: String = await ed.poner(Vector2i(11, 15))
	comprobar(r_e == EditorMapas.TEXTOS["ocupada"], "sobre un cartel no se pone un arbusto: «%s»" % r_e)
	await foto("3_cambios_borde_ocre")
	comprobar(ed.aviso == "", "con estos cambios no se cierra nada (sin aviso; quitar el cartel de 9,9 a propósito no cuenta): «%s»" % ed.aviso)

	# --- aviso de cierre de paso
	var n1: int = ed.cambios.size()
	await ed.poner(Vector2i(3, 16))
	comprobar(ed.aviso.begins_with("Esto cierra el paso") and ed.aviso.contains("la salida hacia Tu casa"), "un arbusto delante de la puerta de casa avisa: «%s»" % ed.aviso)
	comprobar(ed.cambios.has(Vector2i(3, 16)), "es un aviso, no una prohibición: el arbusto se queda")
	ed.deshacer()
	comprobar(ed.aviso == "" and ed.cambios.size() == n1, "al deshacerlo, el aviso se va")
	for c in [Vector2i(10, 13), Vector2i(9, 14), Vector2i(11, 14), Vector2i(10, 15)]:
		await ed.poner(c)
	comprobar(ed.aviso == EditorMapas.TEXTOS["encierra"], "rodear al jugador: «%s»" % ed.aviso)
	_asomar_jugador(ed)
	await foto("4_aviso_cierre")
	for i in 4:
		ed.deshacer()
	comprobar(ed.aviso == "" and ed.cambios.size() == n1, "deshecho, sin aviso")
	# Tope de cambios del servidor (400).
	var guardados: Dictionary = ed.cambios
	var llenos := guardados.duplicate()
	var i_f := 0
	while llenos.size() < PanelBeta.CAMBIOS_MAX:
		llenos[Vector2i(-1000 - i_f, -1000)] = {}
		i_f += 1
	ed.cambios = llenos
	var r_t: String = await ed._poner(Vector2i(7, 16))
	ed.cambios = guardados
	comprobar(r_t == EditorMapas.TEXTOS["tope"] % PanelBeta.CAMBIOS_MAX, "con %d cambios no deja poner más: «%s»" % [PanelBeta.CAMBIOS_MAX, r_t])

	# --- teclado (ordenador)
	if not movil:
		await tecla(KEY_2)
		comprobar(ed.herramienta == "quitar", "en ordenador, la tecla 2 elige «Quitar»")
		await tecla(KEY_1)
		ed.cursor = Vector2i(7, 16)
		await pulsar("derecha")
		comprobar(ed.cursor == Vector2i(8, 16), "las flechas mueven el recuadro blanco")
		await pulsar("aceptar")
		comprobar(ed.cambios.has(Vector2i(8, 16)) and M.letra(8, 16) == "b", "espacio/Z/Intro ponen lo elegido en el recuadro")
		await tecla(KEY_BACKSPACE)
		comprobar(not ed.cambios.has(Vector2i(8, 16)), "Retroceso deshace")

	# --- mover el mapa arrastrando y con la cruceta
	var cam0: Vector2 = M.camara()
	var c_v: Vector2 = a_ventana(ed, (ed.plan()["vista"] as Rect2).get_center())
	await arrastrar(c_v, c_v + Vector2(-120, -60))
	var cam1: Vector2 = M.camara()
	comprobar(cam1 != cam0 and ed.cambios.size() == n1, "arrastrar el mapa lo mueve (cámara %s -> %s) sin poner nada" % [str(cam0), str(cam1)])
	if movil:
		var cam2: Vector2 = M.camara()
		await tocar_boton(ed, "cruz:izquierda")
		comprobar(M.camara().x < cam2.x, "la cruceta pequeña de la paleta mueve el mapa")
	comprobar(M.jx == INICIO.x and M.jy == INICIO.y, "mover el mapa no mueve al jugador")
	ed._poner_desplazo(Vector2.ZERO)
	await cuadros(2)

	# --- probar andando
	await tocar_boton(ed, "probar")
	comprobar(ed.fase == "probar", "«Probar andando» empieza a probar")
	comprobar(not M.is_processing() and Partida.datos.get("fantasma", false) == false, "probando, el mundo no hace nada por su cuenta y no se atraviesa nada")
	await foto("5_probando_andando")
	comprobar(ed.paso_de_prueba("derecha") and M.jx == 11 and M.jy == 14, "probando se anda (a 11,14)")
	comprobar(not ed.paso_de_prueba("arriba") and M.jy == 14, "el arbusto puesto en 11,13 es sólido")
	comprobar(not ed.paso_de_prueba("abajo") and M.jy == 14, "el cartel puesto en 11,15 tapa su casilla")
	ed.hablar()
	await esperar(func(): return (arriba() is Dialogo or arriba() is MenuPausa), 30)
	var d = arriba()
	comprobar((d is Dialogo or d is MenuPausa) and str(d.paginas[0]) == CARTEL, "mirando al cartel nuevo se lee su texto")
	await pasar_textos()
	await esperar(func(): return editor() != null, 30)
	comprobar(ed.paso_de_prueba("izquierda") and ed.paso_de_prueba("abajo") and ed.paso_de_prueba("izquierda") and M.jx == 9 and M.jy == 15, "la hierba puesta en 9,15 se pisa")
	# Andar de verdad: con la tecla apretada o con el dedo en la cruceta.
	var x0: int = M.jx
	if movil:
		await ed.pulsar_zona("cruz_probar:derecha")
	else:
		Input.action_press("derecha")
	await cuadros(20)
	if movil:
		ed._dir_dedo = ""
	else:
		Input.action_release("derecha")
	await esperar(func(): return not M.moviendo, 60)
	comprobar(M.jx > x0, "%s, el jugador anda (de %d a %d)" % ["con el dedo en la cruceta" if movil else "con la flecha apretada", x0, M.jx])
	await foto("5b_probando_andado")
	await tocar_boton(ed, "volver_editor")
	comprobar(ed.fase == "editar" and M.jx == INICIO.x and M.jy == INICIO.y and M.is_processing() and M.mapa_id == MAPA, "«Volver al editor» devuelve al jugador a %d,%d y al editor" % [INICIO.x, INICIO.y])
	comprobar(not Partida.datos.has("fantasma") or Partida.datos.get("fantasma") == false, "el interruptor «fantasma» queda como estaba")

	# --- mandar: primero los errores del servidor
	await tocar_boton(ed, "mandar_abrir")
	comprobar(ed.fase == "mandar", "«Mandar al Mac» abre el cuadro de mandar")
	ed.poner_texto(AL_MAC)
	await foto("6_mandar")
	var nb := {"nombre": NOMBRE, "pin": PIN}
	var casos := [
		["sin_conexion", nb, func(): S.cortado = true, func(): S.cortado = false],
		["pin", {"nombre": NOMBRE, "pin": "0000"}, func(): pass, func(): pass],
		["no_creador", {"nombre": "normal", "pin": "1111"}, func(): pass, func(): pass],
		["bloqueada", nb, func(): S.cuentas[NOMBRE]["bloqueada"] = true, func(): S.cuentas[NOMBRE]["bloqueada"] = false],
		["sin_cuenta", {}, func(): pass, func(): pass],
	]
	for caso in casos:
		if (caso[1] as Dictionary).is_empty():
			Partida.datos.erase("nube")
		else:
			Partida.datos["nube"] = caso[1]
		(caso[2] as Callable).call()
		var antes: int = S.notas.size()
		await ed.pulsar_zona("mandar")
		await esperar(func(): return not ed.ocupado, 60)
		comprobar(ed.fase == "mandar" and ed.nota_error == PanelBeta.mensaje(caso[0]) and S.notas.size() == antes and ed.cambios.size() == n1, "con «%s»: el cuadro sigue abierto, con los cambios, y dice «%s»" % [caso[0], PanelBeta.mensaje(caso[0])])
		if caso[0] == "sin_conexion":
			await foto("6b_error_sin_conexion")
		(caso[3] as Callable).call()
	Partida.datos["nube"] = nb
	# Ahora sí.
	var llamadas_antes: int = S.llamadas.size()
	await ed.pulsar_zona("mandar")
	await esperar(func(): return not ed.ocupado, 60)
	comprobar(S.llamadas.size() == llamadas_antes + 1 and S.llamadas[-1] == "pkh_nota_enviar", "«Mandar al Mac» hace una llamada a pkh_nota_enviar")
	var n: Dictionary = S.notas[-1] if not S.notas.is_empty() else {}
	comprobar(n.get("tipo") == "mapa" and n.get("mapa") == MAPA and n.get("texto") == AL_MAC and n.get("sello_beta") == PanelBeta.sello_propio() and n.get("decidido_por") == NOMBRE, "el servidor la tiene: tipo «mapa», %s, lo escrito, el sello de la beta y la cuenta" % MAPA)
	var cs: Array = n.get("cambios", [])
	comprobar(cs.size() == n1, "con sus %d cambios" % cs.size())
	var fichero := letras_del_fichero(MAPA)
	var bien_antes := true
	var bien_despues := true
	for c in cs:
		var x: int = c["x"]
		var y: int = c["y"]
		if str(fichero[y])[x] != str(c["antes"]):
			bien_antes = false
			print("NOTA   %d,%d: antes «%s», en el fichero «%s»" % [x, y, c["antes"], str(fichero[y])[x]])
		if not Datos.casillas.has(str(c["despues"])) or str(c["despues"]).length() != 1:
			bien_despues = false
	comprobar(bien_antes, "cada «antes» es la letra real de MAPAS/%s.txt" % MAPA)
	comprobar(bien_despues, "cada «despues» es una letra de datos/casillas.json")
	var por: Dictionary = {}
	for c in cs:
		por["%d,%d" % [c["x"], c["y"]]] = c
	comprobar(por.get("11,13", {}).get("despues") == "b" and por.get("13,15", {}).get("despues") == "Z" and por.get("9,15", {}).get("despues") == "r" and por.get("15,15", {}).get("despues") == ".", "arbusto b, piedra Z, hierba r y quitar (b -> .)")
	comprobar(por.get("11,15", {}).get("que") == "cartel" and por.get("11,15", {}).get("texto") == CARTEL and por.get("11,15", {}).get("antes") == por.get("11,15", {}).get("despues"), "el cartel va con su texto (y la letra de debajo no cambia)")
	comprobar(por.get("13,16", {}).get("que") == "persona" and por.get("13,16", {}).get("nombre") == PERSONA[0] and por.get("13,16", {}).get("texto") == PERSONA[1] and str(por.get("13,16", {}).get("sprite", "")) != "", "la persona, con nombre, frase y dibujo")
	comprobar(typeof(por.get("12,12", {}).get("quitar")) == TYPE_DICTIONARY and por["12,12"]["quitar"].get("tipo") == "cartel", "quitar un cartel lleva qué se quita: %s" % str(por.get("12,12", {}).get("quitar")))
	var limpio := true
	for c in cs:
		for k in c:
			if str(k).begins_with("_") or k == "cosa":
				limpio = false
	comprobar(limpio, "en la nota no va nada de uso interno")
	var ctx: Dictionary = n.get("contexto", {})
	comprobar(ctx.get("fichero") == "MAPAS/%s.txt" % MAPA and str(ctx.get("resumen", "")) != "", "el contexto dice el fichero y el resumen: «%s»" % str(ctx.get("resumen", "")))
	print("NOTA   nota mandada: %s" % JSON.stringify(n.get("cambios")))
	comprobar(ed.fase == "enviada" and ed.id_enviada == int(n.get("id", -2)), "el cuadro dice «%s»" % ed._texto_enviada())
	await foto("7_enviada")
	await tocar_boton(ed, "vale")
	await cuadros(4)
	comprobar(editor() == null and P.pila.is_empty() and not M.bloqueado, "«Vale» cierra el editor y el juego sigue")
	comprobar(is_same(M.mapa, Datos.mapa(MAPA)) and M.letra(11, 13) == str(filas_antes[13])[11] and M.objeto_en(11, 15) == null and M.objeto_en(12, 12) != null, "al salir, el mapa es el de verdad: sin arbusto, sin cartel nuevo y con el cartel de antes")
	comprobar(M.desplazo_editor == Vector2.ZERO and M.jx == INICIO.x and M.jy == INICIO.y and Partida.datos["mapa"] == MAPA, "la cámara y el jugador, como estaban")
	tmp_nota = n
	# Salir sin mandar pide confirmación; con nada puesto, sale sin preguntar.
	EditorMapas.empezar(P)
	await esperar(func(): return editor() != null, 30)
	var ed2 = editor()
	if ed2 != null:
		await ed2.poner(Vector2i(11, 13))
		await tocar_boton(ed2, "salir")
		comprobar(ed2.fase == "salir", "«Salir» con cambios pregunta antes")
		await foto("8_salir_sin_mandar")
		await tocar_boton(ed2, "salir_no")
		comprobar(ed2.fase == "editar" and ed2.cambios.size() == 1, "«Seguir» vuelve al editor con lo puesto")
		await pulsar("cancelar")
		await pulsar("aceptar")   # señalado: «Seguir»; con la flecha a la izquierda, «Sí, salir»
		comprobar(ed2.fase == "editar", "Esc + Intro (con «Seguir» señalado) no sale")
		await pulsar("cancelar")
		await pulsar("izquierda")
		await pulsar("aceptar")
		await cuadros(4)
		comprobar(editor() == null and P.pila.is_empty() and M.letra(11, 13) == str(filas_antes[13])[11], "«Sí, salir» cierra sin mandar y el mapa queda como estaba")
	EditorMapas.empezar(P)
	await esperar(func(): return editor() != null, 30)
	if editor() != null:
		await tocar_boton(editor(), "salir")
		await cuadros(3)
		comprobar(editor() == null and P.pila.is_empty() and not M.bloqueado, "sin cambios, «Salir» sale sin preguntar")

var tmp_nota := {}

## Corre el mapa para que se vea al jugador (para la foto del aviso).
func _asomar_jugador(ed) -> void:
	ed._poner_desplazo(Vector2.ZERO)
	await cuadros(2)

# ---------------------------------------------------------------- «Tus notas»

func _tus_notas() -> void:
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	await elige("Panel de la beta")
	await cuadros(4)
	var p = panel()
	comprobar(p != null, "se abre el Panel de la beta")
	if p == null:
		return
	p.pulsar_zona("pestana:notas")
	await esperar(func(): return p.notas_estado == "ok" or p.fase == "error", 60)
	await cuadros(2)
	var textos := []
	for m in p.plan()["tarjetas"]:
		for pz in m["piezas"]:
			textos.append(str(pz["texto"]))
	var titulo := "Mapa · Badajoz, %d cambios" % int(tmp_nota.get("cambios", []).size())
	comprobar(p.notas_estado == "ok" and textos.has(titulo) and textos.has(AL_MAC) and textos.has("ENVIADA"), "en «Tus notas» sale «%s», con lo escrito y la chapa ENVIADA" % titulo)
	await foto("9_tus_notas")
	for i in 8:
		if P.pila.is_empty():
			break
		await pulsar("cancelar")
		await cuadros(2)
	comprobar(P.pila.is_empty() and not M.bloqueado, "fin: todo cerrado, en el mundo")

# ---------------------------------------------------------------- herramientas/nota_mapa.py (lo que hace el Mac)

func _borrar(ruta: String) -> void:
	OS.execute("rm", ["-rf", ProjectSettings.globalize_path(ruta)])

func _python(args: Array) -> Array:
	var salida: Array = []
	var rc := OS.execute("python3", args, salida, true)
	return [rc, "\n".join(salida)]

func _herramienta_mac() -> void:
	if tmp_nota.is_empty():
		comprobar(false, "no hay nota mandada para probar la herramienta del Mac")
		return
	var base := "res://pruebas/_tmp/editor_mapas_%d" % OS.get_process_id()
	tmp_creados.append(base)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(base + "/MAPAS"))
	for f in DirAccess.get_files_at("res://MAPAS"):
		if f.ends_with(".txt"):
			DirAccess.copy_absolute(ProjectSettings.globalize_path("res://MAPAS/" + f), ProjectSettings.globalize_path(base + "/MAPAS/" + f))
	var nota := ProjectSettings.globalize_path(base + "/nota.json")
	var f2 := FileAccess.open(nota, FileAccess.WRITE)
	f2.store_string(JSON.stringify(tmp_nota))
	f2.close()
	var herramienta := ProjectSettings.globalize_path("res://herramientas/nota_mapa.py")
	var carpeta := ProjectSettings.globalize_path(base + "/MAPAS")
	var copia := base + "/MAPAS/%s.txt" % MAPA
	var md5_0 := FileAccess.get_md5(copia)
	var r0: Array = _python([herramienta, "aplicar", nota, "--carpeta", carpeta, "--seco"])
	comprobar(r0[0] == 0 and FileAccess.get_md5(copia) == md5_0, "nota_mapa.py --seco: el verificador la da por buena y no escribe nada")
	var r1: Array = _python([herramienta, "aplicar", nota, "--carpeta", carpeta])
	print("NOTA   nota_mapa.py dice:\n" + str(r1[1]).strip_edges())
	comprobar(r1[0] == 0 and FileAccess.get_md5(copia) != md5_0, "nota_mapa.py aplica la nota a la copia de MAPAS/%s.txt" % MAPA)
	var texto := FileAccess.get_file_as_string(copia)
	var filas: Array = []
	var dentro := false
	for l in texto.split("\n"):
		if l.strip_edges() == "MAPA":
			dentro = true
		elif l.strip_edges() == "FIN":
			dentro = false
		elif dentro and RegEx.create_from_string("^\\d+ ").search(l) != null:
			filas.append(l.substr(RegEx.create_from_string("^\\d+ ").search(l).get_end()))
	var letras_bien := true
	for c in tmp_nota["cambios"]:
		if str(filas[int(c["y"])])[int(c["x"])] != str(c["despues"]):
			letras_bien = false
	comprobar(letras_bien, "en la copia, cada casilla tiene su letra nueva")
	comprobar(texto.contains("COSA 11,15\ntipo: cartel\ntexto: " + CARTEL) and texto.contains("COSA 13,16\ntipo: npc") and texto.contains("nombre: " + PERSONA[0]) and not texto.contains("COSA 12,12\n"), "el cartel y la persona nuevos están en COSAS, y el cartel quitado ya no")
	var r_ok: Array = _python([ProjectSettings.globalize_path("res://herramientas/mapas.py"), "comprobar", "--carpeta", carpeta, "--destino", ProjectSettings.globalize_path(base + "/json")])
	comprobar(r_ok[0] == 0, "y mapas.py comprobar la da por buena: %s" % str(r_ok[1]).strip_edges().split("\n")[-1])
	# Otra vez: «antes» ya no coincide -> falla sin tocar nada.
	var md5_1 := FileAccess.get_md5(copia)
	var r2: Array = _python([herramienta, "aplicar", nota, "--carpeta", carpeta])
	comprobar(r2[0] != 0 and str(r2[1]).contains("NO SE APLICA NADA") and FileAccess.get_md5(copia) == md5_1, "aplicarla otra vez falla («antes» no coincide) sin tocar nada")
	# Una nota que deja al jugador sin salida: el verificador la para.
	var mala := tmp_nota.duplicate(true)
	mala["cambios"] = [{"x": 3, "y": 16, "antes": ",", "despues": "b", "que": "arbusto"}]
	DirAccess.copy_absolute(ProjectSettings.globalize_path("res://MAPAS/%s.txt" % MAPA), ProjectSettings.globalize_path(copia))
	var md5_2 := FileAccess.get_md5(copia)
	var nota_mala := ProjectSettings.globalize_path(base + "/mala.json")
	var f3 := FileAccess.open(nota_mala, FileAccess.WRITE)
	f3.store_string(JSON.stringify(mala))
	f3.close()
	var r3: Array = _python([herramienta, "aplicar", nota_mala, "--carpeta", carpeta])
	print("NOTA   con la puerta tapada, nota_mapa.py dice: " + str(r3[1]).strip_edges().replace("\n", " / ").substr(0, 300))
	comprobar(r3[0] != 0 and FileAccess.get_md5(copia) == md5_2, "una nota que tapa la puerta de casa no pasa el verificador y no se escribe")
