extends Node
## Prueba de la cuerda de huida (D-POKEHISPANIA-ALIMANA-CUERDA-HUIDA, decisión de Javier del 14-12 a las 23:13):
##  1. es un artículo nuevo, a 15 perras, que solo vende la planta baja de La Alimaña Inglesa (la tía Paca no);
##  2. se compra allí y el dependiente dice su frase;
##  3. al pasar de sitio seguro a zona salvaje se apunta la entrada; Badajoz, con sus parques, sigue siendo ciudad;
##  4. desde la Mochila, en zona salvaje, pregunta; «Ahora no» no gasta nada; «Tirar» gasta una y deja en la entrada;
##  5. en la ciudad y en las casas la Mochila no pregunta nada.
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/cuerda_huida.gd --guardado=<copia de la partida de humo>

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

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	await hasta_opciones()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	Nube.creador = false
	Partida.datos["objetos"]["cuerda_huida"] = 0
	Partida.datos["objetos"]["perras"] = 40
	Partida.datos["objetos"]["caldo"] = 0
	Partida.datos.erase("entrada_salvaje")

	# 1. El artículo y dónde se vende.
	var a: Dictionary = Datos.articulo("cuerda_huida")
	ok(str(a.get("nombre", "")) == "Cuerda de huida" and int(a.get("precio", 0)) == 15 and bool(a.get("solo_surtido", false)), "la cuerda de huida es un artículo de 15 perras, solo de surtido")
	M.cargar_mapa("tienda", 4, 5, "arriba")
	await cuadros(3)
	M._guion_tienda("")
	var t = await hasta_opciones()
	var lista := str(t.opciones) if t != null else ""
	ok(t != null and lista.contains("Red de esparto") and not lista.contains("Cuerda"), "la tía Paca no la vende (%s)" % lista)
	if t != null:
		await elige(t, (t.opciones as Array).size() - 1)
	await hasta_opciones()

	# 2. Se compra en la planta baja de La Alimaña Inglesa.
	M.cargar_mapa("alimana_inglesa", 16, 6, "arriba")
	await cuadros(3)
	var marca := dichos.size()
	P.pulsar("aceptar")
	await cuadros(3)
	t = await hasta_opciones()
	lista = str(t.opciones) if t != null else ""
	ok(t != null and lista.contains("Cuerda de huida · 15") and lista.contains("Red fina"), "el dependiente de la planta baja la vende a 15 perras (%s)" % lista)
	if t != null:
		await elige(t, 2)
		t = await hasta_opciones()
	ok(Partida.cuantos("cuerda_huida") == 1 and Partida.cuantos("perras") == 25 and dicho("Para cuando la cueva se pone seria.", marca), "se compra: una cuerda, 15 perras menos y la frase del dependiente (%d, %d)" % [Partida.cuantos("cuerda_huida"), Partida.cuantos("perras")])
	if t != null:
		await elige(t, (t.opciones as Array).size() - 1)
	await hasta_opciones()

	# 3. Qué es zona salvaje y dónde queda la entrada.
	ok(not M.es_salvaje("badajoz") and not M.es_salvaje("casa") and not M.es_salvaje("alimana_inglesa") and M.es_salvaje("vegas") and M.es_salvaje("siberia") and M.es_salvaje("cueva_san_pedro"), "Badajoz y las casas no son zona salvaje; las Vegas, la Siberia y la cueva, sí")
	M.cargar_mapa("badajoz", 84, 66, "derecha")
	await cuadros(3)
	P.ver_mochila()
	t = await hasta_opciones()
	ok(t == null and Partida.cuantos("cuerda_huida") == 1, "en la ciudad la Mochila no pregunta por la cuerda")
	await cuadros(4)
	M.paso("derecha")
	await cuadros(8)
	M.paso("derecha")
	for i in 80:
		await cuadros(1)
		if M.mapa_id == "vegas" and not M.bloqueado:
			break
	await hasta_opciones()
	ok(M.mapa_id == "vegas" and str(Partida.datos.get("entrada_salvaje", "")) == "vegas 1,8 derecha", "al salir de Badajoz a las Vegas se apunta la entrada (%s; %s)" % [M.mapa_id, str(Partida.datos.get("entrada_salvaje", ""))])
	# Se pasa a otra zona salvaje: la entrada sigue siendo la de las Vegas.
	M.cargar_mapa("siberia", 8, 20, "arriba")
	await cuadros(3)
	ok(str(Partida.datos.get("entrada_salvaje", "")) == "vegas 1,8 derecha", "de zona salvaje a zona salvaje no cambia la entrada")

	# 4. Desde la Mochila.
	marca = dichos.size()
	P.ver_mochila()
	t = await hasta_opciones()
	ok(t != null and str(t.opciones).contains("Tirar de la cuerda") and dicho("cuerda de huida", marca), "en zona salvaje la Mochila enseña la cuerda y pregunta si se tira de ella")
	if t != null:
		await elige(t, 1)
	await hasta_opciones()
	ok(M.mapa_id == "siberia" and Partida.cuantos("cuerda_huida") == 1, "«Ahora no» no gasta nada y se sigue en el sitio")
	P.ver_mochila()
	t = await hasta_opciones()
	if t != null:
		await elige(t, 0)
	await hasta_opciones()
	await cuadros(10)
	ok(M.mapa_id == "vegas" and M.jx == 1 and M.jy == 8 and Partida.cuantos("cuerda_huida") == 0, "«Tirar de la cuerda» gasta una y deja en la entrada de la zona (%s %d,%d; quedan %d)" % [M.mapa_id, M.jx, M.jy, Partida.cuantos("cuerda_huida")])
	ok(P.pila.is_empty() and not M.bloqueado and M._fundido < 0.01, "y se puede seguir andando")
	P.ver_mochila()
	t = await hasta_opciones()
	ok(t == null, "sin cuerdas, la Mochila ya no pregunta")
	# Sin entrada apuntada: al sitio de descanso visitado más cercano.
	Partida.datos["objetos"]["cuerda_huida"] = 1
	Partida.datos.erase("entrada_salvaje")
	M.cargar_mapa("vegas", 10, 7, "derecha")
	await cuadros(3)
	P.ver_mochila()
	t = await hasta_opciones()
	if t != null:
		await elige(t, 0)
	await hasta_opciones()
	await cuadros(10)
	ok(M.mapa_id != "vegas" and not M.es_salvaje(str(M.mapa_id)) and Partida.cuantos("cuerda_huida") == 0, "sin entrada apuntada, la cuerda lleva al sitio de descanso visitado más cercano (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
