extends Control
## Cuaderno de campo: lista de todas las alimañas fichadas y la ficha de las vistas o capturadas.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Leyendas = preload("res://codigo/leyendas.gd")
const Herbario = preload("res://codigo/herbario.gd")  ## el herbario de la Profesora Encina
const Estudio = preload("res://codigo/estudio.gd")  ## la guía de la Dra. Blanco: estado «estudiada» y tareas

const VISIBLES := 13

var sel := 0
var desde := 0
var apuntes: Array = []   ## líneas que han dejado las misiones cumplidas («apunte:» en la ficha); si hay, van en la primera fila

var herb := false         ## dentro del Herbario: la lista de la izquierda son las plantas (se entra con Aceptar en su fila; Volver sale)
var sel_h := 0
var pag_ficha := 0        ## 0: la ficha de siempre; 1: el estudio de esa alimaña (tarea y ficha ampliada). Se cambia con Aceptar
var pag_leyenda := 0      ## qué leyenda se está mirando (fila «Leyendas»; se pasa con izquierda y derecha)

## La fila «Leyendas» va la primera, siempre que el juego traiga alguna (aunque no se haya conseguido ninguna).
func _hay_leyendas() -> bool:
	return not Leyendas.todas().is_empty()

## Cuántas filas de la lista van delante de las alimañas («Leyendas» y, si hay algún apunte, «Apuntes»).
func _extra() -> int:
	return (1 if _hay_leyendas() else 0) + 2 + (0 if apuntes.is_empty() else 1)

## La fila «Herbario» (15-12): debajo de «Tabla de tipos». Con Aceptar se entra en la lista de plantas.
func _fila_herbario() -> int:
	return _fila_tipos() + 1

func _en_herbario() -> bool:
	return sel == _fila_herbario()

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
	if herb:
		match a:
			"arriba":
				sel_h = max(0, sel_h - 1)
			"abajo":
				sel_h = min(Herbario.plantas().size() - 1, sel_h + 1)
			"cancelar", "menu":
				herb = false
		queue_redraw()
		return
	if a == "aceptar" and _en_herbario():
		herb = true
		queue_redraw()
		return
	var n: int = Datos.orden_alimanas.size() + _extra()
	if a in ["arriba", "abajo"]:
		pag_ficha = 0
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
			elif sel >= _extra() and _estado(Datos.orden_alimanas[sel - _extra()]) != "":
				pag_ficha = 1 - pag_ficha  # la ficha y su estudio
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
	# Contadores: «Vistas n · Capturadas n · Estudiadas n · de n», con los números en pastilla negra.
	var cu: Dictionary = Estudio.cuenta()
	var x := 940.0
	for par in [["de", str(Datos.orden_alimanas.size())], ["Estudiadas", str(int(cu["estudiadas"]))], ["Capturadas", str(capturadas)], ["Vistas", str(vistas)]]:
		x -= UI.contador(self, x, 32, par[1], 17) + 6
		var w := UI.ancho_t(par[0], 17)
		UI.texto_t(self, Vector2(x - w, 20), par[0], 17, UI.T_GRIS)
		x -= w + 14
	# La barra de estudiadas, con los hitos del 25, 50, 75 y 100 % (los premios de la Dra. Blanco).
	var rb := Rect2(500, 56, 420, 12)
	var pc: float = Estudio.porcentaje()
	draw_style_box(UI._estilo(Color("deded6"), 6.0, 2.0, UI.T_TINTA), rb)
	if pc > 0.0:
		draw_style_box(UI._estilo(UI.OLIVA, 4.0, 0, UI.OLIVA), Rect2(rb.position + Vector2(2, 2), Vector2(maxf(8.0, (rb.size.x - 4.0) * pc / 100.0), 8)))
	for h in [25, 50, 75]:
		draw_line(Vector2(rb.position.x + rb.size.x * h / 100.0, rb.position.y - 3), Vector2(rb.position.x + rb.size.x * h / 100.0, rb.end.y + 3), UI.T_TINTA, 2.0)
	UI.texto_t(self, Vector2(400, 50), "Guía %d %%" % int(floor(pc + 0.001)), 16, UI.OLIVA.darkened(0.25), 92, HORIZONTAL_ALIGNMENT_RIGHT, 900)
	if herb:
		_pintar_herbario()
		return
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
			elif desde + k == _fila_herbario():
				UI.texto_t(self, Vector2(34, y + 2), "Herbario (%d de %d)" % [int(Herbario.cuenta()["apuntadas"]), int(Herbario.cuenta()["total"])], 24, UI.OLIVA.darkened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			else:
				UI.texto_t(self, Vector2(34, y + 2), "Apuntes (%d)" % apuntes.size(), 24, UI.OLIVA.darkened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			continue
		var id: String = Datos.orden_alimanas[i]
		var est: String = Estudio.estado(id)
		var nombre := str(Datos.alimanas[id]["nombre"]) if est != "" else "— — —"
		UI.texto_t(self, Vector2(34, y + 6), "%02d" % (i + 1), 20, UI.T_GRIS)
		UI.texto_t(self, Vector2(74, y + 2), nombre, 25, UI.T_TINTA if est != "" else UI.T_GRIS)
		# Círculo de estado: gris, vista; pizarra, capturada; oliva, estudiada.
		if est == "estudiada":
			draw_circle(Vector2(290, y + 20), 9, UI.T_TINTA, true, -1.0, true)
			draw_circle(Vector2(290, y + 20), 7, UI.OLIVA, true, -1.0, true)
		elif est == "capturada":
			draw_circle(Vector2(290, y + 20), 9, UI.T_TINTA, true, -1.0, true)
			draw_circle(Vector2(290, y + 20), 7, UI.PIZARRA, true, -1.0, true)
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
	if _en_herbario():
		var ch: Dictionary = Herbario.cuenta()
		UI.texto_t(self, Vector2(346, 98), "Herbario", 36, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		UI.parrafo_t(self, Vector2(346, 160), "El herbario de la Profesora Encina. Las plantas no combaten: se apuntan al mirarlas de cerca, y las que se cogen, al cogerlas.", 576, 22)
		UI.parrafo_t(self, Vector2(346, 270), "Apuntadas: %d de %d.  En foto: %d." % [int(ch["apuntadas"]), int(ch["total"]), int(ch["fotos"])], 576, 24, UI.OLIVA.darkened(0.2), 900)
		UI.parrafo_t(self, Vector2(346, 330), "Las protegidas solo se fotografían. Cada planta apuntada tiene su hueco en el jardín de Encina, junto al laboratorio de Badajoz.", 576, 20, UI.T_GRIS)
		UI.texto_t(self, Vector2(324, 664), "Aceptar: ver las plantas", 18, UI.T_GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)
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
	if pag_ficha == 1:
		_pintar_estudio(ids)
		return
	UI.texto_t(self, Vector2(324, 256), "Aceptar: su estudio", 16, UI.T_GRIS, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	UI.fila(self, Rect2(344, 100, 176, 176), Color("e4ecd6"), 16.0)
	UI.alimana(self, Arte.alimana(ids), Vector2(352, 108), 5.0)
	UI.texto_t(self, Vector2(540, 96), f["nombre"], 36, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(540, 146), f["nombre_comun"], 24)
	UI.texto_t(self, Vector2(540, 178), f["nombre_latin"], 22, UI.T_GRIS, -1, HORIZONTAL_ALIGNMENT_LEFT, 700)
	var tipo := Datos.nombre_tipo(f["tipo"])
	var wt := UI.ancho_t(tipo, 20) + 28
	UI.pastilla(self, Rect2(540, 214, wt, 32), tipo, 20, false, Datos.color_tipo(f["tipo"]), UI.BLANCO, false)
	UI.texto_t(self, Vector2(540 + wt + 14, 218), Datos.nombre_rareza(f["rareza"]), 22)
	UI.texto_t(self, Vector2(540, 252), (("Estudiada" if Estudio.estudiada(ids) else "Capturada") + ((" · " + Partida.marca_de(ids)) if Partida.marca_de(ids) != "" else "")) if _estado(ids) == "capturada" else ("Vista y estudiada" if Estudio.estudiada(ids) else "Vista, sin capturar"), 20, UI.OLIVA.darkened(0.25) if _estado(ids) == "capturada" else UI.T_GRIS)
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
		UI.parrafo_t(self, Vector2(346, max(y - 4, 640.0) if fuente.length() > 110 else max(y - 4, 656.0)), "Datos: " + fuente, 420 if fuente.length() <= 60 else 576, 16, UI.T_GRIS, 700, 2 if y > 600.0 else -1)

## El estudio de una alimaña (segunda página de su ficha): la tarea de la Dra. Blanco con sus pasos y, si ya está
## estudiada, la ficha ampliada (dónde vive, qué come, para qué sirve en el campo y cómo crece). Lo que no se sabe no sale.
func _pintar_estudio(ids: String) -> void:
	var f: Dictionary = Datos.alimanas[ids]
	UI.fila(self, Rect2(344, 100, 104, 104), Color("e4ecd6"), 14.0)
	UI.alimana(self, Arte.alimana(ids), Vector2(348, 104), 3.0)
	UI.texto_t(self, Vector2(466, 100), str(f["nombre"]), 32, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	var est: String = Estudio.estado(ids)
	var rot: String = {"estudiada": "Estudiada", "capturada": "Capturada", "vista": "Vista"}.get(est, "")
	var col: Color = {"estudiada": UI.OLIVA, "capturada": UI.PIZARRA}.get(est, UI.T_GRIS)
	UI.pastilla(self, Rect2(466, 150, UI.ancho_t(rot, 20) + 28, 32), rot, 20, false, col, UI.BLANCO, false)
	var y := 224.0
	UI.texto_t(self, Vector2(346, y), "TAREA DE ESTUDIO · DRA. BLANCO", 18, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	y += 32
	var pasos: Array = Estudio.pasos(ids)
	if pasos.is_empty():
		UI.parrafo_t(self, Vector2(346, y), "La Dra. Blanco todavía no pide nada de esta: no sale por la región.", 576, 20, UI.T_GRIS)
		y += 34
	for p in pasos:
		var r := Rect2(346, y + 2, 24, 24)
		draw_style_box(UI._estilo(UI.OLIVA if bool(p[1]) else UI.TARJETA, 6.0, 2.5, UI.T_TINTA), r)
		if bool(p[1]):
			draw_polyline(PackedVector2Array([r.position + Vector2(5, 12), r.position + Vector2(10, 18), r.position + Vector2(19, 6)]), UI.BLANCO, 3.0, true)
		UI.texto_t(self, Vector2(382, y), str(p[0]), 21, UI.T_TINTA if bool(p[1]) else UI.T_GRIS)
		y += 34
	if est == "estudiada":
		UI.texto_t(self, Vector2(346, y), "¡Estudiada!", 20, UI.OLIVA.darkened(0.2), -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		y += 40
		for par in Estudio.ficha(ids):
			UI.texto_t(self, Vector2(346, y), str(par[0]).to_upper(), 17, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			y += 24
			UI.parrafo_t(self, Vector2(346, y), str(par[1]), 576, 20)
			y += UI.alto_parrafo_t(str(par[1]), 576, 20) + 10
	else:
		UI.parrafo_t(self, Vector2(346, y + 8), "Cuando esté estudiada, aquí saldrá su ficha entera: dónde vive, qué come y cómo crece.", 576, 18, UI.T_GRIS)
	UI.texto_t(self, Vector2(324, 664), "Aceptar: volver a su ficha", 16, UI.T_GRIS, 600, HORIZONTAL_ALIGNMENT_RIGHT)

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

## El Herbario por dentro: a la izquierda las plantas (la que no se ha visto, «???» con su sitio) y a la derecha su ficha
## con la chapa: SE COGE, APUNTADA, PROTEGIDA · FOTO, VENENOSA o SIN VER. Arriba, cuántas van y la barra con los hitos.
func _pintar_herbario() -> void:
	var ps: Array = Herbario.plantas()
	var ch: Dictionary = Herbario.cuenta()
	UI.caja_p(self, Rect2(16, 80, 300, 622))
	for k in mini(VISIBLES, ps.size()):
		var i: int = k + maxi(0, sel_h - VISIBLES + 1)
		var p: Dictionary = ps[i]
		var y := 92.0 + k * 46
		if i == sel_h:
			UI.fila(self, Rect2(26, y - 2, 280, 44), UI.MIEL, 12.0)
		var visto: bool = Herbario.apuntada(str(p["id"]))
		UI.texto_t(self, Vector2(34, y + 6), "%02d" % (i + 1), 20, UI.T_GRIS)
		UI.texto_t(self, Vector2(74, y + 2), str(p["nombre"]) if visto else "???", 25, UI.T_TINTA if visto else UI.T_GRIS)
		if Herbario.en_foto(str(p["id"])):
			draw_circle(Vector2(290, y + 20), 9, UI.T_TINTA, true, -1.0, true)
			draw_circle(Vector2(290, y + 20), 7, UI.TEJA, true, -1.0, true)
		elif visto:
			draw_circle(Vector2(290, y + 20), 9, UI.T_TINTA, true, -1.0, true)
			draw_circle(Vector2(290, y + 20), 7, UI.OLIVA, true, -1.0, true)
	UI.caja_p(self, Rect2(324, 80, 620, 622))
	UI.texto_t(self, Vector2(346, 96), "Herbario", 22, UI.PIZARRA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(324, 98), "Apuntadas %d · En foto %d · de %d" % [int(ch["apuntadas"]), int(ch["fotos"]), int(ch["total"])], 18, UI.T_GRIS, 600, HORIZONTAL_ALIGNMENT_RIGHT)
	var rb := Rect2(346, 132, 576, 12)
	var pc: float = Herbario.porcentaje()
	draw_style_box(UI._estilo(Color("deded6"), 6.0, 2.0, UI.T_TINTA), rb)
	if pc > 0.0:
		draw_style_box(UI._estilo(Color("d9a63a"), 4.0, 0, Color("d9a63a")), Rect2(rb.position + Vector2(2, 2), Vector2(maxf(8.0, (rb.size.x - 4.0) * pc / 100.0), 8)))
	for h in [25, 50, 75]:
		draw_line(Vector2(rb.position.x + rb.size.x * h / 100.0, rb.position.y - 3), Vector2(rb.position.x + rb.size.x * h / 100.0, rb.end.y + 3), UI.T_TINTA, 2.0)
	var pl: Dictionary = ps[clampi(sel_h, 0, ps.size() - 1)]
	var tengo: bool = Herbario.apuntada(str(pl["id"]))
	UI.fila(self, Rect2(344, 170, 176, 176), Color("e4ecd6") if tengo else Color("e6e6e0"), 16.0)
	var tex: Texture2D = Arte.textura(str(pl["dibujo"])) if tengo else null
	if tex != null:
		draw_texture_rect(tex, Rect2(344 + 24, 170 + 24, 128, 128), false)
	else:
		UI.texto_t(self, Vector2(344, 226), "?", 64, UI.T_GRIS, 176, HORIZONTAL_ALIGNMENT_CENTER, 900)
	UI.texto_t(self, Vector2(540, 176), str(pl["nombre"]) if tengo else "???", 34, UI.T_TINTA if tengo else UI.T_GRIS, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.parrafo_t(self, Vector2(540, 228), str(pl["sitio"]), 380, 22, UI.T_GRIS)
	var chapa: String = Herbario.etiqueta(pl)
	var col: Color = {"SE COGE": Color("d9a63a"), "APUNTADA": UI.OLIVA, "PROTEGIDA · FOTO": UI.TEJA, "VENENOSA · SOLO MIRAR": UI.PIZARRA}.get(chapa, UI.T_GRIS)
	UI.pastilla(self, Rect2(540, 296, UI.ancho_t(chapa, 18) + 28, 32), chapa, 18, false, col, UI.BLANCO, false)
	if tengo:
		UI.parrafo_t(self, Vector2(346, 376), str(pl["texto"]), 576, 24)
		if Herbario.en_foto(str(pl["id"])):
			UI.texto_t(self, Vector2(346, 470), "La tienes en foto.", 20, UI.TEJA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	else:
		UI.parrafo_t(self, Vector2(346, 376), "Todavía no la has apuntado. Mírala de cerca cuando la encuentres.", 576, 24, UI.T_GRIS)
	UI.texto_t(self, Vector2(324, 664), "Toca Volver para salir del herbario. Las protegidas solo se fotografían.", 16, UI.T_GRIS, 620, HORIZONTAL_ALIGNMENT_CENTER)
