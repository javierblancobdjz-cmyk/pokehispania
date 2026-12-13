extends Control
## Cuaderno de campo: lista de todas las alimañas fichadas y la ficha de las vistas o capturadas.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

const VISIBLES := 13

var sel := 0
var desde := 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func entrada(a: String) -> void:
	var n: int = Datos.orden_alimanas.size()
	match a:
		"arriba":
			sel = max(0, sel - 1)
		"abajo":
			sel = min(n - 1, sel + 1)
		"cancelar", "menu":
			cerrado.emit(-1)
	if sel < desde:
		desde = sel
	if sel >= desde + VISIBLES:
		desde = sel - VISIBLES + 1
	queue_redraw()

func _estado(id: String) -> String:
	return str(Partida.datos["cuaderno"].get(id, ""))

func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), Color("5e3d20"))
	UI.panel(self, Rect2(16, 12, 928, 60))
	var vistas := 0
	var capturadas := 0
	for id in Datos.orden_alimanas:
		if _estado(id) != "":
			vistas += 1
		if _estado(id) == "capturada":
			capturadas += 1
	UI.texto(self, Vector2(38, 22), "Cuaderno de campo", 32)
	UI.texto(self, Vector2(400, 30), "Vistas %d  ·  Capturadas %d  ·  de %d" % [vistas, capturadas, Datos.orden_alimanas.size()], 22, UI.GRIS, 520, HORIZONTAL_ALIGNMENT_RIGHT)
	# Lista
	UI.panel(self, Rect2(16, 80, 300, 628))
	for k in VISIBLES:
		var i := desde + k
		if i >= Datos.orden_alimanas.size():
			break
		var id: String = Datos.orden_alimanas[i]
		var y := 94.0 + k * 46
		if i == sel:
			draw_rect(Rect2(24, y - 2, 284, 44), Color("f2e3a0"))
		var est := _estado(id)
		var nombre := str(Datos.alimanas[id]["nombre"]) if est != "" else "— — —"
		UI.texto(self, Vector2(34, y + 4), "%02d" % (i + 1), 22, UI.GRIS)
		UI.texto(self, Vector2(76, y), nombre, 26)
		if est == "capturada":
			draw_circle(Vector2(290, y + 20), 8, UI.VERDE)
		elif est == "vista":
			draw_arc(Vector2(290, y + 20), 7, 0, TAU, 20, UI.GRIS, 3)
	# Ficha
	UI.panel(self, Rect2(324, 80, 620, 628))
	if Datos.orden_alimanas.is_empty():
		return
	var ids: String = Datos.orden_alimanas[sel]
	var f: Dictionary = Datos.alimanas[ids]
	if _estado(ids) == "":
		UI.texto(self, Vector2(324, 360), "Todavía no la has visto.", 28, UI.GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)
		return
	draw_rect(Rect2(344, 100, 176, 176), Color("dcecc8"))
	UI.alimana(self, Arte.alimana(ids), Vector2(352, 108), 5.0)
	UI.texto(self, Vector2(540, 98), f["nombre"], 38)
	UI.texto(self, Vector2(540, 146), f["nombre_comun"], 24)
	UI.texto(self, Vector2(540, 178), f["nombre_latin"], 22, UI.GRIS)
	draw_rect(Rect2(540, 216, 110, 30), Datos.color_tipo(f["tipo"]))
	UI.texto(self, Vector2(540, 218), Datos.nombre_tipo(f["tipo"]), 22, UI.PAPEL, 110, HORIZONTAL_ALIGNMENT_CENTER)
	UI.texto(self, Vector2(664, 218), Datos.nombre_rareza(f["rareza"]), 22)
	UI.texto(self, Vector2(540, 252), ("Capturada" + ((" · " + Partida.marca_de(ids)) if Partida.marca_de(ids) != "" else "")) if _estado(ids) == "capturada" else "Vista, sin capturar", 20, UI.VERDE_OSC if _estado(ids) == "capturada" else UI.GRIS)
	var y := 296.0
	var etapa := "Etapa: %s" % f["etapa"]
	var destino := str(f.get("evoluciona_a", ""))
	if destino != "" and Datos.alimanas.has(destino):
		etapa += "  ·  crece a %s en el nivel %d" % [Datos.alimanas[destino]["nombre"], f["nivel_evolucion"]]
	UI.texto(self, Vector2(346, y), etapa, 22)
	y += 40
	for par in [["Dónde vive", "habitat"], ["Cómo se comporta", "comportamiento"], ["Dato", "dato"]]:
		var cuerpo := str(f.get(par[1], ""))
		if cuerpo == "":
			continue
		UI.texto(self, Vector2(346, y), par[0], 20, UI.VERDE_OSC)
		y += 28
		UI.parrafo(self, Vector2(346, y), cuerpo, 576, 22)
		y += UI.alto_parrafo(cuerpo, 576, 22) + 10
	var fuente := str(f.get("fuente", ""))
	if fuente != "":
		UI.parrafo(self, Vector2(346, max(y - 4, 660.0)), "Datos: " + fuente, 576, 16, UI.GRIS)
