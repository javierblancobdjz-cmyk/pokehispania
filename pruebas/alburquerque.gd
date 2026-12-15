extends Node
## Prueba del ALBURQUERQUE nuevo (15-12, solo beta; D-POKEHISPANIA-PUEBLOS-COMO-BADAJOZ con MAPAS-MEJORES-RESTO dentro): 32x26, pueblo
## blanco en cuesta: castillo de Luna en su peña (donde estaba), dos bancales con cuestas, plaza con fuente, cuatro casas de dos
## plantas, cercas de piedra y alcornoques. Se sube andando a todo.
## Uso: godot --headless --path . -- --prueba=res://pruebas/alburquerque.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

const UI = preload("res://codigo/ui.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntadas := {}

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
		var clave := "%d:%d" % [t.get_instance_id(), t.i]
		if not _apuntadas.has(clave):
			_apuntadas[clave] = true
			vistos.append(str(t.paginas[t.i]))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Pasa textos hasta que no quede nada, haya que elegir o se abra un combate. foto_en: trozo de texto ante el que sacar foto.
func pasar_textos(foto_en: String = "", nombre_foto: String = "") -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if foto_en != "" and not vistos.is_empty() and str(vistos.back()).contains(foto_en):
			await foto(nombre_foto)
			foto_en = ""
		if con_opciones() or el_combate() != null:
			return
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

func elige(k: int) -> void:
	var t = arriba()
	t.sel = k
	t.cerrado.emit(k)
	await cuadros(3)

## Habla hacia d desde donde está.
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Lleva el combate abierto hasta el final. acciones: opciones del menú del combate que se prueban antes de luchar
## (1 = red, 4 = huir); después siempre Luchar con el primer ataque. Devuelve el resultado.
func combatir(acciones: Array = [], fotos: Dictionary = {}) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var pendientes := acciones.duplicate()
	for i in 8000:
		if res[0] != "":
			break
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if c.intro != "":
			c.saltar_entrada()
			await cuadros(1)
			continue
		if con_opciones():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar" and not pendientes.is_empty():
				await elige(int(pendientes.pop_front()))
			else:
				await elige(0)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

func andar(d: String, n: int = 1) -> void:
	for i in n:
		var mapa_antes: String = M.mapa_id
		M.mover(d)
		for k in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
		if M.mapa_id != mapa_antes:
			await cuadros(3)
			return

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func en(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await cerrar_todo()

func habla(d: String) -> int:
	var marca := vistos.size()
	await hablar(d)
	await cerrar_todo()
	return marca

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]


## Hasta dónde se llega andando SIN saltar bancales (la letra «U» no se pisa): así se comprueba que se puede subir.
func alcance_desde(x: int, y: int) -> Dictionary:
	var visto := {Vector2i(x, y): true}
	var cola: Array = [Vector2i(x, y)]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_back()
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if not visto.has(q) and M.letra(q.x, q.y) != "U" and M.letra(q.x, q.y) != "" and M.transitable(q.x, q.y):
				visto[q] = true
				cola.append(q)
	return visto

func junto(llega: Dictionary, x: int, y: int) -> bool:
	for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(0, 0)]:
		if llega.has(Vector2i(x, y) + v):
			return true
	return false

func mirar_en(x: int, y: int) -> String:
	var t: Array = M.texto_mirar(x, y)
	return "" if t.is_empty() else str(t[0])

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Partida.poner_bandera("cancela_norte")
	await en("alburquerque", 11, 23, "arriba")

	# ---------------- 1. El mapa
	ok(M.ancho == 32 and M.alto == 26, "Alburquerque crece a 32x26 (%dx%d)" % [M.ancho, M.alto])
	ok(M.letra(1, 1) == "K" and M.letra(7, 1) == "Q" and M.letra(4, 5) == "," and M.transitable(4, 4) and M.transitable(4, 3) and M.objeto_en(3, 2) != null and M.objeto_en(5, 2) != null, "el castillo de Luna está donde estaba: patio, puerta, guardesa y la Dra. Blanco")
	ok(M.letra(8, 3) == "Z" and M.letra(2, 7) == "Z" and M.letra(4, 7) == "H" and M.letra(4, 8) == "H" and not M.transitable(2, 7), "el castillo queda en lo alto de una peña de granito, con una escalera de piedra")
	var bancales := 0
	for x in M.ancho:
		for y in [13, 18]:
			if M.letra(x, y) == "U":
				bancales += 1
	ok(bancales == 56 and M.letra(6, 13) == "S" and M.letra(22, 13) == "S" and M.letra(11, 18) == "S" and M.letra(26, 18) == "S", "dos bancales cruzan el pueblo de lado a lado y cada uno tiene dos cuestas (%d casillas de bancal)" % bancales)
	var hierba_alta := 0
	for y in M.alto:
		for x in M.ancho:
			if bool(M.casilla(x, y).get("encuentro", false)):
				hierba_alta += 1
	ok(hierba_alta == 0, "en el pueblo no hay hierba alta")

	# ---------------- 2. Se sube y se llega a todo sin saltar
	var llega: Dictionary = alcance_desde(11, 24)
	ok(llega.has(Vector2i(4, 3)) and llega.has(Vector2i(21, 1)) and llega.has(Vector2i(12, 15)) == false and llega.has(Vector2i(11, 15)), "desde la entrada de la dehesa se sube andando, por las cuestas, hasta la plaza, el patio del castillo y la salida de la sierra")
	var sin: Array = []
	for o in M.mapa["objetos"]:
		if not junto(llega, int(o["x"]), int(o["y"])):
			sin.append("%d,%d" % [int(o["x"]), int(o["y"])])
	var puertas := true
	for p in [[15, 3], [12, 7], [25, 16], [2, 16]]:
		puertas = puertas and M.letra(p[0], p[1]) == "3" and llega.has(Vector2i(p[0], p[1] + 1))
	ok(sin.is_empty() and puertas, "se llega a toda la gente y los carteles, y a la puerta verde de las cuatro casas %s" % str(sin))
	var solidos := true
	for p in [[14, 2], [11, 6], [1, 15], [24, 15], [9, 15], [16, 20], [18, 21], [3, 20], [8, 5]]:
		solidos = solidos and not M.transitable(p[0], p[1])
	ok(solidos, "casas, fuente, cerca, huerta, alcornoques y peña no se atraviesan")

	# ---------------- 3. Mirar
	ok(mirar_en(3, 5).begins_with("El castillo de Luna.") and mirar_en(8, 3).begins_with("La peña del castillo") and mirar_en(10, 13).begins_with("Un bancal:") and mirar_en(16, 21).begins_with("Una cerca de piedra") and mirar_en(3, 20).begins_with("Un alcornoque.") and mirar_en(9, 15).begins_with("La fuente de la plaza."), "al mirar el castillo, la peña, un bancal, la cerca, un alcornoque y la fuente se cuenta lo suyo")

	# ---------------- 4. Fotos (solo con --cap y con ventana)
	for f in [["alburquerque_1_castillo", 4, 7, "arriba"], ["alburquerque_2_calle_alta", 14, 10, "arriba"], ["alburquerque_3_plaza", 11, 16, "arriba"], ["alburquerque_4_entrada", 12, 21, "arriba"], ["alburquerque_5_sabina", 24, 17, "arriba"]]:
		await en("alburquerque", f[1], f[2], f[3])
		await foto(f[0])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
