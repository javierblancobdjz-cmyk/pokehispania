extends Control
## Pantalla de título. Emite cerrado("nueva" | "continuar").

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

var principal
var opciones: Array = []
var sel := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if Partida.hay_partida():
		opciones = [["Continuar", "continuar"], ["Partida nueva", "nueva"], ["Entrar con nombre y PIN", "recuperar"]]
	else:
		opciones = [["Partida nueva", "nueva"], ["Entrar con nombre y PIN", "recuperar"]]

func entrada(a: String) -> void:
	match a:
		"arriba":
			sel = (sel - 1 + opciones.size()) % opciones.size()
		"abajo":
			sel = (sel + 1) % opciones.size()
		"aceptar":
			cerrado.emit(opciones[sel][1])
	queue_redraw()

func _elipse(c: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 40:
		var ang := TAU * k / 40.0
		pts.append(c + Vector2(cos(ang) * r.x, sin(ang) * r.y))
	draw_colored_polygon(pts, color)

func _draw() -> void:
	# Cielo de atardecer sobre la dehesa, pintado a franjas.
	var franjas := ["8fc7e8", "a9d3ea", "c0d8e0", "dfe8d8", "f2e3a0"]
	draw_rect(Rect2(0, -900, 960, 900), Color(franjas[0]))  # cielo y prado siguen en pantallas altas
	draw_rect(Rect2(0, 720, 960, 900), Color("7fb069"))
	for k in franjas.size():
		draw_rect(Rect2(0, k * 80, 960, 80), Color(franjas[k]))
	_elipse(Vector2(200, 470), Vector2(420, 130), Color("a8b5b2"))
	_elipse(Vector2(760, 480), Vector2(460, 150), Color("8fa8a0"))
	_elipse(Vector2(480, 560), Vector2(700, 150), Color("5a9a52"))
	draw_rect(Rect2(0, 560, 960, 160), Color("7fb069"))
	# Encinas
	for p in [Vector2(120, 520), Vector2(820, 540), Vector2(660, 500)]:
		draw_rect(Rect2(p.x - 10, p.y, 20, 60), Color("5e3d20"))
		_elipse(p + Vector2(0, -20), Vector2(70, 50), Color("1f4a2c"))
		_elipse(p + Vector2(-14, -30), Vector2(40, 26), Color("2f6b3a"))
	UI.panel(self, Rect2(130, 90, 700, 190))
	UI.texto(self, Vector2(130, 112), str(Datos.cfg("titulo", "Pokehispania")).to_upper(), 84, UI.TINTA, 700, HORIZONTAL_ALIGNMENT_CENTER)
	UI.texto(self, Vector2(130, 214), str(Datos.cfg("subtitulo", "")), 34, UI.VERDE_OSC, 700, HORIZONTAL_ALIGNMENT_CENTER)
	var h := opciones.size() * 50.0 + 30
	var w := 320.0
	for o in opciones:
		w = max(w, UI.ancho_texto(o[0], 32) + 100)
	var x := (960 - w) / 2.0
	UI.panel(self, Rect2(x, 350, w, h))
	for k in opciones.size():
		if k == sel:
			UI.cursor(self, Vector2(x + 26, 350 + 22 + k * 50))
		UI.texto(self, Vector2(x + 60, 350 + 14 + k * 50), opciones[k][0], 32)
	# Versión, para saber si el aparato enseña la última
	var fv := FileAccess.open("res://datos/version.txt", FileAccess.READ)
	if fv != null:
		UI.texto(self, Vector2(0, 640), ("versión beta " if Nube.en_beta() else "versión ") + fv.get_as_text().strip_edges(), 20, UI.VERDE_OSC, 960, HORIZONTAL_ALIGNMENT_CENTER)
	var ayuda := ("Toca los botones de abajo" if principal.panel.visible else "Cruceta: moverse  ·  A: aceptar  ·  B: atrás  ·  M: menú") if principal != null and principal.tactil != null else "Flechas: moverse  ·  Z o Intro: aceptar  ·  X o Esc: atrás  ·  M: menú"
	UI.texto(self, Vector2(0, 674), ayuda, 22, UI.TINTA, 960, HORIZONTAL_ALIGNMENT_CENTER)
