extends Control
## Cuaderno de campo: lista de todas las alimañas fichadas y la ficha de las vistas o capturadas.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Leyendas = preload("res://codigo/leyendas.gd")

const VISIBLES := 13

var sel := 0
var desde := 0
var apuntes: Array = []   ## líneas que han dejado las misiones cumplidas («apunte:» en la ficha); si hay, van en la primera fila

var pag_leyenda := 0      ## qué leyenda se está mirando (fila «Leyendas»; se pasa con izquierda y derecha)

## La fila «Leyendas» va la primera, siempre que el juego traiga alguna (aunque no se haya conseguido ninguna).
func _hay_leyendas() -> bool:
	return not Leyendas.todas().is_empty()

## Cuántas filas de la lista van delante de las alimañas («Leyendas» y, si hay algún apunte, «Apuntes»).
func _extra() -> int:
	return (1 if _hay_leyendas() else 0) + 1 + (0 if apuntes.is_empty() else 1)

## La fila «Tabla de tipos» (15-12): debajo de «Leyendas» y encima de «Apuntes». Está siempre.
func _fila_tipos() -> int:
	return 1 if _hay_leyendas() else 0

func _en_tipos() -> bool:
	return sel == _fila_tipos()

func _en_leyendas() -> bool:
	return _hay_leyendas() and sel == 0

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	apuntes = Misiones.apuntes()
	sel = _extra()   # se abre, como siempre, en la primera alimaña; las leyendas y los apuntes quedan más arriba
	# Las leyendas se abren por la última conseguida.
	for i in Leyendas.todas().size():
		if Leyendas.conseguida(Leyendas.todas()[i]):
			pag_leyenda = i

func entrada(a: String) -> void:
	var n: int = Datos.orden_alimanas.size() + _extra()
	match a:
		"arriba":
			sel = max(0, sel - 1)
		"abajo":
			sel = min(n - 1, sel + 1)
		"izquierda":
			if _en_leyendas():
				pag_leyenda = max(0, pag_leyenda - 1)
		"derecha":
			if _en_leyendas():
				pag_leyenda = min(Leyendas.todas().size() - 1, pag_leyenda + 1)
		"aceptar":
			# En el móvil el cuaderno solo tiene arriba, abajo, Volver y Aceptar: Aceptar pasa a la leyenda siguiente (y da la vuelta).
			if _en_leyendas() and Leyendas.todas().size() > 1:
				pag_leyenda = (pag_leyenda + 1) % Leyendas.todas().size()
		"cancelar", "menu":
			cerrado.emit(-1)
	if sel < desde:
		desde = sel
	if sel >= desde + VISIBLES:
		desde = sel - VISIBLES + 1
	queue_redraw()

func _estado(id: String) -> String:
	return str(Partida.datos["cuaderno"].get(id, ""))

## Tema común (ui.gd): fondo claro, cabecera con contadores en pastilla negra, lista en tarjeta con la fila
## elegida en amarillo claro y la ficha en otra tarjeta. Mismos sitios que antes.
func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), UI.FONDO)
	var vistas := 0
	var capturadas := 0
	for id in Datos.orden_alimanas:
		if _estado(id) != "":
			vistas += 1
		if _estado(id) == "capturada":
			capturadas += 1
	UI.texto_t(self, Vector2(24, 16), "Cuaderno de campo", 36, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	# Contadores: «Vistas n · Capturadas n · de n», con los números en pastilla negra.
	var x := 940.0
	for par in [["de", str(Datos.orden_alimanas.size())], ["Capturadas", str(capturadas)], ["Vistas", str(vistas)]]:
		x -= UI.contador(self, x, 40, par[1], 20) + 8
		var w := UI.ancho_t(par[0], 20)
		UI.texto_t(self, Vector2(x - w, 26), par[0], 20, UI.T_GRIS)
		x -= w + 22
	# Lista
	UI.caja_p(self, Rect2(16, 80, 300, 622))
	for k in VISIBLES:
		var i := desde + k - _extra()
		if i >= Datos.orden_alimanas.size():
			break
		var y := 92.0 + k * 46
		if i + _extra() == sel:
			UI.fila(self, Rect2(26, y - 2, 280, 44), UI.MIEL, 12.0)
		if i < 0:
			if _hay_leyendas() and desde + k == 0:
				UI.texto_t(self, Vector2(34, y + 2), "Leyendas (%d de %d)" % [Leyendas.cuantas(), Leyendas.todas().size()], 24, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			elif desde + k == _fila_tipos():
				UI.texto_t(self, Vector2(34, y + 2), "Tabla de tipos", 24, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			else:
				UI.texto_t(self, Vector2(34, y + 2), "Apuntes (%d)" % apuntes.size(), 24, UI.OLIVA.darkened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			continue
		var id: String = Datos.orden_alimanas[i]
		var est := _estado(id)
		var nombre := str(Datos.alimanas[id]["nombre"]) if est != "" else "— — —"
		UI.texto_t(self, Vector2(34, y + 6), "%02d" % (i + 1), 20, UI.T_GRIS)
		UI.texto_t(self, Vector2(74, y + 2), nombre, 25, UI.T_TINTA if est != "" else UI.T_GRIS)
		if est == "capturada":
			draw_circle(Vector2(290, y + 20), 8, UI.OLIVA, true, -1.0, true)
		elif est == "vista":
			draw_arc(Vector2(290, y + 20), 7, 0, TAU, 20, UI.T_GRIS, 3, true)
	# Ficha
	UI.caja_p(self, Rect2(324, 80, 620, 622))
	if _en_leyendas():
		_pintar_leyenda()
		return
	if _en_tipos():
		_pintar_tipos()
		return
	if sel < _extra():
		# Apuntes: lo que se ha ido anotando al cumplir misiones (una línea por apunte).
		UI.texto_t(self, Vector2(346, 98), "Apuntes", 36, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		var ya := 160.0
		for linea in apuntes:
			UI.parrafo_t(self, Vector2(346, ya), "· " + str(linea), 576, 22)
			ya += UI.alto_parrafo_t("· " + str(linea), 576, 22) + 14
		return
	if Datos.orden_alimanas.is_empty():
		return
	var ids: String = Datos.orden_alimanas[sel - _extra()]
	var f: Dictionary = Datos.alimanas[ids]
	if _estado(ids) == "":
		UI.texto_t(self, Vector2(324, 360), "Todavía no la has visto.", 28, UI.T_GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)
		return
	UI.fila(self, Rect2(344, 100, 176, 176), Color("e4ecd6"), 16.0)
	UI.alimana(self, Arte.alimana(ids), Vector2(352, 108), 5.0)
	UI.texto_t(self, Vector2(540, 96), f["nombre"], 36, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(540, 146), f["nombre_comun"], 24)
	UI.texto_t(self, Vector2(540, 178), f["nombre_latin"], 22, UI.T_GRIS, -1, HORIZONTAL_ALIGNMENT_LEFT, 700)
	var tipo := Datos.nombre_tipo(f["tipo"])
	var wt := UI.ancho_t(tipo, 20) + 28
	UI.pastilla(self, Rect2(540, 214, wt, 32), tipo, 20, false, Datos.color_tipo(f["tipo"]), UI.BLANCO, false)
	UI.texto_t(self, Vector2(540 + wt + 14, 218), Datos.nombre_rareza(f["rareza"]), 22)
	UI.texto_t(self, Vector2(540, 252), ("Capturada" + ((" · " + Partida.marca_de(ids)) if Partida.marca_de(ids) != "" else "")) if _estado(ids) == "capturada" else "Vista, sin capturar", 20, UI.OLIVA.darkened(0.25) if _estado(ids) == "capturada" else UI.T_GRIS)
	var y := 296.0
	var etapa := "Etapa: %s" % f["etapa"]
	var destino := str(f.get("evoluciona_a", ""))
	if destino != "" and Datos.alimanas.has(destino):
		etapa += "  ·  crece a %s en el nivel %d" % [Datos.alimanas[destino]["nombre"], f["nivel_evolucion"]]
	UI.texto_t(self, Vector2(346, y), etapa, 22)
	y += 40
	for par in [["Dónde vive", "habitat"], ["Cómo se comporta", "comportamiento"], ["Dato", "dato"]]:
		var cuerpo := str(f.get(par[1], ""))
		if cuerpo == "":
			continue
		UI.texto_t(self, Vector2(346, y), par[0], 20, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		y += 28
		UI.parrafo_t(self, Vector2(346, y), cuerpo, 576, 22)
		y += UI.alto_parrafo_t(cuerpo, 576, 22) + 10
	var fuente := str(f.get("fuente", ""))
	if fuente != "":
		UI.parrafo_t(self, Vector2(346, max(y - 4, 656.0)), "Datos: " + fuente, 576, 16, UI.T_GRIS)

## Los nombres de los tipos a los que «tipo» pega mucho (mas = true) o poco (mas = false), en el orden de la tabla.
static func tipos_que(tipo: String, mas: bool) -> Array:
	var r: Array = []
	var fila: Dictionary = Datos.tipos.get("eficacia", {}).get(tipo, {})
	for t in Datos.tipos.get("orden", []):
		var v := float(fila.get(t, 1.0))
		if (mas and v > 1.0) or (not mas and v < 1.0):
			r.append(Datos.nombre_tipo(str(t)))
	return r

## «Tabla de tipos»: una línea por tipo con a quién pega mucho y a quién pega poco. Sale de datos/tipos.json.
func _pintar_tipos() -> void:
	UI.texto_t(self, Vector2(346, 98), "Tabla de tipos", 30, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.parrafo_t(self, Vector2(346, 138), "Cada ataque tiene un tipo. Si pega mucho al tipo del rival, hace el doble; si pega poco, la mitad.", 576, 18, UI.T_GRIS)
	var y := 196.0
	for t in Datos.tipos.get("orden", []):
		var nombre := Datos.nombre_tipo(str(t))
		UI.fila(self, Rect2(344, y, 124, 34), Datos.color_tipo(str(t)), 10.0)
		UI.texto_t(self, Vector2(344, y + 5), nombre, 20, UI.BLANCO if Datos.color_tipo(str(t)).get_luminance() < 0.62 else UI.T_TINTA, 124, HORIZONTAL_ALIGNMENT_CENTER, 900)
		var mas: Array = tipos_que(str(t), true)
		var menos: Array = tipos_que(str(t), false)
		UI.texto_t(self, Vector2(482, y - 6), "Pega mucho a: " + (", ".join(mas) if not mas.is_empty() else "nadie"), 18, UI.T_TINTA)
		UI.texto_t(self, Vector2(482, y + 18), "Pega poco a: " + (", ".join(menos) if not menos.is_empty() else "nadie"), 18, UI.T_GRIS)
		y += 66.0
	UI.texto_t(self, Vector2(324, 664), "En el combate: flecha arriba, pega mucho; flecha abajo, pega poco", 16, UI.T_GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)

## Una página por leyenda: dibujito, título, sitio y texto. La que no se tiene sale como «???» con su sitio.
func _pintar_leyenda() -> void:
	var todas: Array = Leyendas.todas()
	var l: Dictionary = todas[clampi(pag_leyenda, 0, todas.size() - 1)]
	var tengo := Leyendas.conseguida(l)
	UI.texto_t(self, Vector2(346, 98), "Leyendas", 24, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	var cuenta := "%s  %d de %d  %s" % ["‹" if pag_leyenda > 0 else " ", pag_leyenda + 1, todas.size(), "›" if pag_leyenda < todas.size() - 1 else " "]
	UI.texto_t(self, Vector2(324, 100), cuenta, 22, UI.T_GRIS, 596, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.fila(self, Rect2(344, 140, 176, 176), Color("efe6cf") if tengo else Color("e6e6e0"), 16.0)
	var tex: Texture2D = Arte.textura(str(l.get("dibujo", ""))) if tengo else null
	if tex != null:
		var k: float = 144.0 / max(tex.get_width(), tex.get_height())
		var tam := Vector2(tex.get_width(), tex.get_height()) * k
		draw_texture_rect(tex, Rect2(Vector2(344 + 88, 140 + 88) - tam / 2.0, tam), false)
	else:
		UI.texto_t(self, Vector2(344, 196), "?", 64, UI.T_GRIS, 176, HORIZONTAL_ALIGNMENT_CENTER, 900)
	UI.texto_t(self, Vector2(540, 150), str(l.get("titulo", "")) if tengo else "???", 34, UI.T_TINTA if tengo else UI.T_GRIS, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.parrafo_t(self, Vector2(540, 204), str(l.get("sitio", "")), 380, 22, UI.T_GRIS)
	if tengo:
		UI.parrafo_t(self, Vector2(346, 344), str(l.get("texto", "")), 576, 24)
	else:
		UI.parrafo_t(self, Vector2(346, 344), "Todavía no conoces esta leyenda. Por allí hay quien la cuenta.", 576, 24, UI.T_GRIS)
	if todas.size() > 1:
		UI.texto_t(self, Vector2(324, 664), "Aceptar: la leyenda siguiente", 18, UI.T_GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)
