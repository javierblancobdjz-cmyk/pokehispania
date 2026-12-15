extends "res://codigo/dialogo.gd"
## «MISIÓN NUEVA» en su propia ficha (D-POKEHISPANIA-MISIONES-CLARAS, 15-12-2026): título grande, qué hay que hacer,
## dónde y la pista si la hay, y un botón «Entendido». Es un diálogo de una sola página («Misión nueva: «…». …», como
## siempre) que se pinta de otra manera: se cierra igual, con el dedo o con Z, Intro, X o Esc.

const Hoja = preload("res://codigo/hoja_misiones.gd")
const CREMA := Color("fdf9f0")
const M := 18.0

var sobre_el_mapa := true
var P
var capa: CanvasLayer
var f := {}
var rotulo := ""
var S := 1.0
var r := Rect2()          ## la tarjeta, en puntos de la maqueta
var boton_r := Rect2()
var _baja := false

static func ver(P_, ficha: Dictionary, rotulo_: String) -> void:
	var d = (load("res://codigo/ficha_mision.gd") as GDScript).new()
	d.P = P_
	d.f = ficha
	d.rotulo = rotulo_
	d.paginas = ["Misión nueva: «%s». %s" % [ficha["titulo"], ficha["que"]]]
	d.capa = CanvasLayer.new()
	d.capa.layer = 19
	P_.add_child(d.capa)
	d.capa.add_child(d)
	P_.pila.append(d)
	P_.mundo.queue_redraw()
	await d.cerrado
	P_.pila.erase(d)
	P_.mundo.queue_redraw()
	d.capa.queue_free()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_medir()

func _process(_dt: float) -> void:
	if size != get_viewport_rect().size:
		_medir()

func _t(t: float) -> int:
	return maxi(8, roundi(t * S))

func _alto(s: String, w: float, t: float, peso: int) -> float:
	return UI.alto_parrafo_t(s, w * S, _t(t), peso) / S

func _medir() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	var ancha := size.x > size.y * 1.1
	var an := 480.0 if ancha else 348.0
	S = minf(size.x / (an + 24.0), size.y / (380.0 if ancha else 560.0))
	if ancha:
		S = minf(S, 1.7)
	var w := an - 2.0 * M
	var h := 14.0 + 18.0 + _alto(str(f["titulo"]), w, 22.0, 900) + 6.0 + _alto(str(f["que"]), w, 15.5, 800) + 8.0
	for d in datos():
		h += _alto(d[1], w - Hoja.COL, 13.5, 700) + 4.0
	h += 8.0 + 46.0 + 16.0
	var W := size.x / S
	var H := size.y / S
	r = Rect2((W - an) / 2.0, (H - h) / 2.0 if ancha else H - h - 20.0, an, h)
	boton_r = Rect2(r.position.x + M, r.end.y - 16.0 - 46.0, w, 46.0)
	queue_redraw()

func datos() -> Array:
	return Hoja.filas_de(f)

func entrada(a: String) -> void:
	if a in ["aceptar", "cancelar", "menu"]:
		cerrado.emit(-1)

func _input(ev: InputEvent) -> void:
	if not P.pila.is_empty() and P.pila.back() != self:
		return
	var toca: bool = ev is InputEventScreenTouch or (ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION and ev.button_index == MOUSE_BUTTON_LEFT)
	if not toca and not (ev is InputEventMouse or ev is InputEventScreenDrag):
		return
	get_viewport().set_input_as_handled()
	if not toca:
		return
	var p: Vector2 = (get_global_transform_with_canvas().affine_inverse() * ev.position) / S
	var dentro := boton_r.grow(6.0).has_point(p)
	if ev.pressed:
		_baja = dentro
	elif _baja and dentro:
		Sonido.efecto("menu")
		cerrado.emit(-1)
	else:
		_baja = false
	queue_redraw()

func _draw() -> void:
	var px := func(q: Rect2) -> Rect2: return Rect2(q.position * S, q.size * S)
	UI.velo(self, Rect2(Vector2.ZERO, size))
	UI.caja(self, px.call(r), CREMA, 16.0 * S, 5.0 * S, 2.6 * S)
	var x := r.position.x + M
	var w := r.size.x - 2.0 * M
	var y := r.position.y + 14.0
	UI.texto_t(self, Vector2(x, y) * S, rotulo, _t(12.5), Color("8a6118"), -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	y += 18.0
	UI.parrafo_t(self, Vector2(x, y) * S, str(f["titulo"]), w * S, _t(22.0), UI.T_TINTA, 900)
	y += _alto(str(f["titulo"]), w, 22.0, 900) + 6.0
	UI.parrafo_t(self, Vector2(x, y) * S, str(f["que"]), w * S, _t(15.5), UI.T_TINTA, 800)
	y += _alto(str(f["que"]), w, 15.5, 800) + 8.0
	for d in datos():
		UI.texto_t(self, Vector2(x, y) * S, d[0], _t(13.5), UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		UI.parrafo_t(self, Vector2(x + Hoja.COL, y) * S, d[1], (w - Hoja.COL) * S, _t(13.5), Color("4a463c"), 700)
		y += _alto(d[1], w - Hoja.COL, 13.5, 700) + 4.0
	UI.caja(self, px.call(boton_r), Color("ffeeb0") if _baja else Color("f5dd83"), 12.0 * S, 4.0 * S, 2.4 * S)
	UI.texto_t(self, Vector2(boton_r.position.x * S, boton_r.get_center().y * S - _t(17.0) * 0.68), "Entendido", _t(17.0), UI.T_TINTA, boton_r.size.x * S, HORIZONTAL_ALIGNMENT_CENTER, 900)
