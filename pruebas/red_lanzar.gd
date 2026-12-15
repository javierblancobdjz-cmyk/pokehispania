extends Node
## Prueba de la ANIMACIÓN DE LANZAR LA RED (15-12): vuela enrollada en arco, se abre, cae como campana encima de la
## alimaña (que se ve debajo), se mece en cada forcejeo y al final se cierra con brillo o sale despedida.
## Uso: godot --headless --path . -- --prueba=res://pruebas/red_lanzar.gd --guardado=<copia de la partida de humo>
## Con ventana y --fotos=<carpeta> (móvil: --resolution 540x1170 --tactil=1 --ritmo=1) saca tiras de fotogramas.
const Combate = preload("res://codigo/combate.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var fallos := 0
var fotos := ""

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	fotos = str(Partida.args.get("fotos", ""))
	if fotos != "":
		DirAccess.make_dir_recursive_absolute(fotos)
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

## Abre un combate salvaje y espera a que pregunte qué hacer.
func abrir_combate(especie: String) -> Combate:
	P.combatir(Alimana.crear(especie, 6), true)
	await cuadros(3)
	var c = el_combate()
	for i in 2000:
		if c.intro != "":
			c.saltar_entrada()
		var t = arriba()
		if t is Dialogo and not t.opciones.is_empty():
			break
		if t is Dialogo:
			P.pulsar("aceptar")
		await cuadros(1)
	return c

var _grabando := false
var _cuadros: Array = []
func grabar(c: Combate, cada: float) -> void:
	_grabando = true
	_cuadros.clear()
	if fotos == "":
		return
	var t0 := Time.get_ticks_msec()
	var ultimo := -1.0
	while _grabando:
		await RenderingServer.frame_post_draw
		var s := (Time.get_ticks_msec() - t0) / 1000.0
		if ultimo < 0.0 or s - ultimo >= cada:
			ultimo = s
			var img: Image = get_viewport().get_texture().get_image()
			var r := Rect2i(0, 0, img.get_width(), int(img.get_height() * 0.5))
			var trozo := img.get_region(r)
			trozo.resize(trozo.get_width() / 2, trozo.get_height() / 2, Image.INTERPOLATE_BILINEAR)
			_cuadros.append(trozo)

func guardar_tira(nombre: String, por_fila: int = 6) -> void:
	_grabando = false
	await cuadros(2)
	if fotos == "" or _cuadros.is_empty():
		return
	var w: int = _cuadros[0].get_width()
	var h: int = _cuadros[0].get_height()
	var filas := int(ceil(_cuadros.size() / float(por_fila)))
	var tira := Image.create((w + 4) * mini(por_fila, _cuadros.size()) - 4, (h + 4) * filas - 4, false, Image.FORMAT_RGBA8)
	tira.fill(Color("14201b"))
	for i in _cuadros.size():
		var im: Image = _cuadros[i]
		im.convert(Image.FORMAT_RGBA8)
		tira.blit_rect(im, Rect2i(0, 0, w, h), Vector2i((i % por_fila) * (w + 4), (i / por_fila) * (h + 4)))
	tira.save_png(fotos.path_join(nombre + ".png"))
	print("FOTO ", fotos.path_join(nombre + ".png"))

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	P.mundo.sin_encuentros = 99999
	var c := await abrir_combate("crotora")
	ok(c != null and c.red_fase == "" and not c.rival_en_red, "al empezar no hay red en el aire ni encima")
	# 1. Se lanza, cae, tres forcejeos y se queda: nudo y brillo.
	var fases := {}
	var mira := func() -> void:
		while c != null and is_instance_valid(c) and _grabando:
			fases[c.red_fase] = true
			await get_tree().process_frame
	grabar(c, 0.07)
	mira.call()
	await c._lanzar_red()
	ok(c.red_fase == "dentro" and c.rival_en_red, "tras lanzarla, la red está encima de la alimaña")
	for k in 3:
		await c._forcejeo()
	await c._fase_red("atrapada", 0.0)
	await P.pausa(0.7)
	await guardar_tira("red_atrapada")
	ok(fases.has("vuela") and fases.has("abre") and fases.has("cae") and fases.has("dentro"), "pasa por vuela, abre, cae y dentro (%s)" % str(fases.keys()))
	# 2. Se lanza, un forcejeo y se zafa: la red sale volando.
	c.red_fase = ""
	c.rival_en_red = false
	await cuadros(5)
	grabar(c, 0.07)
	await c._lanzar_red()
	await c._forcejeo()
	await c._red_fuera()
	await P.pausa(0.3)
	await guardar_tira("red_zafa")
	ok(c.red_fase == "" and not c.rival_en_red, "al zafarse no queda red y la alimaña vuelve a verse")
	print("FALLOS: %d" % fallos)
	get_tree().quit(1 if fallos > 0 else 0)
