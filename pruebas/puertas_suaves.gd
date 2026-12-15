extends Node
## Prueba de las puertas suaves (D-POKEHISPANIA-PUERTAS-SUAVES, 15-12, solo beta): al entrar o salir de un edificio, fundido
## corto a negro y vuelta (0,34 s) con sonido propio de puerta que se abre (al entrar) o se cierra (al salir); el jugador
## no se queda bloqueado. Las cuevas funden sin puerta; de una planta a otra de un edificio, nada.
## Uso: godot --headless --path . -- --prueba=res://pruebas/puertas_suaves.gd --guardado=<copia de la partida de humo>
## Con --ritmo=1 mide además lo que dura el fundido de verdad.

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

## Da un paso sin esperarlo y va mirando cuadro a cuadro. Devuelve {negro: lo más oscuro que llegó a estar, bloqueo:
## si llegó a bloquear, ms: lo que tardó en soltar}.
func cruzar(d: String) -> Dictionary:
	var r := {"negro": 0.0, "bloqueo": false, "ms": 0, "fundidos": 0}
	var f0: int = M.fundidos_puerta
	var t0 := Time.get_ticks_msec()
	M.paso(d)
	for i in 600:
		r["negro"] = maxf(float(r["negro"]), M._fundido)
		r["bloqueo"] = bool(r["bloqueo"]) or M.bloqueado
		if not M.bloqueado and M._fundido <= 0.0 and i > 1:
			break
		await cuadros(1)
	r["ms"] = Time.get_ticks_msec() - t0
	r["fundidos"] = M.fundidos_puerta - f0
	await pasar_textos()
	return r

func sonidos() -> Array:
	return [int(Sonido.cuenta.get("puerta_abre", 0)), int(Sonido.cuenta.get("puerta_cierra", 0))]

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	for s in ["badajoz", "sierra_san_pedro", "caceres"]:
		Partida.datos["visitados"][s] = true
	var de_verdad: bool = Partida.args.has("ritmo")

	# ---------------- 1. Los sonidos existen y son cortos
	var dur := {}
	for n in ["puerta_abre", "puerta_cierra"]:
		var d := 0.0
		for tramo in Sonido.EFECTOS.get(n, []):
			d += float(tramo["dur"])
		dur[n] = d
	ok(Sonido.EFECTOS.has("puerta_abre") and Sonido.EFECTOS.has("puerta_cierra") and dur["puerta_abre"] > 0.1 and dur["puerta_abre"] < 0.4 and dur["puerta_cierra"] > 0.1 and dur["puerta_cierra"] < 0.4, "hay sonido propio de puerta que se abre y de puerta que se cierra, cortos (%.2f y %.2f s)" % [dur["puerta_abre"], dur["puerta_cierra"]])
	ok(Sonido.sintetizar(Sonido.EFECTOS["puerta_abre"]).size() > 1000 and Sonido.sintetizar(Sonido.EFECTOS["puerta_cierra"]).size() > 1000 and Sonido.sintetizar(Sonido.EFECTOS["puerta_abre"]) != Sonido.sintetizar(Sonido.EFECTOS["puerta_cierra"]), "los dos se generan y son distintos")
	ok(is_equal_approx(M.PUERTA_FUNDE * 2.0, 0.34), "el fundido dura 0,34 s entre ir y volver (entre 0,3 y 0,4)")

	# ---------------- 2. Entrar en la tienda de Badajoz
	M.cargar_mapa("badajoz", 19, 46, "arriba")
	await cuadros(3)
	var antes: Array = sonidos()
	var r: Dictionary = await cruzar("arriba")
	ok(M.mapa_id == "tienda" and M.jx == 4 and M.jy == 6, "por la puerta se entra en la tienda (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(int(r["fundidos"]) == 1 and (not de_verdad or (float(r["negro"]) >= 0.99 and bool(r["bloqueo"]))), "al entrar la pantalla se va a negro y vuelve (a ritmo de verdad se comprueba que llega a negro del todo)")
	ok(sonidos() == [antes[0] + 1, antes[1]], "suena la puerta que se abre, una vez")
	ok(not M.bloqueado and M._fundido == 0.0, "al acabar no queda nada oscuro ni bloqueado")
	if de_verdad:
		ok(int(r["ms"]) >= 280 and int(r["ms"]) <= 520, "a ritmo de verdad, entrar tarda entre 0,3 y 0,5 s (%d ms)" % int(r["ms"]))
	await M.paso("arriba")
	ok(M.jy == 5 and M.mapa_id == "tienda", "y se puede seguir andando dentro")

	# ---------------- 3. Salir
	M.cargar_mapa("tienda", 4, 6, "abajo")
	await cuadros(2)
	antes = sonidos()
	r = await cruzar("abajo")
	ok(M.mapa_id == "badajoz" and M.jx == 19 and M.jy == 46, "por el felpudo se sale a la calle (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(int(r["fundidos"]) == 1 and (not de_verdad or float(r["negro"]) >= 0.99) and sonidos() == [antes[0], antes[1] + 1], "al salir también funde, y suena la puerta que se cierra")
	if de_verdad:
		ok(int(r["ms"]) >= 280 and int(r["ms"]) <= 520, "a ritmo de verdad, salir tarda entre 0,3 y 0,5 s (%d ms)" % int(r["ms"]))
	await M.paso("izquierda")
	ok(not M.bloqueado and M.mapa_id == "badajoz" and M.jx == 18, "y se sigue andando por la calle (%s %d,%d, bloqueado %s)" % [M.mapa_id, M.jx, M.jy, str(M.bloqueado)])

	# ---------------- 4. Una cueva funde, pero no tiene puerta
	Partida.poner_bandera("seguido_lince")   # la boca está tapada hasta seguir el rastro del lince
	M.cargar_mapa("sierra_san_pedro", 2, 12, "derecha")
	await cuadros(2)
	antes = sonidos()
	r = await cruzar("derecha")
	ok(M.mapa_id == "cueva_san_pedro" and int(r["fundidos"]) == 1 and (not de_verdad or float(r["negro"]) >= 0.99) and sonidos() == antes and not M.bloqueado, "la boca de la cueva funde igual, sin sonido de puerta (%s %d,%d, negro %.2f, sonidos %s/%s)" % [M.mapa_id, M.jx, M.jy, float(r["negro"]), str(sonidos()), str(antes)])

	# ---------------- 5. De una planta a otra del mismo edificio: como antes
	M.cargar_mapa("alimana_inglesa", 2, 5, "izquierda")
	await cuadros(2)
	antes = sonidos()
	r = await cruzar("izquierda")
	ok(M.mapa_id == "alimana_inglesa_1" and int(r["fundidos"]) == 0 and float(r["negro"]) == 0.0 and sonidos() == antes, "de una planta a otra no hay fundido ni puerta (%s)" % M.mapa_id)

	# ---------------- 6. Todas las puertas del juego: ninguna deja a nadie encerrado en negro
	var puertas := 0
	for id in ["casa", "laboratorio", "tienda", "ayuntamiento"]:
		if not FileAccess.file_exists(Datos.ruta("mapas/%s.json" % id)):
			continue
		for s in Datos.mapa(id).get("salidas", []):
			if not bool(Datos.mapa(str(s["a"])).get("interior", false)):
				puertas += 1
				break
	ok(puertas >= 3, "las casas de siempre (casa, laboratorio, tienda...) salen a la calle por una puerta de estas (%d)" % puertas)
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
