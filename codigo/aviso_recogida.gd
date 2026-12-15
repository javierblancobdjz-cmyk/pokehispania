extends Control
## El aviso de arriba al recoger una cosa de misión: «Cesta de picotas · 2 de 3» y debajo para quién es y dónde está
## (D-POKEHISPANIA-MISIONES-CLARAS). No atiende a nada ni para el juego: sale, se lee y se va solo. Con el menú o una
## ficha abiertos se esconde y espera.

const UI = preload("res://codigo/ui.gd")
const DURA := 4.5
const T1 := 16.0
const T2 := 13.5

var P
var d := {}
var queda := DURA
var S := 1.0
var r := Rect2()

static func ver(P_, datos: Dictionary) -> void:
	for n in P_.get_tree().get_nodes_in_group("aviso_recogida"):
		n.remove_from_group("aviso_recogida")
		n.get_parent().queue_free()
	var a: Control = (load("res://codigo/aviso_recogida.gd") as GDScript).new()
	a.P = P_
	a.d = datos
	a.add_to_group("aviso_recogida")
	var capa := CanvasLayer.new()
	capa.layer = 12
	P_.add_child(capa)
	capa.add_child(a)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medir()

func _process(dt: float) -> void:
	# Se ve con el mapa solo o mientras se lee el texto de la propia cosa.
	visible = P.mundo.visible and (P.pila.is_empty() or (P.pila.size() == 1 and P.pila[0].get("sobre_el_mapa") == null and P.pila[0].get("paginas") != null))
	if not visible:
		return
	if size != get_viewport_rect().size:
		_medir()
	queda -= dt
	if queda <= 0.0:
		get_parent().queue_free()

func _t(t: float) -> int:
	return maxi(8, roundi(t * S))

func _medir() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	var ancha := size.x > size.y * 1.1
	S = minf(size.x / 372.0, size.y / (420.0 if ancha else 560.0))
	var w := minf(340.0, maxf(250.0, maxf(UI.ancho_t(str(d["titulo"]), _t(T1), 900) / S + _ancho_cuenta() + 44.0, UI.ancho_t(str(d["para"]), _t(T2), 700) / S + 34.0)))
	var h := 12.0 + T1 * 1.4 + 4.0 + UI.alto_parrafo_t(str(d["para"]), (w - 30.0) * S, _t(T2), 700) / S + 10.0
	r = Rect2((size.x / S - w) / 2.0, 52.0, w, h)
	queue_redraw()

func _ancho_cuenta() -> float:
	return UI.ancho_t(str(d["cuenta"]), _t(T2), 900) / S + 18.0

func _draw() -> void:
	UI.caja(self, Rect2(r.position * S, r.size * S), UI.TARJETA, 12.0 * S, 3.5 * S, 2.4 * S)
	UI.texto_t(self, (r.position + Vector2(15.0, 10.0)) * S, str(d["titulo"]), _t(T1), UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	var wc := _ancho_cuenta()
	var rc := Rect2(r.end.x - 12.0 - wc, r.position.y + 10.0, wc, 23.0)
	UI.caja(self, Rect2(rc.position * S, rc.size * S), Color("f5dd83"), 11.5 * S, 0.0, 2.0 * S)
	UI.texto_t(self, Vector2(rc.position.x * S, rc.get_center().y * S - _t(T2) * 0.68), str(d["cuenta"]), _t(T2), UI.T_TINTA, wc * S, HORIZONTAL_ALIGNMENT_CENTER, 900)
	UI.parrafo_t(self, (r.position + Vector2(15.0, 12.0 + T1 * 1.4 + 4.0)) * S, str(d["para"]), (r.size.x - 30.0) * S, _t(T2), Color("4a463c"), 700)
