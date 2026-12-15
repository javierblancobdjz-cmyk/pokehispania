extends Node
## Prueba de CRUZAR LA CAÑADA (15-12, solo beta; D-POKEHISPANIA-CANADA-MONTANERA): se entra desde la Sierra de San Pedro,
## las ovejas pasan sin parar cada fila en su sentido, la que toca devuelve al hueco de la valla y suma un intento, llegar
## arriba da el premio una sola vez y se puede repetir sin premio.
## Uso: godot --headless --path . -- --prueba=res://pruebas/canada.gd --guardado=<copia de la partida de humo>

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


## Deja pasar el fundido de la oveja que toca.
func tras_el_toque() -> void:
	for i in 200:
		await cuadros(1)
		if not Juegos._ocupado and not M.bloqueado:
			return

func poner(x: int, y: int, d: String = "arriba") -> void:
	M.jx = x
	M.jy = y
	M.dir = d
	M.pos_visual = Vector2(x, y) * 48
	M.moviendo = false
	M.queue_redraw()

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	var B: Dictionary = Partida.datos["banderas"]
	for b in B.keys():
		if str(b).contains("canada") or str(b).contains("montanera"):
			B.erase(b)
	Partida.datos.erase("montanera_mejor")
	var C: Dictionary = Juegos.canada()
	# 1. Se entra desde la sierra y no es paso obligado a ningún sitio.
	await en("sierra_san_pedro", 34, 16, "derecha")
	await andar("derecha")
	ok(aqui("canada_real", 1, 14), "desde el este de la Sierra de San Pedro se entra en la cañada (%s)" % donde())
	var solo_sierra := true
	for s in M.mapa.get("salidas", []):
		solo_sierra = solo_sierra and str(s["a"]) == "sierra_san_pedro"
	ok(solo_sierra and M.mapa.get("salidas", []).size() == 3, "la cañada solo tiene la salida a la sierra: no corta ninguna ruta")
	ok(str(M.mapa.get("rotulo", "")) == "CAÑADA REAL", "el rótulo de arriba dice CAÑADA REAL")
	# 2. Las ovejas: seis filas, cada una en su sentido y a su ritmo, sobre el camino.
	var filas := {}
	var en_camino := true
	for o in Juegos.ovejas:
		filas[int(o["y"])] = int(o["sentido"])
		en_camino = en_camino and M.letra(3, int(o["y"])) == ","
	ok(filas.size() == 6 and en_camino and Juegos.ovejas.size() >= 12, "hay %d ovejas en seis filas de camino" % Juegos.ovejas.size())
	var alternan := true
	for y in range(5, 10):
		alternan = alternan and int(filas.get(y, 0)) == -int(filas.get(y + 1, 0))
	ok(alternan, "las filas alternan el sentido")
	var vels := {}
	for f in C["filas"]:
		vels[float(f["vel"])] = true
	ok(vels.size() == 6, "cada fila va a su velocidad")
	await foto("canada_1_entrada")
	var o0: Dictionary = Juegos.ovejas[0]
	var x_antes := float(o0["x"])
	Juegos.avanzar(M, 1.0)
	ok(absf(float(o0["x"]) - x_antes - float(o0["vel"]) * float(o0["sentido"])) < 0.01, "en un segundo la primera avanza lo que marca su fila (%.1f casillas)" % float(o0["vel"]))
	ok(Juegos.toques == 0, "en la entrada, lejos de las filas, ninguna te toca")
	var dentro := true
	for k in 400:
		Juegos.avanzar(M, 0.1)
		for o in Juegos.ovejas:
			dentro = dentro and float(o["x"]) >= -1.01 and float(o["x"]) <= float(M.ancho) + 0.01
	ok(dentro and Juegos.toques == 0, "en 40 segundos salen por un lado y vuelven por el otro, sin perderse")
	# 3. Una oveja que toca devuelve al hueco de la valla de abajo y cuenta un intento.
	poner(6, 7)
	for o in Juegos.ovejas:
		if int(o["y"]) == 7:
			o["x"] = 10.0 if int(o["sentido"]) > 0 else 2.0
	Juegos.avanzar(M, 0.01)
	ok(Juegos.toques == 0 and aqui("canada_real", 6, 7), "con las ovejas de su fila a cuatro casillas, no hay toque")
	await foto("canada_2_en_la_fila")
	var la: Dictionary = {}
	for o in Juegos.ovejas:
		if int(o["y"]) == 7:
			la = o
	la["x"] = 4.0
	la["sentido"] = 1
	var cuadros_toque := 0
	for k in 30:
		Juegos.avanzar(M, 0.05)
		cuadros_toque += 1
		if Juegos.toques > 0:
			break
	ok(Juegos.toques == 1 and cuadros_toque > 3, "la oveja llega andando hasta el jugador y lo toca (a los %d pasos de reloj)" % cuadros_toque)
	await tras_el_toque()
	ok(aqui("canada_real", 6, 12) and M.dir == "arriba", "el toque devuelve al hueco de la valla de abajo (%s)" % donde())
	ok(Juegos.intentos == 1, "y el letrero pasa a «Intentos: 1»")
	ok(not M.bloqueado and M._fundido == 0.0, "tras el fundido se puede volver a andar")
	await foto("canada_3_tras_el_toque")
	# 4. Meterse andando contra una oveja también cuenta.
	for o in Juegos.ovejas:
		o["vel"] = 0.0
		o["x"] = 0.0
	for o in Juegos.ovejas:
		if int(o["y"]) == 10:
			o["x"] = 6.0
			break
	await andar("arriba")
	await andar("arriba")
	Juegos.avanzar(M, 0.01)
	await tras_el_toque()
	ok(Juegos.toques == 2 and Juegos.intentos == 2 and aqui("canada_real", 6, 12), "meterse en la casilla de una oveja: otro intento y a la valla")
	# 5. Llegar arriba da el premio, una sola vez.
	for o in Juegos.ovejas:
		o["x"] = 0.0
	var perras: int = Partida.cuantos("perras")
	var ung: int = Partida.cuantos("unguento")
	var marca := vistos.size()
	await andar("arriba", 8)
	await cerrar_todo()
	ok(aqui("canada_real", 6, 4), "se cruza hasta arriba (%s)" % donde())
	ok(dicho("Has cruzado la cañada", marca), "al llegar, el pastor habla")
	ok(Partida.cuantos("perras") == perras + int(C["premio_perras"]) and Partida.cuantos("unguento") == ung + int(C["premio_cuantos"]), "y da su premio: %d perras y %d ungüentos" % [int(C["premio_perras"]), int(C["premio_cuantos"])])
	ok(Partida.bandera("canada_cruzada") and Juegos.cruces == 1 and Juegos.intentos == 0, "queda la bandera canada_cruzada y los intentos vuelven a cero")
	await foto("canada_4_arriba")
	# 6. El pastor, hablando con él.
	await andar("arriba", 2)
	await en("canada_real", 8, 2, "derecha")
	marca = await habla("derecha")
	ok(dicho("el premio ya te lo llevaste", marca), "el pastor, después: se puede repetir, pero sin premio")
	# 7. Repetir: sin premio.
	await en("canada_real", 6, 11, "arriba")
	for o in Juegos.ovejas:
		o["vel"] = 0.0
		o["x"] = 0.0
	perras = Partida.cuantos("perras")
	marca = vistos.size()
	await andar("arriba", 7)
	await cerrar_todo()
	ok(aqui("canada_real", 6, 4) and Juegos.cruces == 2 and Partida.cuantos("perras") == perras, "la segunda vez se llega arriba y no hay más premio")
	ok(dicho("Ni un roce", marca), "y si ha sido sin toques, el pastor lo dice")
	# 8. De vuelta abajo no salta nada, y se sale a la sierra.
	marca = vistos.size()
	await andar("abajo", 8)
	ok(aqui("canada_real", 6, 12) and vistos.size() == marca, "bajar no dispara nada")
	await en("canada_real", 1, 14, "izquierda")
	await andar("izquierda")
	ok(aqui("sierra_san_pedro", 34, 16), "se vuelve a la sierra por donde se entró (%s)" % donde())
	ok(Juegos.ovejas.is_empty(), "fuera de la cañada no hay ovejas de juego")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
