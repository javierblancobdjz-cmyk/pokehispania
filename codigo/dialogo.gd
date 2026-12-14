extends Control
## Caja de texto por páginas y, si se le dan, lista de opciones. Emite cerrado(n): opción elegida o -1.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")  ## chapa «Cambiar frase» del creador (codigo/cambiar_frase.gd)

var paginas: Array = []
var opciones: Array = []
var cancelable := false
var i := 0
var sel := 0
var extra := {}            ## pistas para el panel táctil: estilo, ids de ataques
var auto := false         ## true: texto que pasa solo (no espera a que se toque nada)
var evita := Rect2()      ## zona que la lista no debe tapar (la ficha en combate): si la taparía, la lista va dentro de la caja, en columnas
const FILAS_REJILLA := 3
var lista_fuera := false  ## true: las opciones las pinta el panel táctil, no la caja
var origen := {}          ## de dónde sale el texto (opcional; lo usa la chapa «Cambiar frase», codigo/cambiar_frase.gd)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	CambiarFrase.enganchar(self)  # solo con la marca de creador; si no, no hace nada

func _ultima() -> bool:
	return i >= paginas.size() - 1

func entrada(a: String) -> void:
	if auto:
		return
	if not opciones.is_empty() and _ultima():
		var n := opciones.size()
		match a:
			"arriba":
				sel = (sel - 1 + n) % n
			"abajo":
				sel = (sel + 1) % n
			"derecha":
				if _en_rejilla() and sel + FILAS_REJILLA < n:
					sel += FILAS_REJILLA
			"izquierda":
				if _en_rejilla() and sel - FILAS_REJILLA >= 0:
					sel -= FILAS_REJILLA
			"aceptar":
				cerrado.emit(sel)
			"cancelar":
				if cancelable:
					cerrado.emit(-1)
	elif a == "aceptar" or a == "cancelar":
		if _ultima():
			cerrado.emit(-1)
		else:
			i += 1
	queue_redraw()

func _rect_lista() -> Rect2:
	var w := 0.0
	for o in opciones:
		w = max(w, UI.ancho_texto(str(o), 28))
	w += 84
	var h := opciones.size() * 42.0 + 30
	return Rect2(940 - w, (548 - h - 8) if not paginas.is_empty() else 20.0, w, h)

## La lista taparía la zona a evitar y cabe en la caja de texto: se pinta ahí dentro, en columnas.
func _en_rejilla() -> bool:
	return evita.has_area() and not lista_fuera and opciones.size() <= FILAS_REJILLA * 2 and _rect_lista().intersects(evita)

func _draw() -> void:
	var hay_texto := not paginas.is_empty()
	if not opciones.is_empty() and _ultima() and _en_rejilla():
		UI.panel(self, Rect2(20, 548, 920, 152))
		for k in opciones.size():
			var p := Vector2(48 + (k / FILAS_REJILLA) * 448, 562 + (k % FILAS_REJILLA) * 42)
			if k == sel:
				UI.cursor(self, p + Vector2(0, 7))
			UI.texto(self, p + Vector2(30, 0), str(opciones[k]), 28)
		return
	if hay_texto:
		UI.panel(self, Rect2(20, 548, 920, 152))
		UI.parrafo(self, Vector2(48, 562), str(paginas[i]), 864, 30)
		if (not _ultima() or opciones.is_empty()) and not auto:
			draw_colored_polygon(PackedVector2Array([Vector2(894, 668), Vector2(918, 668), Vector2(906, 684)]), UI.TINTA)
	if not opciones.is_empty() and _ultima() and not lista_fuera:
		var w := 0.0
		for o in opciones:
			w = max(w, UI.ancho_texto(str(o), 28))
		w += 84
		var h := opciones.size() * 42.0 + 30
		var y := (548 - h - 8) if hay_texto else 20.0
		var x := 940 - w
		UI.panel(self, Rect2(x, y, w, h))
		for k in opciones.size():
			var py := y + 14 + k * 42
			if k == sel:
				UI.cursor(self, Vector2(x + 22, py + 7))
			UI.texto(self, Vector2(x + 52, py), str(opciones[k]), 28)
