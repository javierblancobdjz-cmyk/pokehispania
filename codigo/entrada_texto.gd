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
	# Campo del tema común: blanco, borde de tinta y esquinas redondeadas (maqueta: .campo).
	for estado in ["normal", "focus", "read_only"]:
		var c := StyleBoxFlat.new()
		c.bg_color = UI.BLANCO
		c.border_color = UI.T_TINTA if estado != "focus" else UI.AZUL
		c.set_border_width_all(3)
		c.set_corner_radius_all(14)
		c.content_margin_left = 16
		c.content_margin_right = 16
		c.anti_aliasing = true
		linea.add_theme_stylebox_override(estado, c)
	linea.add_theme_font_override("font", UI.letra(800))
	linea.add_theme_color_override("font_color", UI.T_TINTA)
	linea.add_theme_color_override("caret_color", UI.T_TINTA)
	linea.add_theme_color_override("selection_color", UI.MIEL)
	linea.add_theme_color_override("font_selected_color", UI.T_TINTA)
	linea.select_all_on_focus = true
	add_child(linea)
	linea.text_submitted.connect(func(t): cerrado.emit(str(t).strip_edges()))
	linea.grab_focus.call_deferred()

func entrada(a: String) -> void:
	if a == "aceptar":
		cerrado.emit(linea.text.strip_edges())
	elif a == "cancelar":
		cerrado.emit("")

## Tema común: mapa oscurecido, tarjeta con la pregunta, el campo blanco y la ayuda en gris.
func _draw() -> void:
	UI.velo(self, Rect2(0, -900, 960, 2520))
	UI.caja_p(self, Rect2(200, 250, 560, 200))
	var tam := UI.cabe_t(pregunta, 28, 508, 18)
	UI.texto_t(self, Vector2(226, 270), pregunta, tam)
	var tactil: bool = get_tree().current_scene != null and get_tree().current_scene.get("tactil") != null
	UI.texto_t(self, Vector2(226, 408), "Toca el nombre para cambiarlo y pulsa Aceptar" if tactil else "Intro: aceptar   ·   Esc: cancelar", 20, UI.T_GRIS)
