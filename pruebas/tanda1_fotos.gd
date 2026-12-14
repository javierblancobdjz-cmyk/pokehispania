extends Node
## Capturas de la tanda 1 (con ventana, móvil en vertical):
##   godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/tanda1_fotos.gd --tactil=1 --guardado=<copia> --fotos=<carpeta>
## Deja: hierba_tira.png (los tres dibujos de la mata, seguidos), hierba_movil.png, revancha_bocadillo.png,
## revancha_pregunta.png y menu_sonido.png. Pone a mano la mata, la bandera de vencido y los pasos.

const UI = preload("res://codigo/ui.gd")
var P
var M
var carpeta := ""

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	carpeta = str(Partida.args.get("fotos", "res://pruebas/_tmp"))
	_correr.call_deferred()

func cuadros(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame

func imagen() -> Image:
	await cuadros(4)
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func foto(nombre: String) -> void:
	var img: Image = await imagen()
	img.save_png(carpeta.path_join(nombre + ".png"))
	print("FOTO ", carpeta.path_join(nombre + ".png"))

func _correr() -> void:
	await cuadros(8)
	P.pulsar("aceptar")
	await cuadros(8)
	Datos._noche_forzada = 0
	var H = HierbaViva
	# --- la mata
	M.cargar_mapa("vegas", int(Partida.datos["x"]), int(Partida.datos["y"]), "abajo")
	var mata := Vector2i(-1, -1)
	for y in M.alto:
		for x in M.ancho:
			if mata.x < 0 and H.zona_en(M, x, y) != "" and H.zona_en(M, x + 1, y) != "" and H.zona_en(M, x, y + 1) != "" and M.transitable(x - 1, y + 2) and not M.casilla(x - 1, y + 2).get("encuentro", false):
				mata = Vector2i(x, y)
	if mata.x < 0:
		mata = H.matas_a_la_vista(M)[0]
	else:
		M.cargar_mapa("vegas", mata.x - 1, mata.y + 2, "arriba")
	await cuadros(4)
	H.agitar(M, mata)
	H.mata_t = 999.0
	var trozos: Array = []
	for k in [1, 0, 2]:
		H.dibujo_fijo = k
		M.queue_redraw()
		var img: Image = await imagen()
		if k == 1:
			img.save_png(carpeta.path_join("hierba_movil.png"))
		var f: float = img.get_width() / get_viewport().get_visible_rect().size.x
		var esquina: Vector2 = ((Vector2(mata) * M.T - M.camara()) * M.scale.x + P.marco.position) * f
		var lado: float = M.T * M.scale.x * f
		var r := Rect2i(Vector2i(esquina - Vector2(lado, lado)), Vector2i(Vector2(lado, lado) * 3.0)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))
		var trozo: Image = img.get_region(r)
		trozo.resize(trozo.get_width() * 3, trozo.get_height() * 3, Image.INTERPOLATE_NEAREST)
		trozos.append(trozo)
	var tira := Image.create(trozos[0].get_width() * 3 + 16, trozos[0].get_height(), false, trozos[0].get_format())
	tira.fill(Color.WHITE)
	for i in 3:
		tira.blit_rect(trozos[i], Rect2i(Vector2i.ZERO, trozos[i].get_size()), Vector2i(i * (trozos[0].get_width() + 8), 0))
	tira.save_png(carpeta.path_join("hierba_tira.png"))
	H.dibujo_fijo = -1
	H.quitar()
	# --- la revancha
	M.cargar_mapa("siberia", 1, 1, "abajo")
	var g := {}
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == "guarda_coto":
			g = o
	Partida.poner_bandera("vencido_guarda_coto")
	Partida.datos["banderas"]["rev_guarda_coto"] = int(Partida.datos["pasos"]) - Revanchas.pasos_de_espera()
	var puesto := false
	for d in ["arriba", "izquierda", "derecha", "abajo"]:
		var c: Vector2i = Vector2i(int(g["x"]), int(g["y"])) - M.VEC[d] * 2
		var c1: Vector2i = Vector2i(int(g["x"]), int(g["y"])) - M.VEC[d]
		if not puesto and M.transitable(c.x, c.y) and M.transitable(c1.x, c1.y):
			M.cargar_mapa("siberia", c.x, c.y, d)
			puesto = true
			await cuadros(4)
			M.rotulo_t = 0.0
			await foto("revancha_bocadillo")
			M.paso(d)
			await cuadros(4)
			P.pulsar("aceptar")
			await cuadros(6)
			await foto("revancha_pregunta")
			P.pulsar("cancelar")
			await cuadros(4)
			P.pulsar("aceptar")
			await cuadros(4)
	# --- el menú
	while not P.pila.is_empty():
		P.pulsar("aceptar")
		await cuadros(2)
	P.pulsar("menu")
	await cuadros(6)
	await foto("menu_sonido")
	print("HIJOS DE SONIDO ", Sonido.get_child_count(), " sonando ", Sonido.sonando)
	get_tree().quit()
