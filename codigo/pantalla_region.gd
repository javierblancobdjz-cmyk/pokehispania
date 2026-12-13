extends Control
## Mapa de la región (Menú > Mapa): dónde está el jugador y a qué sitios ya visitados puede viajar.
## Todo sale de datos/region.json; el dibujo se hace aquí a cuadros gordos, con colores de la paleta del juego.
## Emite cerrado(id del sitio al que se viaja), o cerrado("") si solo se cierra.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

const CAJA := Rect2(16, 80, 928, 514)   ## recuadro del mapa
const CELDA := 8                        ## tamaño de cada cuadro del dibujo

var orden: Array = []
var sitios := {}
var sel := 0
var aviso := ""
var fondo: Texture2D

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	sitios = Datos.region.get("sitios", {})
	for id in Datos.region.get("orden", sitios.keys()):
		if sitios.has(id):
			orden.append(id)
	var aqui := sitio_actual()
	sel = max(0, orden.find(aqui))
	fondo = _pintar_fondo()

## El sitio de la región al que pertenece el mapa donde está el jugador ("" si ninguno).
func sitio_actual() -> String:
	var mapa := str(Partida.datos.get("mapa", ""))
	for id in sitios:
		if (sitios[id].get("mapas", []) as Array).has(mapa):
			return id
	return ""

## Un sitio está descubierto cuando se ha pisado alguno de sus mapas.
func visitado(id: String) -> bool:
	var v = Partida.datos.get("visitados", {})
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for m in sitios[id].get("mapas", []):
		if v.has(m):
			return true
	return false

func se_puede_viajar(id: String) -> bool:
	return str(sitios[id].get("mapa", "")) != "" and visitado(id) and id != sitio_actual()

func entrada(a: String) -> void:
	var n := orden.size()
	if n == 0:
		cerrado.emit("")
		return
	match a:
		"arriba", "izquierda":
			sel = (sel - 1 + n) % n
			aviso = ""
		"abajo", "derecha":
			sel = (sel + 1) % n
			aviso = ""
		"aceptar":
			var id: String = orden[sel]
			if se_puede_viajar(id):
				cerrado.emit(id)
				return
			if id == sitio_actual():
				aviso = "Ya estás aquí."
			elif str(sitios[id].get("mapa", "")) == "":
				aviso = "Ese sitio todavía no está dibujado."
			else:
				aviso = "Todavía no has llegado andando. Solo se viaja a sitios que ya conoces."
		"cancelar", "menu":
			cerrado.emit("")
			return
	queue_redraw()

func _punto(p: Variant) -> Vector2:
	return CAJA.position + Vector2(float(p[0]) * CAJA.size.x, float(p[1]) * CAJA.size.y)

func _dentro(p: Vector2, poli: PackedVector2Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, poli)

func _cerca_de_linea(p: Vector2, puntos: Array, radio: float) -> bool:
	for i in puntos.size() - 1:
		var a: Vector2 = puntos[i]
		var b: Vector2 = puntos[i + 1]
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) <= radio:
			return true
	return false

## Dibuja la región a cuadros: tierra de fuera, Extremadura, ríos y caminos.
func _pintar_fondo() -> Texture2D:
	var ancho := int(CAJA.size.x / CELDA)
	var alto := int(CAJA.size.y / CELDA)
	var img := Image.create(ancho, alto, false, Image.FORMAT_RGBA8)
	var poli := PackedVector2Array()
	for p in Datos.region.get("silueta", []):
		poli.append(Vector2(float(p[0]) * ancho, float(p[1]) * alto))
	var rios: Array = []
	for r in Datos.region.get("rios", []):
		var pts: Array = []
		for p in r.get("puntos", []):
			pts.append(Vector2(float(p[0]) * ancho, float(p[1]) * alto))
		rios.append(pts)
	var caminos: Array = []
	for c in Datos.region.get("caminos", []):
		if sitios.has(c[0]) and sitios.has(c[1]):
			caminos.append([Vector2(float(sitios[c[0]]["x"]) * ancho, float(sitios[c[0]]["y"]) * alto), Vector2(float(sitios[c[1]]["x"]) * ancho, float(sitios[c[1]]["y"]) * alto)])
	for s in Datos.region.get("salidas", []):
		if sitios.has(s.get("desde", "")):
			var d: Dictionary = sitios[s["desde"]]
			caminos.append([Vector2(float(d["x"]) * ancho, float(d["y"]) * alto), Vector2(float(s["x"]) * ancho, float(s["y"]) * alto)])
	var fuera := [Color("ead29f"), Color("d9bd85")]
	var tierra := [Color("74c365"), Color("8ad276"), Color("58ad4e")]
	for y in alto:
		for x in ancho:
			var p := Vector2(x + 0.5, y + 0.5)
			var azar := (x * 73 + y * 151 + (x * y) % 7) % 11
			var c: Color = fuera[1 if azar < 2 else 0]
			var en_tierra := _dentro(p, poli)
			if en_tierra:
				c = tierra[1 if azar < 2 else (2 if azar == 5 else 0)]
				# Borde oscuro: un cuadro de tierra que toca fuera.
				for v in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
					if not _dentro(p + v, poli):
						c = Color("2f6b3a")
						break
			for r in rios:
				if _cerca_de_linea(p, r, 0.9):
					c = Color("3f8fc0") if en_tierra else Color("8fc7e8")
			for cam in caminos:
				if _cerca_de_linea(p, cam, 0.7):
					c = Color("f7efd9")
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)

func _draw() -> void:
	draw_rect(Rect2(0, -900, 960, 2520), Color("5a9a52"))
	UI.panel(self, Rect2(16, 12, 928, 60))
	UI.texto(self, Vector2(38, 22), "Mapa  ·  %s" % str(Datos.region.get("nombre", "")), 32)
	UI.panel(self, CAJA.grow(6))
	if fondo != null:
		draw_texture_rect(fondo, CAJA, false)
	var aqui := sitio_actual()
	# Salidas de la región (Portugal, el Jerte)
	for s in Datos.region.get("salidas", []):
		var ps := _punto([s["x"], s["y"]])
		var ancho_s := UI.ancho_texto(str(s["nombre"]), 20) + 20
		var caja_s := Rect2(clampf(ps.x - ancho_s / 2.0, CAJA.position.x + 4, CAJA.end.x - ancho_s - 4), ps.y - 16, ancho_s, 32)
		UI.panel(self, caja_s, Color("d9bd85"), UI.TINTA, 3)
		UI.texto(self, caja_s.position + Vector2(10, 3), str(s["nombre"]), 20)
	# Sitios
	for i in orden.size():
		var id: String = orden[i]
		var n: Dictionary = sitios[id]
		var p := _punto([n["x"], n["y"]])
		var conocido := visitado(id)
		var lado := 22.0 if not bool(n.get("pequeno", false)) else 16.0
		var r := Rect2(p - Vector2(lado, lado) / 2.0, Vector2(lado, lado))
		if i == sel:
			draw_rect(r.grow(8), UI.OCRE)
		draw_rect(r.grow(3), UI.TINTA)
		draw_rect(r, UI.ROJO if id == aqui else (UI.PAPEL if conocido else UI.GRIS))
		var nombre := str(n.get("corto", n["nombre"])).to_upper() if conocido or str(n.get("mapa", "")) == "" else "¿?"
		var tam := 20
		var ancho_n := UI.ancho_texto(nombre, tam) + 16
		var caja_n := Rect2(clampf(p.x - ancho_n / 2.0, CAJA.position.x + 4, CAJA.end.x - ancho_n - 4), (p.y - lado / 2.0 - 38) if str(n.get("rotulo", "")) == "arriba" else (p.y + lado / 2.0 + 8), ancho_n, 30)
		UI.panel(self, caja_n, UI.PAPEL if conocido else Color("c0d8e0"), UI.ROJO if id == aqui else UI.TINTA, 3)
		UI.texto(self, caja_n.position + Vector2(8, 3), nombre, tam, UI.TINTA if conocido else UI.GRIS)
	# Península: todavía no
	var pen := Rect2(CAJA.end - Vector2(250, 50), Vector2(240, 40))
	UI.panel(self, pen, Color("a8b5b2"), UI.GRIS, 3)
	UI.texto(self, pen.position + Vector2(12, 7), "Península · próximamente", 18, UI.GRIS)
	# Franja de abajo
	UI.panel(self, Rect2(16, 606, 928, 102))
	if orden.is_empty():
		return
	var ids: String = orden[sel]
	var ns: Dictionary = sitios[ids]
	var titulo := "%s  ·  %s" % [str(Datos.region.get("nombre", "")), str(ns["nombre"]) if visitado(ids) or str(ns.get("mapa", "")) == "" else "¿?"]
	UI.texto(self, Vector2(38, 614), titulo, 28)
	var linea := aviso
	if linea == "":
		if ids == aqui:
			linea = "Estás aquí. " + str(ns.get("nota", ""))
		elif se_puede_viajar(ids):
			linea = "Aceptar: viajar.  " + str(ns.get("nota", ""))
		elif str(ns.get("mapa", "")) == "":
			linea = str(ns.get("nota", "Todavía sin dibujar."))
		else:
			linea = "Sin descubrir. Hay que llegar andando."
	UI.parrafo(self, Vector2(38, 652), linea, 884, 22, UI.ROJO if aviso != "" else UI.GRIS)
