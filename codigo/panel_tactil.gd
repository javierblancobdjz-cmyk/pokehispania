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
# Colores de la maqueta v3 (luego pasarán a un tema común en ui.gd). Minimalista, sin degradados.
const FONDO := Color("efefea")      ## fondo claro del panel
const HUESO := Color("f8f7ef")      ## cara de los botones claros (cruceta, Hablar, Seguir)
const TINTA := Color("2a2a2a")      ## bordes, sombra plana y letras
const MIEL := Color("f2e08a")       ## Menú y opciones de los menús
const ACEITUNA := Color("8a9a45")
const PIZARRA := Color("4a6f8c")
const TEJA := Color("b4583a")
const AZUL := Color("3f5f8f")       ## flechas de la cruceta
const GRIS := Color("8b8b84")       ## letras secundarias y huecos
const MARCO := GRIS

# Medidas en proporción de la pantalla del móvil en vertical (W = ancho, H = alto).
const ALTO_MAPA := 0.58             ## el panel empieza al 58 % del alto; el mapa queda encima
const CRUZ_X := 0.32                ## centro de la cruceta (x en W, y en H)
const CRUZ_Y := 0.695
const CRUZ_TAM := 0.38              ## lado de la cruceta, en W
const HABLAR_X := 0.77              ## centro de «Hablar · Ver» (a la altura de la cruceta)
const HABLAR_TAM := 0.23            ## diámetro, en W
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
const CRUZ_ALCANCE := 0.75          ## radio de la zona sensible, en lados de cruceta (0,5 = solo el dibujo)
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
var _cruz_c := Vector2.ZERO
var _cruz_lado := 0.0
var _u := 1.0              ## unidades por píxel de la maqueta
var _k := 1.0              ## encogido de los botones en pantallas bajas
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
		return "mundo:%s:%s:%s:%s" % [P.mundo.visible, P.mundo.bloqueado, Partida.datos.get("corriendo", false), Partida.datos.get("atajo", "")]
	var h := str(t.get_instance_id())
	if t is Dialogo:
		h += ":%d:%d" % [t.i, t.sel]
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
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return false
	if _dedos.has(idx) or idx == _dedo_cruceta:
		dedo_suelta(idx, p)  # un toque que no se soltó (no debería pasar): se da por soltado
	var k := _zona_en(p)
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
	if idx == _dedo_cruceta:
		_dedo_cruceta = -1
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
	_mantener("")
	queue_redraw()

## Dirección de la cruceta según el ángulo del dedo desde su centro.
func _apuntar(p: Vector2) -> void:
	var nueva := direccion_de(p - _cruz_c, _mantenida, _cruz_lado)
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
	_medir()
	var w := size.x
	var h := size.y
	var t = _arriba()
	var radio := RADIO_PANEL_PX * _u
	if t == null and P.mundo.visible:
		# Caminando: el mapa se ve detrás de las esquinas redondeadas de arriba.
		_caja(Rect2(0, 0, w, h + radio), FONDO, radio, 0)
		_pinta_mundo()
		return
	draw_rect(Rect2(0, 0, w, h), UI.TINTA)
	_caja(Rect2(0, 0, w, h + radio), FONDO, radio, 0)
	# Los botones de menús y combate, en una franja de alto razonable centrada en el panel.
	var alto_zona := minf(h - 60.0, ALTO_ZONA_MAX)
	var zona := Rect2(44, 30 + (h - 60.0 - alto_zona) / 2.0, w - 88, alto_zona)
	if t == null or t.get("panel_quieto") == true:
		return  # nada abierto, o una pantalla que para el juego y no quiere botones aquí («Esto está mal»)
	if t is Dialogo:
		if t.auto:
			return  # texto que pasa solo: no hay nada que tocar
		if not t.opciones.is_empty() and t._ultima():
			match str(t.extra.get("estilo", "")):
				"acciones": _pinta_acciones(t, zona)
				"ataques": _pinta_ataques(t, zona)
				_: _pinta_opciones(t, zona)
		else:
			_boton(zona, HUESO, "Seguir<sigue>", 40, func(): P.pulsar("aceptar"))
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
		_boton(Rect2(zona.position, Vector2(zona.size.x, alto)), HUESO, "<arriba>", 44, func(): P.pulsar("arriba"))
		_boton(Rect2(zona.position + Vector2(0, alto + 12), Vector2(zona.size.x, alto)), HUESO, "<abajo>", 44, func(): P.pulsar("abajo"))
		_volver(Rect2(zona.position + Vector2(0, 2 * alto + 24), Vector2(mitad, alto)), func(): P.pulsar("cancelar"))
		_boton(Rect2(zona.position + Vector2(mitad + 12, 2 * alto + 24), Vector2(mitad, alto)), ACEITUNA, "Aceptar", 36, func(): P.pulsar("aceptar"))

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

## Equipo: seis fichas de dos en dos con su barra de vida.
func _pinta_equipo(p, zona: Rect2) -> void:
	var equipo: Array = Partida.datos["equipo"]
	var alto_volver := clampf(zona.size.y * 0.16, 72.0, 104.0)
	var alto := minf((zona.size.y - alto_volver - 36.0) / 3.0, 190.0)
	var ancho := (zona.size.x - 12) / 2.0
	for k in 6:
		var r := Rect2(zona.position.x + (k % 2) * (ancho + 12), zona.position.y + (k / 2) * (alto + 12), ancho, alto)
		if k >= equipo.size():
			_hueco(r)
			continue
		var ind: Dictionary = equipo[k]
		var caida: bool = int(ind["vida"]) <= 0
		var zk := zonas.size()
		zonas.append({"r": r, "f": func(): p.sel = k; p.cerrado.emit(k)})
		var fondo: Color = TEJA.lightened(0.35) if caida else ACEITUNA.lightened(0.45)
		r = _relieve(r, fondo, RADIO_BOTON_PX * _u, _apretada(zk))
		if k == p.sel:
			_caja(r.grow(-11), Color(0, 0, 0, 0), 10, 3, TINTA)
		var alto_c := r.size.y
		var esc := clampf((alto_c - 16) / 32.0, 1.5, 3.0)
		UI.alimana(self, Arte.alimana(ind["especie"]), r.position + Vector2(12, (alto_c - 32 * esc) / 2.0), esc)
		var x := r.position.x + 30 + 32 * esc
		var libre := r.end.x - x - 14
		var vida_txt: String = "Sin fuerzas" if caida else "%d / %d" % [ind["vida"], Alimana.vida_max(ind)]
		if alto_c < 120.0:
			# Ficha baja: nombre y nivel arriba, barra y vida debajo, sin que nada se salga.
			var nivel := "Nv %d" % ind["nivel"]
			var hueco_nombre := libre - UI.ancho_texto(nivel, 20) - 10.0
			var tam := 26
			while tam > 16 and UI.ancho_texto(Alimana.nombre(ind), tam) > hueco_nombre:
				tam -= 2
			UI.texto(self, Vector2(x, r.position.y + 8), Alimana.nombre(ind), tam, TINTA)
			UI.texto(self, Vector2(x, r.position.y + 12), nivel, 20, TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
			var ancho_vida := UI.ancho_texto(vida_txt, 18) + 10.0
			UI.barra(self, Rect2(x, r.end.y - 30, libre - ancho_vida, 16), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto(self, Vector2(x, r.end.y - 34), vida_txt, 18, TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var tam := 28
			while tam > 18 and UI.ancho_texto(Alimana.nombre(ind), tam) > libre:
				tam -= 2
			UI.texto(self, Vector2(x, r.position.y + 12), Alimana.nombre(ind), tam, TINTA)
			UI.barra(self, Rect2(x, r.position.y + alto_c * 0.46, libre, 20), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto(self, Vector2(x, r.position.y + alto_c * 0.46 + 26), "Nv %d" % ind["nivel"], 22, TINTA)
			UI.texto(self, Vector2(x, r.position.y + alto_c * 0.46 + 26), vida_txt, 22, TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
	_volver(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): p.cerrado.emit(-1))

# ---------------------------------------------------------------- caminando (maqueta v3)

## Centro y tamaños de las piezas del mapa, en coordenadas del panel.
func medidas_mundo() -> Dictionary:
	_medir()
	var w := size.x
	var h := get_viewport_rect().size.y
	var y0 := position.y
	var lado := w * CRUZ_TAM * _k
	var cruz := Vector2(w * CRUZ_X, maxf(h * CRUZ_Y - y0, lado / 2.0 + 16.0 * _u))
	var d_herr := w * HERR_TAM * _k
	var fila_y := maxf(h * FILA_Y - y0, cruz.y + lado / 2.0 + d_herr / 2.0 + 10.0 * _u)
	return {
		"cruz": cruz, "lado": lado,
		"hablar": Vector2(w * HABLAR_X, cruz.y), "d_hablar": w * HABLAR_TAM * _k,
		"herr1": Vector2(w * HERR1_X, fila_y), "herr2": Vector2(w * HERR2_X, fila_y), "d_herr": d_herr,
		"menu": Rect2(w / 2.0 - w * MENU_ANCHO * _k / 2.0, fila_y - w * MENU_ALTO * _k / 2.0, w * MENU_ANCHO * _k, w * MENU_ALTO * _k),
		"aviso_y": h * AVISO_Y - y0,
	}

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
	if calzado != "":
		var puestas: bool = bool(Partida.datos.get("corriendo", false))
		_herramienta("herr1", m["herr1"], m["d_herr"], TEJA if puestas else ACEITUNA, str(Datos.objetos[calzado]["nombre"]), str(Datos.objetos[calzado].get("icono", "")), puestas, func(): P.mundo.alternar_calzado(), func(): P.mundo.elegir_calzado())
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
	if P.mundo.bloqueado:
		_caja(Rect2(0, 0, size.x, size.y + 40), Color(FONDO, 0.6), RADIO_PANEL_PX * u, 0)

func _pinta_cruceta(c: Vector2, lado: float) -> void:
	var u := _u
	_cruz_c = c
	_cruz_lado = lado
	zonas.append({"r": Rect2(c - Vector2.ONE * lado * CRUZ_ALCANCE, Vector2.ONE * lado * CRUZ_ALCANCE * 2.0), "c": c, "radio": lado * CRUZ_ALCANCE, "f": func(): pass, "cruceta": true, "id": "cruceta"})
	_circulo_pulgar(c, lado * 0.36)
	var b := lado * 0.38   # grueso de cada brazo
	var rad := RADIO_CRUZ_PX * u
	var borde := BORDE_PX * u
	var s := SOMBRA_PX * u
	var barra_h := Rect2(c - Vector2(lado, b) / 2.0, Vector2(lado, b))
	var barra_v := Rect2(c - Vector2(b, lado) / 2.0, Vector2(b, lado))
	for r in [barra_h, barra_v]:
		_caja(Rect2(r.position + Vector2(0, s), r.size), TINTA, rad, 0)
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
			_caja(r_brazo, HUESO.darkened(OSCURO_PULSADO), maxf(0.0, rad - borde), 0)
			hundido = Vector2(0, HUNDIDO_PX * u)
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
	_caja(r, FONDO.darkened(0.08), 14, 3, MARCO)
