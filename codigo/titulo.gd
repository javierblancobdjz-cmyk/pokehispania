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
	# Tema común (ui.gd): tarjeta del título y tarjeta de opciones, la elegida en miel con «▸».
	UI.caja_p(self, Rect2(130, 90, 700, 190))
	UI.texto_t(self, Vector2(130, 108), str(Datos.cfg("titulo", "Pokehispania")).to_upper(), 84, UI.T_TINTA, 700, HORIZONTAL_ALIGNMENT_CENTER, 900)
	UI.texto_t(self, Vector2(130, 214), str(Datos.cfg("subtitulo", "")), 32, UI.OLIVA.darkened(0.3), 700, HORIZONTAL_ALIGNMENT_CENTER)
	var h := opciones.size() * 50.0 + 24
	var w := 320.0
	for o in opciones:
		w = max(w, UI.ancho_t(o[0], 32) + 100)
	var x := (960 - w) / 2.0
	UI.caja_p(self, Rect2(x, 350, w, h))
	for k in opciones.size():
		var fr := Rect2(x + 10, 350 + 12 + k * 50, w - 20, 50)
		if k == sel:
			UI.fila(self, fr, UI.MIEL, 14.0)
			UI.marca(self, Vector2(x + 34, fr.get_center().y), 32)
		UI.texto_t(self, Vector2(x + 60, fr.get_center().y - 32 * 0.7), opciones[k][0], 32)
	# Versión, para saber si el aparato enseña la última
	var fv := FileAccess.open("res://datos/version.txt", FileAccess.READ)
	if fv != null:
		UI.texto_t(self, Vector2(0, 640), ("versión beta " if Nube.en_beta() else "versión ") + fv.get_as_text().strip_edges(), 20, UI.OLIVA.darkened(0.4), 960, HORIZONTAL_ALIGNMENT_CENTER)
	var ayuda := ("Toca los botones de abajo" if principal.panel.visible else "Cruceta: moverse  ·  A: aceptar  ·  B: atrás  ·  M: menú") if principal != null and principal.tactil != null else "Flechas: moverse  ·  Z o Intro: aceptar  ·  X o Esc: atrás  ·  M: menú"
	UI.texto_t(self, Vector2(0, 674), ayuda, 22, UI.T_TINTA, 960, HORIZONTAL_ALIGNMENT_CENTER)
