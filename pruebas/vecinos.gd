extends Node
## Prueba de las ocho misiones cortas de la Plaza de los Vecinos (encargo PLAZA-VECINOS, 15-12, solo beta): Garbanzo (los
## Gómez), la vuelta de Toño, deberes de campo (maestra Pilar), los corchos del señor Anselmo, el traje de la murga (doña
## Matilde), a volar (Rocío), poleo para la tía (Remedios) y la porfía del bar (Mari Carmen). Ninguna lleva combate.
## Uso: godot --headless --path . -- --prueba=res://pruebas/vecinos.gd --guardado=<copia de la partida de humo>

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

## Se pone al lado de la casilla x,y (en una pisable y libre), mirándola. Devuelve hacia dónde mira ("" si no hay sitio).
func junto(mapa: String, x: int, y: int) -> String:
	M.cargar_mapa(mapa, 1, 1, "abajo")
	for par in [["arriba", 0, 1], ["abajo", 0, -1], ["izquierda", 1, 0], ["derecha", -1, 0]]:
		if M.transitable(x + int(par[1]), y + int(par[2])) and M.objeto_en(x + int(par[1]), y + int(par[2])) == null:
			M.cargar_mapa(mapa, x + int(par[1]), y + int(par[2]), str(par[0]))
			await cuadros(3)
			await cerrar_todo()
			return str(par[0])
	return ""

## Habla con quien hay en x,y de ese mapa. Devuelve la marca de lo dicho.
func con(mapa: String, x: int, y: int) -> int:
	var d: String = await junto(mapa, x, y)
	if d == "":
		ok(false, "no hay sitio para hablar con %s %d,%d" % [mapa, x, y])
		return vistos.size()
	return await habla(d)

## Recoge las cosas de esas casillas de Badajoz; devuelve cuántas estaban y se han ido.
func recoge(sitios: Array, dibujo: String) -> int:
	var n := 0
	for s in sitios:
		var d: String = await junto("badajoz", int(s[0]), int(s[1]))
		var o = M.objeto_en(int(s[0]), int(s[1]))
		var estaba: bool = d != "" and o != null and str(o.get("sprite", "")) == dibujo
		await habla(d)
		if estaba and M.objeto_en(int(s[0]), int(s[1])) == null:
			n += 1
	return n

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Partida.datos["visitados"]["badajoz"] = true
	Partida.datos["cuaderno"].erase("crotorin")
	var IDS := ["garbanzo", "la_vuelta_de_tono", "deberes_de_campo", "los_corchos_de_anselmo", "el_traje_de_la_murga", "a_volar", "poleo_para_la_tia", "la_porfia_del_bar"]
	var COSAS := {"gato": [[12, 75]], "banderin": [[33, 75], [58, 76], [45, 82]], "corcho": [[10, 72], [15, 76], [13, 80]], "poleo": [[11, 78], [16, 81], [14, 83]]}

	# ---------------- 0. Las fichas y lo que hay antes de empezar
	var estan := true
	var largos: Array = []
	var pantallas := 0
	for i in IDS:
		var m = null
		for mm in Misiones.todas():
			if str(mm["id"]) == i:
				m = mm
		if m == null or not bool(m.get("secundaria", false)):
			estan = false
			continue
		for k in ["texto_inicio", "texto_pendiente", "texto_persona", "texto_fin"]:
			for pag in Misiones.paginas(str(m.get(k, ""))):
				pantallas += 1
				if UI.alto_parrafo(str(pag), 864, 30) > 134:
					largos.append(str(pag).left(30))
	ok(estan, "las ocho misiones de los vecinos están y son secundarias")
	ok(largos.is_empty() and pantallas >= 30, "sus %d pantallas de texto caben en tres líneas %s" % [pantallas, str(largos)])
	M.cargar_mapa("badajoz", 30, 75, "abajo")
	await cuadros(3)
	var nada := true
	var pisables := true
	for k in COSAS:
		for s in COSAS[k]:
			if M.objeto_en(int(s[0]), int(s[1])) != null:
				nada = false
			if not M.transitable(int(s[0]), int(s[1])):
				pisables = false
	ok(nada, "antes de hablar con los vecinos no hay gato, banderines, corchos ni poleo por la ciudad")
	ok(pisables, "todos esos sitios son casillas a las que se llega andando")

	# ---------------- 1. Garbanzo (los Gómez)
	var perras: int = Partida.cuantos("perras")
	var marca: int = await con("casa_gomez", 8, 4)
	ok(dicho("una oreja mellada", marca) and Misiones.estado("garbanzo") == "activa" and Partida.bandera("garbanzo_buscado"), "la señora Gómez da «Garbanzo»")
	ok(M.objeto_en(3, 6) == null, "el gato todavía no está en casa")
	marca = await con("casa_gomez", 8, 4)
	ok(dicho("Y despacito, que es muy suyo", marca), "si vuelves sin él, te dice por dónde mirar")
	var d: String = await junto("badajoz", 12, 75)
	var gato = M.objeto_en(12, 75)
	ok(gato != null and str(gato.get("sprite", "")) == "personas/gato", "Garbanzo está en la orilla del río")
	await foto("vecinos_1_garbanzo_en_la_orilla")
	marca = await habla(d)
	ok(dicho("se levanta y te sigue", marca) and M.cuenta("gato_garbanzo") == 1 and M.objeto_en(12, 75) == null and M._seguidores().size() == 1, "al arrimarte, se levanta y te sigue")
	M.cargar_mapa("casa_gomez", 6, 6, "arriba")
	await cuadros(3)
	ok(M._seguidores().size() == 1, "te sigue hasta dentro de su casa")
	await foto("vecinos_2_garbanzo_entra_en_casa")
	marca = await con("casa_gomez", 8, 4)
	ok(dicho("¡Garbanzo! ¡Sinvergüenza", marca) and dicho("casi siempre anda a pocas calles", marca) and Misiones.estado("garbanzo") == "hecha" and Partida.bandera("garbanzo_en_casa"), "al llevarlo, misión cumplida y enseña algo")
	ok(Partida.cuantos("perras") == perras + 40 and M._seguidores().size() == 0, "da 40 perras y el gato deja de seguirte")
	M.cargar_mapa("casa_gomez", 6, 6, "arriba")
	await cuadros(3)
	ok(M.objeto_en(3, 6) != null and str(M.objeto_en(3, 6).get("sprite", "")) == "personas/gato", "Garbanzo se queda en su casa")
	await foto("vecinos_3_garbanzo_en_casa")
	marca = await con("casa_gomez", 8, 4)
	ok(dicho("Garbanzo", marca) or vistos.size() > marca, "después la señora Gómez sigue hablando")

	# ---------------- 2. La vuelta de Toño
	perras = Partida.cuantos("perras")
	marca = await con("casa_tono", 6, 3)
	ok(dicho("tres banderines por la plaza", marca) and Misiones.estado("la_vuelta_de_tono") == "activa", "Toño da «La vuelta de Toño»")
	await junto("badajoz", 33, 75)
	await foto("vecinos_4_banderin")
	ok(await recoge(COSAS["banderin"], "casillas/banderin") == 3 and M.cuenta("banderin_tono") == 3, "se tocan los tres banderines de la plaza")
	marca = await con("casa_tono", 6, 3)
	ok(dicho("zapatillas para lo llano", marca) and Misiones.estado("la_vuelta_de_tono") == "hecha" and Partida.cuantos("perras") == perras + 30, "al volver, cumplida: recuerda lo de las zapatillas y da 30 perras")

	# ---------------- 3. Deberes de campo (maestra Pilar)
	var finas: int = Partida.cuantos("red_fina")
	marca = await con("casa_pilar", 6, 3)
	ok(dicho("Antes mira el Cuaderno", marca) and Misiones.estado("deberes_de_campo") == "activa", "la maestra Pilar da «Deberes de campo»")
	marca = await con("casa_pilar", 6, 3)
	ok(dicho("el Cuaderno abierto", marca) and Misiones.estado("deberes_de_campo") == "activa", "sin la crotorín, lo recuerda")
	Partida.datos["cuaderno"]["crotorin"] = "capturada"
	marca = await con("casa_pilar", 6, 3)
	ok(dicho("ya sale con su ficha entera", marca) and Misiones.estado("deberes_de_campo") == "hecha" and Partida.cuantos("red_fina") == finas + 1, "con la crotorín capturada, cumplida: da una red fina")

	# ---------------- 4. Los corchos del señor Anselmo
	var redes: int = Partida.cuantos("red")
	marca = await con("casa_anselmo", 6, 3)
	ok(dicho("se me soltaron tres corchos", marca) and Misiones.estado("los_corchos_de_anselmo") == "activa", "el señor Anselmo da «Los corchos del señor Anselmo»")
	await junto("badajoz", 15, 76)
	await foto("vecinos_5_corcho")
	ok(await recoge(COSAS["corcho"], "casillas/corcho_pesca") == 3, "se recogen los tres corchos de la orilla")
	marca = await con("casa_anselmo", 6, 3)
	ok(dicho("flota porque está lleno de aire", marca) and dicho("a los nueve años", marca) and Misiones.estado("los_corchos_de_anselmo") == "hecha" and Partida.cuantos("red") == redes + 1, "al llevárselos, cumplida: cuenta lo del corcho y da una red")

	# ---------------- 5. El traje de la murga (doña Matilde)
	perras = Partida.cuantos("perras")
	marca = await con("casa_matilde", 6, 3)
	ok(dicho("el traje del letrista de la murga", marca) and Misiones.estado("el_traje_de_la_murga") == "activa", "doña Matilde da «El traje de la murga»")
	marca = await con("casa_matilde", 6, 3)
	ok(dicho("sin correr, que se arruga", marca), "si vuelves con el traje, te manda al teatro")
	marca = await con("teatro", 6, 2)
	ok(dicho("Doña Matilde cose mejor que yo escribo", marca) and Misiones.estado("el_traje_de_la_murga") == "hecha" and Partida.cuantos("perras") == perras + 40, "al dárselo al letrista en el teatro, cumplida: 40 perras")
	await foto("vecinos_6_letrista")
	marca = await con("teatro", 6, 2)
	ok(dicho("Una murga son cuatro cosas", marca), "después el letrista vuelve a lo suyo")

	# ---------------- 6. A volar (Rocío)
	var caldos: int = Partida.cuantos("caldo")
	marca = await con("casa_rocio", 8, 4)
	ok(dicho("desde un sitio alto y despejado", marca) and Misiones.estado("a_volar") == "activa", "Rocío da «A volar»")
	marca = await con("casa_rocio", 8, 4)
	ok(dicho("a la punta del baluarte", marca), "si vuelves sin soltarlo, te dice por dónde se sube")
	await en("murallas", 11, 3, "abajo")
	ok(Misiones.estado("a_volar") == "activa", "en el camino de ronda todavía no se suelta")
	marca = vistos.size()
	await andar("abajo", 2)
	await foto("vecinos_7_vencejo")
	await cerrar_todo()
	ok(dicho("se echa al aire", marca) and dicho("come y duerme volando", marca) and Misiones.estado("a_volar") == "hecha" and Partida.cuantos("caldo") == caldos + 1, "en la punta del baluarte el vencejo sale volando: cumplida")

	# ---------------- 7. Poleo para la tía (Remedios)
	var ung: int = Partida.cuantos("unguento")
	marca = await con("valdepasillas_bloque", 6, 3)
	ok(dicho("Se me ha acabado el poleo", marca) and Misiones.estado("poleo_para_la_tia") == "activa", "la tía Remedios da «Poleo para la tía»")
	await junto("badajoz", 11, 78)
	await foto("vecinos_8_poleo")
	ok(await recoge(COSAS["poleo"], "casillas/mata_poleo") == 3, "se cogen las tres matas de poleo de la ribera")
	marca = await con("valdepasillas_bloque", 6, 3)
	ok(dicho("El poleo es una menta", marca) and Misiones.estado("poleo_para_la_tia") == "hecha" and Partida.cuantos("unguento") == ung + 2, "al llevárselas, cumplida: da dos ungüentos")

	# ---------------- 8. La porfía del bar (Mari Carmen)
	perras = Partida.cuantos("perras")
	marca = await con("bar_ribera", 3, 3)
	ok(dicho("lo llaman el Divino", marca) and Misiones.estado("la_porfia_del_bar") == "activa", "la Mari Carmen da «La porfía del bar»")
	marca = await con("badajoz", 32, 47)
	ok(dicho("Cuentan que es porque casi no pintó más que vírgenes y cristos", marca) and Misiones.estado("la_porfia_del_bar") == "vuelta", "el tío Ceferino lo cuenta como leyenda («cuentan que»)")
	await foto("vecinos_9_ceferino")
	marca = await con("bar_ribera", 3, 3)
	ok(dicho("Una porfía menos", marca) and Misiones.estado("la_porfia_del_bar") == "hecha" and Partida.cuantos("perras") == perras + 20, "al volver al bar, cumplida: 20 perras")

	# ---------------- 9. Nadie ha peleado
	ok(el_combate() == null, "en las ocho misiones no ha habido ningún combate")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
