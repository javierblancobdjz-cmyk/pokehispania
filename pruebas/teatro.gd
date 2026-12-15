extends Node
## Prueba del Teatro López de Ayala (Badajoz grande, 15-12, solo beta): fachada con su texto aprobado en la plaza de San
## Francisco, se entra, dentro ensaya una murga y nadie pelea. De paso: la Alcazaba y las murallas no son «zona salvaje».
## Uso: godot --headless --path . -- --prueba=res://pruebas/teatro.gd --guardado=<copia de la partida de humo>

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
		if str(b).contains("teatro"):
			B.erase(b)
	Partida.datos["visitados"]["badajoz"] = true

	await en("badajoz", 60, 35, "arriba")
	await foto("teatro_1_fachada")
	var marca := await habla("arriba")
	var fach = M.objeto_en(60, 34)
	ok(fach != null and str(fach.get("sprite", "")) == "casillas/teatro" and dicho("Teatro López de Ayala. Aquí se celebra el concurso de murgas del Carnaval de Badajoz", marca), "la fachada del teatro está en la plaza de San Francisco y dice su texto aprobado")
	ok(not M.transitable(60, 33) and not M.transitable(62, 34) and M.transitable(61, 35) and M.transitable(62, 35) and M.transitable(64, 33), "el edificio es sólido y no tapa los caminos de la plaza")
	await en("badajoz", 61, 36, "arriba")
	await andar("arriba", 2)
	ok(aqui("teatro", 6, 9), "en el teatro se entra (%s)" % donde())
	var T: Dictionary = Datos.mapa("teatro")
	var peleones := 0
	var gente := 0
	for o in T.get("objetos", []):
		if str(o.get("tipo", "")) == "combate" or str(o.get("guion", "")) == "combate" or o.has("vista") or o.has("equipo"):
			peleones += 1
		if str(o.get("tipo", "")) == "npc":
			gente += 1
	ok(bool(T.get("interior", false)) and gente >= 4 and peleones == 0, "dentro hay gente (%d) y nadie pelea" % gente)
	await en("teatro", 8, 9, "derecha")
	marca = await habla("derecha")
	ok(dicho("es el concurso de murgas", marca), "el acomodador cuenta que hay ensayo")
	await en("teatro", 6, 3, "arriba")
	await foto("teatro_2_dentro")
	marca = await habla("arriba")
	ok(dicho("letra con guasa, bombo, caja y pito", marca), "en el escenario, el letrista de la murga")
	var ung: int = Partida.cuantos("unguento")
	await en("teatro", 11, 3, "derecha")
	marca = await habla("derecha")
	ok(Partida.cuantos("unguento") == ung + 1, "en la cesta de los disfraces hay un ungüento")
	await en("teatro", 6, 9, "abajo")
	await andar("abajo", 1)
	ok(aqui("badajoz", 61, 35), "y se sale delante de su puerta (%s)" % donde())
	ok((Datos.region["sitios"]["badajoz"]["mapas"] as Array).has("teatro") and (Datos.region["sitios"]["badajoz"]["mapas"] as Array).has("alcazaba") and (Datos.region["sitios"]["badajoz"]["mapas"] as Array).has("murallas"), "los mapas nuevos están apuntados en Badajoz (mapa de la región)")
	ok(not M.es_salvaje("alcazaba") and not M.es_salvaje("murallas") and not M.es_salvaje("badajoz") and M.es_salvaje("vegas") and M.es_salvaje("carretera_olivenza"), "la Alcazaba y las murallas siguen siendo ciudad aunque tengan hierba (no vale la cuerda de huida)")
	var largos: Array = []
	var n_textos := 0
	for o in T.get("objetos", []) + T.get("mirar", []):
		for k in o:
			if str(k).begins_with("texto"):
				for pag in (o[k] if o[k] is Array else [o[k]]):
					n_textos += 1
					if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
						largos.append("%s: %s" % [k, str(pag).left(40)])
	for pag in fach.get("texto", []):
		n_textos += 1
		if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
			largos.append("fachada: %s" % str(pag).left(40))
	ok(largos.is_empty() and n_textos >= 10, "las %d pantallas de texto caben en tres líneas %s" % [n_textos, str(largos)])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
