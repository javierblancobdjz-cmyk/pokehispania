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

## Se viaja a los sitios ya pisados; también al propio, si se está en otro de sus mapas (dentro del jaral, en una casa):
## deja en su entrada.
func se_puede_viajar(id: String) -> bool:
	return str(sitios[id].get("mapa", "")) != "" and visitado(id) and (id != sitio_actual() or not en_la_entrada(id))

## ¿Está ya el jugador en el mapa principal de ese sitio? (entonces viajar a él no llevaría a ninguna parte)
func en_la_entrada(id: String) -> bool:
	return str(Partida.datos.get("mapa", "")) == str(sitios[id].get("mapa", ""))

## El sitio donde está el siguiente paso de la misión ("" si no hay o no cae en ningún sitio del mapa).
func sitio_de_mision() -> String:
	var paso: Dictionary = Misiones.paso_siguiente()
	if paso.is_empty():
		return ""
	for id in sitios:
		if (sitios[id].get("mapas", []) as Array).has(str(paso["mapa"])):
			return id
	return ""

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
				aviso = "Ya estás aquí."  # solo en el mapa principal del sitio; desde dentro (el jaral, una casa) sí se viaja a su entrada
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
			if en_tierra:
				for e in Datos.region.get("embalses", []):
					# Embalses: un óvalo de agua con la orilla más clara.
					var d := Vector2((p.x - float(e["x"]) * ancho) / (float(e["rx"]) * ancho), (p.y - float(e["y"]) * alto) / (float(e["ry"]) * alto)).length()
					if d <= 1.0 + 0.12 * ((azar % 3) - 1):
						c = Color("3f8fc0") if d < 0.72 else Color("8fc7e8")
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
	var mision := sitio_de_mision()
	if mision != "":
		# Arriba a la derecha: qué misión es y dónde cae su siguiente paso.
		var paso: Dictionary = Misiones.paso_siguiente()
		var donde := str(sitios[mision].get("corto", sitios[mision]["nombre"]))
		var aviso_tex := Arte.textura("iconos/sitio_mision")
		var la := UI.lado_entero(7.0, 21.0)
		var rotulo_m := "«%s»: %s" % [str(paso["mision"]["titulo"]), donde]
		var tam_m := 22
		while tam_m > 16 and UI.ancho_texto(rotulo_m, tam_m) > 500.0:
			tam_m -= 2
		var x_m := 926.0 - UI.ancho_texto(rotulo_m, tam_m)
		UI.texto(self, Vector2(x_m, 42.0 - tam_m * 0.72), rotulo_m, tam_m, UI.GRIS)
		if aviso_tex != null:
			draw_texture_rect(aviso_tex, Rect2(((Vector2(x_m - la - 10.0, 42.0 - la * 9.0 / 14.0)) * UI.factor).round() / UI.factor, Vector2(la, la * 9.0 / 7.0)), false)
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
		# Icono según el tipo de sitio (ciudad, campo, jaral), a píxeles enteros, dentro de su cuadro.
		var icono := Arte.textura("iconos/sitio_" + str(n.get("tipo", "")))
		var lado_icono := UI.lado_entero(9.0, 27.0 if not bool(n.get("pequeno", false)) else 18.0)
		var lado := (lado_icono + 6.0) if icono != null else (22.0 if not bool(n.get("pequeno", false)) else 16.0)
		var r := Rect2(((p - Vector2(lado, lado) / 2.0) * UI.factor).round() / UI.factor, Vector2(lado, lado))
		if i == sel:
			draw_rect(r.grow(8), UI.OCRE)
		draw_rect(r.grow(3), UI.TINTA)
		draw_rect(r, UI.ROJO if id == aqui else (UI.PAPEL if conocido else Color("c0d8e0")))
		if icono != null:
			draw_texture_rect(icono, Rect2(r.position + Vector2(3, 3), Vector2(lado_icono, lado_icono)), false, Color.WHITE if conocido or id == aqui else Color(1, 1, 1, 0.45))
		if id == mision:
			# Aquí está el siguiente paso de la misión: aviso amarillo, como el de las personas.
			var aviso_tex := Arte.textura("iconos/sitio_mision")
			if aviso_tex != null:
				var la := UI.lado_entero(7.0, 21.0)
				var x_aviso: float = (r.position.x - 7.0 - la) if str(n.get("rotulo", "")) == "derecha" else (r.end.x + 7.0)  # al otro lado del nombre
				var pa := ((Vector2(x_aviso, r.position.y + lado / 2.0 - la * 9.0 / 14.0)) * UI.factor).round() / UI.factor
				draw_texture_rect(aviso_tex, Rect2(pa, Vector2(la, la * 9.0 / 7.0)), false)
		var nombre := str(n.get("corto", n["nombre"])).to_upper() if conocido or str(n.get("mapa", "")) == "" else "¿?"
		var tam := 20
		var ancho_n := UI.ancho_texto(nombre, tam) + 16
		var caja_n := Rect2(clampf(p.x - ancho_n / 2.0, CAJA.position.x + 4, CAJA.end.x - ancho_n - 4), (p.y - lado / 2.0 - 38) if str(n.get("rotulo", "")) == "arriba" else (p.y + lado / 2.0 + 8), ancho_n, 30)
		if str(n.get("rotulo", "")) == "derecha":
			caja_n.position = Vector2(minf(p.x + lado / 2.0 + 10, CAJA.end.x - ancho_n - 4), p.y - 15)
		UI.panel(self, caja_n, UI.PAPEL if conocido else Color("c0d8e0"), UI.ROJO if id == aqui else UI.TINTA, 3)
		UI.texto(self, caja_n.position + Vector2(8, 3), nombre, tam, UI.TINTA if conocido else UI.GRIS)
	# Península: todavía no
	var texto_pen := "Península · próximamente"
	var ancho_pen := UI.ancho_texto(texto_pen, 18) + 24.0  # la caja mide lo que mida el rótulo
	var pen := Rect2(CAJA.end - Vector2(ancho_pen + 10.0, 50), Vector2(ancho_pen, 40))
	UI.panel(self, pen, Color("a8b5b2"), UI.GRIS, 3)
	UI.texto(self, pen.position + Vector2(12, 7), texto_pen, 18, UI.GRIS)
	# Franja de abajo
	UI.panel(self, Rect2(16, 606, 928, 102))
	if orden.is_empty():
		return
	var ids: String = orden[sel]
	var ns: Dictionary = sitios[ids]
	var titulo := "%s  ·  %s" % [str(Datos.region.get("nombre", "")), str(ns["nombre"]) if visitado(ids) or str(ns.get("mapa", "")) == "" else "¿?"]
	UI.texto(self, Vector2(38, 614), titulo, 28)
	var linea := aviso
	if linea == "" and ids == mision and ids != aqui:
		linea = "Aquí sigue tu misión. " + ("Aceptar: viajar.  " if se_puede_viajar(ids) else ("Hay que llegar andando.  " if str(ns.get("mapa", "")) != "" else ""))
	elif linea == "":
		if ids == aqui and se_puede_viajar(ids):
			linea = "Estás en esta zona. Aceptar: volver a su entrada."
		elif ids == aqui:
			linea = "Estás aquí. " + str(ns.get("nota", ""))
		elif se_puede_viajar(ids):
			linea = "Aceptar: viajar.  " + str(ns.get("nota", ""))
		elif str(ns.get("mapa", "")) == "":
			linea = str(ns.get("nota", "Todavía sin dibujar."))
		else:
			linea = "Sin descubrir. Hay que llegar andando."
	UI.parrafo(self, Vector2(38, 652), linea, 884, 22, UI.ROJO if aviso != "" else UI.GRIS)
