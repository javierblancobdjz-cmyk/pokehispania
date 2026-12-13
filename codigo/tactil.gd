extends CanvasLayer
## Botones en pantalla para jugar con el dedo: cruceta, A (aceptar), B (atrás) y M (menú).
## Se colocan en los márgenes que deja el juego: a los lados en horizontal, debajo en vertical.

const UI = preload("res://codigo/ui.gd")

var botones := {}

func _ready() -> void:
	layer = 10
	for d in [["arriba", "▲"], ["abajo", "▼"], ["izquierda", "◀"], ["derecha", "▶"], ["aceptar", "A"], ["cancelar", "B"], ["menu", "M"]]:
		var b := TouchScreenButton.new()
		b.action = d[0]
		b.texture_normal = _disco(d[0], false)
		b.texture_pressed = _disco(d[0], true)
		add_child(b)
		botones[d[0]] = b

func mostrar_botones(si: bool) -> void:
	for a in botones:
		botones[a].visible = si

func _disco(accion: String, pulsado: bool) -> ImageTexture:
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fondo := Color("f0f3e6") if not pulsado else Color("e0a030")
	fondo.a = 0.82
	var borde := Color("14201b")
	var c := Vector2(n / 2.0 - 0.5, n / 2.0 - 0.5)
	for y in n:
		for x in n:
			var dist := Vector2(x, y).distance_to(c)
			if dist <= n / 2.0 - 1:
				img.set_pixel(x, y, borde if dist > n / 2.0 - 7 else fondo)
	# Marca: flecha o letra hecha con píxeles gordos
	var marcas := {
		"arriba": ["...#...", "..###..", ".#####.", "#######"],
		"abajo": ["#######", ".#####.", "..###..", "...#..."],
		"izquierda": ["...#", "..##", ".###", "####", ".###", "..##", "...#"],
		"derecha": ["#...", "##..", "###.", "####", "###.", "##..", "#..."],
		"aceptar": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
		"cancelar": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
		"menu": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#"],
	}
	var m: Array = marcas[accion]
	var px := 6
	var ox := int((n - str(m[0]).length() * px) / 2.0)
	var oy := int((n - m.size() * px) / 2.0)
	for fy in m.size():
		for fx in str(m[fy]).length():
			if str(m[fy])[fx] == "#":
				for dy in px:
					for dx in px:
						img.set_pixel(ox + fx * px + dx, oy + fy * px + dy, borde)
	return ImageTexture.create_from_image(img)

## zona_juego: rectángulo que ocupa el juego dentro de la ventana; ventana: tamaño total.
func colocar(zona_juego: Rect2, ventana: Vector2) -> void:
	var margen_lado := zona_juego.position.x
	var margen_abajo := ventana.y - zona_juego.end.y
	var t := 1.0          # tamaño de botón respecto a 96 px
	var cruz: Vector2     # centro de la cruceta
	var ab: Vector2       # centro del grupo A/B
	if margen_abajo >= 300 and ventana.y > ventana.x:          # móvil en vertical: mandos debajo del juego
		t = clampf(ventana.x / 960.0 * 1.55, 1.0, 1.6)
		var cy := zona_juego.end.y + minf(margen_abajo * 0.5, 520.0)
		cruz = Vector2(ventana.x * 0.25, cy)
		ab = Vector2(ventana.x * 0.77, cy)
	elif margen_lado >= 150:         # móvil en horizontal: mandos a los lados
		t = clampf(margen_lado / 300.0, 0.75, 1.5)
		cruz = Vector2(margen_lado / 2.0, ventana.y * 0.62)
		ab = Vector2(ventana.x - margen_lado / 2.0, ventana.y * 0.62)
	else:                            # sin márgenes: encima del juego, en las esquinas
		t = 0.95
		cruz = Vector2(150, ventana.y - 330)
		ab = Vector2(ventana.x - 140, ventana.y - 330)
	var lado := 96.0 * t
	var paso := lado * 0.98
	var pos := {
		"arriba": cruz + Vector2(0, -paso), "abajo": cruz + Vector2(0, paso),
		"izquierda": cruz + Vector2(-paso, 0), "derecha": cruz + Vector2(paso, 0),
		"aceptar": ab + Vector2(paso * 0.6, -paso * 0.35), "cancelar": ab + Vector2(-paso * 0.6, paso * 0.35),
		"menu": ab + Vector2(0, -paso * 1.75),
	}
	for a in botones:
		var b: TouchScreenButton = botones[a]
		b.scale = Vector2(t, t)
		b.position = pos[a] - Vector2(lado, lado) / 2.0
