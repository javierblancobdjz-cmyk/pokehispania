extends Control
## Pide una línea de texto por teclado. Emite cerrado(texto); texto vacío = cancelado.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

var pregunta := ""
var texto := ""
var maximo := 14
var linea: LineEdit

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	linea = LineEdit.new()
	linea.text = texto
	linea.max_length = maximo
	linea.position = Vector2(250, 336)
	linea.size = Vector2(460, 60)
	linea.add_theme_font_size_override("font_size", 30)
	linea.select_all_on_focus = true
	add_child(linea)
	linea.text_submitted.connect(func(t): cerrado.emit(str(t).strip_edges()))
	linea.grab_focus.call_deferred()

func entrada(a: String) -> void:
	if a == "aceptar":
		cerrado.emit(linea.text.strip_edges())
	elif a == "cancelar":
		cerrado.emit("")

func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), Color(0.08, 0.12, 0.1, 0.6))
	UI.panel(self, Rect2(200, 250, 560, 200))
	UI.texto(self, Vector2(226, 268), pregunta, 28)
	var tactil: bool = get_tree().current_scene != null and get_tree().current_scene.get("tactil") != null
	UI.texto(self, Vector2(226, 408), "Toca el nombre para cambiarlo y pulsa Aceptar" if tactil else "Intro: aceptar   ·   Esc: cancelar", 20, UI.GRIS)
