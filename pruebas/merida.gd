extends Node
## Prueba de la MÉRIDA nueva (15-12, solo beta; D-POKEHISPANIA-PUEBLOS-COMO-BADAJOZ con MAPAS-MEJORES-RESTO dentro): mapa de 48x30,
## Guadiana ancho con el puente romano largo, Alcazaba, teatro, anfiteatro, templo de Diana en su plaza, olivar y vega; se llega
## a todo; se mira cada monumento; las dos casas; y la secundaria «La excursión de doña Rufina».
## Uso: godot --headless --path . -- --prueba=res://pruebas/merida.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


func alcance_desde(x: int, y: int) -> Dictionary:
	var visto := {Vector2i(x, y): true}
	var cola: Array = [Vector2i(x, y)]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_back()
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if not visto.has(q) and M.transitable(q.x, q.y):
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

func hacer(f: Callable) -> void:
	var fin := [false]
	var g := func():
		await f.call()
		fin[0] = true
	g.call()
	for i in 600:
		await cuadros(2)
		_apuntar()
		if fin[0]:
			break
		if con_opciones():
			await elige(arriba().opciones.size() - 1)
		elif not P.pila.is_empty():
			P.pulsar("aceptar")
	await cuadros(2)

func persona(id: String):
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return null

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Partida.poner_bandera("calzada_abierta")
	for b in Partida.datos["banderas"].keys():
		if str(b).begins_with("cogido_merida_") or str(b) == "cuenta_placa_merida":
			Partida.datos["banderas"].erase(b)
	Partida.datos["misiones"].erase("la_excursion_de_dona_rufina")
	await en("merida", 16, 15, "derecha")

	# ---------------- 1. El mapa
	ok(M.ancho == 48 and M.alto == 30, "Mérida crece a 48x30 (%dx%d)" % [M.ancho, M.alto])
	var agua := 0
	for x in M.ancho:
		if M.letra(x, 5) in ["~", "&", "ň"]:
			agua += 1
	var puente := true
	for x in range(3, 15):
		for y in range(14, 17):
			puente = puente and M.letra(x, y) == "B" and M.transitable(x, y)
	ok(agua == 12 and puente, "el Guadiana tiene doce casillas de ancho y el puente romano lo cruza entero, de tres de ancho (agua %d)" % agua)
	var hierba_alta := 0
	for y in M.alto:
		for x in M.ancho:
			if bool(M.casilla(x, y).get("encuentro", false)):
				hierba_alta += 1
	ok(hierba_alta == 0, "en Mérida no hay hierba alta: no saltan alimañas")
	ok(M.letra(17, 8) == "K" and M.letra(20, 12) == "V" and M.letra(33, 6) == "e" and M.letra(41, 4) == "g" and M.letra(35, 19) == "c" and M.letra(35, 22) == "F", "están la Alcazaba, el teatro, el anfiteatro y el templo de Diana en su plaza con fuente")
	var solidos := true
	for p in [[17, 8], [20, 10], [20, 12], [33, 5], [33, 7], [41, 4], [40, 6], [35, 19], [35, 22], [20, 19], [33, 11], [20, 25], [41, 19]]:
		solidos = solidos and not M.transitable(p[0], p[1])
	ok(solidos, "nada de lo que parece sólido se atraviesa (murallas, gradas, columnas, casas, huerta, olivos)")

	# ---------------- 2. Se llega a todo
	var llega: Dictionary = alcance_desde(16, 15)
	var salidas := true
	for s in M.mapa["salidas"]:
		salidas = salidas and junto(llega, int(s["x"]), int(s["y"]))
	ok(salidas and M.mapa["salidas"].size() == 11, "las tres salidas anchas (Vegas, Llanos, Siberia) y las dos puertas se unen andando (%d salidas)" % M.mapa["salidas"].size())
	var sin: Array = []
	for o in M.mapa["objetos"]:
		if not junto(llega, int(o["x"]), int(o["y"])):
			sin.append("%d,%d" % [int(o["x"]), int(o["y"])])
	ok(sin.is_empty(), "se llega a todas las personas, carteles y placas %s" % str(sin))
	ok(llega.has(Vector2i(42, 6)) and llega.has(Vector2i(35, 21)) and llega.has(Vector2i(27, 26)), "se entra a la arena del anfiteatro, a la plaza del templo y al camino cortado de Zafra")
	Partida.datos["banderas"].erase("calzada_abierta")
	await en("merida", 16, 15, "derecha")
	var cerrada: Dictionary = alcance_desde(16, 15)
	ok(not cerrada.has(Vector2i(26, 1)), "con las ovejas en la calzada no se pasa al norte ni rodeando")
	Partida.poner_bandera("calzada_abierta")
	await en("merida", 16, 15, "derecha")

	# ---------------- 3. Mirar los monumentos
	ok(mirar_en(20, 12).begins_with("La Alcazaba de Mérida.") and mirar_en(41, 4).begins_with("El anfiteatro romano") and mirar_en(35, 20).begins_with("El templo de Diana.") and mirar_en(33, 8).begins_with("El teatro romano de Mérida.") and mirar_en(43, 21).begins_with("Un olivar viejo.") and mirar_en(20, 25).begins_with("La vega:"), "al mirar la Alcazaba, el anfiteatro, el templo, el teatro, el olivar y la vega se cuenta lo suyo")
	ok(mirar_en(42, 6) == "" and mirar_en(42, 20) == "", "y la arena o la hierba entre olivos no dicen nada")

	# ---------------- 4. Las casas
	await en("merida", 22, 21, "arriba")
	Input.action_press("arriba")
	for i in 80:
		await cuadros(2)
		if M.mapa_id != "merida":
			break
	Input.action_release("arriba")
	await cuadros(4)
	await cerrar_todo()
	ok(M.mapa_id == "casa_marcial", "por la puerta de la casa de dos plantas se entra a la del tío Marcial (%s)" % donde())
	await en("casa_maestra", 4, 6, "abajo")
	Input.action_press("abajo")
	for i in 80:
		await cuadros(2)
		if M.mapa_id != "casa_maestra":
			break
	Input.action_release("abajo")
	await cuadros(4)
	await cerrar_todo()
	ok(aqui("merida", 34, 13), "y de la casa de la maestra se sale delante de su puerta (%s)" % donde())

	# ---------------- 5. La excursión de doña Rufina
	await en("merida", 16, 15, "derecha")
	var rufina = persona("vecina_merida")
	var marca := vistos.size()
	await hacer(func(): await Misiones.al_hablar(P, rufina))
	ok(Misiones.estado("la_excursion_de_dona_rufina") == "activa" and dicho("Apúntame las cuatro placas", marca), "la vecina, junto a la casa de la maestra, encarga apuntar las cuatro placas para doña Rufina")
	await en("merida", 16, 15, "derecha")
	for p in [[38, 8], [44, 10], [24, 12], [35, 18]]:
		var o = M.objeto_en(p[0], p[1])
		if o != null:
			await hacer(func(): await M._guion(o))
	ok(M.cuenta("placa_merida") == 4 and M.objeto_en(38, 8) != null and dicho("Año 835", marca), "las cuatro placas cuentan y se quedan en su sitio (%d)" % M.cuenta("placa_merida"))
	var perras0: int = Partida.cuantos("perras")
	await en("merida", 16, 15, "derecha")
	rufina = persona("vecina_merida")
	await hacer(func(): await Misiones.al_hablar(P, rufina))
	ok(Misiones.estado("la_excursion_de_dona_rufina") == "hecha" and Partida.cuantos("perras") == perras0 + 40 and dicho("lo nuevo es lo que tiene menos de quinientos", marca), "y al volver paga 40 perras y 2 ungüentos")

	# ---------------- 6. Fotos (solo con --cap y con ventana)
	for f in [["merida_1_puente", 12, 15, "derecha"], ["merida_2_alcazaba", 20, 14, "arriba"], ["merida_3_calzada", 27, 9, "arriba"], ["merida_4_teatro", 36, 10, "arriba"], ["merida_5_anfiteatro", 42, 11, "arriba"], ["merida_6_templo", 35, 17, "abajo"], ["merida_7_casa_y_vega", 21, 22, "arriba"], ["merida_8_olivar", 41, 20, "derecha"]]:
		await en("merida", f[1], f[2], f[3])
		await foto(f[0])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
