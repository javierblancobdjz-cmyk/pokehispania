extends Node
## Arranque y director: teclas, pila de pantallas, diálogos, menú y encuentros.

const Creador = preload("res://codigo/creador.gd")
const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Mundo = preload("res://codigo/mundo.gd")
const Titulo = preload("res://codigo/titulo.gd")
const Version = preload("res://codigo/version.gd")  ## versión numerada (v0.5…) y hoja de Novedades
const Combate = preload("res://codigo/combate.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const EntradaTexto = preload("res://codigo/entrada_texto.gd")
const Espera = preload("res://codigo/espera.gd")
const Menu = preload("res://codigo/menu.gd")  ## el menú de pausa: menú, ajustes y mi cuenta
const CombateRed = preload("res://codigo/combate_red.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const NotaMal = preload("res://codigo/nota_mal.gd")  ## «Esto está mal» del creador (botón sobre el mapa y tecla F8)
const Vuelo = preload("res://codigo/vuelo.gd")
const Escena = preload("res://codigo/escena.gd")  ## personajes que entran y salen de escena cuando hablan
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")  ## «Cambiar frase» del creador (chapa en los bocadillos y tecla F7)

const TECLAS := {
	"arriba": [KEY_UP, KEY_W],
	"abajo": [KEY_DOWN, KEY_S],
	"izquierda": [KEY_LEFT, KEY_A],
	"derecha": [KEY_RIGHT, KEY_D],
	"aceptar": [KEY_Z, KEY_ENTER, KEY_SPACE],
	"cancelar": [KEY_X, KEY_ESCAPE, KEY_BACKSPACE],
	"menu": [KEY_M, KEY_TAB],
}

const Tactil = preload("res://codigo/tactil.gd")
const PanelTactil = preload("res://codigo/panel_tactil.gd")
const JUEGO := Vector2(960, 720)

var pila: Array = []
var mundo: Node2D
var marco: Control       ## recorta el juego a 960x720 y lo centra en la ventana
var capa_ui: Control
var tactil: CanvasLayer  ## botones en pantalla (móvil); null en ordenador
var telon: ColorRect     ## fondo liso tras las pantallas completas cuando el juego es más alto que ellas
var solape := 0.0        ## alto del mapa que queda bajo las esquinas redondeadas del panel táctil
var zoom_pedido := 0.0   ## acercamiento pedido para probar: --zoom=1.5, o ?zoom=1.5 en la dirección de la web
var boton_completa: Button  ## «pantalla completa», solo en la versión de navegador
var panel: Control       ## panel táctil de debajo del juego (móvil en vertical); null en ordenador
var acceso: Control      ## interruptor «Acceso adelantado» y botón «Sugerir aquí» (codigo/acceso.gd)

func _ready() -> void:
	for a in TECLAS:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in TECLAS[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	marco = Control.new()
	marco.clip_contents = true
	marco.size = JUEGO
	marco.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(marco)
	mundo = Mundo.new()
	mundo.principal = self
	mundo.visible = false
	marco.add_child(mundo)
	telon = ColorRect.new()
	telon.color = Color("14201b")
	telon.visible = false
	telon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_child(telon)
	capa_ui = Control.new()
	capa_ui.size = JUEGO
	capa_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marco.add_child(capa_ui)
	if ((OS.has_feature("web") or OS.has_feature("mobile")) and DisplayServer.is_touchscreen_available()) or OS.has_feature("web_android") or OS.has_feature("web_ios") or Partida.args.has("tactil"):
		tactil = Tactil.new()
		add_child(tactil)
		panel = PanelTactil.new()
		panel.P = self
		panel.visible = false
		tactil.add_child(panel)
		# Botones redondos A/B/cruceta (móvil en horizontal): vibran y hacen clic al apretarlos.
		for b in tactil.botones.values():
			b.pressed.connect(panel.pulsacion)
	zoom_pedido = float(Partida.args.get("zoom", 0.0))
	if OS.has_feature("web"):
		var zq = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get('zoom') || ''", true)
		if str(zq).is_valid_float():
			zoom_pedido = float(str(zq))
	# Instalada como app ya va a pantalla completa: el botón sobra.
	var instalada: bool = OS.has_feature("web") and bool(JavaScriptBridge.eval("window.matchMedia('(display-mode: fullscreen), (display-mode: standalone)').matches || window.navigator.standalone === true", true))
	if (OS.has_feature("web") and not instalada) or Partida.args.has("completa"):
		_crear_boton_completa()
	get_viewport().size_changed.connect(_recolocar)
	_recolocar()
	NotaMal.instalar(self)  # solo se ve y responde con la marca de creador (ver codigo/nota_mal.gd)
	CambiarFrase.instalar(self)  # la chapa de los bocadillos, también solo con la marca (ver codigo/cambiar_frase.gd)
	acceso = load("res://codigo/acceso.gd").instalar(self)  # interruptor del acceso adelantado, solo en las partidas marcadas
	abrir_titulo()
	if Partida.args.has("prueba"):
		var guion = load(Partida.args["prueba"])
		var n := Node.new()
		n.set_script(guion)
		n.name = "Prueba"
		add_child(n)

## Centra el juego en la ventana (arriba si es un móvil en vertical) y coloca los botones táctiles.
## Botón de pantalla completa (navegador). El navegador solo deja entrar en pantalla completa dentro
## del propio toque del dedo, así que el botón deja una marca y es la página la que cambia al levantar el dedo.
func _crear_boton_completa() -> void:
	var capa := CanvasLayer.new()
	capa.layer = 11
	add_child(capa)
	boton_completa = Button.new()
	boton_completa.focus_mode = Control.FOCUS_NONE
	boton_completa.size = Vector2(76, 76)
	var dibujo := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	dibujo.fill(Color(0, 0, 0, 0))
	var tinta := Color("14201b")
	for esquina in [Vector2i(0, 0), Vector2i(20, 0), Vector2i(0, 20), Vector2i(20, 20)]:
		var ox: int = esquina.x
		var oy: int = esquina.y
		dibujo.fill_rect(Rect2i(ox, oy if oy == 0 else oy + 7, 12, 5), tinta)
		dibujo.fill_rect(Rect2i(ox if ox == 0 else ox + 7, oy, 5, 12), tinta)
	boton_completa.icon = ImageTexture.create_from_image(dibujo)
	boton_completa.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for estado in ["normal", "hover", "pressed"]:
		var caja := StyleBoxFlat.new()
		caja.bg_color = Color("f0f3e6") if estado != "pressed" else Color("e0a030")
		caja.border_color = tinta
		caja.set_border_width_all(5)
		caja.set_corner_radius_all(16)
		boton_completa.add_theme_stylebox_override(estado, caja)
	capa.add_child(boton_completa)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("""
			window.pkhPideCompleta = false;
			document.addEventListener('pointerup', function () {
				if (!window.pkhPideCompleta) return;
				window.pkhPideCompleta = false;
				var d = document;
				if (d.fullscreenElement || d.webkitFullscreenElement) {
					(d.exitFullscreen || d.webkitExitFullscreen).call(d);
				} else {
					var e = d.documentElement;
					var pedir = e.requestFullscreen || e.webkitRequestFullscreen;
					if (pedir) pedir.call(e, {navigationUI: 'hide'});
				}
			}, true);
		""", true)
		boton_completa.button_down.connect(func(): JavaScriptBridge.eval("window.pkhPideCompleta = true;", true))
	else:
		boton_completa.pressed.connect(func(): DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN else DisplayServer.WINDOW_MODE_FULLSCREEN))

func _recolocar() -> void:
	var v: Vector2 = get_viewport().get_visible_rect().size
	var sobra := v - JUEGO
	var vertical: bool = sobra.y >= 320
	var con_panel: bool = tactil != null and vertical
	Partida.manejo = "panel" if con_panel else ("botones" if tactil != null else "teclado")
	# En el móvil en vertical el mapa se ve más alto y el panel táctil va debajo.
	var alto_juego: float = JUEGO.y
	if con_panel:
		# Mapa arriba hasta el 58 % del alto; debajo, el panel (maqueta v3). El mapa sigue un poco por
		# debajo, para que se vea tras las esquinas redondeadas del panel; la cámara no cuenta ese trozo.
		alto_juego = maxf(JUEGO.y, floorf(v.y * PanelTactil.ALTO_MAPA))
		solape = ceilf(PanelTactil.RADIO_PANEL_PX * JUEGO.x / PanelTactil.MAQUETA_ANCHO)
	else:
		solape = 0.0
	marco.size = Vector2(JUEGO.x, alto_juego + solape)
	marco.position = Vector2(max(0.0, sobra.x / 2.0), 0.0 if vertical else max(0.0, sobra.y / 2.0)).round()
	telon.size = marco.size
	# Acercamiento del mapa en el móvil en vertical: 1 = 20 casillas de ancho; 2 = 10.
	var z: float = clampf(float(zoom_pedido if zoom_pedido > 0.0 else Datos.cfg("zoom_movil", 1.0)), 1.0, 3.0) if con_panel else 1.0
	var f: float = get_viewport().get_stretch_transform().x.x
	UI.factor = f if f > 0.0 else 1.0
	if con_panel:
		# Cada punto de las casillas (16 por casilla de 48) ocupa un número entero de píxeles de pantalla.
		z = maxf(1.0, roundf(3.0 * z * UI.factor)) / (3.0 * UI.factor)
	mundo.scale = Vector2(z, z)
	mundo.pantalla = marco.size / z
	mundo.tapa = solape / z
	mundo.queue_redraw()
	for n in pila:
		n.queue_redraw()
	if boton_completa != null:
		# Arriba a la derecha del juego (el Menú va en el panel táctil).
		boton_completa.position = marco.position + Vector2(JUEGO.x - 92, 16)
	if tactil != null:
		panel.visible = con_panel
		if con_panel:
			panel.position = Vector2(marco.position.x, alto_juego)
			panel.size = Vector2(JUEGO.x, v.y - alto_juego)
			panel.queue_redraw()
		# Los botones redondos solo salen cuando no hay sitio para el panel (móvil en horizontal).
		tactil.mostrar_botones(not con_panel)
		tactil.colocar(Rect2(marco.position, JUEGO), v)

func _process(_d: float) -> void:
	# Pantallas completas (combate, equipo, Cuaderno, título): centradas sobre un telón liso.
	# Textos y menús sueltos: pegados al borde de abajo del mapa.
	var completa := false
	var ultima = null
	for n in pila:
		if not (n is Dialogo or n is EntradaTexto or n is Espera or n.get("sobre_el_mapa") == true):
			completa = true
			ultima = n
	var hueco: float = marco.size.y - solape - JUEGO.y
	# El combate en el móvil en vertical ocupa todo el alto: no va centrado ni lleva telón.
	var combate_alto: bool = ultima is Combate and hueco_combate() >= 240.0
	for n in pila:
		if n is Combate:
			n.visible = n == ultima or hueco <= 0.0
	telon.visible = completa and hueco > 0.0 and not combate_alto
	capa_ui.position.y = floorf(hueco / 2.0) if completa and not combate_alto else hueco
	if boton_completa != null:
		var en_titulo: bool = pila.size() == 1 and pila[0] is Titulo
		boton_completa.visible = en_titulo or (pila.is_empty() and mundo.visible and not mundo.bloqueado)

## Alto de más que tiene el combate en el móvil en vertical (0 si se juega apaisado o con teclado).
func hueco_combate() -> float:
	return marco.size.y - solape - JUEGO.y if panel != null and panel.visible else 0.0

func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey or ev is InputEventAction) or not ev.is_pressed():
		return
	if ev is InputEventKey and not ev.echo and pila.is_empty() and mundo.visible:
		if ev.keycode == KEY_C:
			mundo.alternar_calzado()
			return
		if ev.keycode == KEY_V:
			mundo.usar_atajo()
			return
	for a in TECLAS:
		if ev.is_action_pressed(a, true):
			if ev.is_echo() and a in ["aceptar", "cancelar", "menu"]:
				return
			pulsar(a)
			get_viewport().set_input_as_handled()
			return

## Entrega una acción a la pantalla de arriba de la pila (o al mundo). Las pruebas lo llaman directamente.
func pulsar(a: String) -> void:
	Sonido.tecla(a, not pila.is_empty())
	var destino = pila.back() if not pila.is_empty() else (mundo if mundo.visible else null)
	if destino != null and destino.has_method("entrada"):
		destino.entrada(a)

func abrir(n: Node) -> void:
	capa_ui.add_child(n)
	pila.append(n)
	mundo.queue_redraw()  # la flecha de la misión se quita mientras hay algo abierto encima del mapa

func cerrar(n: Node) -> void:
	pila.erase(n)
	n.queue_free()
	mundo.queue_redraw()

## origen (opcional): de dónde sale el texto, para la chapa «Cambiar frase» (codigo/cambiar_frase.gd).
## extra (opcional): solo aspecto, p. ej. {"hoja": …} para enseñar las páginas como una hoja de filas (ver dialogo.gd).
func decir(texto: Variant, origen: Dictionary = {}, extra: Dictionary = {}) -> void:
	var d := Dialogo.new()
	var partes := Escena.separar(texto if texto is Array else [texto])  # fuera las órdenes {entra=…}, {sale}, {voz}
	d.paginas = partes["paginas"]
	d.origen = origen
	d.extra = extra
	if hay_escena() and not extra.has("hoja"):
		d.escena = Escena.new(mundo, d.paginas, partes["ordenes"])
	abrir(d)
	await d.cerrado
	cerrar(d)

## ¿Pueden entrar y salir personajes mientras se lee un texto? Con el mapa a la vista y nada más abierto.
func hay_escena() -> bool:
	return mundo != null and mundo.visible and mundo.ancho > 0 and pila.is_empty() and not mundo.sin_escena

## Texto que se queda en pantalla sin esperar a que se toque nada. Quien lo abre lo cierra con cerrar().
func mostrar(texto: String) -> Dialogo:
	var d := Dialogo.new()
	d.auto = true
	d.paginas = Escena.separar([texto])["paginas"]
	abrir(d)
	return d

## Velocidad de las pausas de combate: 1 = normal; en las pruebas, casi cero.
func ritmo() -> float:
	if Partida.args.has("prueba") and not Partida.args.has("ritmo"):
		return 0.02
	return clampf(float(Partida.args.get("ritmo", Datos.cfg("ritmo_combate", 1.0))), 0.02, 3.0)

func pausa(segundos: float) -> void:
	await get_tree().create_timer(maxf(0.01, segundos * ritmo())).timeout

func elegir(pregunta: String, opciones: Array, cancelable: bool = false, inicial: int = 0, extra: Dictionary = {}) -> int:
	var d := Dialogo.new()
	d.extra = extra
	d.lista_fuera = panel != null and panel.visible
	if extra.has("evita"):
		d.evita = extra["evita"]
	else:
		for n in pila:
			if n is Combate:
				d.evita = n.plan()["ficha_mia"]  # la ficha de la alimaña propia: la lista no la tapa
	d.paginas = [pregunta] if pregunta != "" else []
	d.opciones = opciones
	d.cancelable = cancelable
	d.sel = clampi(inicial, 0, opciones.size() - 1)
	abrir(d)
	var r: int = await d.cerrado
	Sonido.efecto("menu")
	cerrar(d)
	return r

# ---------------------------------------------------------------- título y partida

func abrir_titulo() -> void:
	mundo.visible = false
	var op := ""
	if Nube.tomar_seguir() and Partida.hay_partida():
		op = "continuar"  # se acaba de cambiar de versión con el interruptor del acceso adelantado: sigue la misma partida
	else:
		var t := Titulo.new()
		t.principal = self
		abrir(t)
		await Version.al_abrir(self)  # «Novedades de la v0.X», una vez por versión y por aparato
		op = await t.cerrado
		cerrar(t)
	Nube.creador = false  # se vuelve a preguntar al servidor con la partida que se abra
	var es_nueva := true
	if op == "recuperar":
		Partida.nueva()
		if not await entrar_en_cuenta():
			abrir_titulo()
			return
		es_nueva = false
	elif op == "continuar":
		if Partida.cargar():
			es_nueva = false
			Nube.comprobar_creador()  # sin esperar: si es la de creador, se enciende al contestar el servidor
		else:
			var copia := Partida.apartar_guardado()
			Partida.nueva()
			await decir([
				"La partida guardada no se puede leer.",
				("Queda apartada con el nombre %s, sin tocar." % copia) if copia != "" else "No se ha podido apartar: si guardas ahora, se perderá.",
				"Empieza una partida nueva.",
			])
	else:
		Partida.nueva()
	mundo.visible = true
	mundo.bloqueado = false
	mundo.cargar_mapa(Partida.datos["mapa"], Partida.datos["x"], Partida.datos["y"], Partida.datos["dir"])
	mundo.desatascar()
	if mundo.casilla(mundo.jx, mundo.jy).get("solido", false) or mundo.objeto_en(mundo.jx, mundo.jy) != null:
		# El guardado apunta a una casilla que ya no se puede pisar (mapa cambiado): a casa.
		mundo.cargar_mapa(str(Datos.cfg("mapa_inicial", "casa")), int(Datos.cfg("x_inicial", 4)), int(Datos.cfg("y_inicial", 4)), "abajo")
	if Partida.movida_de_sitio:
		Partida.movida_de_sitio = false
		await decir("El sitio donde lo dejaste es distinto en esta versión. Amaneces en tu casa, con todo lo tuyo.")
	load("res://codigo/novedades_beta.gd").al_entrar(self)  # sin esperar: «Nuevo en tu beta», solo al creador y una vez por subida
	if es_nueva:
		mundo.bloqueado = true
		if not await crear_cuenta():
			var nombre: String = await pedir_texto("¿Cómo te llamas?", "Viajero", 12)
			if nombre != "":
				Partida.datos["nombre"] = nombre
		elif not Partida.datos["equipo"].is_empty():
			# El nombre y el PIN eran de una partida que ya existía: se ha cargado esa.
			mundo.cargar_mapa(Partida.datos["mapa"], Partida.datos["x"], Partida.datos["y"], Partida.datos["dir"])
			mundo.desatascar()
			mundo.bloqueado = false
			return
		await decir([
			"Badajoz, a orillas del Guadiana. Hoy empieza tu viaje.",
			"La Profesora Encina te espera en su laboratorio, al este de tu casa.",
		])
		mundo.bloqueado = false

# ---------------------------------------------------------------- menú

func abrir_menu() -> void:
	if mundo.bloqueado:
		return
	mundo.bloqueado = true
	var opciones := ["Equipo", "Cuaderno de campo", "Mochila", "Guardar", "Cuenta y copia", "Conexión", "Misiones", "Mapa", "Aviso de misión", "Salir al título", "Cerrar"]
	opciones.insert(9, "Alimaña detrás")  # la primera del equipo te sigue (codigo/companera.gd): se puede quitar
	if tactil != null:
		opciones.insert(9, "Vibración")  # solo con botones en pantalla
		opciones.insert(10, "Colocar mandos")
	if Version.numero() != "":
		opciones.insert(opciones.find("Salir al título"), "Novedades · " + Version.corta())
	var Palabras = load("res://codigo/palabras.gd")
	if Palabras.cuantas() > 0:
		opciones.insert(opciones.find("Salir al título"), "Palabras de aquí")  # el cuaderno de palabras (Tajo arriba): sale al apuntar la primera
	if acceso.charla_permitida() and acceso.has_method("muda"):  # la charla de antes no suena: no hay qué silenciar
		opciones.insert(opciones.find("Salir al título"), "Silenciar charla")
	if Nube.creador:
		Creador.preparar()
		opciones.insert(opciones.find("Salir al título"), "Creador")
	# La lista lleva todo lo que se puede elegir; en qué pantalla va cada cosa y cómo se pinta, codigo/menu.gd.
	var pagina := "menu"
	var foco := ""
	var teclas := tactil == null
	while true:
		opciones[8] = "Aviso de misión: sí" if Partida.guia_activa() else "Aviso de misión: no"
		Sonido.poner_en_menu(opciones)
		for i in opciones.size():
			if str(opciones[i]).begins_with("Alimaña detrás"):
				opciones[i] = "Alimaña detrás: sí" if Companera.puesta() else "Alimaña detrás: no"
		for i in opciones.size():
			if str(opciones[i]).begins_with("Silenciar charla"):
				opciones[i] = "Silenciar charla: sí" if acceso.muda() else "Silenciar charla: no"
		if tactil != null:
			for i in opciones.size():
				if str(opciones[i]).begins_with("Vibración"):
					opciones[i] = "Vibración: sí" if panel.vibracion_activa() else "Vibración: no"
		var menu: Control = Menu.abrir(self, opciones.duplicate(), datos_menu(), pagina, foco, teclas)
		var op: int = await menu.cerrado
		pagina = menu.pagina  # al volver de lo elegido se sigue en la misma pantalla, con lo mismo marcado
		foco = menu.foco
		teclas = menu.con_teclas
		menu.quitar()
		var que: String = opciones[op] if op >= 0 and op < opciones.size() else "Cerrar"
		if que == "Creador":
			if await Creador.menu(self):
				break
		elif que == "Equipo":
			if await gestionar_equipo():
				break  # ha volado: el menú se cierra
		elif que == "Cuaderno de campo":
			if Partida.tiene_cuaderno():
				await ver_cuaderno()
			else:
				await decir("Todavía no tienes Cuaderno de campo. Sin él no se apunta nada.")
		elif que == "Mochila":
			await ver_mochila()
		elif que == "Guardar":
			if not Partida.guardar():
				await decir("No se ha podido guardar la partida.")
			elif not Nube.con_cuenta():
				await decir("Partida guardada en este aparato. Para tenerla también en internet: «Cuenta y copia».")
			else:
				var estado: String = await Nube.guardar()
				await decir("Partida guardada aquí y en internet." if estado == "ok" else "Partida guardada en este aparato. En internet no: %s." % texto_estado_nube(estado))
		elif que == "Cuenta y copia":
			await copia_de_partida()
		elif que == "Conexión":
			await menu_conexion()
		elif que == "Misiones":
			Misiones.marcar_vistas()
			var diario: Array = Misiones.diario()
			await decir(diario, {}, {"hoja": hoja_misiones(diario)})
		elif que == "Palabras de aquí":
			await decir(Palabras.paginas())
		elif que == "Mapa":
			Misiones.marcar_vistas()
			if await ver_region():
				break  # ha viajado: el menú se cierra
			if Partida.bandera("poder_desde_arriba"):
				load("res://codigo/guardianes.gd").tras_mapa(mundo)  # poder «Desde arriba»: los pasos ocultos del sitio
				break
		elif que.begins_with("Aviso de misión"):
			# Se enciende o se apaga la flecha que señala el siguiente paso; queda guardado con la partida.
			Partida.datos["guia"] = not Partida.guia_activa()
			Partida.guardar_solo()
			mundo.queue_redraw()
		elif que.begins_with("Alimaña detrás"):
			# La primera alimaña del equipo va detrás o no; queda guardado con la partida.
			Partida.datos["companera"] = not Companera.puesta()
			Partida.guardar_solo()
			mundo.queue_redraw()
		elif que.begins_with("Vibración"):
			# Interruptor de la vibración de los botones; queda guardado con la partida.
			Partida.datos["vibracion"] = not panel.vibracion_activa()
			Partida.guardar_solo()
			panel.vibrar()  # al encenderla, se nota en el momento
		elif que.begins_with("Silenciar charla"):
			# Sin sonidito ni globito cuando llega algo a la charla (codigo/acceso.gd); queda guardado con la partida.
			Partida.datos["charla_muda"] = not acceso.muda()
			Partida.guardar_solo()
		elif que.begins_with("Novedades"):
			await Version.ver(self)
			if Version.toca():
				Version.marcar_vista()
		elif que == "Colocar mandos":
			# La cruceta, donde caiga el pulgar. Queda guardado con la partida.
			await panel.colocar_mandos()
		elif que.begins_with("Sonido: "): Sonido.alternar()
		elif que == "Salir al título":
			var seguro: int = await elegir("¿Salir al título? Lo que no hayas guardado se pierde.", ["No", "Sí"], true)
			if seguro == 1:
				mundo.bloqueado = false
				abrir_titulo()
				return
		else:
			break
	mundo.bloqueado = false

## Lo que enseña el menú: chapitas de arriba, globitos, la tarjeta de «Mi cuenta» y el pie.
func datos_menu() -> Dictionary:
	var t := Time.get_datetime_dict_from_system()
	var cuenta: bool = Nube.con_cuenta()
	var nombre := str(Partida.datos["nube"]["nombre"]) if cuenta else str(Partida.datos.get("nombre", ""))
	var sin_cuenta: bool = Nube.activa() and not cuenta
	return {
		"hojas": load("res://codigo/reputacion.gd").valor(), "perras": Partida.cuantos("perras"), "hora": "%d:%02d" % [t["hour"], t["minute"]],
		"alimanas": Partida.datos["equipo"].size(), "misiones_nuevas": Misiones.sin_ver().size(),
		"sin_cuenta": sin_cuenta, "novedades_nuevas": Version.toca(), "nombre": nombre,
		"copia": "¡Sin nombre ni PIN! Solo en este aparato" if sin_cuenta else Nube.texto_copia(),
		"pie": " · ".join(PackedStringArray([Version.corta(), nombre].filter(func(x): return str(x) != ""))),
	}

## Cabecera del menú (tema común): «Menú» y, a la derecha, el sitio y la hora. Solo aspecto.
func cabecera_menu() -> Dictionary:
	var sitio := str(mundo.mapa.get("nombre", "")) if mundo.visible else ""
	var t := Time.get_datetime_dict_from_system()
	var hora := "%d:%02d" % [t["hour"], t["minute"]]
	# «hoja_campo»: la reputación ambiental (codigo/reputacion.gd), una hojita con su número junto al título; y las perras, en el dato.
	# El sitio ya no va aquí (lo dice el rótulo del mapa): no cabía con la hojita.
	return {"titulo": "Menú", "dato": "%d perras · %s" % [Partida.cuantos("perras"), hora], "iconos": true, "hoja_campo": load("res://codigo/reputacion.gd").valor()}

## La mochila como hoja de filas (tema común): las mismas páginas de siempre; cada página marca su fila.
## La primera página (el resumen) no marca ninguna; las siguientes, la de su objeto o encargo, en el mismo orden.
func hoja_mochila(paginas: int) -> Dictionary:
	var filas: Array = []
	var basicos := [["red", "Redes de esparto", ["4a6f8c", "enlace"]], ["red_fina", "Redes finas", ["3f5f8f", "enlace"]], ["unguento", "Ungüentos", ["b4583a", "cruz"]], ["caldo", "Caldos de la abuela", ["b98a35", "cuenco"]]]
	if Partida.cuantos("cuerda_huida") > 0:
		basicos.append(["cuerda_huida", "Cuerdas de huida", ["7a5a3a", "enlace"]])
	for b in basicos:
		filas.append({"titulo": b[1], "sub": str(Datos.articulo(b[0]).get("descripcion", "")), "cnt": str(Partida.cuantos(b[0])), "icono": [Color(b[2][0]), b[2][1]]})
	var de_pagina: Array = [-1]
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Partida.cuantos(id) > 0:
			de_pagina.append(filas.size())
			var fila := {"titulo": str(Datos.objetos[id]["nombre"]), "sub": str(Datos.objetos[id].get("descripcion", "")).replace("{n}", str(Partida.cuantos(id))), "icono": [UI.OLIVA, "estrella"]}
			if str(Datos.objetos[id].get("clase", "")) == "planta":
				fila["cnt"] = str(Partida.cuantos(id))
			filas.append(fila)
	for e in Misiones.encargos():
		de_pagina.append(filas.size())
		filas.append({"titulo": "Encargo", "sub": str(e), "icono": [UI.PIZARRA, "bolsa"]})
	while de_pagina.size() < paginas:
		de_pagina.append(-1)
	return {"titulo": "Mochila", "dato": "%d perras" % Partida.cuantos("perras"), "filas": filas, "fila_de_pagina": de_pagina}

## El diario de misiones como hoja (tema común): una fila por página, la que se lee marcada; las pestañas
## (Historia, Secundarias, Cumplidas) solo dicen en qué parte del diario se está.
func hoja_misiones(paginas: Array) -> Dictionary:
	var filas: Array = []
	var de_pagina: Array = []
	var pest_de: Array = []
	var marcha := 0
	for p in paginas:
		var t := str(p)
		var f := {"titulo": t, "sub": ""}
		var a := t.find("«")
		var b := t.find("»")
		if a >= 0 and b > a:
			f = {"titulo": t.substr(a + 1, b - a - 1), "sub": t.substr(b + 1).trim_prefix(".").strip_edges(), "cnt": t.substr(0, a).get_slice("(", 1).get_slice(")", 0).replace(" de ", "/")}
		elif t.find(": ") > 0 and t.find(": ") < 40 and not t.substr(0, t.find(": ")).contains(". "):
			f = {"titulo": t.substr(0, t.find(": ")), "sub": t.substr(t.find(": ") + 2)}
		elif t.find(". ") > 0:
			f = {"titulo": t.substr(0, t.find(". ") + 1), "sub": t.substr(t.find(". ") + 2)}  # primera frase arriba
		var secundaria := t.begins_with("Secundaria")
		var cumplida := t.begins_with("Cumplidas") or t.begins_with("Secundarias cumplidas")
		f["icono"] = [UI.OLIVA if cumplida else (UI.TEJA if secundaria else UI.PIZARRA), "escudo"]
		if (t.begins_with("En marcha") or t.begins_with("Secundaria en marcha")):
			marcha += 1
		pest_de.append(2 if cumplida else (1 if secundaria else 0))
		de_pagina.append(filas.size())
		filas.append(f)
	return {"titulo": "Misiones", "dato": "%d en marcha" % marcha, "filas": filas, "fila_de_pagina": de_pagina, "pestanas": ["Historia", "Secundarias", "Cumplidas"], "pestana_de_pagina": pest_de}

func ver_mochila() -> void:
	var lineas: Array = ["Mochila: %d perras. %d redes de esparto, %d redes finas, %d ungüentos y %d caldos de la abuela." % [Partida.cuantos("perras"), Partida.cuantos("red"), Partida.cuantos("red_fina"), Partida.cuantos("unguento"), Partida.cuantos("caldo")]]
	if Partida.cuantos("cuerda_huida") > 0:
		lineas[0] = str(lineas[0]) + " Y %d de cuerda de huida." % Partida.cuantos("cuerda_huida")
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Partida.cuantos(id) > 0:
			var cuantos_txt := (" (%d)" % Partida.cuantos(id)) if str(Datos.objetos[id].get("clase", "")) == "planta" else ""
			lineas.append("%s%s. %s" % [Datos.objetos[id]["nombre"], cuantos_txt, str(Datos.objetos[id].get("descripcion", "")).replace("{n}", str(Partida.cuantos(id)))])  # «{n}»: cuántas quedan (la lata de perrunillas)
	for e in Misiones.encargos():
		lineas.append("Encargo: %s." % e)
	await decir(lineas, {}, {"hoja": hoja_mochila(lineas.size())})
	# Caldo de la abuela: levanta a una alimaña caída.
	while Partida.cuantos("caldo") > 0:
		var caidas: Array = []
		var nombres: Array = []
		for ind in Partida.datos["equipo"]:
			if not Alimana.en_pie(ind):
				caidas.append(ind)
				nombres.append(Alimana.nombre(ind))
		if caidas.is_empty():
			break
		nombres.append("Ahora no")
		var k: int = await elegir("Tienes %d de caldo de la abuela. ¿A quién se lo das?" % Partida.cuantos("caldo"), nombres, true)
		if k < 0 or k >= caidas.size():
			break
		Partida.sumar("caldo", -1)
		caidas[k]["vida"] = max(1, int(Alimana.vida_max(caidas[k]) * float(Datos.articulo("caldo").get("revive", 0.5))))
		await decir("%s se toma el caldo y se pone en pie." % Alimana.nombre(caidas[k]))
	await load("res://codigo/plantas.gd").usar(self)  # plantas de la región: dárselas de comer o que las lleve una alimaña
	await usar_cuerda()

## Cuerda de huida (se vende en La Alimaña Inglesa): desde la Mochila, en una cueva o en zona salvaje, saca a la
## entrada de la zona (por donde se pasó de sitio seguro a campo) o, si no se sabe, al sitio de descanso visitado más
## cercano. Se gasta. En ciudades y casas no pregunta nada. Devuelve true si se ha usado.
func usar_cuerda() -> bool:
	var M = mundo
	if Partida.cuantos("cuerda_huida") <= 0 or not M.visible or not M.es_salvaje(str(M.mapa_id)):
		return false
	var k: int = await elegir("Tienes %d de cuerda de huida. ¿Tiras de ella y sales de aquí?" % Partida.cuantos("cuerda_huida"), ["Tirar de la cuerda", "Ahora no"], true, 1)
	if k != 0:
		return false
	var sitio := str(Partida.datos.get("entrada_salvaje", "")).split(" ", false)
	var xy := (sitio[1] if sitio.size() > 1 else "").split(",")
	var destino: Array = []
	if sitio.size() >= 2 and xy.size() == 2 and Datos.mapa(sitio[0]).has("filas") and M.es_salvaje(sitio[0]):
		destino = [sitio[0], int(xy[0]), int(xy[1]), sitio[2] if sitio.size() > 2 else "abajo"]
	else:
		var s: Dictionary = Tiempo.descanso_cercano(str(M.mapa_id))
		if not s.is_empty():
			destino = [str(s["mapa"]), int(s["x"]), int(s["y"]) + 1, "arriba"]
	if destino.is_empty() or (destino[0] == str(M.mapa_id) and destino[1] == M.jx and destino[2] == M.jy):
		await decir("Tiras de la cuerda, pero ya estás en la entrada. La guardas otra vez.")
		return false
	Partida.sumar("cuerda_huida", -1)
	print("CUERDA de ", M.mapa_id, " a ", destino[0], " ", destino[1], ",", destino[2])
	await decir("Tiras de la cuerda de huida y desandas el camino.")
	await M.funde(1.0, 0.5)
	M.cargar_mapa(destino[0], destino[1], destino[2], destino[3])
	M.desatascar()
	await M.funde(0.0, 0.5)
	await decir("Estás otra vez en la entrada. La cuerda se ha quedado por el camino.")
	return true

## Mapa de la región. Devuelve true si el jugador ha viajado a otro sitio.
func ver_region() -> bool:
	# Desde el 15-12 (PLANO-CIUDADES): elegir un sitio visitado abre su plano (codigo/plano.gd), y se viaja desde él.
	var destino := ""
	var marcado := ""
	while true:
		var p := PantallaRegion.new()
		p.con_plano = true
		abrir(p)
		if marcado != "" and p.orden.has(marcado):
			p.sel = p.orden.find(marcado)
		destino = await p.cerrado
		cerrar(p)
		if destino == "":
			return false
		if not destino.begins_with("plano:"):
			break
		marcado = destino.substr(6)
		if await load("res://codigo/plano.gd").usar(self, marcado) == "viajar":
			destino = marcado
			break
	var n: Dictionary = Datos.region.get("sitios", {}).get(destino, {})
	var e: Dictionary = n.get("entrada", {})
	mundo.cargar_mapa(str(n.get("mapa", "")), int(e.get("x", 1)), int(e.get("y", 1)), str(e.get("dir", "abajo")))
	Partida.guardar_solo()
	return true

func ver_equipo(modo: String = "ver", inicial: int = 0) -> int:
	var p := PantallaEquipo.new()
	p.modo = modo
	p.sel = inicial
	abrir(p)
	var r: int = await p.cerrado
	cerrar(p)
	return r

## Devuelve true si se ha volado a otro sitio (entonces el menú se cierra).
func gestionar_equipo() -> bool:
	var equipo: Array = Partida.datos["equipo"]
	if equipo.is_empty():
		await decir("Todavía no te acompaña ninguna alimaña.")
		return false
	var sel := 0
	while true:
		var i: int = await ver_equipo("ver", sel)
		if i < 0:
			return false
		sel = i
		var ind: Dictionary = equipo[i]
		# Desde el 15-12 se abre su ficha (codigo/ficha_alimana.gd): sus ataques y qué hace cada uno. Lo que antes
		# era un menú (ponerla la primera, el ungüento, volar) son los botones de abajo de la ficha.
		var acc: Array = []
		if i != 0:
			acc.append({"id": "primera", "txt": "Poner la primera"})
		acc.append({"id": "unguento", "txt": "Ungüento (%d)" % Partida.cuantos("unguento")})
		if Vuelo.sabe_volar(ind):
			acc.append({"id": "volar", "txt": "Volar"})  # codigo/vuelo.gd: a un sitio ya visitado del mapa de la región
		var op: String = await load("res://codigo/ficha_alimana.gd").usar(self, ind, {"acciones": acc})
		if op == "volar":
			if await Vuelo.volar(self, ind):
				return true
			continue
		if op == "primera" and i != 0:
			equipo[i] = equipo[0]
			equipo[0] = ind
			sel = 0
		elif op == "unguento":
			await usar_unguento(ind)
	return false

## Devuelve true si se ha gastado un ungüento.
func usar_unguento(ind: Dictionary) -> bool:
	if Partida.cuantos("unguento") <= 0:
		await decir("No te quedan ungüentos.")
		return false
	if ind["vida"] >= Alimana.vida_max(ind):
		await decir("%s está en plena forma." % Alimana.nombre(ind))
		return false
	Partida.sumar("unguento", -1)
	ind["vida"] = min(Alimana.vida_max(ind), ind["vida"] + int(Alimana.vida_max(ind) * 0.5) + 5)
	await decir("Le das ungüento a %s. Se recupera." % Alimana.nombre(ind))
	return true

func ver_cuaderno() -> void:
	var p := PantallaCuaderno.new()
	abrir(p)
	await p.cerrado
	cerrar(p)

# ---------------------------------------------------------------- encuentros y combates

## Elige qué alimaña salta en una zona (datos/encuentros.json). Devuelve {} si no salta ninguna.
func sortear_encuentro(zona: String) -> Dictionary:
	var lista: Array = []
	var total := 0.0
	for e in Datos.encuentros.get(zona, []):
		if not Datos.encuentro_ahora(e):
			continue  # «solo_noche», «solo_verano»
		if not Datos.alimanas.has(e.get("id", "")):
			continue
		lista.append(e)
		total += float(e.get("peso", 1))
	if lista.is_empty():
		return {}
	var tirada := Partida.rng.randf() * total
	var elegido: Dictionary = lista[-1]
	for e in lista:
		tirada -= float(e.get("peso", 1))
		if tirada < 0.0:
			elegido = e
			break
	var nivel := Partida.rng.randi_range(int(elegido.get("nivel_min", 2)), int(elegido.get("nivel_max", 4)))
	return Alimana.crear(elegido["id"], nivel)

func iniciar_encuentro(zona: String) -> void:
	if Partida.primera_en_pie() < 0:
		return
	var rival := sortear_encuentro(zona)
	if rival.is_empty():
		return
	await combatir(rival, true)

## al_perder: «mapa columna,fila» donde se despierta el jugador si pierde (vacío = en casa).
## extra: {"reserva": [más rivales], "frases": [entre una y otra], "captura": true si la red funciona en un combate fijo}.
func combatir(rival: Dictionary, salvaje: bool, aviso_red: String = "", al_perder: String = "", extra: Dictionary = {}) -> String:
	var antes: bool = mundo.bloqueado
	mundo.bloqueado = true
	if al_perder == "":
		al_perder = mundo.al_perder_del_mapa()  # el mapa dice dónde se despierta (el castillo de Alburquerque)
	var c := Combate.new()
	c.principal = self
	c.rival = rival
	c.salvaje = salvaje
	c.aviso_red = aviso_red
	c.reserva = (extra.get("reserva", []) as Array).duplicate()
	c.frases_entre = (extra.get("frases", []) as Array).duplicate()
	c.captura_fija = bool(extra.get("captura", false))
	c.red_inutil = bool(extra.get("red_inutil", false))
	c.huye_turnos = int(extra.get("huye_turnos", 0))
	c.entre_turnos = (extra.get("entre_turnos", []) as Array).duplicate()
	c.texto_se_va = str(extra.get("texto_se_va", ""))
	c.retador = (extra.get("retador", {}) as Dictionary).duplicate()
	abrir(c)
	var res: String = await c.terminado
	cerrar(c)
	load("res://codigo/lince.gd").tras_combate(mundo, res)  # el Viejo del Risco no sale hasta que se ganan combates en su sierra
	load("res://codigo/estudio.gd").tras_combate(c, res)  # la guía: victorias con ella, y las que no se capturan
	if res != "derrota":
		await load("res://codigo/estudio.gd").avisar(self)
		await load("res://codigo/reputacion.gd").presentar(self)
	if res == "derrota":
		await Tiempo.desmayo(self, al_perder)  # transición suave: se despierta en el sitio de descanso más cercano
	mundo.bloqueado = antes
	Partida.guardar_solo()
	return res

# ---------------------------------------------------------------- copia de partida

## Enseña un texto para que la persona lo copie. En el navegador usa su propio cuadro, que deja seleccionar y copiar.
func mostrar_para_copiar(titulo: String, texto: String) -> void:
	DisplayServer.clipboard_set(texto)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.prompt(%s, %s)" % [JSON.stringify(titulo), JSON.stringify(texto)], true)

## Pide un texto largo (un código de partida). En el navegador usa su propio cuadro, que deja pegar.
func pedir_pegado(titulo: String) -> String:
	if OS.has_feature("web"):
		var r = JavaScriptBridge.eval("(window.prompt(%s, '') || '')" % JSON.stringify(titulo), true)
		return str(r) if r != null else ""
	var t := DisplayServer.clipboard_get()
	if t.strip_edges().begins_with("PKH1:"):
		return t
	return await pedir_texto(titulo, "", 20000)

func texto_estado_nube(estado: String) -> String:
	return {
		"sin_conexion": "no hay conexión",
		"pin": "el PIN no coincide con el de ese nombre",
		"bloqueada": "demasiados intentos con PIN equivocado; espera un cuarto de hora",
		"lleno": "no caben más jugadores",
		"datos": "el nombre tiene que tener de 2 a 12 letras y el PIN, 4 cifras",
		"nuevo": "no hay ninguna partida con ese nombre",
	}.get(estado, estado)

## Pide nombre y PIN. Devuelve [nombre, pin], o [] si se cancela.
func pedir_nombre_y_pin(texto_nombre: String, texto_pin: String, nombre_inicial: String = "") -> Array:
	var nombre: String = (await pedir_texto(texto_nombre, nombre_inicial, 12)).strip_edges()
	if nombre.length() < 2:
		if nombre != "":
			await decir("El nombre tiene que tener al menos 2 letras.")
		return []
	var pin: String = (await pedir_texto(texto_pin, "", 4)).strip_edges()
	if pin.length() != 4 or not pin.is_valid_int() or pin.begins_with("-") or pin.begins_with("+"):
		if pin != "":
			await decir("El PIN son 4 cifras, por ejemplo 2580.")
		return []
	return [nombre, pin]

## Partida nueva: el jugador elige nombre y PIN para que su partida se guarde en internet.
## Devuelve true si queda con cuenta (o si ha cargado una que ya existía). false: sigue sin cuenta.
func crear_cuenta() -> bool:
	if not Nube.activa():
		return false
	await decir("Elige un nombre y un PIN de 4 cifras. Con ellos tu partida se guarda sola en internet y la recuperas en cualquier móvil.")
	for intento in 4:
		var np: Array = await pedir_nombre_y_pin("Tu nombre de jugador (2 a 12 letras):", "Elige un PIN de 4 cifras (apúntatelo):", str(Partida.datos.get("nombre", "")) if Partida.datos.get("nombre", "Viajero") != "Viajero" else "")
		if np.is_empty():
			var seguir: int = await elegir("Sin nombre y PIN la partida solo se guarda en este aparato.", ["Poner nombre y PIN", "Jugar sin cuenta"])
			if seguir == 1:
				return false
			continue
		var r: Dictionary = await Nube.cargar(np[0], np[1])
		var estado := str(r.get("estado", "sin_conexion"))
		if estado == "nuevo":
			Partida.datos["nombre"] = np[0]
			Partida.datos["nube"] = {"nombre": np[0], "pin": np[1]}
			return true
		if estado == "ok":
			var que: int = await elegir("Ya hay una partida guardada con ese nombre y ese PIN.", ["Seguir esa partida", "Elegir otro nombre"])
			if que == 0 and Partida.aplicar(r.get("datos")):
				Partida.datos["nube"] = {"nombre": np[0], "pin": np[1]}
				Partida.guardar()
				return true
			continue
		if estado == "pin":
			await decir("Ese nombre ya lo tiene otro jugador. Elige otro.")
			continue
		await decir("No se ha podido comprobar: %s." % texto_estado_nube(estado))
		if estado == "sin_conexion":
			return false
	return false

## Título → «Entrar con nombre y PIN»: carga la partida guardada en internet. Devuelve si se ha cargado.
func entrar_en_cuenta() -> bool:
	if not Nube.activa():
		await decir("Esta versión no tiene guardado en internet.")
		return false
	var np: Array = await pedir_nombre_y_pin("Tu nombre de jugador:", "Tu PIN de 4 cifras:")
	if np.is_empty():
		return false
	var r: Dictionary = await Nube.cargar(np[0], np[1])
	var estado := str(r.get("estado", "sin_conexion"))
	if estado != "ok" or not Partida.aplicar(r.get("datos")):
		await decir("No se ha podido entrar: %s." % texto_estado_nube(estado if estado != "ok" else "datos"))
		return false
	Partida.datos["nube"] = {"nombre": np[0], "pin": np[1]}
	Creador.preparar()
	Partida.guardar()
	Nube.ajustar_canal()  # la cuenta probadora salta a la versión beta; las demás, a la que les toca
	return true

func copia_de_partida() -> void:
	var cuenta := "Juegas como %s: tu partida se guarda sola en internet." % Partida.datos["nube"]["nombre"] if Nube.con_cuenta() else "Esta partida solo está en este aparato."
	var opciones: Array = ["Subir ahora" if Nube.con_cuenta() else "Poner nombre y PIN", "Sacar código", "Meter código", "Atrás"]
	var op: int = await elegir(cuenta, opciones, true)
	if op == 0 and Nube.con_cuenta():
		Partida.guardar()
		var estado: String = await Nube.guardar()
		await decir("Subida." if estado == "ok" else "No se ha subido: %s." % texto_estado_nube(estado))
	elif op == 0:
		var np: Array = await pedir_nombre_y_pin("Tu nombre de jugador (2 a 12 letras):", "Elige un PIN de 4 cifras (apúntatelo):", str(Partida.datos.get("nombre", "")))
		if np.is_empty():
			return
		var r: Dictionary = await Nube.cargar(np[0], np[1])
		var estado := str(r.get("estado", "sin_conexion"))
		if estado == "nuevo" or estado == "ok":
			if estado == "ok":
				var pisar: int = await elegir("Ya hay una partida en internet con ese nombre y PIN. ¿La sustituyes por esta?", ["No", "Sí"], true)
				if pisar != 1:
					return
			Partida.datos["nombre"] = np[0]
			Partida.datos["nube"] = {"nombre": np[0], "pin": np[1]}
			Partida.guardar()
			var subida: String = await Nube.guardar()
			await decir("Hecho. Tu partida queda en internet con el nombre %s." % np[0] if subida == "ok" else "No se ha subido: %s." % texto_estado_nube(subida))
		elif estado == "pin":
			await decir("Ese nombre ya lo tiene otro jugador. Prueba con otro.")
		else:
			await decir("No se ha podido: %s." % texto_estado_nube(estado))
	elif op == 1:
		Partida.guardar()
		var codigo := Partida.a_codigo()
		mostrar_para_copiar("Código de tu partida. Cópialo entero y guárdalo:", codigo)
		await decir("Código sacado (%d letras). En otro aparato: Menú, «Cuenta y copia», «Meter código»." % codigo.length())
	elif op == 2:
		var seguro: int = await elegir("Meter un código sustituye la partida de este aparato. ¿Seguro?", ["No", "Sí"], true)
		if seguro == 1 and await recuperar_con_codigo():
			await decir("Partida recuperada.")

## Pide un código y carga esa partida. Devuelve si se ha cargado. Si el código no vale, no cambia nada.
func recuperar_con_codigo() -> bool:
	var texto: String = await pedir_pegado("Pega aquí el código de tu partida:")
	if texto.strip_edges() == "":
		return false
	var antes: Dictionary = Partida.datos.duplicate(true)
	if not Partida.de_codigo(texto):
		Partida.datos = antes
		await decir("Ese código no vale: está incompleto o no es de Pokehispania. No se ha cambiado nada.")
		return false
	Partida.guardar()
	if mundo.visible:
		mundo.cargar_mapa(Partida.datos["mapa"], Partida.datos["x"], Partida.datos["y"], Partida.datos["dir"])
		mundo.desatascar()
	return true

# ---------------------------------------------------------------- conexión entre dos jugadores

func pedir_texto(pregunta: String, inicial: String = "", maximo: int = 14) -> String:
	if OS.has_feature("web") and tactil != null:
		var r = JavaScriptBridge.eval("(window.prompt(%s, %s) || '')" % [JSON.stringify(pregunta), JSON.stringify(inicial)], true)
		return str(r).strip_edges().substr(0, maximo) if r != null else ""
	var e := EntradaTexto.new()
	e.pregunta = pregunta
	e.texto = inicial
	e.maximo = maximo
	abrir(e)
	var r: String = await e.cerrado
	cerrar(e)
	return r

## Cartel de espera hasta que se cumpla la condición. Devuelve false si se cancela o se corta la conexión.
func esperar_red(texto: String, condicion: Callable, cancelable: bool = true) -> bool:
	if condicion.call():
		return true
	var e := Espera.new()
	e.texto = texto
	e.cancelable = cancelable
	abrir(e)
	var aviso := func():
		if condicion.call() or not Red.activo:
			e.cerrado.emit(condicion.call())
	Red.cambio.connect(aviso)
	var r: bool = await e.cerrado
	Red.cambio.disconnect(aviso)
	cerrar(e)
	return r

func menu_conexion() -> void:
	if Nube.creador:
		await decir("El perfil de creador no combate ni intercambia con amigos. Para eso, entra con tu partida normal.")
		return
	if Partida.datos["equipo"].is_empty():
		await decir("Para conectar con otro jugador necesitas al menos una alimaña.")
		return
	var opciones: Array = []
	var claves: Array = []
	if Red.hay_salas():
		opciones += ["Crear sala", "Unirme con código"]
		claves += ["crear", "unirme"]
	if not OS.has_feature("web"):
		opciones += ["Misma red: abrir sala", "Misma red: unirme"]
		claves += ["abrir_directa", "unirme_directa"]
	if opciones.is_empty():
		await decir("La conexión entre jugadores no está preparada en esta versión.")
		return
	opciones.append("Atrás")
	var op: int = await elegir("Pelear o intercambiar con un amigo. Uno crea la sala y le dice el código al otro.", opciones, true)
	if op < 0 or op >= claves.size():
		return
	var avisos := {"sin_conexion": "No hay conexión a internet.", "lleno": "Ahora mismo hay demasiadas salas abiertas. Prueba dentro de un rato.", "no_existe": "No hay ninguna sala con ese código. Mira que esté bien escrito y que tu amigo la tenga abierta.", "llena": "En esa sala ya hay dos jugadores."}
	var ok := false
	if claves[op] == "crear":
		var e1 := Espera.new()
		e1.texto = "Abriendo sala..."
		e1.cancelable = false
		abrir(e1)
		var r1: String = await Red.crear_sala()
		cerrar(e1)
		if r1 != "ok":
			await decir(str(avisos.get(r1, "No se ha podido abrir la sala.")))
			return
		ok = await esperar_red("Sala abierta. Código:  %s\nDíselo a tu amigo para que se una." % Red.codigo, func(): return Red.enlazado)
	elif claves[op] == "unirme":
		var cod: String = (await pedir_texto("Código de la sala (4 letras o números):", "", 4)).to_upper()
		if cod == "":
			return
		var e2 := Espera.new()
		e2.texto = "Buscando la sala %s..." % cod
		e2.cancelable = false
		abrir(e2)
		var r2: String = await Red.unirse_sala(cod)
		cerrar(e2)
		if r2 != "ok":
			await decir(str(avisos.get(r2, "No se ha podido entrar en la sala.")))
			return
		ok = true
	elif claves[op] == "abrir_directa":
		if Red.crear() != OK:
			await decir("No se ha podido abrir la sala. ¿Hay ya otra abierta en este ordenador?")
			return
		ok = await esperar_red("Sala abierta. Tu amigo tiene que unirse a esta dirección: %s" % ", ".join(Red.direcciones()), func(): return Red.enlazado)
	else:
		var dir: String = await pedir_texto("Dirección de la sala:", str(Partida.datos.get("ultima_sala", "")), 40)
		if dir == "":
			return
		Partida.datos["ultima_sala"] = dir
		if Red.unirse(dir) != OK:
			await decir("Esa dirección no vale.")
			return
		ok = await esperar_red("Conectando con %s..." % dir, func(): return Red.enlazado)
	if not ok:
		Red.cerrar()
		await decir("No se ha establecido la conexión.")
		return
	await sala()
	Red.cerrar()

func sala() -> void:
	await decir("Conectado con %s." % Red.nombre_rival)
	while Red.enlazado:
		var op := -2
		if not Red.hay("propuesta"):
			var d := Dialogo.new()
			d.paginas = ["Sala con %s." % Red.nombre_rival]
			d.opciones = ["Proponer combate", "Proponer intercambio", "Desconectar"]
			abrir(d)
			var aviso := func():
				if Red.hay("propuesta") or not Red.enlazado:
					d.cerrado.emit(-2)
			Red.cambio.connect(aviso)
			op = await d.cerrado
			Red.cambio.disconnect(aviso)
			cerrar(d)
		if not Red.enlazado:
			break
		if op == -2:
			var p: Dictionary = Red.sacar("propuesta")
			var que := str(p.get("que", ""))
			var si: int = await elegir("%s te propone %s." % [Red.nombre_rival, "un combate amistoso" if que == "combate" else "un intercambio"], ["Aceptar", "Rechazar"])
			_limpiar_intercambio()
			Red.enviar("respuesta", {"si": si == 0, "equipo": Partida.datos["equipo"]})
			if si == 0:
				await _actividad_red(que, p.get("equipo", []))
		elif op == 0 or op == 1:
			var que2 := "combate" if op == 0 else "intercambio"
			_limpiar_intercambio()
			Red.enviar("propuesta", {"que": que2, "equipo": Partida.datos["equipo"]})
			var llego: bool = await esperar_red("Esperando la respuesta de %s..." % Red.nombre_rival, func(): return Red.hay("respuesta") or Red.hay("propuesta"), false)
			if not llego:
				break
			if Red.hay("respuesta"):
				var r: Dictionary = Red.sacar("respuesta")
				if bool(r.get("si", false)):
					await _actividad_red(que2, r.get("equipo", []))
				else:
					await decir("%s prefiere dejarlo para otro rato." % Red.nombre_rival)
			else:
				# Los dos han propuesto a la vez: vale lo que propuso quien abrió la sala.
				var cruzada: Dictionary = Red.sacar("propuesta")
				await _actividad_red(que2 if Red.soy_anfitrion else str(cruzada.get("que", "")), cruzada.get("equipo", []))
		else:
			break
	Red.cerrar()  # antes del cartel: si se cierra la pestaña ahí, la sala no se queda abierta en el servidor
	await decir("Conexión cerrada.")

func sanear(ind: Variant) -> Dictionary:
	return Partida.sanear(ind)

func _actividad_red(que: String, equipo_rival: Variant) -> void:
	var suyas: Array = []
	if typeof(equipo_rival) == TYPE_ARRAY:
		for ind in equipo_rival:
			var s := sanear(ind)
			if not s.is_empty() and suyas.size() < 6:
				suyas.append(s)
	if que == "combate":
		if suyas.is_empty():
			await decir("El equipo de %s no se puede leer." % Red.nombre_rival)
			return
		var c := CombateRed.new()
		c.principal = self
		c.mi_equipo = Partida.datos["equipo"].duplicate(true)
		c.su_equipo = suyas
		for ind in c.mi_equipo + c.su_equipo:
			Alimana.curar(ind)  # combate amistoso: las dos partes salen descansadas
		abrir(c)
		await c.terminado
		cerrar(c)
	elif que == "intercambio":
		await _intercambio_red()

## Quita ofertas viejas antes de proponer o aceptar algo (no al empezar el intercambio:
## la oferta del otro puede llegar a la vez que su respuesta, y borrarla lo dejaría esperando para siempre).
func _limpiar_intercambio() -> void:
	Red.buzon.erase("oferta")
	Red.buzon.erase("confirmo")

func _intercambio_red() -> void:
	var equipo: Array = Partida.datos["equipo"]
	var i: int = await ver_equipo("ofrecer", 0)
	Red.enviar("oferta", {"ind": equipo[i] if i >= 0 else {}})
	if not await esperar_red("Esperando la oferta de %s..." % Red.nombre_rival, func(): return Red.hay("oferta"), false):
		return
	var suya := sanear(Red.sacar("oferta").get("ind", {}))
	var acepto := false
	if i >= 0 and not suya.is_empty():
		var conf: int = await elegir("Das a %s (Nv %d) y recibes a %s (Nv %d)." % [Alimana.nombre(equipo[i]), equipo[i]["nivel"], Alimana.nombre(suya), suya["nivel"]], ["Aceptar", "Cancelar"])
		acepto = conf == 0
	Red.enviar("confirmo", {"si": acepto})
	if not await esperar_red("Esperando a %s..." % Red.nombre_rival, func(): return Red.hay("confirmo"), false):
		return
	var acepta_el: bool = bool(Red.sacar("confirmo").get("si", false))
	if not acepto or not acepta_el:
		await decir("El intercambio se cancela.")
		return
	equipo[i] = suya
	Partida.marcar_capturada(suya["especie"])
	Partida.guardar()
	await decir(["¡Intercambio hecho! %s se une a tu equipo." % Alimana.nombre(suya), "Partida guardada."])
