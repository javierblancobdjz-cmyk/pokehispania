extends Node
## Prueba de LA LATA DE PERRUNILLAS (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, pieza 2): Lucio da doce;
## Fulgencio, la vecina de los soportales y la tía Felisa piden una (se puede dar o no, y piden una sola vez); la
## mochila dice cuántas quedan; y Herminia las cuenta: dice y paga según lleguen doce, de ocho a once o menos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/lata.gd --guardado=<copia de la partida de humo>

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


const Lata = preload("res://codigo/lata.gd")

func cosa_de(mapa: String, id: String) -> Dictionary:
	for o in Datos.mapa(mapa)["objetos"]:
		if str(o.get("id", "")) == id:
			return o
	return {}

## Como hablarle (lo suyo y, detrás, si pide perrunilla). dar: 0 se la da, 1 no; devuelve si ha preguntado.
func visita(o: Dictionary, dar: int) -> bool:
	var fin := [false]
	var pregunto := [false]
	var f := func():
		await M._guion(o)
		await Lata.pedir(M, o)
		fin[0] = true
	f.call()
	for i in 500:
		await cuadros(2)
		_apuntar()
		if fin[0]:
			break
		if con_opciones():
			pregunto[0] = str(arriba().opciones[0]) == "Darle una"
			await elige(dar)
		elif not P.pila.is_empty():
			P.pulsar("aceptar")
	await cuadros(2)
	return pregunto[0]

func mision(id: String) -> Dictionary:
	for m in Misiones.todas():
		if str(m["id"]) == id:
			return m
	return {}

## Herminia recibe la lata con n perrunillas: devuelve lo que ha dicho desde entonces.
func entrega(n: int) -> int:
	Partida.datos["misiones"].erase("la_guia_herminia")
	Partida.datos["banderas"].erase("lata_entregada")
	Partida.poner_bandera("lata_lucio")
	Partida.poner_bandera("lata_abierta")
	Partida.datos["objetos"]["perrunilla"] = n
	var marca := vistos.size()
	Misiones.al_hablar(P, cosa_de("villarreal", "herminia_villarreal"))
	await cuadros(2)
	await pasar_textos()
	await cuadros(2)
	return marca

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Partida.poner_bandera("inicial_elegido")
	for id in ["lata_de_lucio", "la_guia_herminia", "la_montanera"]:
		Partida.datos["misiones"].erase(id)
	for b in ["lata_lucio", "lata_abierta", "lata_entregada", "vencido_herminia_buitrera", "hecha_fulgencio", "hecha_vecina_soportales", "pidio_una_fulgencio", "pidio_una_vecina_soportales", "pidio_una_tia_felisa"]:
		Partida.datos["banderas"].erase(b)
	Partida.datos["objetos"].erase("perrunilla")

	# ---------------- 1. Sin lata nadie pide nada
	ok(Datos.objetos.has("perrunilla") and str(Datos.objetos["perrunilla"]["clase"]) == "recuerdo" and Partida.cuantos("perrunilla") == 0 and not Lata.la_lleva(), "la lata es un objeto con cuenta y al principio no se lleva")
	await en("casa_hospedera", 6, 5, "arriba")
	var felisa := cosa_de("casa_hospedera", "tia_felisa")
	var marca := vistos.size()
	var p: bool = await visita(felisa, 1)
	ok(not p and dicho("Esmorecerse es llorar tanto", marca) and not dicho("perrunillas", marca), "sin lata, la tía Felisa dice lo suyo y no pide nada")

	# ---------------- 2. Lucio da doce
	Partida.poner_bandera("vencido_barquero_lucio")
	marca = vistos.size()
	Misiones.al_hablar(P, cosa_de("riberos_tajo", "barquero_lucio"))
	await cuadros(2)
	await pasar_textos()
	ok(Partida.cuantos("perrunilla") == 12 and Lata.la_lleva() and dicho("Misión cumplida: «La lata de Lucio». Recibes 12 perrunillas.", marca), "Lucio da la lata con doce perrunillas (%d)" % Partida.cuantos("perrunilla"))
	await cerrar_todo()

	# ---------------- 3. La tía Felisa pide una, por la vía de verdad (hablarle de frente)
	await en("casa_hospedera", 6, 4, "arriba")
	marca = vistos.size()
	P.pulsar("aceptar")
	for i in 300:
		await cuadros(2)
		_apuntar()
		if con_opciones():
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	var pregunta := str(arriba().paginas.back()) if con_opciones() else ""
	ok(con_opciones() and str(arriba().opciones[0]) == "Darle una" and str(arriba().opciones[1]) == "No, son de Herminia" and pregunta.contains("quedan doce") and dicho("¿Eso que huele son perrunillas?", marca), "al hablarle, después de lo suyo pide una y se puede elegir (%s)" % pregunta)
	await elige(0)
	await pasar_textos()
	await cuadros(3)
	ok(Partida.cuantos("perrunilla") == 11 and dicho("¡Ay, qué rica!", marca) and dicho("En la lata quedan once.", marca) and Partida.bandera("pidio_una_tia_felisa"), "si se le da, queda una menos y lo dice (%d)" % Partida.cuantos("perrunilla"))
	marca = vistos.size()
	p = await visita(felisa, 0)
	ok(not p and Partida.cuantos("perrunilla") == 11 and dicho("Esmorecerse", marca), "no pide dos veces")

	# ---------------- 4. Fulgencio no pide hasta tener sus cochinos; se le puede decir que no
	var fulg := cosa_de("garrovillas", "fulgencio")
	ok(not Lata.pide(fulg), "Fulgencio no pide mientras le faltan los cochinos")
	Partida.poner_bandera("hecha_fulgencio")
	await en("garrovillas", 15, 20, "arriba")
	marca = vistos.size()
	p = await visita(fulg, 1)
	ok(p and Partida.cuantos("perrunilla") == 11 and dicho("¿No llevarás alguna perrunilla?", marca) and dicho("Lo que es de otro se entrega entero.", marca) and Partida.bandera("pidio_una_fulgencio"), "con los cochinos en casa pide una; si no se la das, la lata sigue igual")
	marca = vistos.size()
	p = await visita(fulg, 0)
	ok(not p, "y tampoco insiste")

	# ---------------- 5. La vecina de los soportales, con el recado hecho; en la partida de creador también se gasta
	var vec := cosa_de("garrovillas", "vecina_soportales_despues")
	ok(not Lata.pide(vec) and str(cosa_de("garrovillas", "vecina_soportales").get("pide_una", "")) == "perrunilla", "la vecina no pide hasta acabar su recado")
	Partida.poner_bandera("hecha_vecina_soportales")
	var era_creador: bool = Nube.creador
	Nube.creador = true
	marca = vistos.size()
	p = await visita(vec, 0)
	Nube.creador = era_creador
	ok(p and Partida.cuantos("perrunilla") == 10 and dicho("Estas llevan manteca de la buena.", marca) and dicho("En la lata quedan diez.", marca), "la vecina pide una y, dada, quedan diez (también con la partida de creador)")

	# ---------------- 6. La mochila dice cuántas quedan
	marca = vistos.size()
	P.ver_mochila()
	await cuadros(3)
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Lata de perrunillas.", marca) and dicho("quedan 10.", marca), "en la mochila sale la lata con las que quedan")

	# ---------------- 7. Herminia las cuenta: tres tramos, tres premios
	var caldo0: int = Partida.cuantos("caldo")
	marca = await entrega(10)
	ok(Misiones.estado("la_guia_herminia") == "hecha" and dicho("Herminia: ¿Perrunillas de mi hermano Lucio? A ver, a ver...", marca) and dicho("Aquí hay diez. ¿Te las has comido tú o el porquero?", marca) and dicho("el rey Carlos III", marca) and Partida.cuantos("caldo") == caldo0 + 2 and Partida.cuantos("perrunilla") == 0 and not Lata.la_lleva(), "con diez: «Aquí hay diez…», 2 caldos, y se queda la lata")
	ok(dicho("Misión cumplida: «La guía Herminia». Recibes 2 caldos de la abuela.", marca), "y el aviso dice el premio de ese tramo")
	var miel0: int = Partida.cuantos("miel")
	marca = await entrega(12)
	ok(dicho("¡Doce! O eres de fiar o no te gustan las perrunillas.", marca) and dicho("miel de la Maruja, que es de fiar como tú", marca) and Partida.cuantos("miel") == miel0 + 1, "con doce: «¡Doce!…» y un tarro de miel de la Maruja")
	var ung0: int = Partida.cuantos("unguento")
	marca = await entrega(7)
	ok(dicho("¿Siete? Esto no es una lata, es un rumor de lata.", marca) and Partida.cuantos("unguento") == ung0 + 1, "con siete: «un rumor de lata» y 1 ungüento")
	marca = vistos.size()
	p = await visita(felisa, 0)
	ok(not p, "entregada la lata, ya nadie pide")

	# ---------------- 8. Partidas de la beta anterior: lata recibida sin cuenta
	Partida.datos["banderas"].erase("lata_entregada")
	Partida.datos["banderas"].erase("lata_abierta")
	Partida.datos["objetos"].erase("perrunilla")
	Partida.poner_bandera("lata_lucio")
	Lata.poner_al_dia()
	ok(Partida.cuantos("perrunilla") == 12 and Partida.bandera("lata_abierta"), "a quien recibió la lata antes de que contara se le ponen sus doce")
	Lata.poner_al_dia()
	Partida.datos["objetos"]["perrunilla"] = 0
	Lata.poner_al_dia()
	ok(Partida.cuantos("perrunilla") == 0, "y solo una vez")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
