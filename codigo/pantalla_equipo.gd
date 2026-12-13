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

func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), Color("2f6b3a"))
	UI.panel(self, Rect2(20, 16, 920, 64))
	UI.texto(self, Vector2(44, 28), {"ver": "Equipo", "ofrecer": "¿A quién ofreces?", "dejar": "¿Quién se queda en el laboratorio?"}.get(modo, "¿Quién sale a combatir?"), 34)
	UI.texto(self, Vector2(500, 36), "Toca abajo la que quieras" if Partida.manejo == "panel" else Partida.ayuda("elegir", "volver"), 22, UI.GRIS, 416, HORIZONTAL_ALIGNMENT_RIGHT)
	var equipo: Array = Partida.datos["equipo"]
	for i in 6:
		var r := Rect2(20, 92 + i * 102, 920, 96)
		if i >= equipo.size():
			UI.panel(self, r, Color("3d7a48"), Color("1f4a2c"), 4)
			continue
		var ind: Dictionary = equipo[i]
		var f := Alimana.ficha(ind)
		UI.panel(self, r, Color("f2e3a0") if i == sel else UI.PAPEL)
		UI.alimana(self, Arte.alimana(ind["especie"]), r.position + Vector2(34, 8), 2.5)
		if i == sel:
			UI.cursor(self, r.position + Vector2(12, 36))
		UI.texto(self, r.position + Vector2(130, 8), Alimana.nombre(ind), 30)
		UI.texto(self, r.position + Vector2(130, 48), "%s  ·  %s" % [f["nombre_comun"], Datos.nombre_tipo(f["tipo"])], 22, UI.GRIS)
		UI.texto(self, r.position + Vector2(560, 8), "Nv %d" % ind["nivel"], 30)
		UI.barra(self, Rect2(r.position + Vector2(660, 16), Vector2(236, 22)), float(ind["vida"]) / Alimana.vida_max(ind))
		UI.texto(self, r.position + Vector2(660, 48), "Vida %d / %d" % [ind["vida"], Alimana.vida_max(ind)], 22)
