extends Node
## Prueba del mercadillo de la Plaza Alta (Badajoz grande, 15-12, solo beta): tres puestos bajo los soportales, cada uno
## con su tendero y su surtido (plantas, cacharros y pesca). Es una tienda más: no pelea nadie.
## Uso: godot --headless --path . -- --prueba=res://pruebas/mercadillo.gd --guardado=<copia de la partida de humo>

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

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Partida.poner_bandera("cuaderno")
	Partida.datos["visitados"]["badajoz"] = true
	Partida.sumar("perras", 200)
	var puestos := [
		[22, 34, "mercadillo_plantas", ["unguento", "caldo"], "Hierbera: Romero, árnica y tomillo", "casillas/puesto_plantas", 23],
		[29, 34, "mercadillo_cacharros", ["red", "cuerda_huida"], "Cacharrera: Redes de esparto y cuerda", "casillas/puesto_cacharros", 30],
		[34, 34, "mercadillo_pesca", ["red_fina"], "Pescador: Aparejos de río", "casillas/puesto_pesca", 35],
	]
	var nombres := {}
	var precios := {}
	for a in Datos.tienda["articulos"]:
		nombres[str(a["id"])] = str(a["nombre"])
		precios[str(a["id"])] = int(a["precio"])
	var k_foto := 0
	for p in puestos:
		var x: int = p[0]
		var y: int = p[1]
		await en("badajoz", x, y + 1, "arriba")
		var tendero = M.objeto_en(x, y)
		var puesto = M.objeto_en(int(p[6]), y)
		ok(tendero != null and str(tendero.get("guion", "")) == "tienda" and str(tendero.get("puesto", "")) == str(p[2]) and puesto != null and str(puesto.get("sprite", "")) == str(p[5]), "%s: está el puesto y, a su lado, quien lo atiende" % str(p[2]))
		k_foto += 1
		if k_foto == 1:
			await foto("mercadillo_1_plantas")
		elif k_foto == 3:
			await foto("mercadillo_3_pesca")
		var marca := vistos.size()
		await hablar("arriba")
		var ops: Array = arriba().opciones if con_opciones() else []
		var bien := ops.size() == (p[3] as Array).size() + 1 and str(ops.back()) == "Nada más"
		for i in (p[3] as Array).size():
			if bien and not str(ops[i]).begins_with(nombres[str(p[3][i])]):
				bien = false
		ok(dicho(str(p[4]), marca) and bien, "%s: saluda y enseña su surtido %s" % [str(p[2]), str(ops)])
		if k_foto == 2:
			await foto("mercadillo_2_cacharros_menu")
		var id := str(p[3][0])
		var antes_n: int = Partida.cuantos(id)
		var antes_p: int = Partida.cuantos("perras")
		await elige(0)
		await pasar_textos()
		ok(Partida.cuantos(id) == antes_n + 1 and Partida.cuantos("perras") == antes_p - int(precios[id]) and con_opciones(), "%s: se compra «%s» por %d perras y sigue el menú" % [str(p[2]), nombres[id], int(precios[id])])
		await elige((p[3] as Array).size())
		await pasar_textos()
		await cerrar_todo()
		ok(P.pila.is_empty() and not M.bloqueado and M.mapa_id == "badajoz", "%s: con «Nada más» se despide y se sigue en la plaza" % str(p[2]))
	# Sin cuaderno no hay redes (norma de la doctora), y nadie pelea.
	Partida.datos["banderas"].erase("cuaderno")
	await en("badajoz", 34, 35, "arriba")
	var marca2 := vistos.size()
	var redes: int = Partida.cuantos("red_fina")
	await hablar("arriba")
	await elige(0)
	await pasar_textos()
	ok(dicho("Sin cuaderno no te vendo red", marca2) and Partida.cuantos("red_fina") == redes, "sin cuaderno, el pescador no vende red")
	await elige(1)
	await pasar_textos()
	await cerrar_todo()
	Partida.poner_bandera("cuaderno")
	var largos: Array = []
	var n_textos := 0
	for p in puestos:
		for k in Datos.tienda["textos_" + str(p[2])]:
			n_textos += 1
			if UI.alto_parrafo(str(Datos.tienda["textos_" + str(p[2])][k]), 864, 30) > 134.0:
				largos.append("%s %s" % [str(p[2]), k])
	ok(largos.is_empty() and n_textos >= 16, "las %d frases de los tenderos caben en tres líneas %s" % [n_textos, str(largos)])
	ok(M.transitable(38, 34) and M.transitable(38, 33) and M.transitable(26, 35), "los puestos no tapan el paso a la escalera de la Alcazaba ni la plaza")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
