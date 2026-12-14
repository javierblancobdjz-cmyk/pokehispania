extends Node
## Convierte los dibujos de texto de arte/ en texturas. Un carácter = un color de arte/paleta.txt.

var paleta := {}
var _cache := {}

func _ready() -> void:
	var f := FileAccess.open("res://arte/paleta.txt", FileAccess.READ)
	if f == null:
		push_error("Falta arte/paleta.txt")
		return
	for l in f.get_as_text().split("\n"):
		if l.length() < 3 or l.begins_with("//"):
			continue
		var valor := l.substr(2).strip_edges()
		paleta[l[0]] = Color(0, 0, 0, 0) if valor == "transparente" else Color(valor)

## Devuelve la textura de arte/<rel>.txt, o null si no existe.
func textura(rel: String) -> Texture2D:
	if _cache.has(rel):
		return _cache[rel]
	var tex: Texture2D = null
	var f := FileAccess.open("res://arte/%s.txt" % rel, FileAccess.READ)
	if f != null:
		var filas: Array = []
		var ancho := 0
		for l in f.get_as_text().split("\n"):
			l = l.strip_edges(false, true)
			if l == "" or l.begins_with("//"):
				continue
			filas.append(l)
			ancho = max(ancho, l.length())
		if not filas.is_empty():
			var img := Image.create(ancho, filas.size(), false, Image.FORMAT_RGBA8)
			img.fill(Color(0, 0, 0, 0))
			for y in filas.size():
				var fila: String = filas[y]
				for x in fila.length():
					img.set_pixel(x, y, paleta.get(fila[x], Color(1, 0, 1)))
			tex = ImageTexture.create_from_image(img)
	_cache[rel] = tex
	return tex

## Dibujo de una alimaña; si no tiene, uno genérico (para que una fila nueva en la tabla ya funcione).
## Si hay un PNG (arte/alimanas/<id>.png, hecho con herramientas/dibujo_png.gd) manda sobre el dibujo de texto.
func alimana(id: String) -> Texture2D:
	var clave := "png:" + id
	if not _cache.has(clave):
		var ruta := "res://arte/alimanas/%s.png" % id
		_cache[clave] = load(ruta) if ResourceLoader.exists(ruta) else null
	if _cache[clave] != null:
		return _cache[clave]
	var t := textura("alimanas/" + id)
	if t == null:
		t = textura("alimanas/_generica")
	return t

## El dibujo normal de 32 × 32 (el de texto), aunque haya un PNG: es el que se ve en el combate del móvil.
func alimana_txt(id: String) -> Texture2D:
	var t := textura("alimanas/" + id)
	return t if t != null else alimana(id)

## Dibujo de algo que anda, en su paso n (1 o 2). Si hay fichero propio (arte/<rel>_paso1.txt y _paso2.txt) es ese;
## si no, se saca del dibujo quieto: las tres filas de abajo son las piernas (o las patas) y en cada paso se recoge
## una mitad: el paso 1 levanta las de la derecha del dibujo y el paso 2 las de la izquierda. Así cualquier persona
## o animal del mapa anda sin tener que dibujarle los pasos a mano.
func paso(rel: String, n: int) -> Texture2D:
	var clave := "%s_paso%d" % [rel, n]
	if _cache.has(clave):
		return _cache[clave]
	var tex := textura(clave)
	if tex == null:
		var quieto := textura(rel)
		if quieto != null:
			tex = _paso_sacado(quieto.get_image(), n)
		_cache[clave] = tex
	return tex

func _paso_sacado(img: Image, n: int) -> Texture2D:
	var w := img.get_width()
	var h := img.get_height()
	var abajo := -1  # la última fila con algo pintado: ahí están los pies
	for y in range(h - 1, -1, -1):
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				abajo = y
				break
		if abajo >= 0:
			break
	if abajo < 3:
		return ImageTexture.create_from_image(img)
	var x0 := w
	var x1 := -1
	for y in range(abajo - 2, abajo + 1):
		for x in w:
			if img.get_pixel(x, y).a > 0.0:
				x0 = mini(x0, x)
				x1 = maxi(x1, x)
	var medio := (x0 + x1 + 1) / 2
	var r: Image = img.duplicate()
	var desde := medio if n == 1 else x0
	var hasta := x1 + 1 if n == 1 else medio
	# La pierna que se recoge: el pie sube dos puntos (queda pegado al cuerpo) y debajo se cierra con contorno.
	for x in range(desde, hasta):
		var pie := img.get_pixel(x, abajo)
		r.set_pixel(x, abajo - 2, pie)
		r.set_pixel(x, abajo - 1, paleta.get("k", Color.BLACK) if pie.a > 0.0 else Color(0, 0, 0, 0))
		r.set_pixel(x, abajo, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(r)
