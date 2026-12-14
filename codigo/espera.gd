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

## Tema común: la caja de los diálogos (codigo/dialogo.gd), en el mismo sitio.
func _draw() -> void:
	UI.caja(self, Rect2(20, 548, 920, 152))
	UI.parrafo_t(self, Vector2(48, 562), texto, 864, 28)
	if cancelable:
		UI.texto_t(self, Vector2(48, 660), Partida.ayuda("", "cancelar"), 20, UI.T_GRIS)
