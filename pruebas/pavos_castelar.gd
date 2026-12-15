extends Node
## Prueba del recado S11 «Los pavos de Castelar» (Badajoz grande, 15-12, solo beta): el jardinero del parque pide los tres
## pavos reales escapados por el casco antiguo; al tocarlos te siguen (como las ovejas) y al llevárselos quedan en el parque.
## Uso: godot --headless --path . -- --prueba=res://pruebas/pavos_castelar.gd --guardado=<copia de la partida de humo>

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

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func pavos_detras() -> int:
	var n := 0
	for o in M._seguidores():
		if str(o.get("objeto_mision", "")) == "pavo_castelar":
			n += 1
	return n

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]
	for b in ["pavos_buscados", "pavos_castelar", "hecha_jardinero_castelar", "cuenta_pavo_castelar", "cogido_badajoz_26_34", "cogido_badajoz_37_47", "cogido_badajoz_14_24"]:
		B.erase(b)
	Partida.datos["visitados"]["badajoz"] = true

	# ---------------- 1. Antes de la misión
	M.cargar_mapa("badajoz", 65, 35, "arriba")
	await cuadros(3)
	var jar = M.objeto_en(65, 34)
	ok(jar != null and str(jar.get("id", "")) == "jardinero_castelar" and Misiones.marca(jar) != "", "el jardinero está en el parque de Castelar, con su aviso de recado")
	ok(M.objeto_en(26, 36) == null and M.objeto_en(36, 51) == null and M.objeto_en(14, 24) == null and M.objeto_en(63, 45) == null, "antes de hablarle no hay pavos escapados por el casco")
	ok(M.transitable(65, 35) and M.transitable(64, 34), "el jardinero no tapa el paso")
	await foto("pavos_1_jardinero")

	# ---------------- 2. Empezar
	var marca := vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("se me han ido tres pavos reales al casco antiguo", marca) and Misiones.estado("los_pavos_de_castelar") == "activa" and Partida.bandera("pavos_buscados"), "al hablarle da «Los pavos de Castelar» y salen los pavos")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("Tres, criatura, son tres", marca) and Misiones.estado("los_pavos_de_castelar") == "activa", "si vuelves sin ellos, te lo recuerda")

	# ---------------- 3. Los tres pavos
	var sitios := [[26, 36, "Plaza Alta"], [36, 51, "Plaza de España"], [14, 24, "camino del río"]]
	var llevo := 0
	for s in sitios:
		var x: int = s[0]
		var y: int = s[1]
		var desde := ""
		for par in [["arriba", 0, 1], ["abajo", 0, -1], ["izquierda", 1, 0], ["derecha", -1, 0]]:
			if M.transitable(x + int(par[1]), y + int(par[2])) and M.objeto_en(x + int(par[1]), y + int(par[2])) == null:
				desde = str(par[0])
				M.cargar_mapa("badajoz", x + int(par[1]), y + int(par[2]), desde)
				break
		await cuadros(3)
		var pavo = M.objeto_en(x, y)
		var estaba: bool = pavo != null and str(pavo.get("sprite", "")) == "personas/pavo_real"
		if llevo == 0:
			await foto("pavos_2_en_la_plaza_alta")
		marca = vistos.size()
		await hablar(desde)
		await cerrar_todo()
		llevo += 1
		ok(estaba and dicho("pavo real", marca) and M.cuenta("pavo_castelar") == llevo and M.objeto_en(x, y) == null and pavos_detras() == llevo, "el pavo de %s se deja llevar: van %d detrás" % [s[2], llevo])
	await M.paso("abajo") if M.transitable(M.jx, M.jy + 1) else await M.paso("arriba")
	await cuadros(3)
	await foto("pavos_3_me_siguen")

	# ---------------- 4. De vuelta al parque
	var perras: int = Partida.cuantos("perras")
	var caldo: int = Partida.cuantos("caldo")
	M.cargar_mapa("badajoz", 65, 35, "arriba")
	await cuadros(3)
	ok(pavos_detras() == 3, "los tres siguen detrás al llegar al parque")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("¡Los tres, y con todas las plumas!", marca) and dicho("lo trajeron de la India", marca) and Misiones.estado("los_pavos_de_castelar") == "hecha", "al llevárselos, recado cumplido y cuenta de dónde es el pavo real")
	ok(Partida.cuantos("perras") == perras + 40 and Partida.cuantos("caldo") == caldo + 1 and Partida.bandera("pavos_castelar"), "da 40 perras y un caldo")
	ok(pavos_detras() == 0 and M.objeto_en(63, 45) != null and M.objeto_en(65, 45) != null and M.objeto_en(64, 46) != null, "los pavos dejan de seguirte y quedan en el parque")
	await foto("pavos_4_en_el_parque")
	marca = vistos.size()
	await hablar("arriba")
	await cerrar_todo()
	ok(dicho("Y la cancela, cerrada", marca), "después el jardinero dice otra cosa")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
