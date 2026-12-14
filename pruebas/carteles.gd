extends Node
## Prueba de los carteles de sitio (codigo/cartel_sitio.gd, datos/carteles.json). Parte de la partida que deja humo.gd.
## Uso: godot --headless --path . -- --prueba=res://pruebas/carteles.gd --carteles=1 --guardado=<copia>
##      con ventana (--resolution 540x1170 --tactil=1, o 960x720) y --cap=<carpeta> deja capturas.

const CartelSitio = preload("res://codigo/cartel_sitio.gd")
const UI = preload("res://codigo/ui.gd")

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, texto: String) -> void:
	print(("OK     " if cond else "FALLO  ") + texto)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	await cuadros(3)
	if DisplayServer.get_name() == "headless" or not Partida.args.has("cap"):
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join("cartel_%s.png" % nombre))

func cartel():
	return P.pila.back() if not P.pila.is_empty() and P.pila.back() is CartelSitio else null

## Pone al jugador junto a una salida del mapa «de» que lleva a «a» y la cruza. No espera a lo que provoque.
func cruzar(de: String, a: String) -> bool:
	for s in Datos.mapa(de).get("salidas", []):
		if str(s["a"]) != a:
			continue
		for d in M.VEC:
			var v: Vector2i = M.VEC[d]
			var x := int(s["x"]) - v.x
			var y := int(s["y"]) - v.y
			M.cargar_mapa(de, x, y, d)
			if M.letra(x, y) == "" or M.casilla(x, y).get("solido", false) or M.objeto_en(x, y) != null:
				continue
			if M.mover(d):
				M.pos_visual = Vector2(M.jx, M.jy) * M.T
				M.moviendo = false
				M._al_llegar()  # sin esperar: si hay cartel, se queda abierto hasta que se toque
				return true
	return false

func hasta(cond: Callable, n: int = 400) -> bool:
	for i in n:
		await cuadros(1)
		if cond.call():
			return true
	return false

func _correr() -> void:
	await cuadros(8)
	if not P.pila.is_empty():
		P.pulsar("aceptar")  # Continuar
		await cuadros(8)
	M = P.mundo
	ok(CartelSitio.activos(), "la prueba va con los carteles encendidos (--carteles=1)")
	# Datos: los 11 sitios, cada uno con sus textos y con mapas que existen; y todos caben en la pantalla.
	var bien := Datos.carteles.size() >= 11
	var k := UI.u()
	var zona := Rect2(0, -P.hueco_combate(), 960, 720 + P.hueco_combate())
	var no_caben: Array = []
	for id in Datos.carteles:
		var c: Dictionary = Datos.carteles[id]
		for campo in ["nombre", "subtitulo", "sabias", "descubriras"]:
			bien = bien and str(c.get(campo, "")) != ""
		for m in c.get("mapas", []):
			bien = bien and not Datos.mapa(str(m)).is_empty() and not bool(Datos.mapa(str(m)).get("interior", false))
		var kk := k
		var cabe := false
		for intento in 10:
			var ancho := minf(960.0 - 24.0 * kk, maxf(372.0 * kk - 24.0 * kk, 700.0) if intento > 0 else 372.0 * kk - 24.0 * kk)
			if float(CartelSitio.plan(c, ancho, kk)["alto"]) <= zona.size.y - 16.0 * kk:
				cabe = kk >= k * 0.75
				break
			kk *= 0.95
		if not cabe:
			no_caben.append(id)
	ok(bien, "datos/carteles.json trae %d sitios con nombre, subtítulo, «¿Sabías que…?» y «Aquí descubrirás…», y sus mapas existen" % Datos.carteles.size())
	ok(no_caben.is_empty(), "todos los carteles caben enteros en esta pantalla sin encoger la letra más de un cuarto %s" % str(no_caben))
	ok(CartelSitio.de_mapa("badajoz") == "badajoz" and CartelSitio.de_mapa("parque") == "parque" and CartelSitio.de_mapa("jaral_1") == "" and CartelSitio.de_mapa("casa") == "" and CartelSitio.de_mapa("cueva_san_pedro") == "", "los mapas de dentro (casas, jaral, cueva) no tienen cartel propio")
	# Primera vez: fundido y cartel entero; el juego espera.
	Partida.datos["carteles"] = {}
	M.cargar_mapa("vegas", 10, 3)
	ok(str(Partida.datos.get("sitio", "")) == "vegas", "estar en un sitio lo apunta en la partida")
	ok(await cruzar("vegas", "merida"), "cruzo la salida de las Vegas a Mérida")
	ok(await hasta(func(): return cartel() != null), "al entrar en Mérida por primera vez sale su cartel")
	ok(M.mapa_id == "merida" and M._fundido >= 0.99 and M.bloqueado, "el mapa nuevo ya está cargado, fundido a negro, y el jugador no se mueve")
	await cuadros(40)
	await foto("1_merida")
	ok(cartel() != null and cartel().datos["nombre"] == "MÉRIDA", "el cartel es el de MÉRIDA y sigue ahí hasta que se toca")
	if P.panel != null and P.panel.visible:
		ok(P.panel.zonas.size() == 2, "en el móvil el panel enseña «Seguir» (y vale tocar en cualquier parte)")
		P.panel.tocar(0)
	else:
		P.pulsar("aceptar")
	ok(await hasta(func(): return cartel() == null and M._fundido <= 0.0), "al tocar se cierra y se aclara")
	for i in 80:  # lo que venga después al llegar (una misión que empieza al entrar): se lee y se sigue
		await cuadros(2)
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
	ok(P.pila.is_empty() and not M.bloqueado, "después se puede andar")
	ok(CartelSitio.visto("merida") and not CartelSitio.visto("vegas"), "queda apuntado en la partida que el de Mérida ya se ha visto")
	# Volver a las Vegas: es la primera vez que se entra cruzando, así que cartel entero; y de vuelta a Mérida, solo banda.
	ok(await cruzar("merida", "vegas") and await hasta(func(): return cartel() != null), "las Vegas, primera vez: cartel entero")
	P.pulsar("aceptar")
	await hasta(func(): return P.pila.is_empty() and not M.bloqueado)
	ok(await cruzar("vegas", "merida"), "cruzo otra vez a Mérida")
	ok(await hasta(func(): return M.mapa_id == "merida" and M.banda_t > 0.0 and not M.bloqueado) and cartel() == null, "la segunda vez no hay cartel: solo la banda con el nombre, y no para el juego")
	await foto("2_banda")
	ok(M.banda.get("nombre") == "MÉRIDA" and M.banda_t <= CartelSitio.BANDA_SEG, "la banda es la de MÉRIDA y dura %.1f s" % CartelSitio.BANDA_SEG)
	# Entrar en una casa del mismo sitio y salir: ni cartel ni banda.
	M.banda_t = 0.0
	var casa := ""
	for s in Datos.mapa("merida").get("salidas", []):
		if CartelSitio.de_mapa(str(s["a"])) == "":
			casa = str(s["a"])
	ok(casa != "" and await cruzar("merida", casa), "entro en una casa de Mérida (%s)" % casa)
	await cuadros(10)
	ok(M.mapa_id == casa and cartel() == null and M.banda_t <= 0.0 and str(Partida.datos["sitio"]) == "merida", "entrar en la casa no saca cartel ni banda")
	ok(await cruzar(casa, "merida"), "salgo de la casa")
	await cuadros(10)
	ok(M.mapa_id == "merida" and cartel() == null and M.banda_t <= 0.0, "salir de la casa a su mismo sitio tampoco")
	# La partida guarda lo visto.
	Partida.guardar()
	var visto_antes := CartelSitio.visto("merida")
	Partida.cargar()
	ok(visto_antes and CartelSitio.visto("merida") and CartelSitio.visto("vegas") and str(Partida.datos.get("sitio", "")) == "merida", "al guardar y volver a cargar se conserva qué carteles se han visto")
	# Un cartel largo, para la captura.
	Partida.datos["carteles"] = {}
	ok(await cruzar("sierra_san_pedro", "alcantara") and await hasta(func(): return cartel() != null), "Alcántara, primera vez: cartel")
	await cuadros(40)
	await foto("3_alcantara")
	P.pulsar("aceptar")
	await hasta(func(): return P.pila.is_empty() and not M.bloqueado)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
