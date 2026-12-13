extends Control
## Cartel de espera (conexión, respuesta del otro jugador). Emite cerrado(true) si llega lo esperado, false si se cancela.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

var texto := ""
var cancelable := true

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func entrada(a: String) -> void:
	if a == "cancelar" and cancelable:
		cerrado.emit(false)

func _draw() -> void:
	UI.panel(self, Rect2(20, 548, 920, 152))
	UI.parrafo(self, Vector2(48, 562), texto, 864, 28)
	if cancelable:
		UI.texto(self, Vector2(48, 660), Partida.ayuda("", "cancelar"), 20, UI.GRIS)
