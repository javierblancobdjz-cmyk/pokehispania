extends Node
## Prueba del paseo de murallas (Badajoz grande, 15-12, solo beta): se sube por la escalera de la muralla del sur, se recorre
## el camino de ronda con sus dos baluartes en punta, hay hierba con alimañas en los huecos, dos cosas olvidadas y nadie pelea.
## Uso: godot --headless --path . -- --prueba=res://pruebas/murallas.gd --guardado=<copia de la partida de humo>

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
	var B: Dictionary = Partida.datos["banderas"]
	for b in B.keys():
		if str(b).contains("murallas"):
			B.erase(b)
	Partida.datos["visitados"]["badajoz"] = true

	# ---------------- 1. Subir y bajar
	await en("badajoz", 52, 61, "abajo")
	await foto("murallas_1_escalera")
	ok(M.letra(52, 63) == "H" and M.transitable(52, 62) and not M.transitable(52, 64), "en la muralla del sur hay una escalera, y no sirve de atajo a la ronda")
	await andar("abajo", 3)
	ok(aqui("murallas", 22, 2), "por la escalera se sube al paseo de murallas (%s)" % donde())
	await foto("murallas_2_arriba")
	await andar("arriba", 1)
	ok(aqui("badajoz", 52, 62), "y se baja al mismo sitio (%s)" % donde())

	# ---------------- 2. El paseo
	var mm: Dictionary = Datos.mapa("murallas")
	await en("murallas", 22, 2, "abajo")
	var paseo := true
	for x in range(1, 45):
		# donde hay alguien parado no se pisa, pero se pasa por la casilla de al lado
		if (not M.transitable(x, 2) and M.objeto_en(x, 2) == null) or (not M.transitable(x, 3) and M.objeto_en(x, 3) == null) or (M.objeto_en(x, 2) != null and M.objeto_en(x, 3) != null):
			paseo = false
	ok(paseo and not bool(mm.get("interior", false)), "el camino de ronda se anda de punta a punta, dos casillas de ancho")
	ok(M.letra(11, 9) == "K" and M.letra(34, 9) == "K" and M.transitable(11, 7) and M.transitable(34, 7) and M.letra(11, 7) == "y", "hay dos baluartes en punta, con hierba en los huecos")
	var ids: Array = []
	for z in Datos.encuentros.get("murallas_huecos", []):
		ids.append(str(z["id"]))
	ids.sort()
	var peleones := 0
	for o in mm.get("objetos", []):
		if str(o.get("tipo", "")) == "combate" or str(o.get("guion", "")) == "combate" or o.has("vista") or o.has("equipo"):
			peleones += 1
	ok(str(mm.get("encuentros", {}).get("y", "")) == "murallas_huecos" and ids == ["crotora", "crotorin", "gazapin", "pinchurro"] and peleones == 0, "en la hierba salen alimañas %s y no hay entrenadores" % str(ids))
	await en("murallas", 11, 5, "abajo")
	await foto("murallas_3_baluarte")

	# ---------------- 3. Lo olvidado y la gente
	var ung: int = Partida.cuantos("unguento")
	var red: int = Partida.cuantos("red")
	await en("murallas", 11, 7, "abajo")
	var marca := await habla("abajo")
	ok(Partida.cuantos("unguento") == ung + 1 and M.objeto_en(11, 8) == null, "en la punta del primer baluarte hay un ungüento olvidado")
	await en("murallas", 34, 7, "abajo")
	marca = await habla("abajo")
	ok(Partida.cuantos("red") == red + 1 and M.objeto_en(34, 8) == null, "y en la del segundo, una red")
	await en("murallas", 34, 5, "abajo")
	marca = await habla("abajo")
	ok(dicho("cada baluarte es una punta de la estrella", marca), "la pintora explica el dibujo de la muralla")
	await en("murallas", 22, 2, "arriba")
	await andar("derecha", 1)
	marca = await habla("arriba")
	ok(dicho("Muralla abaluartada, del siglo XVII", marca), "al mirar el pretil se dice lo que es")
	var largos: Array = []
	var n_textos := 0
	for o in mm.get("objetos", []) + mm.get("mirar", []):
		for k in o:
			if str(k).begins_with("texto"):
				for pag in (o[k] if o[k] is Array else [o[k]]):
					n_textos += 1
					if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
						largos.append("%s: %s" % [k, str(pag).left(40)])
	ok(largos.is_empty() and n_textos >= 10, "las %d pantallas de texto caben en tres líneas %s" % [n_textos, str(largos)])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
