extends SceneTree
## Prepara un dibujo PNG de una alimaña para el juego: lo recorta a lo dibujado, lo pone en un cuadro
## con los pies abajo y centrado, y lo deja en arte/alimanas/<id>.png.
##
##   godot --headless --path . -s herramientas/dibujo_png.gd -- <origen.png> <id> suave      (ilustración: se reduce con suavizado a 128 px)
##   godot --headless --path . -s herramientas/dibujo_png.gd -- <origen.png> <id> pixel 8    (pixel art ampliado ×8: se devuelve a su punto exacto)
##   godot --headless --path . -s herramientas/dibujo_png.gd -- <origen.png> <id> pixelar 48 (ilustración pasada a pixel art de ese lado: borde duro y pocos colores)
##
## El dibujo tiene que ser transparente por fuera y mirar a la izquierda. Después: godot --headless --path . --import

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	if a.size() < 3:
		print("uso: -- <origen.png> <id> suave | pixel <aumento>")
		quit(2); return
	var img := Image.load_from_file(a[0])
	if img == null:
		print("no se puede leer ", a[0]); quit(1); return
	img.convert(Image.FORMAT_RGBA8)
	if a[2] == "pixel":
		var k := int(a[3]) if a.size() > 3 else 8
		img.resize(img.get_width() / k, img.get_height() / k, Image.INTERPOLATE_NEAREST)
	# Lo casi transparente, fuera: evita halos y que el recorte se quede grande.
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.12:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	var r := img.get_used_rect()
	if r.size.x == 0:
		print("el dibujo está vacío"); quit(1); return
	var rec := img.get_region(r)
	var lado: int
	if a[2] == "pixel":
		lado = int(ceil(float(max(r.size.x, r.size.y)) / 0.94))
		lado += lado % 2
	elif a[2] == "pixelar":
		var n := int(a[3]) if a.size() > 3 else 48
		var fp: float = float(n) * 0.94 / float(max(r.size.x, r.size.y))
		rec.resize(max(1, int(round(r.size.x * fp))), max(1, int(round(r.size.y * fp))), Image.INTERPOLATE_LANCZOS)
		var tinta := Color("14201b")
		for y in rec.get_height():
			for x in rec.get_width():
				var c := rec.get_pixel(x, y)
				if c.a < 0.5:
					rec.set_pixel(x, y, Color(0, 0, 0, 0))
					continue
				# pocos colores: cada canal a 10 escalones
				rec.set_pixel(x, y, Color(roundf(c.r * 9.0) / 9.0, roundf(c.g * 9.0) / 9.0, roundf(c.b * 9.0) / 9.0, 1.0))
		# contorno limpio con la tinta del juego: todo punto del borde, y lo ya muy oscuro
		var copia: Image = rec.duplicate()
		for y in rec.get_height():
			for x in rec.get_width():
				var c: Color = copia.get_pixel(x, y)
				if c.a < 0.5:
					continue
				var borde: bool = x == 0 or y == 0 or x == rec.get_width() - 1 or y == rec.get_height() - 1
				if not borde:
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if copia.get_pixel(x + d.x, y + d.y).a < 0.5:
							borde = true
				if borde or c.get_luminance() < 0.17:
					rec.set_pixel(x, y, tinta)
		lado = n + n % 2
	else:
		lado = 128
		var f: float = 120.0 / float(max(r.size.x, r.size.y))
		rec.resize(max(1, int(round(r.size.x * f))), max(1, int(round(r.size.y * f))), Image.INTERPOLATE_LANCZOS)
		rec.fix_alpha_edges()
	var fin := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	fin.fill(Color(0, 0, 0, 0))
	var pie := int(round(lado * 2.0 / 32.0))
	fin.blit_rect(rec, Rect2i(Vector2i.ZERO, rec.get_size()), Vector2i((lado - rec.get_width()) / 2, lado - pie - rec.get_height()))
	var destino := "res://arte/alimanas/%s.png" % a[1]
	fin.save_png(destino)
	print("%s: %d x %d (dibujado %d x %d) -> %s" % [a[1], lado, lado, rec.get_width(), rec.get_height(), destino])
	quit(0)
