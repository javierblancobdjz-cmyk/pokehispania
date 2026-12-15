extends Control
## Panel táctil: en un móvil en vertical ocupa la franja de debajo del juego y convierte
## cada menú en botones grandes que se tocan con el dedo (acciones de combate, ataques,
## equipo, opciones de cualquier menú y «seguir» en los textos).
## Caminando enseña la cruceta, «Hablar · Ver», las dos herramientas y «Menú» (maqueta v3, 14-12).
## No guarda estado de partida: en cada cuadro mira qué hay arriba de la pila de Principal y lo pinta.
## Multitoque: cada dedo se sigue por su índice (InputEventScreenTouch/Drag); el ratón cuenta como un dedo más.

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")

# ---------------------------------------------------------------- tema y medidas
# Colores del tema común (ui.gd, maqueta v3 y tema de paneles del 14-12). Minimalista, sin degradados.
const FONDO := UI.FONDO             ## fondo claro del panel
const HUESO := UI.TARJETA           ## cara de los botones claros (cruceta, Hablar, Seguir)
const TINTA := UI.T_TINTA           ## bordes, sombra plana y letras
const MIEL := UI.MIEL               ## Menú y opciones de los menús
const ACEITUNA := UI.OLIVA
const PIZARRA := UI.PIZARRA
const TEJA := UI.TEJA
const AZUL := UI.AZUL               ## flechas de la cruceta
const GRIS := UI.T_GRIS             ## letras secundarias y huecos
const MARCO := GRIS

# Medidas en proporción de la pantalla del móvil en vertical (W = ancho, H = alto).
const ALTO_MAPA := 0.58             ## el panel empieza al 58 % del alto; el mapa queda encima
const CRUZ_X := 0.32                ## centro de la cruceta (x en W, y en H)
const CRUZ_Y := 0.695
const CRUZ_TAM := 0.49              ## lado de la cruceta, en W (un 30 % más que la primera, decisión de Javier 14-12)
const HABLAR_X := 0.77              ## centro de «Hablar · Ver» (a la altura de la cruceta)
const HABLAR_TAM := 0.25            ## diámetro, en W
const FILA_Y := 0.88                ## fila de abajo: herramienta 1, Menú, herramienta 2
const HERR1_X := 0.22
const HERR2_X := 0.78
const HERR_TAM := 0.18              ## diámetro de las herramientas, en W
const MENU_ANCHO := 0.32            ## pastilla de Menú, en W
const MENU_ALTO := 0.11
const AVISO_Y := 0.965              ## «Mantén pulsada una herramienta para cambiarla»
const PROPORCION_REF := 2340.0 / 1080.0  ## alto/ancho del móvil de referencia; los más bajos encogen los botones
const ESCALA_MIN := 0.72            ## lo más que se encogen en pantallas bajas
# Píxeles de la maqueta (pantalla de 372 de ancho): se pasan a unidades del juego con W / 372.
const MAQUETA_ANCHO := 372.0
const BORDE_PX := 3.0               ## borde de tinta
const SOMBRA_PX := 4.0              ## sombra plana debajo
const HUNDIDO_PX := 2.0             ## lo que baja un botón mientras se aprieta
const OSCURO_PULSADO := 0.14        ## y lo que se oscurece
const RADIO_PANEL_PX := 20.0        ## esquinas de arriba del panel
const RADIO_BOTON_PX := 9.0
const RADIO_CRUZ_PX := 6.0
const ALTO_ZONA_MAX := 660.0        ## alto máximo de los botones de menús y combate (unidades)

# Sensibilidad de la cruceta: decide por el ángulo desde su centro.
const CRUZ_ALCANCE := 0.85          ## radio de la zona sensible, en lados de cruceta (0,5 = solo el dibujo)
const CRUZ_GIRO := 0.20             ## empuje corto: a menos de esto del centro (40 % del radio del dibujo) solo gira, sin dar paso
const CRUZ_GIRO_VUELTA := 0.15      ## andando, hay que volver más adentro que esto para quedarse solo girando (que no tiemble)
const LADEO_GIRO := 0.018           ## lo que se inclina la cruz hacia el lado empujado al girar, en lados
const LADEO_ANDA := 0.04            ## y al andar
const CRUZ_MUERTA := 0.07           ## zona muerta del centro, en lados de cruceta
const HISTERESIS := 12.0            ## grados de más que aguanta la dirección actual antes de pasar a la vecina
const MARGEN_BOTON := 14.0          ## unidades de más alrededor de los botones redondos
const LARGO_MS := 450               ## mantener pulsada una herramienta: abre el selector

# Vibración, en milisegundos.
const VIBRA_BOTON := 20
const VIBRA_CRUZ := 15
const VIBRA_LARGO := 35
const VIBRA_GOLPE := 60
const VIBRA_CAPTURA := 90

const DEDO_RATON := 1000            ## el ratón (ordenador) cuenta como el dedo 1000
const ANGULO := {"derecha": 0.0, "abajo": 90.0, "izquierda": 180.0, "arriba": -90.0}

var P                      ## Principal
var zonas: Array = []      ## [{r: Rect2, f: Callable, c/radio: círculo, largo: Callable, cruceta, id}] de lo último pintado
var _huella := ""          ## para repintar solo cuando cambia lo que se ve
var _mantenida := ""       ## dirección que se está apretando (se anda mientras dure)
var _dedos := {}           ## índice de dedo → {k: zona, t: ms al apoyar, largo: ya abrió el selector, fuera: se ha salido}
var _dedo_cruceta := -1    ## dedo que lleva la cruceta (-1: ninguno)
var _solo_gira := false    ## el pulgar empuja poco: gira al personaje sin dar paso
var colocando := false     ## «Colocar mandos»: el pulgar dice dónde va el centro de la cruceta
var _dedo_coloca := -1
signal colocado
var _cruz_c := Vector2.ZERO
var _cruz_lado := 0.0
var _u := 1.0              ## unidades por píxel de la maqueta
var _k := 1.0              ## encogido de los botones en pantallas bajas
var _alcance_arriba := 0.0 ## una hoja que sube por encima del panel (menú, mochila): hasta dónde se puede tocar (y < 0)
var vibraciones := 0       ## para pruebas: vibraciones pedidas (con el interruptor encendido)
var ultima_vibracion := 0  ## y la duración de la última

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_d: float) -> void:
	if not visible:
		return
	var h := _calcular_huella()
	if h != _huella:
		_huella = h
		for i in _dedos:
			_dedos[i]["k"] = -1  # lo que se pintaba ya no está: soltar ese dedo no hace nada
		queue_redraw()
	# Herramienta mantenida: abre el selector sin esperar a soltar.
	for i in _dedos:
		var d: Dictionary = _dedos[i]
		var k: int = d["k"]
		if k >= 0 and k < zonas.size() and zonas[k].has("largo") and not d["largo"] and not d["fuera"] and Time.get_ticks_msec() - int(d["t"]) >= LARGO_MS:
			d["largo"] = true
			vibrar(VIBRA_LARGO)
			zonas[k]["largo"].call()
			queue_redraw()

func _arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func _calcular_huella() -> String:
	var t = _arriba()
	if t == null:
		return "mundo:%s:%s:%s:%s:%s:%s" % [P.mundo.visible, P.mundo.bloqueado, str(Partida.datos.get("corriendo", false)) + str(Partida.en_bici()) + str(Partida.cuantos("bici")), Partida.datos.get("atajo", ""), colocando, Partida.datos.get("mandos", "")]
	var h := str(t.get_instance_id())
	if t is Dialogo:
		h += ":%d:%d:%s:%s:%s:%d" % [t.i, t.sel, t.en_escena, t.extra.get("_mochila", ""), t.extra.get("_ayuda", ""), t.mostradas()]
	elif t is PantallaEquipo:
		h += ":%d" % t.sel
		for ind in Partida.datos["equipo"]:
			h += ":%s%d" % [ind["especie"], ind["vida"]]
	return h

# ---------------------------------------------------------------- dedos

func _input(ev: InputEvent) -> void:
	if not visible:
		return
	var idx := -1
	var que := ""  # pulsa, mueve, suelta
	if ev is InputEventScreenTouch:
		idx = ev.index
		que = "pulsa" if ev.pressed else "suelta"
	elif ev is InputEventScreenDrag:
		idx = ev.index
		que = "mueve"
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION:
		idx = DEDO_RATON  # el ratón de verdad; el que imita al dedo ya llega como ScreenTouch
		que = "pulsa" if ev.pressed else "suelta"
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		idx = DEDO_RATON
		que = "mueve"
	else:
		return
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	var usado := false
	match que:
		"pulsa": usado = dedo_pulsa(idx, p)
		"mueve": usado = dedo_mueve(idx, p)
		"suelta": usado = dedo_suelta(idx, p)
	if usado:
		get_viewport().set_input_as_handled()

## Un dedo se apoya en p (coordenadas del panel). Devuelve si el toque era del panel.
func dedo_pulsa(idx: int, p: Vector2) -> bool:
	var alcance := minf(0.0, _alcance_arriba)
	if not Rect2(Vector2(0, alcance), size - Vector2(0, alcance)).has_point(p):
		return false
	if _dedos.has(idx) or idx == _dedo_cruceta:
		dedo_suelta(idx, p)  # un toque que no se soltó (no debería pasar): se da por soltado
	var k := _zona_en(p)
	if colocando and k < 0:
		if p.y < 0.0:
			return true  # en la tarjeta de arriba, fuera de sus botones: nada
		_dedo_coloca = idx
		_colocar_en(p)
		return true
	if k < 0:
		return true
	if zonas[k].has("cruceta"):
		_dedo_cruceta = idx
		_apuntar(p)  # responde al apoyar, no al levantar
	else:
		_dedos[idx] = {"k": k, "t": Time.get_ticks_msec(), "largo": false, "fuera": false}
		pulsacion()
	queue_redraw()
	return true

func dedo_mueve(idx: int, p: Vector2) -> bool:
	if idx == _dedo_coloca:
		_colocar_en(p)
		return true
	if idx == _dedo_cruceta:
		_apuntar(p)  # deslizar cambia de dirección sin levantar; fuera del dibujo sigue valiendo hasta soltar
		return true
	if _dedos.has(idx):
		var d: Dictionary = _dedos[idx]
		var fuera: bool = _zona_en(p) != int(d["k"])
		if fuera != bool(d["fuera"]):
			d["fuera"] = fuera
			queue_redraw()
		return true
	return false

func dedo_suelta(idx: int, p: Vector2) -> bool:
	if idx == _dedo_coloca:
		_dedo_coloca = -1
		return true
	if idx == _dedo_cruceta:
		_dedo_cruceta = -1
		_girar_solo(false)
		_mantener("")
		queue_redraw()
		return true
	if not _dedos.has(idx):
		return false
	var d: Dictionary = _dedos[idx]
	_dedos.erase(idx)
	var k: int = d["k"]
	queue_redraw()
	if not d["largo"] and k >= 0 and k < zonas.size() and _zona_en(p) == k:
		zonas[k]["f"].call()
	return true

func soltar_todo() -> void:
	_dedos.clear()
	_dedo_cruceta = -1
	_dedo_coloca = -1
	_girar_solo(false)
	_mantener("")
	queue_redraw()

## Dirección de la cruceta según el ángulo del dedo desde su centro.
func _apuntar(p: Vector2) -> void:
	var nueva := direccion_de(p - _cruz_c, _mantenida, _cruz_lado)
	var gira := solo_gira_a((p - _cruz_c).length(), _solo_gira and _mantenida != "", _cruz_lado)
	if gira != _solo_gira:
		_girar_solo(gira)
		queue_redraw()
	if nueva != _mantenida:
		_mantener(nueva)
		if nueva != "":
			vibrar(VIBRA_CRUZ)  # al cambiar de dirección, no en cada casilla
			clic()
		queue_redraw()

## Ángulo → dirección. En la zona muerta se queda la que había. La diagonal va al eje que domina,
## pero la dirección actual aguanta HISTERESIS grados de más para que no tiemble.
static func direccion_de(v: Vector2, actual: String, lado: float) -> String:
	if v.length() < CRUZ_MUERTA * lado:
		return actual
	var ang := atan2(v.y, v.x)
	if actual != "" and absf(angle_difference(ang, deg_to_rad(ANGULO[actual]))) <= deg_to_rad(45.0 + HISTERESIS):
		return actual
	if absf(v.x) >= absf(v.y):
		return "derecha" if v.x > 0 else "izquierda"
	return "abajo" if v.y > 0 else "arriba"

## Sensación de joystick: cerca del centro el empuje es corto y solo gira; más allá, anda.
## «girando»: ya estaba solo girando (para pasar a andar hay que llegar a CRUZ_GIRO; para volver, bajar de CRUZ_GIRO_VUELTA).
static func solo_gira_a(dist: float, girando: bool, lado: float) -> bool:
	return dist < (CRUZ_GIRO if girando else CRUZ_GIRO_VUELTA) * lado

func _girar_solo(si: bool) -> void:
	_solo_gira = si
	if P != null and P.mundo != null:
		P.mundo.solo_girar = si

func solo_gira() -> bool:
	return _solo_gira

func _mantener(accion: String) -> void:
	if _mantenida != "":
		Input.action_release(_mantenida)
	_mantenida = accion
	if accion != "":
		Input.action_press(accion)

func direccion() -> String:
	return _mantenida

func _notification(que: int) -> void:
	if que == NOTIFICATION_VISIBILITY_CHANGED and not visible:
		soltar_todo()
	elif que == NOTIFICATION_WM_WINDOW_FOCUS_OUT or que == NOTIFICATION_APPLICATION_FOCUS_OUT:
		soltar_todo()

## Zona bajo p: primero los botones y, si no, la zona sensible de la cruceta.
func _zona_en(p: Vector2) -> int:
	for k in zonas.size():  # lo que va encima de otro botón (el «?» de un ataque) gana
		if zonas[k].get("encima", false) and p.distance_to(zonas[k]["c"]) <= float(zonas[k]["radio"]):
			return k
	for k in zonas.size():
		var z: Dictionary = zonas[k]
		if z.has("cruceta"):
			continue
		if z.has("radio"):
			if p.distance_to(z["c"]) <= float(z["radio"]) + MARGEN_BOTON:
				return k
		elif z["r"].has_point(p):
			return k
	for k in zonas.size():
		if zonas[k].has("cruceta") and p.distance_to(zonas[k]["c"]) <= float(zonas[k]["radio"]):
			return k
	return -1

func _apretada(k: int) -> bool:
	for i in _dedos:
		if int(_dedos[i]["k"]) == k and not _dedos[i]["fuera"] and not _dedos[i]["largo"]:
			return true
	return false

## Para pruebas: toca el botón k-ésimo como lo haría un dedo.
func tocar(k: int) -> bool:
	if k < 0 or k >= zonas.size():
		return false
	zonas[k]["f"].call()
	return true

## Para pruebas: índice de la zona con ese id (cruceta, hablar, herr1, menu, herr2), o -1.
func zona_id(id: String) -> int:
	for k in zonas.size():
		if str(zonas[k].get("id", "")) == id:
			return k
	return -1

# ---------------------------------------------------------------- vibración y clic

func vibracion_activa() -> bool:
	return bool(Partida.datos.get("vibracion", true))

## Vibración corta. En la web, navigator.vibrate (el iPhone no lo tiene: no hace nada y no da error);
## en Android/iOS nativos, vibrate_handheld; en el ordenador, nada.
func vibrar(ms: int = VIBRA_BOTON) -> void:
	if not vibracion_activa():
		return
	vibraciones += 1
	ultima_vibracion = ms
	if OS.has_feature("web"):
		JavaScriptBridge.eval("navigator.vibrate && navigator.vibrate(%d)" % ms, true)
	elif OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)

## Clic corto: el del autoload Sonido, si está.
func clic() -> void:
	var s := get_node_or_null("/root/Sonido")
	if s != null:
		s.call("efecto", "clic")

## Lo que pasa al apretar cualquier botón: vibración corta y clic (el hundido lo pinta _draw).
func pulsacion() -> void:
	vibrar(VIBRA_BOTON)
	clic()

# ---------------------------------------------------------------- pintar

func _caja(r: Rect2, fondo: Color, radio: float = 18.0, borde: float = 5.0, color_borde: Color = TINTA) -> void:
	var c := StyleBoxFlat.new()
	c.bg_color = fondo
	c.border_color = color_borde
	c.set_border_width_all(int(round(borde)))
	c.set_corner_radius_all(int(round(radio)))
	c.corner_detail = 16 if radio > 30.0 else 8
	c.anti_aliasing = true
	draw_style_box(c, r)

## Botón con borde de tinta y sombra plana debajo. r incluye la sombra. Devuelve la cara (hundida si se aprieta).
func _relieve(r: Rect2, color: Color, radio: float, apretado: bool) -> Rect2:
	var s := SOMBRA_PX * _u
	var cara := Rect2(r.position, r.size - Vector2(0, s))
	_caja(Rect2(cara.position + Vector2(0, s), cara.size), TINTA, radio, 0)
	if apretado:
		cara.position.y += HUNDIDO_PX * _u
	_caja(cara, color.darkened(OSCURO_PULSADO) if apretado else color, radio, BORDE_PX * _u)
	return cara

## Botón redondeado con su sombra. icono: dibujo de arte/ a la izquierda del rótulo.
func _boton(r: Rect2, color: Color, titulo: String, tam: int, f: Callable, sub: String = "", marcado: bool = false, icono: String = "") -> void:
	var k := zonas.size()
	zonas.append({"r": r, "f": f})
	var cara := _relieve(r, color, RADIO_BOTON_PX * _u, _apretada(k))
	var claro := color.get_luminance() < 0.55
	var tinta := HUESO if claro else TINTA
	if marcado:
		_caja(cara.grow(-11), Color(0, 0, 0, 0), 10, 3, tinta)
	var x0 := cara.position.x
	var ancho := cara.size.x
	var tex: Texture2D = Arte.textura(icono) if icono != "" else null
	if tex != null:
		var esc := floorf(clampf((cara.size.y - 28) / tex.get_height(), 2.0, 5.0))
		UI.sprite(self, tex, Vector2(cara.position.x + 18, cara.position.y + (cara.size.y - tex.get_height() * esc) / 2.0), esc)
		x0 += 18 + tex.get_width() * esc
		ancho -= 18 + tex.get_width() * esc
	# Las flechas se pintan a mano: la fuente del navegador no trae esos signos.
	var marca := ""
	for m in ["<arriba>", "<abajo>", "<volver>", "<sigue>"]:
		if titulo.contains(m):
			marca = m
			titulo = titulo.replace(m, "")
	while tam > 18 and UI.ancho_texto(titulo, tam) > ancho - 24 - (tam * 1.4 if marca != "" else 0.0):
		tam -= 2
	var alto := tam + (28 if sub != "" else 0)
	var y := cara.position.y + (cara.size.y - alto) / 2.0 - 6
	if marca != "":
		var q := tam * 0.42
		var w_texto := UI.ancho_texto(titulo, tam) if titulo != "" else 0.0
		var total := w_texto + (q * 3.2 if titulo != "" else 0.0)
		var cx := x0 + (ancho - total) / 2.0
		var cy := cara.position.y + cara.size.y / 2.0 - 3
		var m := Vector2(cx + q, cy)
		if marca == "<sigue>":
			m = Vector2(cx + total - q, cy)
		elif titulo == "":
			m = Vector2(x0 + ancho / 2.0, cy)
		match marca:
			"<arriba>": draw_colored_polygon(PackedVector2Array([m + Vector2(0, -q), m + Vector2(q * 1.2, q * 0.8), m + Vector2(-q * 1.2, q * 0.8)]), tinta)
			"<abajo>": draw_colored_polygon(PackedVector2Array([m + Vector2(0, q), m + Vector2(q * 1.2, -q * 0.8), m + Vector2(-q * 1.2, -q * 0.8)]), tinta)
			"<sigue>": draw_colored_polygon(PackedVector2Array([m + Vector2(q, 0), m + Vector2(-q * 0.8, q * 1.2), m + Vector2(-q * 0.8, -q * 1.2)]), tinta)
			"<volver>":
				draw_colored_polygon(PackedVector2Array([m + Vector2(-q, 0), m + Vector2(q * 0.3, q * 1.1), m + Vector2(q * 0.3, -q * 1.1)]), tinta)
				draw_rect(Rect2(m + Vector2(q * 0.3, -q * 0.35), Vector2(q * 0.9, q * 0.7)), tinta)
		if titulo != "":
			UI.texto(self, Vector2(cx + (0.0 if marca == "<sigue>" else q * 3.2), y), titulo, tam, tinta)
	else:
		UI.texto(self, Vector2(x0, y), titulo, tam, tinta, ancho, HORIZONTAL_ALIGNMENT_CENTER)
	if sub != "":
		UI.texto(self, Vector2(x0, y + tam + 6), sub, 22, tinta, ancho, HORIZONTAL_ALIGNMENT_CENTER)

func _volver(r: Rect2, f: Callable, rotulo: String = "Volver") -> void:
	_boton(r, PIZARRA, "<volver>" + rotulo, 30, f)

## Medidas de la pantalla de ahora: unidades por píxel de maqueta y encogido en pantallas bajas.
func _medir() -> void:
	var w := size.x
	var h := get_viewport_rect().size.y
	_u = w / MAQUETA_ANCHO
	_k = clampf((h / w) / PROPORCION_REF, ESCALA_MIN, 1.0) if w > 0.0 else 1.0

func _draw() -> void:
	zonas.clear()
	_alcance_arriba = 0.0
	_medir()
	var w := size.x
	var h := size.y
	var t = _arriba()
	var radio := RADIO_PANEL_PX * _u
	if t == null and P.mundo.visible:
		# Caminando: el mapa se ve detrás de las esquinas redondeadas de arriba.
		_caja(Rect2(0, 0, w, h + radio), FONDO, radio, 0)
		if colocando:
			_pinta_colocar()
		else:
			_pinta_mundo()
		return
	if _combate() and t != null and (t is Dialogo or t.has_method("saltar_entrada")):
		_pinta_combate(t)  # combate (maqueta v4): caja de texto y botones grandes en el panel
		return
	_caja(Rect2(0, 0, w, h + radio), FONDO, radio, 0)  # fuera de combate, tras las esquinas se ve lo de arriba
	# Los botones de menús y combate, en una franja de alto razonable centrada en el panel.
	var alto_zona := minf(h - 60.0, ALTO_ZONA_MAX)
	var zona := Rect2(44, 30 + (h - 60.0 - alto_zona) / 2.0, w - 88, alto_zona)
	if t == null or t.get("panel_quieto") == true:
		return  # nada abierto, o una pantalla que para el juego y no quiere botones aquí («Esto está mal»)
	var combate := _combate()  # la pantalla de combate se queda con su aspecto (fuera del tema común)
	if t is Dialogo:
		if t.auto or t.en_escena:
			return  # texto que pasa solo, o alguien entrando en escena: no hay nada que tocar
		if not t.opciones.is_empty() and t._ultima():
			match str(t.extra.get("estilo", "")):
				"acciones": _pinta_acciones(t, zona)
				"ataques": _pinta_ataques(t, zona)
				_:
					if combate:
						_pinta_opciones(t, zona)
					elif t.extra.has("creador"):
						_pinta_creador_t(t)
					else:
						_pinta_lista_t(t, zona)
		elif combate:
			_boton(zona, HUESO, "Seguir<sigue>", 40, func(): P.pulsar("aceptar"))
		elif t.extra.has("hoja"):
			_pinta_hoja_t(t)
		else:
			_boton_t(zona, HUESO, "Seguir", 44, func(): P.pulsar("aceptar"), [], false, "seguir")
	elif t is PantallaEquipo:
		_pinta_equipo(t, zona)
	elif t.has_method("saltar_entrada"):
		# Combate sin texto abierto: es la entrada, que se puede saltar.
		if t.intro != "":
			_boton(zona, HUESO, "Saltar<sigue>", 40, func(): t.saltar_entrada())
	elif t.has_method("entrada"):
		# Pantallas sin botones propios todavía (título, Cuaderno, nombre): aceptar y volver.
		var mitad := (zona.size.x - 12) / 2.0
		var alto := minf(170.0, (zona.size.y - 24) / 3.0)
		_boton_t(Rect2(zona.position, Vector2(zona.size.x, alto)), HUESO, "", 44, func(): P.pulsar("arriba"), [], false, "arriba")
		_boton_t(Rect2(zona.position + Vector2(0, alto + 12), Vector2(zona.size.x, alto)), HUESO, "", 44, func(): P.pulsar("abajo"), [], false, "abajo")
		_volver_t(Rect2(zona.position + Vector2(0, 2 * alto + 24), Vector2(mitad, alto)), func(): P.pulsar("cancelar"))
		_boton_t(Rect2(zona.position + Vector2(mitad + 12, 2 * alto + 24), Vector2(mitad, alto)), ACEITUNA, "Aceptar", 40, func(): P.pulsar("aceptar"))

# ---------------------------------------------------------------- combate (maqueta v4)

const OCRE_MOCHILA := Color("b98a35")

## El combate que hay abierto (o null).
func _nodo_combate():
	for n in P.pila:
		if n.has_method("saltar_entrada"):
			return n
	return null

## Panel del combate: crema con borde de tinta arriba, desde el 55 % del alto. Arriba la caja de texto (la
## pregunta y los mensajes del combate) y debajo los botones: 2 × 2 de acciones, los ataques en tarjetas del
## color de su tipo con su «?», o «Seguir». Las zonas llevan id (luchar, mochila, alimanas, huir, red,
## unguento, atq0…, ayuda0…, volver, seguir, saltar, op0…) para que las pruebas no dependan del orden.
func _pinta_combate(t) -> void:
	var u := UI.u()
	var vy: float = get_viewport().get_visible_rect().size.y
	var arriba := minf(0.0, vy * UI.COMBATE_ESCENA - position.y)
	_alcance_arriba = arriba
	draw_rect(Rect2(0, arriba, size.x, size.y - arriba + 4.0), FONDO)
	draw_rect(Rect2(0, arriba, size.x, BORDE_PX * _u), TINTA)
	var k := u * clampf((size.y - arriba) / (350.0 * u), 0.62, 1.0)   # en pantallas bajas todo encoge un poco
	var m := 14.0 * k
	var zona := Rect2(m, arriba + BORDE_PX * _u + 12.0 * k, size.x - 2.0 * m, size.y - arriba - BORDE_PX * _u - 12.0 * k - m)
	if not (t is Dialogo):
		if t.intro != "":  # la entrada del combate, que se puede saltar
			_carta_c(Rect2(zona.position, Vector2(zona.size.x, 92.0 * k)), HUESO, "Saltar", "", func(): t.saltar_entrada(), "saltar", k, true)
		return
	if t.en_escena:
		return
	var con_ops: bool = not t.opciones.is_empty() and t._ultima()
	var estilo := str(t.extra.get("estilo", ""))
	var ids: Array = t.extra.get("ids", [])
	var ayuda := int(t.extra.get("_ayuda", -1))
	if con_ops and estilo == "ataques" and ayuda >= 0 and ayuda < ids.size():
		_pinta_ayuda_ataque(t, str(ids[ayuda]), zona, k)
		return
	var texto := str(t.paginas[t.i]) if not t.paginas.is_empty() else ""
	if con_ops and t.extra.get("_mochila", false):
		texto = "¿Qué sacas de la mochila?"
	var espera: bool = not con_ops and not t.auto
	var y := zona.position.y
	if texto != "":
		y = _texto_c(texto, zona, k, espera, t.mostradas() if not t.extra.get("_mochila", false) else -1) + 14.0 * k
	var resto := Rect2(zona.position.x, y, zona.size.x, zona.end.y - y)
	if espera:
		# Un mensaje: «Seguir» debajo y, además, vale tocar en cualquier parte del panel.
		_carta_c(Rect2(resto.position, Vector2(resto.size.x, minf(92.0 * k, resto.size.y))), HUESO, "Seguir", "", func(): P.pulsar("aceptar"), "seguir", k, true)
		zonas.append({"r": Rect2(0, arriba, size.x, size.y - arriba), "f": func(): P.pulsar("aceptar"), "id": "seguir_todo"})
		return
	if not con_ops:
		return
	var cartas: Array = []   # [{t, sub, color, f, id, ayuda}]
	var volver := Callable()
	if estilo == "acciones" and t.opciones.size() == 5 and not t.extra.get("_mochila", false):
		cartas = [
			{"t": "Luchar", "sub": "Elegir ataque", "color": TEJA, "f": _elige.bind(t, 0), "id": "luchar"},
			{"t": "Mochila", "sub": "Redes y ungüentos", "color": OCRE_MOCHILA, "f": _mochila.bind(t, true), "id": "mochila"},
			{"t": "Alimañas", "sub": "Cambiar", "color": ACEITUNA, "f": _elige.bind(t, 3), "id": "alimanas"},
			{"t": "Huir", "sub": "Salir", "color": PIZARRA, "f": _elige.bind(t, 4), "id": "huir"}]
	elif estilo == "acciones" and t.opciones.size() == 5:
		var redes := Partida.cuantos("red") + Partida.cuantos("red_fina")
		cartas = [
			{"t": "Lanzar red", "sub": "Te quedan %d" % redes, "color": OCRE_MOCHILA, "f": _elige.bind(t, 1), "id": "red"},
			{"t": "Ungüento", "sub": "Te quedan %d" % Partida.cuantos("unguento"), "color": OCRE_MOCHILA, "f": _elige.bind(t, 2), "id": "unguento"}]
		volver = _mochila.bind(t, false)
	elif estilo == "ataques":
		var c = _nodo_combate()
		var tipo_rival := ""
		if c != null and c.get("rival") is Dictionary and not c.rival.is_empty():
			tipo_rival = str(Alimana.ficha(c.rival)["tipo"])
		for j in ids.size():
			var a: Dictionary = Datos.ataques[ids[j]]
			var sub := Datos.nombre_tipo(a["tipo"])
			var flecha := flecha_de(str(ids[j]), tipo_rival)  # 1 = ▲ muy eficaz contra el rival de delante; -1 = ▼ poco eficaz
			if flecha > 0:
				sub += " · muy eficaz"
			elif flecha < 0:
				sub += " · poco eficaz"
			cartas.append({"t": str(a["nombre"]), "sub": sub, "color": UI.color_carta(Datos.color_tipo(a["tipo"])), "f": _elige.bind(t, j), "id": "atq%d" % j, "ayuda": j, "flecha": flecha})
		volver = func(): t.cerrado.emit(-1)
	else:
		var n: int = t.opciones.size()
		if t.cancelable and n > 1 and str(t.opciones[n - 1]) in ["Cerrar", "Atrás", "Dejarlo así"]:
			n -= 1
		var colores := [TEJA, ACEITUNA, PIZARRA] if estilo == "acciones" else []
		for j in n:
			cartas.append({"t": str(t.opciones[j]), "sub": "", "color": colores[j] if j < colores.size() else (MIEL if j == t.sel else HUESO), "f": _elige.bind(t, j), "id": "op%d" % j})
		if t.cancelable:
			volver = func(): t.cerrado.emit(-1)
	# Rejilla de dos en dos (una columna si son tres o menos y no son las acciones ni los ataques).
	var cols := 2 if cartas.size() > 3 or estilo in ["acciones", "ataques"] else 1
	if cartas.size() == 3 and estilo == "acciones":
		cols = 1
	var filas := int(ceil(float(cartas.size()) / cols))
	if estilo == "ataques":
		filas = maxi(filas, 2)  # «Volver» siempre en el mismo sitio, sepa dos ataques o cuatro
	var hueco := 12.0 * k
	var alto_volver := (44.0 * k + SOMBRA_PX * k + hueco) if volver.is_valid() else 0.0
	var alto := minf(92.0 * k, (resto.size.y - alto_volver - SOMBRA_PX * k - hueco * (filas - 1)) / filas)
	var ancho := (resto.size.x - hueco * (cols - 1)) / cols
	for j in cartas.size():
		var q: Dictionary = cartas[j]
		var r := Rect2(resto.position.x + (j % cols) * (ancho + hueco), resto.position.y + (j / cols) * (alto + hueco), ancho, alto)
		if cols == 2 and j == cartas.size() - 1 and cartas.size() % 2 == 1:
			r.size.x = resto.size.x
		_carta_c(r, q["color"], q["t"], q["sub"], q["f"], q["id"], k, cols == 1 and q["sub"] == "")
		if q.has("ayuda"):
			_interrogacion(r, t, int(q["ayuda"]), k)
		if int(q.get("flecha", 0)) != 0:
			_flecha_eficaz(r, int(q["flecha"]), k)
	if volver.is_valid():
		var yv := resto.position.y + filas * (alto + hueco)
		_carta_c(Rect2(resto.position.x, yv, resto.size.x, 44.0 * k), MIEL, "Volver", "", volver, "volver", k, true)

func _mochila(t, abierta: bool) -> void:
	t.extra["_mochila"] = abierta
	queue_redraw()

func _ayuda(t, cual: int) -> void:
	t.extra["_ayuda"] = cual
	queue_redraw()

## Caja de texto del combate: una línea si cabe; si el mensaje es largo, las que hagan falta. Devuelve dónde acaba.
## mostradas: letras a la vista (el texto se escribe poco a poco, codigo/dialogo.gd); -1 = entero.
func _texto_c(texto: String, zona: Rect2, k: float, espera: bool, mostradas: int = -1) -> float:
	var tam := int(round(17.0 * k))
	var ancho := zona.size.x - 28.0 * k - (20.0 * k if espera else 0.0)
	var alto_t := UI.alto_parrafo_t(texto, ancho, tam, 800)
	while tam > int(round(12.0 * k)) and alto_t > tam * 1.4 * 3.2:
		tam -= 2
		alto_t = UI.alto_parrafo_t(texto, ancho, tam, 800)
	var r := Rect2(zona.position, Vector2(zona.size.x, maxf(tam * 1.36, alto_t) + 18.0 * k))
	UI.caja(self, r, HUESO, 14.0 * k, SOMBRA_PX * k, BORDE_PX * k)
	Dialogo.pinta_parcial(self, UI.letra(800), r.position + Vector2(14.0 * k, 7.0 * k), texto, ancho, tam, TINTA, mostradas)
	if espera and (mostradas < 0 or mostradas >= texto.length()):
		UI.seguir(self, Vector2(r.end.x - 16.0 * k, r.end.y - 10.0 * k), 10.0 * k)
	return r.end.y + SOMBRA_PX * k

## Botón del combate: tarjeta de color con borde de tinta y sombra plana; nombre grande y, debajo, una línea.
## centrado: rótulo en el centro (Volver, Seguir); si no, a la izquierda como en la maqueta.
func _carta_c(r: Rect2, color: Color, titulo: String, sub: String, f: Callable, id: String, k: float, centrado: bool = false) -> void:
	var kz := zonas.size()
	zonas.append({"r": Rect2(r.position, r.size + Vector2(0, SOMBRA_PX * k)), "f": f, "id": id})
	var ap := _apretada(kz)
	var cara := Rect2(r.position + Vector2(0, HUNDIDO_PX * k if ap else 0.0), r.size)
	UI.caja(self, cara, color.darkened(OSCURO_PULSADO) if ap else color, minf(16.0 * k, cara.size.y * 0.32), (SOMBRA_PX - (HUNDIDO_PX if ap else 0.0)) * k, BORDE_PX * k)
	var tinta := UI.BLANCO if color.get_luminance() < 0.62 else TINTA
	var x := cara.position.x + 14.0 * k
	var ancho := cara.size.x - 28.0 * k
	if centrado:
		var tc := UI.cabe_t(titulo, int(round((19.0 if cara.size.y > 60.0 * k else 16.0) * k)), ancho, int(round(11.0 * k)), 900)
		UI.texto_t(self, Vector2(x, cara.get_center().y - tc * 0.7), titulo, tc, tinta, ancho, HORIZONTAL_ALIGNMENT_CENTER, 900)
		if id == "seguir" or id == "saltar":
			UI.seguir(self, Vector2(cara.get_center().x + UI.ancho_t(titulo, tc, 900) / 2.0 + tc * 0.8, cara.get_center().y + tc * 0.3), tc * 0.8)
		return
	var tam := UI.cabe_t(titulo, int(round(19.0 * k)), ancho, int(round(12.0 * k)), 900)
	var tam_s := int(round(12.0 * k))
	var bloque := tam * 1.25 + (tam_s * 1.3 if sub != "" else 0.0)
	var y := cara.position.y + (cara.size.y - bloque) / 2.0
	UI.texto_t(self, Vector2(x, y - tam * 0.08), titulo, tam, tinta, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	if sub != "":
		var c2 := tinta
		c2.a = 0.92
		UI.texto_t(self, Vector2(x, y + tam * 1.25), UI.recorta_t(sub, tam_s, ancho, 800), tam_s, c2, -1, HORIZONTAL_ALIGNMENT_LEFT, 800)

## Qué flecha lleva un ataque contra un rival de ese tipo: 1 (▲, pega mucho), -1 (▼, pega poco) o 0 (ninguna:
## pega normal, no hace daño o no hay rival delante).
static func flecha_de(ataque: String, tipo_rival: String) -> int:
	var a: Dictionary = Datos.ataques.get(ataque, {})
	if a.is_empty() or tipo_rival == "" or int(a.get("potencia", 0)) <= 0:
		return 0
	var ef := Datos.eficacia(str(a["tipo"]), tipo_rival)
	return 1 if ef > 1.0 else (-1 if ef < 1.0 else 0)

## La flechita de un ataque: ▲ si es muy eficaz contra el rival de delante, ▼ si es poco eficaz. Arriba a la
## derecha de su tarjeta, dibujada (no es una letra: así sale igual en todos los teléfonos). No se toca.
func _flecha_eficaz(r: Rect2, sentido: int, k: float) -> void:
	var c := Vector2(r.end.x - 20.0 * k, r.position.y + 18.0 * k)
	var a := 9.0 * k
	var s := -1.0 if sentido > 0 else 1.0
	var pts := PackedVector2Array([c + Vector2(0, s * a), c + Vector2(-a, -s * a * 0.7), c + Vector2(a, -s * a * 0.7)])
	draw_colored_polygon(pts, UI.BLANCO if sentido > 0 else Color("d6dcde"))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), TINTA, maxf(2.0, 2.2 * k), true)

## El «?» de un ataque: redondo, abajo a la derecha de su tarjeta. Se toca más ancho de lo que se ve.
func _interrogacion(r: Rect2, t, cual: int, k: float) -> void:
	var c := Vector2(r.end.x - 20.0 * k, r.end.y - 20.0 * k)
	var kz := zonas.size()
	zonas.append({"c": c, "radio": 24.0 * k, "r": Rect2(c - Vector2(24, 24) * k, Vector2(48, 48) * k), "encima": true, "f": _ayuda.bind(t, cual), "id": "ayuda%d" % cual})
	var ap := _apretada(kz)
	draw_circle(c, 12.0 * k, TINTA, true, -1.0, true)
	draw_circle(c, 12.0 * k - 2.0 * k, HUESO.darkened(OSCURO_PULSADO) if ap else HUESO, true, -1.0, true)
	var tam := int(round(14.0 * k))
	UI.texto_t(self, Vector2(c.x - 12.0 * k, c.y - tam * 0.7), "?", tam, TINTA, 24.0 * k, HORIZONTAL_ALIGNMENT_CENTER, 900)

## Ficha corta de un ataque (el «?»): qué hace, fuerza, puntería y efecto. No gasta el turno ni elige el ataque.
func _pinta_ayuda_ataque(t, id: String, zona: Rect2, k: float) -> void:
	var a: Dictionary = Datos.ataques[id]
	var color := UI.color_carta(Datos.color_tipo(a["tipo"]))
	var alto_volver := 44.0 * k
	var r := Rect2(zona.position, Vector2(zona.size.x, zona.size.y - alto_volver - SOMBRA_PX * k * 2.0 - 12.0 * k))
	UI.caja(self, r, HUESO, 14.0 * k, SOMBRA_PX * k, BORDE_PX * k)
	var cab := Rect2(r.position + Vector2(BORDE_PX * k, BORDE_PX * k), Vector2(r.size.x - 2.0 * BORDE_PX * k, 40.0 * k))
	draw_style_box(UI._estilo(color, 11.0 * k, 0, color), cab)
	draw_rect(Rect2(cab.position + Vector2(0, cab.size.y / 2.0), Vector2(cab.size.x, cab.size.y / 2.0)), color)
	draw_rect(Rect2(cab.position.x, cab.end.y, cab.size.x, BORDE_PX * k), TINTA)
	var x := r.position.x + 14.0 * k
	var ancho := r.size.x - 28.0 * k
	var tam := UI.cabe_t(str(a["nombre"]), int(round(19.0 * k)), ancho * 0.62, int(round(12.0 * k)), 900)
	UI.texto_t(self, Vector2(x, cab.get_center().y - tam * 0.7), str(a["nombre"]), tam, UI.BLANCO, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(x, cab.get_center().y - 13.0 * k * 0.7), Datos.nombre_tipo(a["tipo"]).to_upper(), int(round(13.0 * k)), UI.BLANCO, ancho, HORIZONTAL_ALIGNMENT_RIGHT, 900)
	var lineas: Array = []
	var fuerza := "Fuerza %d" % int(a["potencia"]) if int(a["potencia"]) > 0 else "Sin daño"
	lineas.append("%s  ·  Puntería %d de 100" % [fuerza, int(a["precision"])])
	var ef := Alimana.texto_efecto(id)
	if ef != "":
		lineas.append("Además: %s." % ef)
	var que := str(a.get("descripcion", ""))
	var y := cab.end.y + 10.0 * k
	var tam_l := int(round(14.0 * k))
	var libre := r.end.y - y - 8.0 * k
	var total := 0.0
	for intento in 6:
		total = 0.0
		for l in lineas:
			total += UI.alto_parrafo_t(l, ancho, tam_l, 800) + 4.0 * k
		if que != "":
			total += UI.alto_parrafo_t(que, ancho, tam_l, 700)
		if total <= libre or tam_l <= int(round(10.0 * k)):
			break
		tam_l -= 2
	for l in lineas:
		UI.parrafo_t(self, Vector2(x, y), l, ancho, tam_l, TINTA, 800)
		y += UI.alto_parrafo_t(l, ancho, tam_l, 800) + 4.0 * k
	if que != "":
		UI.parrafo_t(self, Vector2(x, y), que, ancho, tam_l, UI.LETRA_SUAVE, 700)
	_carta_c(Rect2(zona.position.x, zona.end.y - alto_volver - SOMBRA_PX * k, zona.size.x, alto_volver), MIEL, "Volver", "", _ayuda.bind(t, -1), "volver", k, true)

## ¿Hay un combate abierto? (su aspecto no entra en el tema común)
func _combate() -> bool:
	for n in P.pila:
		if n.has_method("saltar_entrada"):
			return true
	return false

# ---------------------------------------------------------------- tema común (menús, respuestas, hojas)

## Botón del tema: tarjeta con borde de tinta, esquinas de 16 y sombra plana; se hunde al apretarlo.
## icono: [color, dibujo] a la izquierda; elegido: fondo de fila elegida (o «▸» si es una respuesta en miel);
## flecha: "volver" (← delante), "seguir" (triángulo azul detrás), "arriba" / "abajo" (solo flecha).
func _boton_t(r: Rect2, fondo: Color, titulo: String, tam: int, f: Callable, icono: Array = [], elegido: bool = false, flecha: String = "") -> void:
	var kz := zonas.size()
	zonas.append({"r": r, "f": f})
	var u := UI.u()
	var s := UI.SOMBRA * u
	var hundido := HUNDIDO_PX * _u if _apretada(kz) else 0.0
	var cara := Rect2(r.position + Vector2(0, hundido), r.size - Vector2(0, s))
	var color := UI.ELEGIDA if elegido and fondo == HUESO else fondo
	if hundido > 0.0:
		color = color.darkened(OSCURO_PULSADO)
	UI.caja(self, cara, color, -2.0, s - hundido)
	var tinta := UI.BLANCO if color.get_luminance() < 0.62 else TINTA
	var cy := cara.get_center().y
	var x := cara.position.x + 18 * u
	var ancho := cara.size.x - 36 * u
	if icono.size() == 2:
		var rad := minf(17 * u, cara.size.y * 0.3)
		UI.icono(self, Vector2(x + rad, cy), rad, icono[0], icono[1])
		x += rad * 2.0 + 12 * u
		ancho = cara.end.x - 14 * u - x
	if flecha == "arriba" or flecha == "abajo":
		var q := tam * 0.5
		var v := -1.0 if flecha == "arriba" else 1.0
		var c := cara.get_center()
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, v * q), c + Vector2(q * 1.2, -v * q * 0.8), c + Vector2(-q * 1.2, -v * q * 0.8)]), UI.AZUL)
		return
	var marca_sel := elegido and fondo == MIEL
	if marca_sel:
		# Respuesta elegida: «▸» pegado a la izquierda y el rótulo centrado en lo que queda.
		UI.marca(self, Vector2(x + tam * 0.3, cy), tam * 1.2, tinta)
		x += tam * 0.9
		ancho -= tam * 1.8
		marca_sel = false
	var w_extra := tam * 1.3 if flecha != "" else 0.0
	# Un rótulo largo («Cuaderno de campo») va en dos líneas con la letra de los demás, si cabe en alto.
	if flecha == "" and not marca_sel and UI.ancho_t(titulo, tam, 900) > ancho and titulo.contains(" ") and cara.size.y > tam * 2.5:
		var corte := _corte(titulo)
		var l1 := titulo.substr(0, corte)
		var l2 := titulo.substr(corte + 1)
		var t2 := UI.cabe_t(l1 if UI.ancho_t(l1, tam, 900) > UI.ancho_t(l2, tam, 900) else l2, tam, ancho, 18, 900)
		if t2 >= tam * 0.8:
			var al := HORIZONTAL_ALIGNMENT_LEFT if icono.size() == 2 else HORIZONTAL_ALIGNMENT_CENTER
			UI.texto_t(self, Vector2(x, cy - t2 * 1.35), l1, t2, tinta, ancho, al, 900)
			UI.texto_t(self, Vector2(x, cy - t2 * 0.1), l2, t2, tinta, ancho, al, 900)
			return
	tam = UI.cabe_t(titulo, tam, ancho - w_extra, 18, 900)
	var wt := UI.ancho_t(titulo, tam, 900)
	var x0 := x if icono.size() == 2 else x + (ancho - wt - w_extra) / 2.0
	if flecha == "volver":
		var g := maxf(3.0, 3.0 * u * 0.9)
		var a := Vector2(x0, cy)
		var b := Vector2(x0 + tam * 0.9, cy)
		draw_line(a, b, tinta, g, true)
		draw_polyline(PackedVector2Array([a + Vector2(tam * 0.38, -tam * 0.38), a, a + Vector2(tam * 0.38, tam * 0.38)]), tinta, g, true)
		x0 += w_extra
	UI.texto_t(self, Vector2(x0, cy - tam * 0.7), titulo, tam, tinta, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	if flecha == "seguir":
		UI.seguir(self, Vector2(x0 + wt + tam * 0.75, cy + tam * 0.3), tam * 0.8)

func _volver_t(r: Rect2, f: Callable, rotulo: String = "Volver", fondo: Color = HUESO) -> void:
	_boton_t(r, fondo, rotulo, 40, f, [], false, "volver")

## Hoja que sube por encima del panel hasta «arriba» (coordenadas del panel, < 0 si pasa del mapa):
## el mapa se oscurece detrás y lo que queda de hoja se puede tocar.
func _hoja_desde(arriba: float) -> Rect2:
	var alto_mapa := position.y
	arriba = clampf(arriba, -alto_mapa + 60.0, 0.0)
	_alcance_arriba = arriba
	UI.velo(self, Rect2(0, -alto_mapa, size.x, alto_mapa + arriba + RADIO_PANEL_PX * _u))
	return UI.hoja(self, Rect2(0, arriba, size.x, size.y - arriba + 2.0))

## Menús y respuestas del tema. Sin pregunta (el menú): hoja que sube con su cabecera, opciones de dos en
## dos con su icono y «Volver» abajo. Con pregunta (que se lee en la caja de texto del mapa): las respuestas
## en tarjetas dentro del panel, la elegida en miel con «▸». Los botones van en el orden de las opciones y
## «Volver» el último (las pruebas tocan por posición).
func _pinta_lista_t(d, zona: Rect2) -> void:
	var u := UI.u()
	var n: int = d.opciones.size()
	if d.cancelable and n > 1 and str(d.opciones[n - 1]) in ["Cerrar", "Atrás", "Dejarlo así"]:
		n -= 1  # «Cerrar» o «Atrás» al final sobran: ya está «Volver»
	var hueco := 12.0 * u
	var m := 18.0 * u
	var sombra := UI.SOMBRA * u
	var alto_volver := 50.0 * u + sombra if d.cancelable else 0.0
	if d.paginas.is_empty():
		# Hoja que sube (maqueta «Menú»).
		var cols := 1 if n <= 3 else 2
		var filas := int(ceil(float(n) / cols))
		var titulo := str(d.extra.get("titulo", ""))
		var cab := (22.0 * u * 1.35 + 12.0 * u) if titulo != "" else 0.0
		var fijo := 27.0 * u + cab + (hueco + alto_volver if d.cancelable else 0.0) + m
		var maximo := get_viewport_rect().size.y * 0.64
		var alto_fila := clampf((maximo - fijo - hueco * (filas - 1)) / filas, 84.0, 58.0 * u + sombra)
		var necesita := fijo + filas * alto_fila + hueco * (filas - 1)
		var dentro := _hoja_desde(minf(0.0, size.y - necesita))
		if titulo != "":
			UI.cabecera(self, dentro, titulo, str(d.extra.get("dato", "")))
			if d.extra.has("hoja_campo"):  # la reputación ambiental: hojita y número, junto al título
				var Rep = load("res://codigo/reputacion.gd")
				var tt := int(round(22 * UI.u()))
				var xh: float = dentro.position.x + UI.ancho_t(titulo, tt, 900) + tt * 0.8
				Rep.hoja(self, Vector2(xh, dentro.position.y + tt * 0.72), tt * 0.9, Rep.color())
				UI.texto_t(self, Vector2(xh + tt * 0.55, dentro.position.y + tt * 0.18), str(int(d.extra["hoja_campo"])), int(round(tt * 0.72)), UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		var y0 := dentro.position.y + cab
		var ancho := (dentro.size.x - hueco * (cols - 1)) / cols
		var iconos: bool = d.extra.get("iconos", false)
		var tam_h := _tam_comun(d, n, ancho - (36.0 * u + (46.0 * u if iconos else 0.0)), int(round(14.5 * u)))
		for k in n:
			var r := Rect2(dentro.position.x + (k % cols) * (ancho + hueco), y0 + (k / cols) * (alto_fila + hueco), ancho, alto_fila)
			if cols == 2 and k == n - 1 and n % 2 == 1:
				r.size.x = dentro.size.x
			_boton_t(r, HUESO, str(d.opciones[k]), tam_h, _elige.bind(d, k), UI.icono_de(str(d.opciones[k])) if iconos else [], k == d.sel)
		if d.cancelable:
			var rv := Rect2(dentro.position.x, y0 + filas * (alto_fila + hueco), dentro.size.x, alto_volver)
			_volver_t(rv, func(): d.cerrado.emit(-1), "Volver al juego" if titulo == "Menú" else "Volver", MIEL if titulo == "Menú" else HUESO)
		return
	# Con pregunta: respuestas en tarjetas dentro del panel, que aquí usan todo su alto (con márgenes de hoja).
	zona = Rect2(m, 24.0 * u, size.x - 2.0 * m, size.y - 24.0 * u - m)
	var cols2 := 1 if n <= 5 else (2 if n <= 10 else 3)
	var filas2 := int(ceil(float(n) / cols2))
	var hueco_y := zona.size.y - (alto_volver + hueco if d.cancelable else 0.0)
	var alto2 := minf((hueco_y - hueco * (filas2 - 1)) / filas2, 58.0 * u + sombra)
	var ancho2 := (zona.size.x - hueco * (cols2 - 1)) / cols2
	var tam2 := _tam_comun(d, n, ancho2 - 36.0 * u - 16.0 * u * 1.8, int(round(16 * u)))
	for k in n:
		var r := Rect2(zona.position.x + (k % cols2) * (ancho2 + hueco), zona.position.y + (k / cols2) * (alto2 + hueco), ancho2, alto2)
		_boton_t(r, MIEL if k == d.sel else HUESO, str(d.opciones[k]), tam2, _elige.bind(d, k), [], k == d.sel)
	if d.cancelable:
		_volver_t(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): d.cerrado.emit(-1))

## Hoja del modo creador (maqueta «Modo creador, más claro»): sube casi hasta arriba, con sus tres bloques,
## una fila por opción (se toca y hace lo suyo al momento) y «Cerrar» abajo. En pantallas bajas encoge.
## Las zonas van en el orden de las opciones y «Cerrar» la última (las pruebas tocan por posición).
func _pinta_creador_t(d) -> void:
	var h: Dictionary = d.extra["creador"]
	var u := UI.u()
	var m := 18.0 * u
	var arriba_max := -position.y + 60.0
	var libre := size.y - arriba_max - 27.0 * u - m     # alto útil de la hoja más alta posible
	var k := u
	var plan := {}
	var alto_cerrar := 0.0
	for intento in 8:
		plan = UI.creador_plan(h, size.x - 2.0 * m, k)
		alto_cerrar = 42.0 * k + UI.SOMBRA * k
		if float(plan["alto"]) + 6.0 * k + alto_cerrar <= libre or k <= u * 0.62:
			break
		k *= 0.94
	var necesita: float = 27.0 * u + float(plan["alto"]) + 6.0 * k + alto_cerrar + m
	var dentro := _hoja_desde(minf(0.0, size.y - necesita))
	var n: int = d.opciones.size()
	var kz := zonas.size()
	var apretadas: Array = []
	var filas_vistas := 0
	var y_max := size.y - m - alto_cerrar - 6.0 * k
	for p in plan["piezas"]:
		if str(p["que"]) != "fila":
			continue
		var r: Rect2 = p["r"]
		r.position += dentro.position
		if r.end.y > y_max + 0.5:
			r = Rect2(0, -99999, 0, 0)  # no cabe (pantalla muy baja): sin zona que tocar
		zonas.append({"r": r, "f": _elige.bind(d, int(p["i"]))})
		if _apretada(zonas.size() - 1):
			apretadas.append(int(p["i"]))
		filas_vistas += 1
	UI.creador_pinta(self, plan, h, dentro.position, k, d.sel if d.sel < n - 1 else -1, apretadas, dentro.position.y, y_max)
	var rc := Rect2(m, size.y - m - alto_cerrar, size.x - 2.0 * m, alto_cerrar - UI.SOMBRA * k)
	zonas.append({"r": rc, "f": func(): d.cerrado.emit(-1)})
	var ap := _apretada(kz + filas_vistas)
	UI.caja(self, Rect2(rc.position + Vector2(0, UI.SOMBRA * k * 0.75 if ap else 0.0), rc.size), UI.TARJETA.darkened(0.08) if ap else UI.TARJETA, -1.0, UI.SOMBRA * k * (0.25 if ap else 1.0), UI.BORDE * k)
	var tam := int(round(16 * k))
	UI.texto_t(self, Vector2(rc.position.x, rc.get_center().y - tam * 0.68 + (UI.SOMBRA * k * 0.75 if ap else 0.0)), str(d.opciones[n - 1]) if n > 0 else "Cerrar", tam, UI.T_TINTA, rc.size.x, HORIZONTAL_ALIGNMENT_CENTER, 900)

## Una sola letra para todos los botones de una lista: la mayor con la que cabe cada rótulo en una línea o,
## si tiene espacios, partido en dos (ver _boton_t, que lo parte si el botón es bastante alto). Nunca menos de 24.
func _tam_comun(d, n: int, ancho: float, tam: int) -> int:
	var t := tam
	for k in n:
		var o := str(d.opciones[k])
		var una := UI.cabe_t(o, tam, ancho, 24, 900)
		var dos := 0
		var corte := _corte(o)
		if corte > 0:
			var l1 := o.substr(0, corte)
			var l2 := o.substr(corte + 1)
			dos = UI.cabe_t(l1 if l1.length() > l2.length() else l2, tam, ancho, 24, 900)
		t = mini(t, maxi(una, dos))
	return t

## Espacio más cercano a la mitad de un rótulo (-1 si no tiene).
static func _corte(o: String) -> int:
	var corte := -1
	for j in o.length():
		if o[j] == " " and (corte < 0 or absi(j - o.length() / 2) < absi(corte - o.length() / 2)):
			corte = j
	return corte

## Texto por páginas enseñado como hoja de filas (mochila, misiones): la hoja sube, la página que se lee
## marca su fila y abajo va «Seguir» (o «Volver» en la última página).
func _pinta_hoja_t(d) -> void:
	var u := UI.u()
	var alto_boton := 50.0 * u + UI.SOMBRA * u
	var pie := alto_boton + 12.0 * u
	var necesita := UI.alto_hoja(d.extra["hoja"], size.x, pie)
	var arriba := minf(0.0, size.y - maxf(necesita, get_viewport_rect().size.y * 0.5))
	arriba = clampf(arriba, -position.y + 60.0, 0.0)
	_alcance_arriba = arriba
	UI.velo(self, Rect2(0, -position.y, size.x, position.y + arriba + RADIO_PANEL_PX * _u))
	UI.pinta_hoja(self, Rect2(0, arriba, size.x, size.y - arriba + 2.0), d.extra["hoja"], d.i, pie)
	var m := 18.0 * u
	var ultima: bool = d._ultima()
	_boton_t(Rect2(m, size.y - m - alto_boton, size.x - 2 * m, alto_boton), MIEL if ultima else HUESO, str(d.extra["hoja"].get("boton", "Volver")) if ultima else "Seguir", 40, func(): P.pulsar("aceptar"), [], false, "volver" if ultima else "seguir")

func _elige(d, k: int) -> void:
	d.sel = k
	d.cerrado.emit(k)

## Combate: «Luchar» grande arriba y el resto en una fila debajo.
func _pinta_acciones(d, zona: Rect2) -> void:
	var n: int = d.opciones.size()
	var alto_fila := clampf(zona.size.y * 0.3, 96.0, 170.0)
	var grande := Rect2(zona.position, Vector2(zona.size.x, zona.size.y - alto_fila - 12))
	_boton(grande, TEJA, str(d.opciones[0]), 56, _elige.bind(d, 0), str(d.extra.get("sub", "")))
	var colores := [MIEL, MIEL, ACEITUNA, PIZARRA]
	var resto := n - 1
	var ancho := (zona.size.x - 12.0 * (resto - 1)) / resto
	for k in range(1, n):
		var r := Rect2(zona.position.x + (k - 1) * (ancho + 12), grande.end.y + 12, ancho, alto_fila)
		var color: Color = PIZARRA if k == n - 1 else colores[min(k - 1, 3)]
		_boton(r, color, str(d.opciones[k]), 30, _elige.bind(d, k))

## Ataques: tarjetas de dos en dos con el color del tipo, y «Volver» ancho debajo.
func _pinta_ataques(d, zona: Rect2) -> void:
	var ids: Array = d.extra.get("ids", [])
	var alto_volver := clampf(zona.size.y * 0.2, 80.0, 120.0)
	var filas: int = max(1, int(ceil(ids.size() / 2.0)))
	var alto := minf((zona.size.y - alto_volver - 12.0 * filas) / filas, 230.0)
	var ancho := (zona.size.x - 12) / 2.0
	for k in ids.size():
		var a: Dictionary = Datos.ataques[ids[k]]
		var r := Rect2(zona.position.x + (k % 2) * (ancho + 12), zona.position.y + (k / 2) * (alto + 12), ancho, alto)
		var color := Color(str(Datos.tipos.get("colores", {}).get(a["tipo"], "a8b5b2")))
		_boton(r, color, str(a["nombre"]), 36, _elige.bind(d, k), "%s  ·  fuerza %s" % [Datos.nombre_tipo(a["tipo"]), str(a["potencia"])])
	_volver(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): d.cerrado.emit(-1))

## Cualquier otro menú: sus opciones como botones, en una o dos columnas.
func _pinta_opciones(d, zona: Rect2) -> void:
	var n: int = d.opciones.size()
	# «Cerrar» o «Atrás» al final sobran: ya está el botón de volver.
	if d.cancelable and n > 1 and str(d.opciones[n - 1]) in ["Cerrar", "Atrás", "Dejarlo así"]:
		n -= 1
	var hueco := zona.size.y
	var alto_volver := 0.0
	if d.cancelable:
		alto_volver = clampf(zona.size.y * 0.18, 76.0, 110.0)
		hueco -= alto_volver + 12
	var columnas := 1 if n <= 3 else (2 if n <= 6 else 3)  # los menús largos, en tres columnas para que los botones no queden bajos
	var filas := int(ceil(float(n) / columnas))
	var alto := minf((hueco - 12.0 * (filas - 1)) / filas, 150.0)
	var ancho := (zona.size.x - 12.0 * (columnas - 1)) / columnas
	for k in n:
		var r := Rect2(zona.position.x + (k % columnas) * (ancho + 12), zona.position.y + (k / columnas) * (alto + 12), ancho, alto)
		if columnas == 2 and k == n - 1 and n % 2 == 1:
			r.size.x = zona.size.x
		var tam_op := 32
		while tam_op > 18 and UI.ancho_texto(str(d.opciones[k]), tam_op) > r.size.x - 28.0:
			tam_op -= 2
		_boton(r, MIEL if d.paginas.is_empty() else HUESO, str(d.opciones[k]), tam_op, _elige.bind(d, k), "", k == d.sel)
	if d.cancelable:
		_volver(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): d.cerrado.emit(-1))

## Equipo: seis fichas de dos en dos con su barra de vida (tema común: tarjetas claras, la elegida en
## amarillo claro, la que no puede más en teja suave; huecos vacíos con borde gris).
func _pinta_equipo(p, zona: Rect2) -> void:
	var u := UI.u()
	var equipo: Array = Partida.datos["equipo"]
	var alto_volver := clampf(zona.size.y * 0.16, 72.0, 50.0 * u + UI.SOMBRA * u)
	var alto := minf((zona.size.y - alto_volver - 36.0) / 3.0, 190.0)
	var ancho := (zona.size.x - 12) / 2.0
	for k in 6:
		var r := Rect2(zona.position.x + (k % 2) * (ancho + 12), zona.position.y + (k / 2) * (alto + 12), ancho, alto)
		if k >= equipo.size():
			_hueco(Rect2(r.position, r.size - Vector2(0, UI.SOMBRA * u)))
			continue
		var ind: Dictionary = equipo[k]
		var caida: bool = int(ind["vida"]) <= 0
		var zk := zonas.size()
		zonas.append({"r": r, "f": func(): p.sel = k; p.cerrado.emit(k)})
		var s := UI.SOMBRA * u
		var hundido := HUNDIDO_PX * _u if _apretada(zk) else 0.0
		r = Rect2(r.position + Vector2(0, hundido), r.size - Vector2(0, s))
		var fondo: Color = Color("f3dcd2") if caida else (UI.ELEGIDA if k == p.sel else HUESO)
		UI.caja(self, r, fondo.darkened(OSCURO_PULSADO) if hundido > 0.0 else fondo, -2.0, s - hundido)
		var alto_c := r.size.y
		var esc := clampf((alto_c - 16) / 32.0, 1.5, 3.0)
		UI.alimana(self, Arte.alimana(ind["especie"]), r.position + Vector2(12, (alto_c - 32 * esc) / 2.0), esc)
		var x := r.position.x + 30 + 32 * esc
		var libre := r.end.x - x - 16
		var vida_txt: String = "Sin fuerzas" if caida else "%d / %d" % [ind["vida"], Alimana.vida_max(ind)]
		var nivel := "Nv %d" % ind["nivel"]
		if alto_c < 120.0:
			# Ficha baja: nombre y nivel arriba, barra y vida debajo, sin que nada se salga.
			var hueco_nombre := libre - UI.ancho_t(nivel, 20) - 10.0
			var tam := UI.cabe_t(Alimana.nombre(ind), 26, hueco_nombre, 16, 900)
			UI.texto_t(self, Vector2(x, r.position.y + 8), Alimana.nombre(ind), tam, TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			UI.texto_t(self, Vector2(x, r.position.y + 12), nivel, 20, UI.T_GRIS, libre, HORIZONTAL_ALIGNMENT_RIGHT)
			var ancho_vida := UI.ancho_t(vida_txt, 18) + 10.0
			UI.barra_t(self, Rect2(x, r.end.y - 30, libre - ancho_vida, 16), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto_t(self, Vector2(x, r.end.y - 34), vida_txt, 18, TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var tam := UI.cabe_t(Alimana.nombre(ind), 30, libre - UI.ancho_t(nivel, 22) - 12.0, 18, 900)
			UI.texto_t(self, Vector2(x, r.position.y + 12), Alimana.nombre(ind), tam, TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			UI.texto_t(self, Vector2(x, r.position.y + 16), nivel, 22, UI.T_GRIS, libre, HORIZONTAL_ALIGNMENT_RIGHT)
			UI.barra_t(self, Rect2(x, r.position.y + alto_c * 0.48, libre, 22), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto_t(self, Vector2(x, r.position.y + alto_c * 0.48 + 28), vida_txt, 22, TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
	_volver_t(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): p.cerrado.emit(-1))

# ---------------------------------------------------------------- caminando (maqueta v3)

## Centro y tamaños de las piezas del mapa, en coordenadas del panel.
func medidas_mundo() -> Dictionary:
	_medir()
	var w := size.x
	var h := get_viewport_rect().size.y
	var y0 := position.y
	var lado := w * CRUZ_TAM * _k
	var d_herr := w * HERR_TAM * _k
	var d_hablar := w * HABLAR_TAM * _k
	var borde := 6.0 * _u
	var hueco := 10.0 * _u
	var cruz := Vector2(w * CRUZ_X, maxf(h * CRUZ_Y - y0, lado / 2.0 + borde))
	var hablar_x := w * HABLAR_X
	var fila_y := maxf(h * FILA_Y - y0, cruz.y + lado / 2.0 + d_herr / 2.0 + hueco)
	var aviso_y := h * AVISO_Y - y0
	var puesta = Partida.datos.get("mandos")
	if typeof(puesta) == TYPE_DICTIONARY and size.y > 0.0:
		# «Colocar mandos»: la cruceta va donde cae el pulgar, acotada para que quepa entera y nada se pise.
		var q := Vector2(float(puesta.get("x", CRUZ_X)) * w, float(puesta.get("y", CRUZ_Y)) * h - y0)
		var sitio_hablar := d_hablar + 3.0 * borde  # lo que necesita «Hablar · Ver» al otro lado
		if q.x <= w / 2.0:
			cruz.x = clampf(q.x, lado / 2.0 + borde, maxf(lado / 2.0 + borde, w - sitio_hablar - lado / 2.0))
			hablar_x = maxf(w * HABLAR_X, cruz.x + lado / 2.0 + borde + d_hablar / 2.0)
		else:
			cruz.x = clampf(q.x, minf(w - lado / 2.0 - borde, sitio_hablar + lado / 2.0), w - lado / 2.0 - borde)
			hablar_x = minf(w * (1.0 - HABLAR_X), cruz.x - lado / 2.0 - borde - d_hablar / 2.0)
		# Arriba o abajo: la fila de herramientas y Menú se queda debajo de la cruceta o, si esta baja mucho, pasa encima.
		var rotulo := 44.0 * _k + SOMBRA_PX * _u  # el nombre de la herramienta, debajo de su botón
		var y_min := lado / 2.0 + borde
		var y_max := size.y - lado / 2.0 - borde
		var tope_a := size.y - borde - rotulo - d_herr - hueco - lado / 2.0  # lo más bajo con la fila debajo
		var base_b := borde + d_herr + rotulo + hueco + lado / 2.0           # lo más alto con la fila encima
		if base_b > y_max or q.y <= (tope_a + base_b) / 2.0:
			cruz.y = clampf(q.y, y_min, maxf(y_min, tope_a))
			fila_y = maxf(h * FILA_Y - y0, cruz.y + lado / 2.0 + d_herr / 2.0 + hueco)
		else:
			cruz.y = clampf(q.y, base_b, y_max)
			fila_y = borde + d_herr / 2.0
		aviso_y = size.y * 2.0  # con los mandos movidos, el aviso de abajo no se pinta
	return {
		"cruz": cruz, "lado": lado,
		"hablar": Vector2(hablar_x, cruz.y), "d_hablar": d_hablar,
		"herr1": Vector2(w * HERR1_X, fila_y), "herr2": Vector2(w * HERR2_X, fila_y), "d_herr": d_herr,
		"menu": Rect2(w / 2.0 - w * MENU_ANCHO * _k / 2.0, fila_y - w * MENU_ALTO * _k / 2.0, w * MENU_ANCHO * _k, w * MENU_ALTO * _k),
		"aviso_y": aviso_y,
	}

## «Colocar mandos»: el centro de la cruceta pasa a donde está el pulgar (se guarda en proporción de la pantalla).
func _colocar_en(p: Vector2) -> void:
	var w := size.x
	var h := get_viewport_rect().size.y
	if w <= 0.0 or h <= 0.0:
		return
	Partida.datos["mandos"] = {"x": p.x / w, "y": (p.y + position.y) / h}
	var m := medidas_mundo()  # se apunta ya acotada: lo guardado es lo que se ve
	Partida.datos["mandos"] = {"x": snappedf(m["cruz"].x / w, 0.001), "y": snappedf((m["cruz"].y + position.y) / h, 0.001)}
	queue_redraw()

## Abre «Colocar mandos» y espera a «Listo». Devuelve si la cruceta ha quedado movida de su sitio de serie.
func colocar_mandos() -> bool:
	colocando = true
	queue_redraw()
	await colocado
	colocando = false
	_dedo_coloca = -1
	Partida.guardar_solo()
	queue_redraw()
	return Partida.datos.has("mandos")

## Lo que se ve mientras se colocan: los mandos donde van a quedar (sin funcionar) y, encima del panel, la tarjeta
## con la instrucción, «Volver a como estaba» y «Listo».
func _pinta_colocar() -> void:
	_pinta_mundo()
	zonas.clear()
	var u := _u
	var alto := 250.0
	var r := Rect2(24, -alto - 24, size.x - 48, alto)
	_alcance_arriba = r.position.y - 10.0
	_caja(Rect2(r.position + Vector2(0, SOMBRA_PX * u), r.size), TINTA, RADIO_BOTON_PX * u, 0)
	_caja(r, FONDO, RADIO_BOTON_PX * u, 3, TINTA)
	UI.texto(self, Vector2(r.position.x, r.position.y + 22), "Pon el pulgar donde te resulte cómodo", 34, TINTA, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	UI.texto(self, Vector2(r.position.x, r.position.y + 70), "La cruceta se queda ahí.", 26, GRIS, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var by := r.position.y + 122.0
	var ancho := (r.size.x - 60.0) / 2.0
	_boton_id(Rect2(r.position.x + 20, by, ancho * 1.25, 100), HUESO, "Volver a como estaba", 28, func(): Partida.datos.erase("mandos"); queue_redraw(), "mandos_serie")
	_boton_id(Rect2(r.position.x + 40 + ancho * 1.25, by, ancho * 0.75, 100), ACEITUNA, "Listo", 34, func(): colocado.emit(), "mandos_listo")

func _boton_id(r: Rect2, color: Color, rotulo: String, tam: int, f: Callable, id: String) -> void:
	var k := zonas.size()
	zonas.append({"r": r, "f": f, "id": id})
	var cara := _relieve(Rect2(r.position, r.size + Vector2(0, SOMBRA_PX * _u)), color, RADIO_BOTON_PX * _u, _apretada(k))
	UI.texto(self, Vector2(cara.position.x, cara.get_center().y - tam * 0.62), rotulo, tam, HUESO if color == ACEITUNA else TINTA, cara.size.x, HORIZONTAL_ALIGNMENT_CENTER)

## Caminando: cruceta a la izquierda, «Hablar · Ver» a la derecha y, abajo, herramienta 1, Menú y herramienta 2.
func _pinta_mundo() -> void:
	var m := medidas_mundo()
	var u := _u
	var k := _k
	# Herramientas, Menú y Hablar se apuntan antes que la cruceta: tienen prioridad sobre su margen.
	var calzado := ""
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado" and Partida.cuantos(id) > 0:
			calzado = id
	if P.mundo.modos_de_ir().size() >= 2:
		# Un botón para cómo se va: despacio, al trote (zapatillas) o en bici (15-12).
		var modo: String = P.mundo.modo_de_ir()
		var puestas: bool = modo != "despacio"
		var rotulo: String = {"bici": "En bici", "trote": "Al trote"}.get(modo, "Despacio" if calzado != "" else "A pie")
		var icono_h := "iconos/bici" if modo == "bici" or calzado == "" else str(Datos.objetos[calzado].get("icono", ""))
		_herramienta("herr1", m["herr1"], m["d_herr"], MIEL if modo == "bici" else (TEJA if puestas else ACEITUNA), rotulo, icono_h, puestas, func(): P.mundo.alternar_calzado(), func(): P.mundo.elegir_calzado())
	else:
		_hueco_redondo(m["herr1"], m["d_herr"])
	var atajo := str(Partida.datos.get("atajo", ""))
	if atajo != "" and Datos.objetos.has(atajo) and Partida.cuantos(atajo) > 0:
		_herramienta("herr2", m["herr2"], m["d_herr"], PIZARRA, str(Datos.objetos[atajo]["nombre"]), str(Datos.objetos[atajo].get("icono", "")), false, func(): P.mundo.usar_atajo(), func(): P.mundo.elegir_atajo())
	else:
		_hueco_redondo(m["herr2"], m["d_herr"])
	# Menú: pastilla amarilla con tres rayas.
	var rm: Rect2 = m["menu"]
	var km := zonas.size()
	zonas.append({"r": rm.grow(MARGEN_BOTON), "f": func(): P.pulsar("menu"), "id": "menu"})
	var cara := _relieve(Rect2(rm.position, rm.size + Vector2(0, SOMBRA_PX * u)), MIEL, rm.size.y / 2.0, _apretada(km))
	var tam := int(round(36 * k))
	var w_txt := UI.ancho_texto("Menú", tam)
	var w_rayas := 30.0 * k
	var x := cara.get_center().x - (w_rayas + 14 * k + w_txt) / 2.0
	var cy := cara.get_center().y
	for f in [-1, 0, 1]:
		draw_rect(Rect2(x, cy + f * 10.0 * k - 2.5 * k, w_rayas, 5.0 * k), TINTA)
	UI.texto(self, Vector2(x + w_rayas + 14 * k, cy - tam * 0.62), "Menú", tam, TINTA)
	# Hablar · Ver: redondo, con su círculo de pulgar discontinuo.
	var ch: Vector2 = m["hablar"]
	var rh: float = m["d_hablar"] / 2.0
	_circulo_pulgar(ch, rh * 1.12)
	var kh := zonas.size()
	zonas.append({"r": Rect2(ch - Vector2(rh, rh), Vector2(rh, rh) * 2.0), "c": ch, "radio": rh, "f": func(): P.pulsar("aceptar"), "id": "hablar"})
	var caja_h := _relieve(Rect2(ch - Vector2(rh, rh), Vector2(rh * 2.0, rh * 2.0 + SOMBRA_PX * u)), HUESO, rh, _apretada(kh))
	var tam_h := int(round(38 * k))
	UI.texto(self, Vector2(caja_h.position.x, caja_h.get_center().y - tam_h * 1.08), "Hablar", tam_h, TINTA, caja_h.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	UI.texto(self, Vector2(caja_h.position.x, caja_h.get_center().y - tam_h * 0.02), "· Ver", tam_h, TINTA, caja_h.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	# Cruceta: cuenta todo su dibujo y un margen generoso alrededor (círculo de CRUZ_ALCANCE).
	_pinta_cruceta(m["cruz"], m["lado"])
	# Aviso de abajo, si cabe.
	var tam_a := int(round(22 * k))
	if m["aviso_y"] + tam_a < size.y - 4:
		UI.texto(self, Vector2(0, m["aviso_y"] - tam_a / 2.0), "Mantén pulsada una herramienta para cambiarla", tam_a, GRIS, size.x, HORIZONTAL_ALIGNMENT_CENTER)
	if P.mundo.bloqueado and not colocando:
		_caja(Rect2(0, 0, size.x, size.y + 40), Color(FONDO, 0.6), RADIO_PANEL_PX * u, 0)

func _pinta_cruceta(c: Vector2, lado: float) -> void:
	var u := _u
	_cruz_c = c
	_cruz_lado = lado
	_alcance_arriba = minf(_alcance_arriba, c.y - lado * CRUZ_ALCANCE)  # el círculo sensible sigue por encima del borde del panel
	zonas.append({"r": Rect2(c - Vector2.ONE * lado * CRUZ_ALCANCE, Vector2.ONE * lado * CRUZ_ALCANCE * 2.0), "c": c, "radio": lado * CRUZ_ALCANCE, "f": func(): pass, "cruceta": true, "id": "cruceta"})
	_circulo_pulgar(c, lado * 0.36)
	var b := lado * 0.38   # grueso de cada brazo
	var rad := RADIO_CRUZ_PX * u
	var borde := BORDE_PX * u
	var s := SOMBRA_PX * u
	# La sombra se queda en su sitio y la cruz se ladea hacia donde empuja el pulgar: poco al girar, del todo al andar.
	var base_h := Rect2(c - Vector2(lado, b) / 2.0, Vector2(lado, b))
	var base_v := Rect2(c - Vector2(b, lado) / 2.0, Vector2(b, lado))
	for r in [base_h, base_v]:
		_caja(Rect2(r.position + Vector2(0, s), r.size), TINTA, rad, 0)
	if _mantenida != "":
		c += Vector2.from_angle(deg_to_rad(ANGULO[_mantenida])) * lado * (LADEO_GIRO if _solo_gira else LADEO_ANDA)
	var barra_h := Rect2(c - Vector2(lado, b) / 2.0, Vector2(lado, b))
	var barra_v := Rect2(c - Vector2(b, lado) / 2.0, Vector2(b, lado))
	for r in [barra_h, barra_v]:
		_caja(r, TINTA, rad, 0)
	for r in [barra_h, barra_v]:
		_caja(r.grow(-borde), HUESO, maxf(0.0, rad - borde), 0)
	var flechas := {"arriba": Vector2(0, -1), "abajo": Vector2(0, 1), "izquierda": Vector2(-1, 0), "derecha": Vector2(1, 0)}
	for d in flechas:
		var v: Vector2 = flechas[d]
		var punta := c + v * (lado / 2.0 - borde)
		var centro_brazo := c + v * (b / 2.0 + (lado / 2.0 - b / 2.0) / 2.0)
		var hundido := Vector2.ZERO
		if _mantenida == d:
			# Brazo apretado: más oscuro y la flecha baja un poco.
			var largo := lado / 2.0 - borde - b / 2.0   # del borde del centro a la punta, por dentro
			var grueso := b - 2.0 * borde
			var r_brazo := Rect2(c.x - grueso / 2.0, c.y + (b / 2.0 if v.y > 0 else -b / 2.0 - largo), grueso, largo) if v.x == 0 else Rect2(c.x + (b / 2.0 if v.x > 0 else -b / 2.0 - largo), c.y - grueso / 2.0, largo, grueso)
			_caja(r_brazo, HUESO.darkened(OSCURO_PULSADO * (0.45 if _solo_gira else 1.0)), maxf(0.0, rad - borde), 0)
			hundido = Vector2(0, HUNDIDO_PX * u * (0.5 if _solo_gira else 1.0))
		var q := lado * 0.075
		var perp := Vector2(-v.y, v.x)
		var mm := centro_brazo + hundido
		draw_colored_polygon(PackedVector2Array([mm + v * q, mm - v * q * 0.8 + perp * q * 1.15, mm - v * q * 0.8 - perp * q * 1.15]), AZUL)

## Herramienta redonda con su dibujo y su nombre debajo. Tocar: usarla. Mantener: elegir otra.
func _herramienta(id: String, c: Vector2, diam: float, color: Color, nombre: String, icono: String, marcado: bool, f: Callable, largo: Callable) -> void:
	var r := diam / 2.0
	var k := zonas.size()
	zonas.append({"r": Rect2(c - Vector2(r, r), Vector2(r, r) * 2.0), "c": c, "radio": r, "f": f, "largo": largo, "id": id})
	var cara := _relieve(Rect2(c - Vector2(r, r), Vector2(diam, diam + SOMBRA_PX * _u)), color, r, _apretada(k))
	if marcado:
		_caja(cara.grow(-9.0 * _k), Color(0, 0, 0, 0), r, 3, HUESO)
	var tex: Texture2D = Arte.textura(icono) if icono != "" else null
	if tex != null:
		var esc := maxf(1.0, floorf(diam * 0.62 / maxf(tex.get_width(), tex.get_height())))
		UI.sprite(self, tex, cara.get_center() - tex.get_size() * esc / 2.0, esc)
	var tam := int(round(26 * _k))
	UI.texto(self, Vector2(c.x - 140, c.y + r + SOMBRA_PX * _u + 6), nombre, tam, TINTA, 280, HORIZONTAL_ALIGNMENT_CENTER)

func _hueco_redondo(c: Vector2, diam: float) -> void:
	_circulo_pulgar(c, diam / 2.0, GRIS)

## Círculo discontinuo donde cae el pulgar (como en la maqueta).
func _circulo_pulgar(c: Vector2, radio: float, color: Color = TEJA) -> void:
	draw_circle(c, radio, Color(color, 0.10))
	var n := 28
	for i in n:
		if i % 2 == 0:
			var a0 := TAU * i / n
			draw_arc(c, radio, a0, a0 + TAU / n, 4, Color(color, 0.75), 1.6 * _u, true)

func _hueco(r: Rect2) -> void:
	UI.caja(self, r, FONDO.darkened(0.04), -2.0, 0.0, UI.BORDE * UI.u() * 0.7, Color("d9d9d2"))
