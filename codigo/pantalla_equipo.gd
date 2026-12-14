extends Control
## Lista del equipo. Emite cerrado(indice) al aceptar o cerrado(-1) al salir.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")

var modo := "ver"
var sel := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func entrada(a: String) -> void:
	var n: int = Partida.datos["equipo"].size()
	match a:
		"arriba":
			if n > 0:
				sel = (sel - 1 + n) % n
		"abajo":
			if n > 0:
				sel = (sel + 1) % n
		"aceptar":
			if n > 0:
				cerrado.emit(sel)
		"cancelar", "menu":
			cerrado.emit(-1)
	queue_redraw()

## Tema común (ui.gd): fondo claro, cabecera, una tarjeta por alimaña (la elegida en amarillo claro),
## nivel en pastilla negra y barra de vida redondeada. Mismo sitio para cada fila que antes.
func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), UI.FONDO)
	var titulo: String = {"ver": "Equipo", "ofrecer": "¿A quién ofreces?", "dejar": "¿Quién se queda en el laboratorio?"}.get(modo, "¿Quién sale a combatir?")
	UI.texto_t(self, Vector2(28, 22), titulo, 38, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(480, 34), "Toca abajo la que quieras" if Partida.manejo == "panel" else Partida.ayuda("elegir", "volver"), 22, UI.T_GRIS, 452, HORIZONTAL_ALIGNMENT_RIGHT)
	var equipo: Array = Partida.datos["equipo"]
	for i in 6:
		var r := Rect2(20, 88 + i * 102, 920, 90)
		if i >= equipo.size():
			UI.caja(self, r, UI.FONDO.darkened(0.04), 24.0, 0.0, 3.0, Color("d9d9d2"))
			continue
		var ind: Dictionary = equipo[i]
		var f := Alimana.ficha(ind)
		UI.caja_p(self, r, UI.ELEGIDA if i == sel else UI.TARJETA)
		UI.alimana(self, Arte.alimana(ind["especie"]), r.position + Vector2(34, 5), 2.5)
		if i == sel:
			UI.marca(self, r.position + Vector2(20, 45), 30)
		UI.texto_t(self, r.position + Vector2(130, 8), Alimana.nombre(ind), 30, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		UI.texto_t(self, r.position + Vector2(130, 48), "%s  ·  %s" % [f["nombre_comun"], Datos.nombre_tipo(f["tipo"])], 22, UI.LETRA_SUAVE, 400)
		UI.contador(self, 640, r.position.y + 30, "Nv %d" % ind["nivel"], 22)
		UI.barra_t(self, Rect2(r.position + Vector2(660, 18), Vector2(236, 22)), float(ind["vida"]) / Alimana.vida_max(ind))
		UI.texto_t(self, r.position + Vector2(660, 48), "Vida %d / %d" % [ind["vida"], Alimana.vida_max(ind)], 22, UI.T_TINTA, 236, HORIZONTAL_ALIGNMENT_RIGHT)
