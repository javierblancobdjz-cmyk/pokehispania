extends Control
## MENÚ > MISIONES (D-POKEHISPANIA-MISIONES-CLARAS, 15-12-2026): Historia, Recados y Cumplidas. Cada misión en su tarjeta:
## qué hay que hacer (entero, en letra que se lee), dónde, cuántas llevas y el premio. Los datos, de codigo/diario.gd.
## Con el dedo: arrastrar para bajar y tocar una pestaña. Con teclado: izquierda y derecha cambian de pestaña, arriba y
## abajo pasan de tarjeta, y Z, Intro, X o Esc cierran.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Diario = preload("res://codigo/diario.gd")
const CEN := HORIZONTAL_ALIGNMENT_CENTER
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const CREMA := Color("f3f0e4")
const CARA := Color("fdf9f0")
const ELEGIDA := Color("fff6dc")
const AMARILLO := Color("f5dd83")
const VERDE := Color("cfe3b8")
const OLIVA := Color("8a9a45")
const PESTANAS := ["Historia", "Recados", "Cumplidas"]
const VACIO := [
	"Ahora no tienes ninguna misión de la historia en marcha. Habla con la gente: quien tiene algo que pedirte lleva un aviso amarillo sobre la cabeza.",
	"Nadie te ha pedido nada todavía. Habla con la gente de los pueblos, que siempre hay quien necesita una mano.",
	"Aún no has cumplido ninguna. Todo se andará, criatura."]
const T_TIT := 16.5
const T_QUE := 14.5
const T_DATO := 13.0
const M := 16.0

var sobre_el_mapa := true
var P
var capa: CanvasLayer
var datos := {}
var pest := 0
var sel := 0
var corre := 0.0           ## cuánto se ha bajado la lista
var S := 1.0
var W := 372.0
var H := 720.0
var hoja_r := Rect2()
var lista_r := Rect2()     ## la ventana por donde se ve la lista
var volver_r := Rect2()
var con_teclas := false
var _tarjetas: Array = []  ## [{"f": ficha, "y", "h"}] de la pestaña que se ve
var _alto := 0.0
var _baja = null
var _ultimo := Vector2.ZERO
var _arrastra := false
var _hecho := false
var _lienzo: Control       ## la lista, recortada a su ventana

static func abrir(P_) -> Control:
	var h: Control = (load("res://codigo/hoja_misiones.gd") as GDScript).new()
	h.P = P_
	h.datos = Diario.todo()
	h.con_teclas = P_.tactil == null
	if h.datos["marcha"][0].is_empty() and not h.datos["marcha"][1].is_empty():
		h.pest = 1
	h.capa = CanvasLayer.new()
	h.capa.layer = 19
	P_.add_child(h.capa)
	h.capa.add_child(h)
	P_.pila.append(h)
	P_.mundo.queue_redraw()
	return h

func quitar() -> void:
	P.pila.erase(self)
	P.mundo.queue_redraw()
	capa.queue_free()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_lienzo = Control.new()
	_lienzo.clip_contents = true
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_pinta_lista)
	add_child(_lienzo)
	_medir()

func _process(_dt: float) -> void:
	if size != get_viewport_rect().size:
		_medir()

func ancha() -> bool:
	return size.x > size.y * 1.1

func _medir() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	var an := 620.0 if ancha() else 372.0
	S = minf(size.x / an, size.y / (400.0 if ancha() else 560.0))
	if ancha():
		S = minf(S, 1.6)
	W = size.x / S
	H = size.y / S
	_componer()

## Mide las tarjetas de la pestaña y coloca la hoja: tan alta como haga falta, sin pasar de casi toda la pantalla.
func _componer() -> void:
	var an := minf(W, 620.0 if ancha() else 372.0)
	var w := an - 2.0 * M
	_tarjetas = []
	_alto = 0.0
	if pest == 2:
		for c in datos["hechas"]:
			_tarjetas.append({"c": c, "y": _alto, "h": 30.0})
			_alto += 30.0
	else:
		for f in datos["marcha"][pest]:
			var h := _alto_tarjeta(f, w)
			_tarjetas.append({"f": f, "y": _alto, "h": h})
			_alto += h + 14.0
		_alto = maxf(0.0, _alto - 14.0)
	if _tarjetas.is_empty():
		_alto = _parrafo_alto(VACIO[pest], w - 20.0, T_QUE) + 30.0
	var arriba := 26.0 + 34.0 + 12.0 + _alto_toca() + 34.0 + 14.0
	var abajo := 12.0 + 50.0 + 16.0
	var alto := clampf(arriba + _alto + abajo, H * 0.66 if not ancha() else 300.0, H * (0.93 if not ancha() else 0.96))
	hoja_r = Rect2((W - an) / 2.0, H - alto, an, alto)
	lista_r = Rect2(hoja_r.position.x + M - 3.0, hoja_r.position.y + arriba - 3.0, w + 6.0, alto - arriba - abajo + 3.0)
	volver_r = Rect2(hoja_r.position.x + M, hoja_r.end.y - 16.0 - 50.0, w, 50.0)
	sel = clampi(sel, 0, maxi(0, _tarjetas.size() - 1))
	_poner_corre(corre)

func tope() -> float:
	return maxf(0.0, _alto + 6.0 - lista_r.size.y)

func _poner_corre(v: float) -> void:
	corre = clampf(v, 0.0, tope())
	if _lienzo != null:
		_lienzo.position = lista_r.position * S
		_lienzo.size = lista_r.size * S
		_lienzo.queue_redraw()
	queue_redraw()

func _rect_pest(i: int) -> Rect2:
	var w := (hoja_r.size.x - 2.0 * M - 16.0) / 3.0
	return Rect2(hoja_r.position.x + M + i * (w + 8.0), hoja_r.position.y + 72.0 + _alto_toca(), w, 34.0)

func ver_pestana(i: int) -> void:
	pest = clampi(i, 0, 2)
	sel = 0
	corre = 0.0
	_componer()

# ---------------------------------------------------------------- manejo

func _acabar() -> void:
	if not _hecho:
		_hecho = true
		cerrado.emit(-1)

func entrada(a: String) -> void:
	con_teclas = true
	match a:
		"izquierda", "derecha":
			ver_pestana(posmod(pest + (1 if a == "derecha" else -1), 3))
		"arriba", "abajo":
			if pest == 2 or _tarjetas.is_empty():
				_poner_corre(corre + (60.0 if a == "abajo" else -60.0))
				return
			var t: Dictionary = _tarjetas[sel]
			# Una tarjeta más alta que la ventana: primero se acaba de leer.
			if a == "abajo" and t["y"] + t["h"] > corre + lista_r.size.y:
				_poner_corre(minf(corre + 70.0, t["y"] + t["h"] + 6.0 - lista_r.size.y))
				return
			sel = clampi(sel + (1 if a == "abajo" else -1), 0, _tarjetas.size() - 1)
			t = _tarjetas[sel]
			if t["y"] < corre:
				_poner_corre(t["y"])
			elif t["y"] + t["h"] > corre + lista_r.size.y:
				_poner_corre(minf(t["y"], t["y"] + t["h"] + 6.0 - lista_r.size.y))
			_poner_corre(corre)
		"aceptar", "cancelar", "menu":
			_acabar()

func _input(ev: InputEvent) -> void:
	if not P.pila.is_empty() and P.pila.back() != self:
		return
	if ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
		_poner_corre(corre + (36.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -36.0))
	elif ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT):
		var p := _punto(ev.position)
		if ev.pressed:
			dedo_baja(p)
		else:
			dedo_sube(p)
	elif ev is InputEventScreenDrag or (ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION):
		dedo_mueve(_punto(ev.position))
	elif not (ev is InputEventMouse):
		return
	get_viewport().set_input_as_handled()

func _punto(p: Vector2) -> Vector2:
	return (get_global_transform_with_canvas().affine_inverse() * p) / S

func dedo_baja(p: Vector2) -> void:
	_baja = p
	_ultimo = p
	_arrastra = false
	con_teclas = false
	queue_redraw()

func dedo_mueve(p: Vector2) -> void:
	if _baja == null:
		return
	if not _arrastra and absf(p.y - (_baja as Vector2).y) > 8.0 and lista_r.has_point(_baja):
		_arrastra = true
	if _arrastra:
		_poner_corre(corre + _ultimo.y - p.y)
	_ultimo = p

func dedo_sube(p: Vector2) -> void:
	if _baja == null:
		return
	var de: Vector2 = _baja
	_baja = null
	queue_redraw()
	if _arrastra:
		return
	for i in 3:
		if _rect_pest(i).grow(4.0).has_point(p) and _rect_pest(i).grow(4.0).has_point(de):
			Sonido.efecto("menu")
			ver_pestana(i)
			return
	if (volver_r.grow(4.0).has_point(p) and volver_r.grow(4.0).has_point(de)) or (not hoja_r.has_point(p) and not hoja_r.has_point(de)):
		Sonido.efecto("menu")
		_acabar()

# ---------------------------------------------------------------- pintar

static func _tam(t: float, s: float) -> int:
	return maxi(8, roundi(t * s))

func _parrafo_alto(s: String, w: float, t: float, peso: int = 800) -> float:
	return UI.alto_parrafo_t(s, w * S, _tam(t, S), peso) / S

func _tx(ci: CanvasItem, s: String, x: float, cy: float, t: float, col: Color = UI.T_TINTA, w: float = -1.0, alin: int = IZQ, peso: int = 900) -> void:
	UI.texto_t(ci, Vector2(x * S, cy * S - _tam(t, S) * 0.68), s, _tam(t, S), col, w * S if w > 0.0 else -1.0, alin, peso)

func _an(s: String, t: float, peso: int = 900) -> float:
	return UI.ancho_t(s, _tam(t, S), peso) / S

static func _px(r: Rect2, s: float) -> Rect2:
	return Rect2(r.position * s, r.size * s)

## Los datos de abajo de la tarjeta: [[rótulo, texto]…]
static func filas_de(f: Dictionary) -> Array:
	var r: Array = []
	for par in [["Dónde", "donde"], ["Pista", "pista"], ["Para", "para"], ["Premio", "premio"]]:
		if str(f.get(par[1], "")) != "":
			r.append([par[0], str(f[par[1]])])
	return r

const COL := 58.0   ## ancho de «Dónde», «Premio»…

func _alto_titulo(f: Dictionary, w: float) -> float:
	return _parrafo_alto(str(f["titulo"]), w - 44.0 - (_an(str(f["pastilla"]), T_DATO) + 28.0 if str(f["pastilla"]) != "" else 0.0), T_TIT, 900)

func _alto_tarjeta(f: Dictionary, w: float) -> float:
	var h := 10.0 + _alto_titulo(f, w) + 4.0 + _parrafo_alto(str(f["que"]), w - 28.0, T_QUE) + 6.0
	if int(f["de"]) > 0:
		h += 24.0
	for d in filas_de(f):
		h += _parrafo_alto(d[1], w - 28.0 - COL, T_DATO, 700) + 3.0
	return h + 9.0

## «Ahora toca: …», la misma línea que arriba del mapa, encima de las pestañas. Sale aunque se haya quitado del mapa.
var _toca := ""
func toca() -> String:
	if _toca == "":
		_toca = Misiones.linea_ahora_toca()
	return _toca

func _ancho_hoja() -> float:
	return minf(W, 620.0 if ancha() else 372.0) - 2.0 * M

func _alto_toca() -> float:
	return _parrafo_alto(toca(), _ancho_hoja() - 24.0, T_QUE, 800) + 14.0 + 10.0

func _draw() -> void:
	if size.x <= 0.0:
		return
	UI.velo(self, Rect2(Vector2.ZERO, size))
	UI.velo(self, Rect2(Vector2.ZERO, size))
	UI.caja(self, _px(Rect2(hoja_r.position - Vector2(1, 0), hoja_r.size + Vector2(2, 40)), S), CREMA, 24.0 * S, 0.0, 2.4 * S)
	UI.fila(self, _px(Rect2(hoja_r.get_center().x - 22.0, hoja_r.position.y + 10.0, 44.0, 5.0), S), UI.ASA, 2.5 * S)
	var x := hoja_r.position.x + M
	_tx(self, "Misiones", x, hoja_r.position.y + 43.0, 24.0)
	_tx(self, "%d en marcha" % int(datos["n"]), x, hoja_r.position.y + 45.0, T_QUE, Color("6d675a"), hoja_r.size.x - 2.0 * M, HORIZONTAL_ALIGNMENT_RIGHT, 800)
	var rt := Rect2(x, hoja_r.position.y + 70.0, _ancho_hoja(), _alto_toca() - 10.0)
	UI.caja(self, _px(rt, S), ELEGIDA, 11.0 * S, 0.0, 2.0 * S)
	UI.parrafo_t(self, (rt.position + Vector2(12.0, 6.0)) * S, toca(), (rt.size.x - 24.0) * S, _tam(T_QUE, S), UI.T_TINTA, 800)
	for i in 3:
		var r := _rect_pest(i)
		UI.caja(self, _px(r, S), UI.T_TINTA if i == pest else CARA, 17.0 * S, 0.0, 2.2 * S)
		var n: int = datos["marcha"][i].size() if i < 2 else 0
		_tx(self, PESTANAS[i] + (" · %d" % n if n > 0 else ""), r.position.x, r.get_center().y, 14.0, UI.BLANCO if i == pest else UI.T_TINTA, r.size.x, CEN)
	UI.caja(self, _px(volver_r, S), AMARILLO, 13.0 * S, 4.5 * S, 2.4 * S)
	_tx(self, "Volver", volver_r.position.x, volver_r.get_center().y, 17.0, UI.T_TINTA, volver_r.size.x, CEN)

## La lista: en su propio lienzo, recortado, con (0,0) en la esquina de la ventana.
func _pinta_lista() -> void:
	var w := lista_r.size.x - 6.0
	if _tarjetas.is_empty():
		UI.parrafo_t(_lienzo, Vector2(13.0, 8.0) * S, VACIO[pest], (w - 20.0) * S, _tam(T_QUE, S), UI.T_TINTA, 700)
		return
	for i in _tarjetas.size():
		var t: Dictionary = _tarjetas[i]
		var y: float = t["y"] - corre + 3.0
		if y > lista_r.size.y or y + t["h"] < -8.0:
			continue
		if t.has("c"):
			var c := Vector2(16.0, y + 15.0)
			_lienzo.draw_polyline(PackedVector2Array([(c + Vector2(-5, 0)) * S, (c + Vector2(-1.5, 4)) * S, (c + Vector2(5.5, -5)) * S]), OLIVA, 2.6 * S, true)
			_tx(_lienzo, UI.recorta_t(str(t["c"][0]), _tam(T_QUE, S), (w - 110.0) * S, 800), 30.0, y + 15.0, T_QUE, UI.T_TINTA, -1.0, IZQ, 800)
			_tx(_lienzo, str(t["c"][1]), 3.0, y + 15.0, T_DATO, Color("6d675a"), w - 6.0, HORIZONTAL_ALIGNMENT_RIGHT, 700)
		else:
			pinta_ficha(_lienzo, t["f"], Rect2(3.0, y, w, t["h"]), con_teclas and i == sel)
	if tope() > 0.0:  # cuánto queda: una rayita a la derecha
		var h := maxf(26.0, lista_r.size.y * lista_r.size.y / (_alto + 6.0))
		UI.fila(_lienzo, _px(Rect2(lista_r.size.x - 3.0, (lista_r.size.y - h) * corre / tope(), 3.0, h), S), Color(UI.T_TINTA, 0.4), 1.5 * S)

func pinta_ficha(ci: CanvasItem, f: Dictionary, r: Rect2, marcada: bool) -> void:
	UI.caja(ci, _px(r, S), ELEGIDA if marcada or str(f["pastilla"]) == "Aquí" else CARA, 13.0 * S, 3.5 * S, (3.6 if marcada else 2.4) * S)
	var x := r.position.x + 14.0
	var y := r.position.y + 10.0
	ci.draw_circle(Vector2(x + 6.0, y + 12.0) * S, 6.0 * S, UI.T_TINTA, true, -1.0, true)
	ci.draw_circle(Vector2(x + 6.0, y + 12.0) * S, 4.2 * S, Color("b4583a") if int(f["pest"]) == 1 else Color("4a6f8c"), true, -1.0, true)
	var past := str(f["pastilla"])
	var wp := _an(past, T_DATO) + 20.0 if past != "" else 0.0
	if past != "":
		var rp := Rect2(r.end.x - 12.0 - wp, y, wp, 24.0)
		UI.caja(ci, _px(rp, S), VERDE if f["listo"] else AMARILLO, 12.0 * S, 0.0, 2.0 * S)
		_tx(ci, past, rp.position.x, rp.get_center().y, T_DATO, UI.T_TINTA, wp, CEN)
	var ht := _alto_titulo(f, r.size.x)
	UI.parrafo_t(ci, Vector2(x + 20.0, y) * S, str(f["titulo"]), (r.size.x - 44.0 - (wp + 8.0 if past != "" else 0.0)) * S, _tam(T_TIT, S), UI.T_TINTA, 900)
	y += ht + 4.0
	UI.parrafo_t(ci, Vector2(x, y) * S, str(f["que"]), (r.size.x - 28.0) * S, _tam(T_QUE, S), UI.T_TINTA, 800)
	y += _parrafo_alto(str(f["que"]), r.size.x - 28.0, T_QUE) + 6.0
	if int(f["de"]) > 0:
		barra(ci, Rect2(x, y, r.size.x - 28.0, 24.0), f)
		y += 24.0
	for d in filas_de(f):
		_tx(ci, d[0], x, y + T_DATO * 0.72, T_DATO)
		UI.parrafo_t(ci, Vector2(x + COL, y) * S, d[1], (r.size.x - 28.0 - COL) * S, _tam(T_DATO, S), Color("4a463c"), 700)
		y += _parrafo_alto(d[1], r.size.x - 28.0 - COL, T_DATO, 700) + 3.0

## «Llevas n de m»: un segmento por cosa; con más de ocho (la reputación), una barra seguida.
func barra(ci: CanvasItem, r: Rect2, f: Dictionary) -> void:
	var s := "%d de %d" % [f["llevas"], f["de"]]
	var ws := _an(s, T_QUE) + 10.0
	var total := r.size.x - ws
	var cy := r.position.y + 10.0
	if int(f["de"]) > 8:
		UI.caja(ci, _px(Rect2(r.position.x, cy - 5.0, total, 10.0), S), UI.BLANCO, 5.0 * S, 0.0, 2.0 * S)
		var lleno := total * float(f["llevas"]) / float(f["de"])
		if lleno > 10.0:
			UI.caja(ci, _px(Rect2(r.position.x, cy - 5.0, lleno, 10.0), S), OLIVA, 5.0 * S, 0.0, 2.0 * S)
	else:
		var w := (total - 5.0 * (int(f["de"]) - 1)) / int(f["de"])
		for i in int(f["de"]):
			UI.caja(ci, _px(Rect2(r.position.x + i * (w + 5.0), cy - 5.0, w, 10.0), S), OLIVA if i < int(f["llevas"]) else UI.BLANCO, 5.0 * S, 0.0, 2.0 * S)
	_tx(ci, s, r.position.x, cy, T_QUE, UI.T_TINTA, r.size.x, HORIZONTAL_ALIGNMENT_RIGHT)
