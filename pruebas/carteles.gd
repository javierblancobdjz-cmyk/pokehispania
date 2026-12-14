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

## Ya no hay cartel grande: si alguna pantalla lo fuera, tendría «datos» con «sabias».
func cartel():
	return P.pila.back() if not P.pila.is_empty() and P.pila.back().get("panel_seguir") == true else null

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
	ok(CartelSitio.activos(), "la prueba va con las bandas encendidas (--carteles=1)")
	var bien := Datos.carteles.size() >= 11
	for id in Datos.carteles:
		var c: Dictionary = Datos.carteles[id]
		bien = bien and str(c.get("nombre", "")) != "" and str(c.get("subtitulo", "")) != "" and not c.has("sabias") and not c.has("descubriras")
		for m in c.get("mapas", []):
			bien = bien and not Datos.mapa(str(m)).is_empty() and not bool(Datos.mapa(str(m)).get("interior", false))
	ok(bien, "datos/carteles.json trae %d sitios con nombre y subtítulo (sin los textos largos), y sus mapas existen" % Datos.carteles.size())
	ok(CartelSitio.de_mapa("badajoz") == "badajoz" and CartelSitio.de_mapa("parque") == "parque" and CartelSitio.de_mapa("jaral_1") == "" and CartelSitio.de_mapa("casa") == "" and CartelSitio.de_mapa("cueva_san_pedro") == "", "los mapas de dentro (casas, jarales, cuevas) no tienen banda")
	# Primera vez y siguientes: lo mismo, solo la banda; nunca se abre un cartel ni se para el juego.
	Partida.datos["carteles"] = {}
	M.cargar_mapa("vegas", 10, 3)
	ok(str(Partida.datos.get("sitio", "")) == "vegas", "estar en un sitio lo apunta en la partida")
	for vez in 2:
		ok(await cruzar("vegas", "merida"), "cruzo la salida de las Vegas a Mérida (vez %d)" % (vez + 1))
		ok(await hasta(func(): return M.mapa_id == "merida" and M.banda_t > 0.0 and M._fundido <= 0.0), "sale la banda y el mapa se aclara solo, sin tocar nada")
		ok(M.banda.get("nombre") == "MÉRIDA" and M.banda_t <= CartelSitio.BANDA_SEG and cartel() == null, "es la banda de MÉRIDA (%.1f s) y no hay cartel grande" % CartelSitio.BANDA_SEG)
		if vez == 0:
			await foto("1_banda_primera_vez")
		for i in 80:  # lo que venga después al llegar (una misión que empieza al entrar): se lee y se sigue
			await cuadros(2)
			if P.pila.is_empty() and not M.bloqueado:
				break
			P.pulsar("aceptar")
		ok(P.pila.is_empty() and not M.bloqueado, "se puede andar")
		ok(await hasta(func(): return M.banda_t <= 0.0), "la banda se va sola")
		ok(await cruzar("merida", "vegas") and await hasta(func(): return M.mapa_id == "vegas" and M.banda_t > 0.0 and not M.bloqueado), "de vuelta a las Vegas: su banda")
		await hasta(func(): return M.banda_t <= 0.0)
	# Entrar en una casa del mismo sitio y salir: nada.
	ok(await cruzar("vegas", "merida") and await hasta(func(): return not M.bloqueado and M.banda_t > 0.0), "otra vez en Mérida")
	for i in 40:
		await cuadros(2)
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
	M.banda_t = 0.0
	var casa := ""
	for s in Datos.mapa("merida").get("salidas", []):
		if CartelSitio.de_mapa(str(s["a"])) == "":
			casa = str(s["a"])
	ok(casa != "" and await cruzar("merida", casa), "entro en una casa de Mérida (%s)" % casa)
	await cuadros(10)
	ok(M.mapa_id == casa and M.banda_t <= 0.0 and str(Partida.datos["sitio"]) == "merida", "entrar en la casa no saca banda")
	ok(await cruzar(casa, "merida"), "salgo de la casa")
	await cuadros(10)
	ok(M.mapa_id == "merida" and M.banda_t <= 0.0, "salir de la casa a su mismo sitio tampoco")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
