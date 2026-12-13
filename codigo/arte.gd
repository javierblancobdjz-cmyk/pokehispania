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
