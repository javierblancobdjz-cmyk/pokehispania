extends Node
## Prueba de COMBATES SOLO EN ZONA SALVAJE (15-12, solo beta; D-POKEHISPANIA-COMBATES-SOLO-SALVAJE, decisión de Javier del 14-12):
## en los pueblos, las ciudades y dentro de las casas nadie pelea ni te reta al verte; cada entrenador movido está en su
## zona salvaje, se le puede llegar y conserva su equipo; la vecina de Garrovillas y el relojero ya no pelean.
## Queda fuera, dicho en la cola: el tío Lucio, el barquero (se muda con el encargo de los mapas de Alcántara).
## Uso: godot --headless --path . -- --prueba=res://pruebas/combates_fuera.gd --guardado=<copia de la partida de humo>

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


const PENDIENTES := []  ## el barquero se mudó a los Riberos el 15-12, con los mapas nuevos de Alcántara
const PUEBLOS_SIN_TIPO := ["cabezuela", "villarreal"]
## [id, mapa donde está ahora, columna, fila, mapa donde estaba, primera alimaña, nivel]
const MOVIDOS := [
	["porquerillo", "riberos_tajo", 13, 15, "garrovillas", "hozon", 13],
	["pescador_alconetar", "jaraltajo_1", 6, 8, "garrovillas", "barbillo", 12],
	["bascula", "valle_jerte", 6, 15, "cooperativa", "berreon", 17],
	["abuelo_balcon", "valle_jerte", 10, 24, "cabezuela", "granduque", 18],
	["ciclista", "valle_jerte", 30, 24, "cabezuela", "patirroja", 18],
	["barquillero", "valle_jerte", 4, 24, "plasencia", "barbillo", 17],
	["eusebio_reto", "salto_gitano", 5, 2, "villarreal", "berreon", 13],
	["chaval_urraca", "via_plata", 14, 14, "plasencia", "crotora", 17],
	["estudiante", "via_plata", 5, 17, "plasencia", "anillona", 17],
	["herminia_revancha", "garganta_infiernos", 30, 24, "plasencia", "granduque", 19],
	["vicente_tortugas", "vegas", 13, 3, "badajoz", "orejarroja", 5],
	["nino_tirachinas", "llanos", 11, 1, "caceres", "bueyerita", 6],
	["cetrera_aldonza", "llanos", 17, 1, "caceres", "uniblanca", 7],
	["revancha_aldonza", "llanos", 17, 1, "halconera", "uniblanca", 10],
	["campeon_del_barrio", "llanos", 10, 8, "posada", "gazapin", 9],
	["barquero_lucio", "riberos_tajo", 4, 21, "alcantara", "chapotin", 11],
]

func de(mapa: String, id: String, con_combate: bool = true) -> Dictionary:
	for o in Datos.mapa(mapa).get("objetos", []):
		if str(o.get("id", "")) == id and (not con_combate or str(o.get("guion", "")) == "combate"):
			return o
	return {}

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	# 1. En ningún pueblo, ciudad ni interior queda un combate ni nadie que rete al verte.
	var pueblos := {}
	var sitios = Datos.region.get("sitios", {})
	for s in sitios:
		if typeof(sitios[s]) == TYPE_DICTIONARY and str(sitios[s].get("tipo", "")) == "ciudad":
			pueblos[str(sitios[s].get("mapa", s))] = true
	for id in Datos.region.get("de_ciudad", []):
		pueblos[str(id)] = true
	for id in PUEBLOS_SIN_TIPO:
		pueblos[id] = true
	var d := DirAccess.open("res://datos/mapas")
	var mapas: Array = []
	for f in d.get_files():
		if str(f).ends_with(".json"):
			mapas.append(str(f).trim_suffix(".json"))
	var quedan: Array = []
	var retan: Array = []
	var n_pueblos := 0
	for id in mapas:
		var m: Dictionary = Datos.mapa(id)
		if not (pueblos.has(id) or bool(m.get("interior", false))):
			continue
		n_pueblos += 1
		for o in m.get("objetos", []):
			if str(o.get("guion", "")) == "combate" and not (str(o.get("id", "")) in PENDIENTES):
				quedan.append("%s:%s" % [id, str(o.get("id", "?"))])
			if o.has("vista") and str(o.get("guion", "")) == "combate":
				retan.append("%s:%s" % [id, str(o.get("id", "?"))])
	ok(mapas.size() >= 165 and n_pueblos >= 60, "se miran %d mapas; %d son pueblo, ciudad o interior" % [mapas.size(), n_pueblos])
	ok(quedan.is_empty(), "en pueblos, ciudades y casas no queda ningún combate %s" % str(quedan))
	ok(retan.is_empty(), "y nadie te reta al verte %s" % str(retan))
	ok(de("alcantara", "barquero_lucio", false).is_empty() and not de("riberos_tajo", "barquero_lucio").is_empty(), "el barquero ya no está en Alcántara: espera nada más cruzar el puente, en los Riberos")
	# 2. Cada entrenador movido está en su zona salvaje, con su equipo de siempre, y se le puede llegar.
	for c in MOVIDOS:
		var o: Dictionary = de(str(c[1]), str(c[0]))
		var en_sitio: bool = not o.is_empty() and int(o["x"]) == int(c[2]) and int(o["y"]) == int(c[3])
		var fuera: bool = de(str(c[4]), str(c[0])).is_empty()
		var equipo: bool = not o.is_empty() and str(o.get("especie", "")) == str(c[5]) and int(o.get("nivel", 0)) == int(c[6])
		var m: Dictionary = Datos.mapa(str(c[1]))
		var salvaje: bool = M.es_salvaje(str(c[1])) and not bool(m.get("interior", false))
		ok(en_sitio and fuera and equipo and salvaje, "%s: en %s %d,%d (zona salvaje), ya no en %s, con %s nivel %d" % [c[0], c[1], c[2], c[3], c[4], c[5], c[6]])
	# Se llega andando a su lado (o es un paso tapado por él).
	var sin_llegar: Array = []
	for c in MOVIDOS:
		M.cargar_mapa(str(c[1]), 1, 1, "abajo")
		var al_lado := false
		for v: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = Vector2i(int(c[2]), int(c[3])) + v
			if M.letra(q.x, q.y) != "" and not M.casilla(q.x, q.y).get("solido", false):
				al_lado = true
		if not al_lado:
			sin_llegar.append(c[0])
	ok(sin_llegar.is_empty(), "todos tienen una casilla libre al lado para hablarles %s" % str(sin_llegar))
	# 3. El pescador sigue tapando un paso: ahora, la entrada del monte de las jaras.
	var B: Dictionary = Partida.datos["banderas"]
	B.erase("vencido_pescador_alconetar")
	await en("jaraltajo_1", 6, 9, "arriba")
	ok(not M.transitable(6, 8) and not M.transitable(5, 9) and not M.transitable(7, 9), "desde la entrada del monte solo se sigue por la casilla del pescador, y está él")
	ok(M.transitable(6, 1) and Datos.mapa("garrovillas")["objetos"].all(func(o): return str(o.get("id", "")) != "pescador_alconetar"), "en el puente de Alconétar (Garrovillas) ya no hay nadie tapando")
	Partida.poner_bandera("vencido_pescador_alconetar")
	await en("jaraltajo_1", 6, 9, "arriba")
	ok(M.transitable(6, 8) and M.objeto_en(5, 7) != null, "al ganarle se aparta (a 5,7) y deja pasar")
	B.erase("vencido_pescador_alconetar")
	# 4. La vecina de los soportales ya no pelea: da un recado (tres cestas) y paga 80 perras.
	for b in B.keys():
		if str(b).contains("vecina_soportales") or str(b).contains("cesta_colada") or str(b).begins_with("cogido_garrovillas"):
			B.erase(b)
	await en("garrovillas", 23, 12, "izquierda")
	var marca := vistos.size()
	await hablar("izquierda")
	await pasar_textos()
	await cerrar_todo()
	ok(el_combate() == null and dicho("Hazme un recado", marca), "la vecina no reta: pide un recado")
	var perras: int = Partida.cuantos("perras")
	for c in [[23, 13, "abajo"], [28, 14, "abajo"], [30, 12, "abajo"]]:
		await en("garrovillas", int(c[0]), int(c[1]), str(c[2]))
		await hablar(str(c[2]))
		await pasar_textos()
		await cerrar_todo()
	ok(M.cuenta("cesta_colada") == 3, "se recogen las tres cestas por la plaza (%d)" % M.cuenta("cesta_colada"))
	await en("garrovillas", 23, 12, "izquierda")
	marca = vistos.size()
	await hablar("izquierda")
	await pasar_textos()
	await cerrar_todo()
	ok(Partida.bandera("hecha_vecina_soportales") and Partida.cuantos("perras") == perras + 80 and dicho("Las tres", marca), "al llevárselas da 80 perras (lo que daba al ganarle)")
	marca = vistos.size()
	await hablar("izquierda")
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Cucha quiere decir mira", marca) and el_combate() == null, "y después cuenta lo de «cucha»")
	# 5. El relojero, con su prueba hecha, ya no pelea.
	Partida.poner_bandera("hecha_relojero")
	await en("torre_reloj", 4, 3, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	await cerrar_todo()
	ok(el_combate() == null and dicho("el nuestro da las horas", marca), "el relojero solo habla")
	# 6. Eusebio: la pelea amistosa es en el Salto del Gitano; después vuelve al pueblo.
	Partida.poner_bandera("hecha_eusebio")
	B.erase("vencido_eusebio_reto")
	await en("villarreal", 16, 16, "arriba")
	ok(M.objeto_en(16, 15) == null, "con la prueba de Canelo hecha, Eusebio no está en Villarreal: ha subido al Salto")
	await en("salto_gitano", 5, 3, "arriba")
	var eu = M.objeto_en(5, 2)
	ok(eu != null and str(eu.get("id", "")) == "eusebio_reto" and str(eu.get("guion", "")) == "combate" and str(eu.get("texto", "")).contains("En el pueblo no se pelea, pero aquí sí"), "en el Salto del Gitano ofrece la pelea amistosa")
	ok(eu != null and str(eu.get("especie", "")) == "berreon" and int(eu.get("nivel", 0)) == 13 and str(eu.get("equipo", "")) != "", "con su equipo de siempre: Cuernos (13) y dos más")
	Partida.poner_bandera("vencido_eusebio_reto")
	await en("villarreal", 16, 16, "arriba")
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Canelo te ha cogido cariño", marca) and el_combate() == null, "ganada la pelea, Eusebio está otra vez en casa y solo habla")
	await en("salto_gitano", 5, 3, "arriba")
	ok(M.objeto_en(5, 2) == null, "y ya no está en el Salto")
	# 7. Las aves de Aldonza salen en los Llanos con el collar puesto (misión 11), no antes; y las del campeón, cuando reta.
	for b in ["collar_puesto", "vencido_cetrera_aldonza", "campeon_retado", "vencido_campeon_del_barrio"]:
		B.erase(b)
	await en("llanos", 16, 1, "derecha")
	ok(M.objeto_en(17, 1) == null and M.objeto_en(10, 8) == null, "antes de tiempo no hay aves ni alimañas del campeón en los Llanos")
	Partida.poner_bandera("collar_puesto")
	Partida.poner_bandera("campeon_retado")
	await en("llanos", 16, 1, "derecha")
	ok(M.objeto_en(17, 1) != null and str(M.objeto_en(17, 1).get("id", "")) == "cetrera_aldonza" and M.objeto_en(10, 8) != null, "con el collar puesto salen las aves de Aldonza; con el reto del campeón, sus tres alimañas")
	Partida.poner_bandera("vencido_cetrera_aldonza")
	await en("llanos", 16, 1, "derecha")
	ok(M.objeto_en(17, 1) != null and str(M.objeto_en(17, 1).get("id", "")) == "revancha_aldonza", "ganada la cetrera, en el mismo sitio esperan las de la revancha")
	# Una partida con la S3 empezada antes de este cambio (sin la bandera nueva) también ve a las alimañas del campeón.
	B.erase("campeon_retado")
	var mis_antes = Partida.datos["misiones"].get("campeon_del_barrio", "")
	Partida.datos["misiones"]["campeon_del_barrio"] = "activa"
	await en("llanos", 10, 9, "arriba")
	ok(Partida.bandera("campeon_retado") and M.objeto_en(10, 8) != null, "quien tenía a medias la secundaria del campeón encuentra sus alimañas en los Llanos")
	if str(mis_antes) == "":
		Partida.datos["misiones"].erase("campeon_del_barrio")
	else:
		Partida.datos["misiones"]["campeon_del_barrio"] = mis_antes
	# 8. Las misiones tocadas dicen el sitio nuevo.
	var dicen := true
	for par in [["nino_del_tirachinas", "Llanos"], ["cetrera_de_la_muralla", "Llanos"], ["la_revancha", "Llanos"], ["campeon_del_barrio", "Llanos"], ["el_que_suelta_tortugas", "Vegas"]]:
		var esta := false
		for m in Misiones.todas():
			if str(m["id"]) == str(par[0]):
				esta = str(m.get("resumen", "")).contains(str(par[1])) and (str(m.get("texto_pendiente", "")).contains(str(par[1])) or str(m.get("texto_inicio", "")).contains(str(par[1])))
		if not esta:
			dicen = false
			print("       no lo dice: ", par[0])
	ok(dicen, "las cinco misiones tocadas dicen dónde es ahora el combate (los Llanos o las Vegas)")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
