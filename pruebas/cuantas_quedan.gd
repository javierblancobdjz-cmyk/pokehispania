extends Node
## Prueba de «quién me reta y cuántas le quedan» (D-POKEHISPANIA-COMBATE-CUANTAS-QUEDAN, decisión de Javier del 14-12):
##  1. contra un entrenador, antes del primer turno sale la presentación: «¡<nombre> te reta! Lleva <n> alimañas»;
##  2. durante el combate cada lado lleva sus bolitas: una por alimaña, llena si está en pie y gris si ha caído;
##  3. al caer una alimaña del rival, su bolita se apaga y sale la siguiente;
##  4. contra una salvaje no hay presentación ni bolitas del rival (las mías, sí).
## Parte de una partida con equipo (la que deja humo.gd). Con ventana y --cap=<carpeta> saca fotos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/cuantas_quedan.gd --guardado=<copia de la partida de humo>

const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

var P
var M
var fallos := 0
var dichos: Array = []
var _vistos := {}

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not _vistos.has(t.get_instance_id()):
		_vistos[t.get_instance_id()] = true
		for pg in t.paginas:
			dichos.append(str(pg))

func dicho(trozo: String, desde: int = 0) -> bool:
	for i in range(desde, dichos.size()):
		if str(dichos[i]).contains(trozo):
			return true
	return false

## Pasa textos hasta que haya una lista de opciones arriba (la devuelve) o no quede nada (null).
func hasta_opciones() -> Variant:
	for i in 200:
		_apuntar()
		var t = arriba()
		if t == null or not (t is Dialogo):
			if M.bloqueado or M._fundido > 0.01:
				await cuadros(2)
				continue
			await cuadros(4)
			if arriba() == null:
				return null
			continue
		if not (t.opciones as Array).is_empty():
			return t
		P.pulsar("aceptar")
		await cuadros()
	return null

func elige(t, k: int) -> void:
	t.sel = k
	await cuadros()
	P.pulsar("aceptar")
	await cuadros(3)

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func el_combate() -> Variant:
	for n in P.pila:
		if n is Combate:
			return n
	return null

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	await hasta_opciones()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	Nube.creador = false
	Partida.curar_equipo()
	var mias: int = (Partida.datos["equipo"] as Array).size()

	# 1. Contra un entrenador con tres alimañas.
	M.cargar_mapa("vegas", 10, 7, "derecha")
	await cuadros(3)
	var rival: Dictionary = Alimana.crear("galapozo", 2)
	var extra := {"reserva": [Alimana.crear("galapozo", 2), Alimana.crear("galapozo", 2)], "retador": {"nombre": "el guarda Ramón", "sprite": "personas/guarda"}}
	var marca := dichos.size()
	P.combatir(rival, false, "", "vegas 10,7 derecha", extra)
	await cuadros(6)
	var c = el_combate()
	_apuntar()
	ok(c != null and c.presenta and dicho("¡El guarda Ramón te reta! Lleva 3 alimañas.", marca), "antes del primer turno sale la presentación: «¡El guarda Ramón te reta! Lleva 3 alimañas.»")
	ok(c != null and c.bolitas("rival") == [true, true, true] and c.bolitas("mia").size() == mias, "en la presentación, tres bolitas llenas del rival y una por cada alimaña mía (%d)" % mias)
	await foto("cuantas_1_presentacion")
	var t = await hasta_opciones()
	ok(t != null and str(t.opciones).contains("Luchar") and not c.presenta, "se pasa tocando y empieza el combate")
	await foto("cuantas_2_combate")
	# 2 y 3. Cae la primera del rival.
	for intento in 12:
		if c.caidas_rival > 0 or el_combate() == null:
			break
		c.rival["vida"] = 1
		t = await hasta_opciones()
		if t == null:
			break
		if str(t.opciones).contains("Luchar"):
			await elige(t, 0)
			t = await hasta_opciones()
			if t != null and not str(t.opciones).contains("Luchar"):
				await elige(t, 0)  # el primer ataque
		else:
			await elige(t, 0)
		await cuadros(10)
	t = await hasta_opciones()
	ok(el_combate() != null and c.caidas_rival == 1 and c.bolitas("rival") == [false, true, true], "al caer la primera, su bolita se apaga y quedan dos (%s)" % str(c.bolitas("rival")))
	ok(dicho("¡Sale ", marca), "y su dueño saca la siguiente")
	await foto("cuantas_3_una_caida")
	# Una mía cae: su bolita también se apaga.
	if mias >= 1:
		Partida.datos["equipo"][c.activo]["vida"] = 0
		ok(c.bolitas("mia")[c.activo] == false, "una mía debilitada apaga su bolita")
		Partida.curar_equipo()
	# Se acaba el combate (se cierra a mano: lo que se prueba ya está visto).
	c._fin("victoria")
	await cuadros(10)
	await hasta_opciones()
	await cuadros(10)

	# 4. Contra una salvaje.
	marca = dichos.size()
	P.combatir(Alimana.crear("galapozo", 2), true)
	await cuadros(6)
	c = el_combate()
	t = await hasta_opciones()
	ok(c != null and not dicho("te reta", marca) and not dicho("Te retan", marca) and c.bolitas("rival").is_empty() and c.bolitas("mia").size() == mias, "contra una salvaje no hay presentación ni bolitas del rival; las mías, sí")
	await foto("cuantas_4_salvaje")
	if c != null:
		c._fin("victoria")
	await cuadros(10)

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
