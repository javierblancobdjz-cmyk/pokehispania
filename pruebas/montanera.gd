extends Node
## Prueba de LA MONTANERA (15-12, solo beta; D-POKEHISPANIA-CANADA-MONTANERA): se entra desde la Dehesa del norte, el porquero
## explica y empieza, se cogen bellotas, el jabalí que ve al jugador en su línea embiste, el tope quita la mitad y aturde,
## y al acabar el tiempo se cuentan las bellotas (con ocho, prueba pasada y premio una vez).
## Uso: godot --headless --path . -- --prueba=res://pruebas/montanera.gd --guardado=<copia de la partida de humo>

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


func poner(x: int, y: int, d: String = "abajo") -> void:
	M.jx = x
	M.jy = y
	M.dir = d
	M.pos_visual = Vector2(x, y) * 48
	M.moviendo = false
	M.queue_redraw()

## Habla con el porquero y dice que sí.
func empezar() -> void:
	await en("montanera", 2, 6, "arriba")
	await hablar("arriba")
	await pasar_textos()
	if con_opciones():
		await elige(0)
	await cuadros(3)

## Deja a los jabalíes quietos y lejos (para medir otra cosa).
func jabalies_fuera() -> void:
	for j in Juegos.jabalies:
		j["de"] = int(j["de"])
		j["modo"] = "pasea"
	Juegos.cfg["montanera"]["paso"] = 0.0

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
	var m: Dictionary = Juegos.montanera()
	var paso_real := float(m["paso"])
	# 1. Se entra desde la dehesa; encinar cerrado de unas 12 x 13 casillas.
	await en("dehesa_norte", 28, 10, "derecha")
	await andar("derecha")
	ok(aqui("montanera", 1, 7), "desde el este de la Dehesa del norte se entra en el encinar (%s)" % donde())
	ok(M.ancho == 14 and M.alto == 15 and M.mapa.get("salidas", []).size() == 3, "encinar cerrado de 12 x 13 por dentro, con una sola entrada")
	ok(not Juegos.en_juego and Juegos.suelo.is_empty() and Juegos.jabalies.is_empty(), "antes de hablar con el porquero no hay bellotas ni jabalíes")
	# Las casillas de las bellotas y las líneas de los jabalíes están libres de encinas.
	var malas: Array = []
	for b in m["bellotas"]:
		if not M.transitable(int(b[0]), int(b[1])):
			malas.append(b)
	for d in m["jabalies"]:
		for k in range(int(d["de"]), int(d["a"]) + 1):
			var c := Vector2i(k, int(d["fijo"])) if str(d["eje"]) == "x" else Vector2i(int(d["fijo"]), k)
			if not M.transitable(c.x, c.y):
				malas.append(c)
	ok(malas.is_empty() and m["bellotas"].size() >= 16 and m["jabalies"].size() in [2, 3], "%d bellotas y %d jabalíes, todos sobre casillas libres %s" % [m["bellotas"].size(), m["jabalies"].size(), str(malas)])
	await foto("montanera_1_antes")
	# 2. El porquero explica y pregunta; «Ahora no» no empieza.
	await en("montanera", 2, 6, "arriba")
	var marca := vistos.size()
	await hablar("arriba")
	await pasar_textos()
	ok(dicho("Tienes medio minuto", marca) and con_opciones(), "el porquero explica el juego y pregunta si se empieza")
	await elige(1)
	await cerrar_todo()
	ok(not Juegos.en_juego, "con «Ahora no», no empieza")
	# 3. Empieza: 30 segundos, bellotas repartidas y jabalíes sueltos.
	await empezar()
	ok(Juegos.en_juego and absf(Juegos.queda - float(m["segundos"])) < 0.01 and int(m["segundos"]) == 30, "al decir que sí empieza: quedan 30 segundos")
	ok(Juegos.suelo.size() == m["bellotas"].size() and Juegos.jabalies.size() == m["jabalies"].size() and Juegos.bellotas == 0, "salen %d bellotas y %d jabalíes; el letrero dice «Bellotas: 0»" % [Juegos.suelo.size(), Juegos.jabalies.size()])
	await foto("montanera_2_empieza")
	# 4. Los jabalíes van y vienen en línea recta.
	var j0: Dictionary = Juegos.jabalies[0]
	poner(1, 9)  # lejos de todas las líneas
	var minimo := 99.0
	var maximo := -99.0
	var fila_fija := true
	for k in 120:
		Juegos.avanzar(M, 0.1)
		minimo = minf(minimo, float(j0["p"]))
		maximo = maxf(maximo, float(j0["p"]))
		fila_fija = fila_fija and int(j0["fijo"]) == 3
	ok(absf(minimo - float(j0["de"])) < 0.01 and absf(maximo - float(j0["a"])) < 0.01 and fila_fija, "el primero recorre su fila de punta a punta y vuelve (de %d a %d)" % [int(j0["de"]), int(j0["a"])])
	ok(Juegos.topes == 0 and absf(Juegos.queda - 18.0) < 0.05, "y el reloj ha bajado doce segundos (quedan %.1f)" % Juegos.queda)
	# 5. Coger bellotas andando.
	Juegos.cfg["montanera"]["paso"] = 0.0
	for j in Juegos.jabalies:
		j["modo"] = "pasea"
		j["p"] = float(j["a"])
	poner(1, 9)
	await andar("abajo")
	ok(aqui("montanera", 1, 10) and Juegos.bellotas == 1 and not Juegos.suelo.has(Vector2i(1, 10)), "al pisar una bellota se coge: «Bellotas: 1»")
	await foto("montanera_3_bellota")
	# 6. El jabalí que te ve en su línea, a cuatro casillas o menos, avisa con «!» y embiste más rápido.
	j0["p"] = 10.0
	j0["sentido"] = -1
	poner(5, 3)
	ok(not Juegos.lo_ve(M, j0), "a cinco casillas no te ve")
	poner(6, 3)
	ok(Juegos.lo_ve(M, j0), "a cuatro casillas, en su fila y de frente, te ve")
	poner(6, 4)
	ok(not Juegos.lo_ve(M, j0), "fuera de su fila no te ve")
	j0["sentido"] = 1
	poner(6, 3)
	ok(not Juegos.lo_ve(M, j0), "de espaldas no te ve")
	var j2: Dictionary = Juegos.jabalies[2]
	j2["p"] = 9.0
	j2["sentido"] = -1
	poner(8, 6)
	ok(Juegos.lo_ve(M, j2), "el que va de arriba abajo ve en su columna")
	j0["sentido"] = -1
	j2["p"] = 4.0
	Juegos.bellotas = 7
	poner(6, 3)
	Juegos.cfg["montanera"]["paso"] = paso_real
	Juegos.avanzar(M, 0.05)
	ok(str(j0["modo"]) == "aviso", "al verte se para y suelta el «!»")
	await foto("montanera_4_te_ve")
	var p_aviso := float(j0["p"])
	Juegos.avanzar(M, 0.2)
	ok(absf(float(j0["p"]) - p_aviso) < 0.01, "mientras avisa no se mueve")
	Juegos.avanzar(M, 0.2)
	ok(str(j0["modo"]) == "embiste", "y embiste")
	var p1 := float(j0["p"])
	Juegos.avanzar(M, 0.1)
	ok(absf(p1 - float(j0["p"]) - float(m["embiste"]) * 0.1) < 0.01 and float(m["embiste"]) > paso_real * 2.0, "embistiendo va en recto a %.1f casillas por segundo (paseando, %.1f)" % [float(m["embiste"]), paso_real])
	# 7. Si te topa: pierdes la mitad y un instante de aturdimiento.
	for k in 20:
		Juegos.avanzar(M, 0.05)
		if Juegos.topes > 0:
			break
	ok(Juegos.topes == 1 and Juegos.bellotas == 3, "el tope quita la mitad: de 7 quedan %d" % Juegos.bellotas)
	ok(M.bloqueado, "y deja un instante aturdido (no se puede andar)")
	await foto("montanera_5_tope")
	Juegos.avanzar(M, 0.3)
	ok(M.bloqueado, "a las tres décimas sigue aturdido")
	Juegos.avanzar(M, 0.5)
	ok(not M.bloqueado, "en menos de un segundo se puede andar otra vez")
	var topes_antes: int = Juegos.topes
	j0["p"] = 6.2
	Juegos.avanzar(M, 0.05)
	ok(Juegos.topes == topes_antes, "recién topado hay un respiro: no te topan dos veces seguidas")
	# 8. Fin del tiempo con menos de ocho: no pasa la prueba y se puede reintentar.
	Juegos.cfg["montanera"]["paso"] = 0.0
	for j in Juegos.jabalies:
		j["modo"] = "pasea"
		j["p"] = float(j["a"])
	poner(1, 9)
	marca = vistos.size()
	var perras: int = Partida.cuantos("perras")
	Juegos.avanzar(M, 60.0)
	await cuadros(3)
	await pasar_textos()
	await cerrar_todo()
	ok(not Juegos.en_juego and Juegos.partidas == 1, "al acabar el tiempo se para el juego")
	ok(dicho("Has cogido 3 bellotas", marca) and dicho("lo intentas otra vez", marca), "cuenta las bellotas (3) y, con menos de ocho, manda repetir")
	ok(not Partida.bandera("montanera_pasada") and Partida.cuantos("perras") == perras, "sin premio ni prueba pasada")
	ok(Juegos.suelo.is_empty() and Juegos.jabalies.is_empty(), "y se recogen bellotas y jabalíes")
	# 9. Reintento con ocho o más: prueba pasada y premio, una sola vez.
	Juegos.cfg["montanera"]["paso"] = paso_real
	await empezar()
	ok(Juegos.en_juego and Juegos.bellotas == 0 and Juegos.suelo.size() == m["bellotas"].size(), "se puede reintentar: todo empieza de cero")
	Juegos.cfg["montanera"]["paso"] = 0.0
	for j in Juegos.jabalies:
		j["p"] = float(j["a"])
	Juegos.bellotas = 9
	poner(1, 9)
	marca = vistos.size()
	Juegos.avanzar(M, 60.0)
	await cuadros(3)
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Has cogido 9 bellotas", marca) and dicho("Prueba pasada", marca), "con nueve: prueba pasada")
	ok(Partida.bandera("montanera_pasada") and Partida.cuantos("perras") == perras + int(m["premio_perras"]), "queda la bandera montanera_pasada y da %d perras" % int(m["premio_perras"]))
	ok(int(Partida.datos.get("montanera_mejor", 0)) == 9, "apunta la mejor marca (9)")
	# 10. Otra vez: ya no hay premio de paso; con catorce, el premio gordo una vez.
	Juegos.cfg["montanera"]["paso"] = paso_real
	await empezar()
	Juegos.cfg["montanera"]["paso"] = 0.0
	for j in Juegos.jabalies:
		j["p"] = float(j["a"])
	Juegos.bellotas = int(m["oro"])
	poner(1, 9)
	perras = Partida.cuantos("perras")
	var redes: int = Partida.cuantos(str(m["premio_oro"]))
	marca = vistos.size()
	Juegos.avanzar(M, 60.0)
	await cuadros(3)
	await pasar_textos()
	await cerrar_todo()
	ok(Partida.cuantos("perras") == perras and dicho("mejor montanera", marca), "repetir no da más perras, y canta la marca nueva")
	ok(Partida.bandera("montanera_oro") and Partida.cuantos(str(m["premio_oro"])) == redes + 1, "con %d bellotas, el premio gordo (una vez)" % int(m["oro"]))
	# 11. Salir del encinar a medias lo deja todo recogido.
	Juegos.cfg["montanera"]["paso"] = paso_real
	await empezar()
	await en("montanera", 1, 7, "izquierda")
	ok(not Juegos.en_juego, "volver a entrar en el mapa para el juego")
	await empezar()
	await en("montanera", 1, 7, "izquierda")
	await andar("izquierda")
	ok(aqui("dehesa_norte", 28, 10) and not Juegos.en_juego and Juegos.jabalies.is_empty() and not M.bloqueado, "salir a la dehesa a medias para el juego sin dejar nada colgado (%s)" % donde())
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
