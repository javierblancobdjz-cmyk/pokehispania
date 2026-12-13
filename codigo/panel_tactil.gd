extends Control
## Panel táctil: en un móvil en vertical ocupa la franja de debajo del juego y convierte
## cada menú en botones grandes que se tocan con el dedo (acciones de combate, ataques,
## equipo, opciones de cualquier menú y «seguir» en los textos).
## No guarda estado: en cada cuadro mira qué hay arriba de la pila de Principal y lo pinta.

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")

const FONDO := Color("efefea")
const MARCO := Color("8a8a9c")
const TEJA := Color("b8432f")
const ACEITUNA := Color("7d8f3a")
const PIZARRA := Color("3f6f8f")
const MIEL := Color("d9a441")

var P                      ## Principal
var zonas: Array = []      ## [{r: Rect2, f: Callable}] de lo último pintado
var _huella := ""          ## para repintar solo cuando cambia lo que se ve
var _pulsada := -1
var _mantenida := ""       ## flecha que se está apretando (se anda mientras dure)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP

func _process(_d: float) -> void:
	if not visible:
		return
	var h := _calcular_huella()
	if h != _huella:
		_huella = h
		_pulsada = -1
		queue_redraw()

func _arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func _calcular_huella() -> String:
	var t = _arriba()
	if t == null:
		return "mundo:%s:%s:%s:%s:%s" % [P.mundo.visible, P.mundo.bloqueado, Partida.datos.get("corriendo", false), Partida.datos.get("atajo", ""), _mantenida]
	var h := str(t.get_instance_id())
	if t is Dialogo:
		h += ":%d:%d" % [t.i, t.sel]
	elif t is PantallaEquipo:
		h += ":%d" % t.sel
		for ind in Partida.datos["equipo"]:
			h += ":%s%d" % [ind["especie"], ind["vida"]]
	return h

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var k := _zona_en(ev.position)
		if ev.pressed:
			_pulsada = k
			if k >= 0 and zonas[k].has("mantener"):
				_mantener(str(zonas[k]["mantener"]))
		else:
			var era := _pulsada
			_pulsada = -1
			_mantener("")
			if k >= 0 and k == era and not zonas[k].has("mantener"):
				zonas[k]["f"].call()
		queue_redraw()
		accept_event()
	elif ev is InputEventMouseMotion and _mantenida != "":
		# Deslizar el dedo de una flecha a otra cambia de dirección sin levantar.
		var k := _zona_en(ev.position)
		if k >= 0 and zonas[k].has("mantener") and str(zonas[k]["mantener"]) != _mantenida:
			_pulsada = k
			_mantener(str(zonas[k]["mantener"]))
			queue_redraw()

func _mantener(accion: String) -> void:
	if _mantenida != "":
		Input.action_release(_mantenida)
	_mantenida = accion
	if accion != "":
		Input.action_press(accion)

func _notification(que: int) -> void:
	if que == NOTIFICATION_VISIBILITY_CHANGED or que == NOTIFICATION_WM_WINDOW_FOCUS_OUT or que == NOTIFICATION_MOUSE_EXIT:
		if _mantenida != "" and (que != NOTIFICATION_MOUSE_EXIT or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			_mantener("")

func _zona_en(p: Vector2) -> int:
	for k in zonas.size():
		if zonas[k]["r"].has_point(p):
			return k
	return -1

## Para pruebas: toca el botón k-ésimo como lo haría un dedo.
func tocar(k: int) -> bool:
	if k < 0 or k >= zonas.size():
		return false
	zonas[k]["f"].call()
	return true

# ---------------------------------------------------------------- pintar

func _caja(r: Rect2, fondo: Color, radio: int = 18, borde: int = 5, color_borde: Color = UI.TINTA) -> void:
	var c := StyleBoxFlat.new()
	c.bg_color = fondo
	c.border_color = color_borde
	c.set_border_width_all(borde)
	c.set_corner_radius_all(radio)
	c.anti_aliasing = true
	draw_style_box(c, r)

## Botón redondeado con su sombra. icono: dibujo de arte/ a la izquierda del rótulo.
func _boton(r: Rect2, color: Color, titulo: String, tam: int, f: Callable, sub: String = "", marcado: bool = false, icono: String = "") -> void:
	var k := zonas.size()
	zonas.append({"r": r, "f": f})
	var apretado := k == _pulsada
	var cara := Rect2(r.position + Vector2(0, 6 if apretado else 0), r.size - Vector2(0, 8))
	_caja(Rect2(r.position + Vector2(0, 8), r.size - Vector2(0, 8)), color.darkened(0.35))
	_caja(cara, color.darkened(0.12) if apretado else color)
	if marcado:
		_caja(cara.grow(-9), Color(0, 0, 0, 0), 10, 3, UI.PAPEL)
	var claro := color.get_luminance() < 0.55
	var tinta := UI.PAPEL if claro else UI.TINTA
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

func _draw() -> void:
	zonas.clear()
	var w := size.x
	var h := size.y
	draw_rect(Rect2(0, 0, w, h), UI.TINTA)
	_caja(Rect2(4, 4, w - 8, h - 8), FONDO, 34, 6, MARCO)
	var zona := Rect2(44, 30, w - 88, h - 60)
	var t = _arriba()
	if t == null:
		if P.mundo.visible:
			_pinta_mundo(zona)
		return
	if t is Dialogo:
		if t.auto:
			return  # texto que pasa solo: no hay nada que tocar
		if not t.opciones.is_empty() and t._ultima():
			match str(t.extra.get("estilo", "")):
				"acciones": _pinta_acciones(t, zona)
				"ataques": _pinta_ataques(t, zona)
				_: _pinta_opciones(t, zona)
		else:
			_boton(zona, UI.PAPEL, "Seguir<sigue>", 40, func(): P.pulsar("aceptar"))
	elif t is PantallaEquipo:
		_pinta_equipo(t, zona)
	elif t.has_method("saltar_entrada"):
		# Combate sin texto abierto: es la entrada, que se puede saltar.
		if t.intro != "":
			_boton(zona, UI.PAPEL, "Saltar<sigue>", 40, func(): t.saltar_entrada())
	elif t.has_method("entrada"):
		# Pantallas sin botones propios todavía (título, Cuaderno, nombre): aceptar y volver.
		var mitad := (zona.size.x - 12) / 2.0
		var alto := minf(170.0, (zona.size.y - 24) / 3.0)
		_boton(Rect2(zona.position, Vector2(zona.size.x, alto)), UI.PAPEL, "<arriba>", 44, func(): P.pulsar("arriba"))
		_boton(Rect2(zona.position + Vector2(0, alto + 12), Vector2(zona.size.x, alto)), UI.PAPEL, "<abajo>", 44, func(): P.pulsar("abajo"))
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
		_boton(r, MIEL if d.paginas.is_empty() else UI.PAPEL, str(d.opciones[k]), tam_op, _elige.bind(d, k), "", k == d.sel)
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
		var fondo: Color = TEJA.lightened(0.25) if caida else ACEITUNA.lightened(0.35)
		if zk == _pulsada:
			fondo = fondo.darkened(0.2)
		_caja(r, fondo)
		if k == p.sel:
			_caja(r.grow(-9), Color(0, 0, 0, 0), 10, 3, UI.PAPEL)
		var esc := clampf((alto - 16) / 32.0, 1.5, 3.0)
		UI.alimana(self, Arte.alimana(ind["especie"]), r.position + Vector2(12, (alto - 32 * esc) / 2.0), esc)
		var x := r.position.x + 20 + 32 * esc
		var libre := r.end.x - x - 14
		var vida_txt: String = "Sin fuerzas" if caida else "%d / %d" % [ind["vida"], Alimana.vida_max(ind)]
		if alto < 120.0:
			# Ficha baja: nombre y nivel arriba, barra y vida debajo, sin que nada se salga.
			var nivel := "Nv %d" % ind["nivel"]
			var hueco_nombre := libre - UI.ancho_texto(nivel, 20) - 10.0
			var tam := 26
			while tam > 16 and UI.ancho_texto(Alimana.nombre(ind), tam) > hueco_nombre:
				tam -= 2
			UI.texto(self, Vector2(x, r.position.y + 8), Alimana.nombre(ind), tam)
			UI.texto(self, Vector2(x, r.position.y + 12), nivel, 20, UI.TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
			var ancho_vida := UI.ancho_texto(vida_txt, 18) + 10.0
			UI.barra(self, Rect2(x, r.end.y - 30, libre - ancho_vida, 16), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto(self, Vector2(x, r.end.y - 34), vida_txt, 18, UI.TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			var tam := 28
			while tam > 18 and UI.ancho_texto(Alimana.nombre(ind), tam) > libre:
				tam -= 2
			UI.texto(self, Vector2(x, r.position.y + 12), Alimana.nombre(ind), tam)
			UI.barra(self, Rect2(x, r.position.y + alto * 0.46, libre, 20), float(ind["vida"]) / Alimana.vida_max(ind))
			UI.texto(self, Vector2(x, r.position.y + alto * 0.46 + 26), "Nv %d" % ind["nivel"], 22)
			UI.texto(self, Vector2(x, r.position.y + alto * 0.46 + 26), vida_txt, 22, UI.TINTA, libre, HORIZONTAL_ALIGNMENT_RIGHT)
	_volver(Rect2(zona.position.x, zona.end.y - alto_volver, zona.size.x, alto_volver), func(): p.cerrado.emit(-1))

## Caminando: cruceta de una pieza a la izquierda y, a la derecha, zapatillas, objeto a mano y hablar.
## El menú va en un botón sobre el mapa (Principal.boton_menu).
func _pinta_mundo(zona: Rect2) -> void:
	var lado := minf(zona.size.y, zona.size.x * 0.46)
	var c := zona.position + Vector2(lado / 2.0, zona.size.y / 2.0)
	var b := lado / 3.0
	var flechas := {"arriba": Vector2(0, -1), "abajo": Vector2(0, 1), "izquierda": Vector2(-1, 0), "derecha": Vector2(1, 0)}
	var barra_h := Rect2(c - Vector2(lado, b) / 2.0, Vector2(lado, b))
	var barra_v := Rect2(c - Vector2(b, lado) / 2.0, Vector2(b, lado))
	for sombra in [true, false]:
		var desplazo := Vector2(0, 8) if sombra else Vector2.ZERO
		var color: Color = MARCO if sombra else UI.TINTA
		_caja(Rect2(barra_h.position + desplazo, barra_h.size), color, 22, 0)
		_caja(Rect2(barra_v.position + desplazo, barra_v.size), color, 22, 0)
	_caja(barra_h.grow(-6), UI.PAPEL, 16, 0)
	_caja(barra_v.grow(-6), UI.PAPEL, 16, 0)
	for d in flechas:
		var v: Vector2 = flechas[d]
		var r := Rect2(c + v * b - Vector2(b, b) / 2.0, Vector2(b, b))
		var k := zonas.size()
		zonas.append({"r": r, "f": func(): pass, "mantener": d})
		if k == _pulsada or _mantenida == d:
			_caja(r.grow(-8), UI.PAPEL.darkened(0.2), 14, 0)
		var m := r.get_center()
		var q := b * 0.2
		var perp := Vector2(-v.y, v.x)
		draw_colored_polygon(PackedVector2Array([m + v * q, m - v * q * 0.8 + perp * q, m - v * q * 0.8 - perp * q]), Color("3d4a6a"))
	draw_line(Vector2(zona.position.x + lado + 22, zona.position.y + 10), Vector2(zona.position.x + lado + 22, zona.end.y - 10), Color("3f5a4c", 0.5), 3.0)
	# Columna derecha
	var x := zona.position.x + lado + 44
	var ancho := zona.end.x - x
	var alto := (zona.size.y - 32) / 3.0
	var con_sub: bool = alto >= 190.0  # en el panel compacto, una sola línea por botón
	var y := zona.position.y
	var calzado := ""
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado" and Partida.cuantos(id) > 0:
			calzado = id
	if calzado != "":
		var puestas: bool = bool(Partida.datos.get("corriendo", false))
		var w_c := minf(100.0, ancho * 0.24)
		var color_c: Color = TEJA if puestas else ACEITUNA
		_boton(Rect2(x, y, ancho - w_c - 8, alto), color_c, str(Datos.objetos[calzado]["nombre"]), 30, func(): P.mundo.alternar_calzado(), ("puestas · al trote" if puestas else "quitadas · al paso") if con_sub else "", puestas, str(Datos.objetos[calzado].get("icono", "")))
		_boton(Rect2(x + ancho - w_c, y, w_c, alto), color_c.lightened(0.15), "<abajo>", 30, func(): P.mundo.elegir_calzado())
	else:
		_hueco(Rect2(x, y, ancho, alto))
	y += alto + 16
	var atajo := str(Partida.datos.get("atajo", ""))
	if atajo != "" and Datos.objetos.has(atajo) and Partida.cuantos(atajo) > 0:
		var w_cambio := minf(100.0, ancho * 0.24)
		_boton(Rect2(x, y, ancho - w_cambio - 8, alto), PIZARRA, str(Datos.objetos[atajo]["nombre"]), 30, func(): P.mundo.usar_atajo(), "", false, str(Datos.objetos[atajo].get("icono", "")))
		_boton(Rect2(x + ancho - w_cambio, y, w_cambio, alto), PIZARRA.lightened(0.15), "<abajo>", 30, func(): P.mundo.elegir_atajo())
	else:
		_hueco(Rect2(x, y, ancho, alto))
	y += alto + 16
	_boton(Rect2(x, y, ancho, alto), UI.PAPEL, "Hablar · Ver", 34, func(): P.pulsar("aceptar"))
	if P.mundo.bloqueado:
		_caja(Rect2(4, 4, size.x - 8, size.y - 8), Color(FONDO, 0.6), 26, 0)

func _hueco(r: Rect2) -> void:
	_caja(r, FONDO.darkened(0.12), 18, 4, MARCO)
