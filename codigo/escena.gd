extends RefCounted
## PERSONAJES EN ESCENA (D-POKEHISPANIA-PERSONAJES-EN-ESCENA, 14-12): nadie habla «desde la nada».
##
## NORMA, para todo texto que pasa por Principal.decir() con el mapa a la vista (misiones, cosas del mapa, textos
## de entrada): si la página empieza por un nombre («Dra. Blanco: …») y ese personaje no es con quien se está
## hablando ni está a tres casillas o menos del jugador, ENTRA EN ESCENA antes de que se lea la página:
##   - si está en el mapa (y se ve), viene andando desde su sitio hasta ponerse junto al jugador;
##   - si no está en el mapa, aparece por una salida cercana (puerta, camino, borde) o, si quedan lejos, por
##     fuera de lo que se ve, y viene andando;
##   - al acabar el texto se va por donde vino (y, si era del mapa, vuelve a su sitio).
## El nombre se busca entre las personas de los mapas (cosas con dibujo «personas/…» y nombre): «Dra. Blanco»
## casa con «la Dra. Blanco», «Guarda» con «el guarda del paso». Un rótulo que no es de nadie («Camino del
## este: …») no trae a nadie. «Tú: …» es el jugador.
##
## ÓRDENES en el guion, delante de una pantalla de cualquier texto (como «{inicial=…}»; no se ven):
##   {entra=Dra. Blanco}                entra ya, antes de esta pantalla (aunque sea de narrador: «Al rato sube…»)
##   {entra=tomasa desde 20,29}         quién: nombre o id de una cosa del mapa; desde: casilla «col,fila» o «borde»
##   {sale} · {sale=Dra. Blanco}        se va antes de esta pantalla (todos los que entraron, o ese)
##   {voz}                              esta pantalla es una llamada (teléfono, emisora): quien habla no entra y su
##                                      nombre lleva un icono de teléfono
## Quien entra con {entra=…} y es una cosa del mapa cuyo sitio queda a tres casillas o menos del jugador, va
## andando hasta SU sitio y se queda (así «aparece» andando quien acaba de salir por una bandera).
##
## No hay escena: en combate, con otra pantalla abierta debajo, en las hojas (mochila, misiones), en el editor
## y cuando Mundo.sin_escena está puesto (el creador leyendo «Personajes de este mapa»).

const VOZ_CERCA := 3      ## casillas (en cualquier dirección) a las que se habla sin moverse del sitio
const MAX_PASOS := 10     ## como mucho, casillas que se ven andar (lo de antes pasa fuera de la vista)
const Dialogo = preload("res://codigo/dialogo.gd")
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")
const ARTICULOS := ["el", "la", "los", "las", "de", "del", "un", "una"]

var M                     ## Mundo
var ordenes := {}         ## página → [{que: "entra"|"sale"|"voz", quien, desde}]
var dentro: Array = []    ## quien ha entrado: {o, nombre, temporal, inicio: Vector2i, casa: Vector2i, se_queda}
var _paginas: Array = []

static var _elenco: Array = []   ## personas de todos los mapas: [{id, nombre, sprite, mapa}]

# ---------------------------------------------------------------- textos y órdenes

## Quita las órdenes de delante de cada página. Devuelve {paginas: [...], ordenes: {i: [...]}}.
static func separar(paginas: Array) -> Dictionary:
	var limpias: Array = []
	var ords := {}
	for i in paginas.size():
		var t := str(paginas[i]).strip_edges()
		var lista: Array = []
		while t.begins_with("{"):
			var fin := t.find("}")
			if fin < 0:
				break
			var dentro_llaves := t.substr(1, fin - 1).strip_edges()
			var que := dentro_llaves.get_slice("=", 0).strip_edges()
			if not que in ["entra", "sale", "voz"]:
				break
			var resto := dentro_llaves.substr(que.length()).trim_prefix("=").strip_edges() if dentro_llaves.contains("=") else ""
			var desde := ""
			var corte := resto.find(" desde ")
			if corte >= 0:
				desde = resto.substr(corte + 7).strip_edges()
				resto = resto.substr(0, corte).strip_edges()
			lista.append({"que": que, "quien": resto, "desde": desde})
			t = t.substr(fin + 1).strip_edges()
		if not lista.is_empty():
			ords[i] = lista
		limpias.append(t if t != "" else "...")
	return {"paginas": limpias, "ordenes": ords}

## «la Dra. Blanco» → ["dra", "blanco"]: minúsculas, sin tildes, sin puntos ni comas y sin artículos.
static func palabras(s: String) -> Array:
	var t := s.to_lower()
	for par in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], [".", " "], [",", " "]]:
		t = t.replace(par[0], par[1])
	var r: Array = []
	for p in t.split(" ", false):
		if not p in ARTICULOS:
			r.append(p)
	return r

## ¿El nombre con que se habla («Guarda») es el de esa cosa («el guarda del paso»)? Sus palabras tienen que ir
## seguidas en el nombre y no detrás de un «de»: «Camino del este» no es «el vecino del camino del este».
## suelto = true (para con quien ya se está hablando): basta con que estén todas («Campeón» y «las alimañas
## del campeón del barrio»).
static func casa(hablante: String, nombre: String, suelto: bool = false) -> bool:
	if suelto:
		var a := palabras(hablante)
		var b := palabras(nombre)
		if a.is_empty() or b.is_empty():
			return false
		for p in a:
			if not b.has(p):
				return false
		return true
	var h := _todas(hablante)
	while not h.is_empty() and h[0] in ["el", "la", "los", "las"]:
		h.pop_front()
	var n := _todas(nombre)
	if h.is_empty() or n.size() < h.size():
		return false
	for k in range(0, n.size() - h.size() + 1):
		if n.slice(k, k + h.size()) == h and (k == 0 or not n[k - 1] in ["de", "del"]):
			return true
	return false

static func _todas(s: String) -> Array:
	var t := s.to_lower()
	for par in [["á", "a"], ["é", "e"], ["í", "i"], ["ó", "o"], ["ú", "u"], ["ü", "u"], [".", " "], [",", " "]]:
		t = t.replace(par[0], par[1])
	return Array(t.split(" ", false))

## Las personas de todos los mapas (una vez): cosas con nombre y dibujo de persona.
static func elenco() -> Array:
	if _elenco.is_empty():
		var dir := DirAccess.open("res://datos/mapas")
		if dir != null:
			for f in dir.get_files():
				if not f.ends_with(".json"):
					continue
				var id_mapa := f.get_basename()
				for o in Datos.mapa(id_mapa).get("objetos", []):
					if str(o.get("nombre", "")) != "" and str(o.get("sprite", "")).begins_with("personas/") and not bool(o.get("_temporal", false)):
						_elenco.append({"id": str(o.get("id", "")), "nombre": str(o["nombre"]), "sprite": str(o["sprite"]), "mapa": id_mapa})
	return _elenco

static func _del_elenco(quien: String, mapa_id: String) -> Dictionary:
	var mejor := {}
	for e in elenco():
		if str(e["id"]) == quien or casa(quien, str(e["nombre"])):
			if str(e["mapa"]) == mapa_id:
				return e
			if mejor.is_empty():
				mejor = e
	return mejor

# ---------------------------------------------------------------- lo que usa Dialogo

func _init(mundo, paginas: Array, ords: Dictionary) -> void:
	M = mundo
	_paginas = paginas
	ordenes = ords

func _hablante(i: int) -> String:
	if i < 0 or i >= _paginas.size():
		return ""
	return Dialogo.quien(str(_paginas[i]))

func es_voz(i: int) -> bool:
	for o in ordenes.get(i, []):
		if str(o["que"]) == "voz":
			return true
	return false

## ¿Hay que hacer algo antes de enseñar la página i?
func necesita(i: int) -> bool:
	for o in ordenes.get(i, []):
		if str(o["que"]) != "voz":
			return true
	return not _a_traer(i).is_empty()

## Lo que pasa antes de la página i: órdenes y, si quien habla no está, su entrada.
func antes(i: int) -> void:
	for o in ordenes.get(i, []):
		match str(o["que"]):
			"entra":
				await _entrar(str(o["quien"]), str(o["desde"]), true)
			"sale":
				await _salir_de(str(o["quien"]))
	var q := _a_traer(i)
	if q != "":
		await _entrar(q, "", false)

func hay_final() -> bool:
	for d in dentro:
		if not bool(d["se_queda"]):
			return true
	return false

## Al acabar el texto: los que entraron se van por donde vinieron.
func final() -> void:
	await _salir_de("")

# ---------------------------------------------------------------- quién falta

func _jugador() -> Vector2i:
	return Vector2i(M.jx, M.jy)

func _cerca(o: Dictionary) -> bool:
	return maxi(absi(int(o["x"]) - M.jx), absi(int(o["y"]) - M.jy)) <= VOZ_CERCA

func _ya_dentro(quien: String) -> bool:
	for d in dentro:
		if casa(quien, str(d["nombre"])) or str(d["o"].get("id", "")) == quien:
			return true
	return false

## Nombre de quien habla en la página i si hay que traerlo; "" si no hace falta.
func _a_traer(i: int) -> String:
	var q := _hablante(i)
	if q == "" or q == "Tú" or es_voz(i) or _ya_dentro(q):
		return ""
	var con: Dictionary = CambiarFrase.hablando.get("cosa", {}) if str(CambiarFrase.hablando.get("mapa", "")) == M.mapa_id else {}
	if not con.is_empty() and casa(q, str(con.get("nombre", "")), true):
		return ""  # es con quien se está hablando
	var hay_lejos := false
	var pq := palabras(q)
	for o in M.mapa.get("objetos", []):
		if not M.objeto_visible(o) or str(o.get("tipo", "")) == "invisible" or str(o.get("nombre", "")) == "":
			continue
		var es_persona := str(o.get("sprite", "")).begins_with("personas/")
		if _cerca(o):
			# Está ahí al lado: habla desde su sitio. Vale también quien tiene al lado el mismo oficio
			# («Guarda del coto: …» junto a «el guarda del jaral»): es él quien habla.
			var po := palabras(str(o["nombre"]))
			if casa(q, str(o["nombre"])) or (es_persona and not pq.is_empty() and not po.is_empty() and pq[0] == po[0]):
				return ""
		elif es_persona and casa(q, str(o["nombre"])):
			hay_lejos = true
	if hay_lejos or not _del_elenco(q, M.mapa_id).is_empty():
		return q
	return ""

# ---------------------------------------------------------------- entrar y salir

## Casillas por las que se anda (como Mundo._andar_cosa): sin sólidos y sin cosas encima.
func _libre(c: Vector2i) -> bool:
	return M.letra(c.x, c.y) != "" and M.transitable(c.x, c.y) and not M.casilla(c.x, c.y).get("solido", false) and c != _jugador()

## Anchura desde «origen»: {casilla: anterior}. «tambien»: una casilla que vale aunque esté ocupada (la de quien anda).
func _alcance(origen: Vector2i, tambien: Vector2i = Vector2i(-9, -9), tope: int = 80) -> Dictionary:
	var previo := {origen: origen}
	var dist := {origen: 0}
	var cola: Array = [origen]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		if int(dist[p]) >= tope:
			continue
		for d in M.VEC:
			var q: Vector2i = p + M.VEC[d]
			if not previo.has(q) and (_libre(q) or q == tambien):
				previo[q] = p
				dist[q] = int(dist[p]) + 1
				cola.append(q)
	return {"previo": previo, "dist": dist}

## Casilla libre pegada al jugador: mejor la de delante; si no, la más cercana a «desde».
func _junto_al_jugador(desde: Vector2i) -> Vector2i:
	var j := _jugador()
	var delante: Vector2i = j + M.VEC[M.dir]
	if _libre(delante):
		return delante
	var mejor := Vector2i(-1, -1)
	for d in M.VEC:
		var c: Vector2i = j + M.VEC[d]
		if _libre(c) and (mejor.x < 0 or Vector2(c).distance_to(Vector2(desde)) < Vector2(mejor).distance_to(Vector2(desde))):
			mejor = c
	return mejor

func _a_la_vista(c: Vector2i) -> bool:
	var cam: Vector2 = M.camara()
	var r := Rect2(cam, M.pantalla - Vector2(0, M.tapa)).grow(-4.0)
	return r.intersects(Rect2(Vector2(c) * M.T, Vector2(M.T, M.T)))

## Por dónde aparece quien no está en el mapa y va a «destino»: la salida (o el borde) más cercana a la que se
## llega andando; si queda a más de MAX_PASOS, la casilla de ese camino que está a MAX_PASOS (fuera de la vista
## casi siempre). Sin salidas a mano, la casilla más lejana a la que se llega en MAX_PASOS.
func _por_donde(destino: Vector2i, modo: String) -> Vector2i:
	var a := _alcance(destino)
	var previo: Dictionary = a["previo"]
	var dist: Dictionary = a["dist"]
	var mejor := Vector2i(-1, -1)
	for c in previo:
		if c == destino:
			continue
		var borde: bool = c.x == 0 or c.y == 0 or c.x == M.ancho - 1 or c.y == M.alto - 1
		var es_entrada: bool = borde if modo == "borde" else (M._en_salida.has(c) or borde)
		if es_entrada and (mejor.x < 0 or int(dist[c]) < int(dist[mejor])):
			mejor = c
	if mejor.x < 0:
		# Sin salida a la que llegar: lo más lejos que se pueda, mejor si no se ve.
		for c in previo:
			if c == destino or int(dist[c]) > MAX_PASOS:
				continue
			if mejor.x < 0 or (not _a_la_vista(c) and _a_la_vista(mejor)) or (_a_la_vista(c) == _a_la_vista(mejor) and int(dist[c]) > int(dist[mejor])):
				mejor = c
		return mejor
	while int(dist[mejor]) > MAX_PASOS:
		mejor = previo[mejor]
	return mejor

## Trae a escena a «quien» (nombre o id). obligado: la orden {entra=…} (entra aunque esté cerca).
func _entrar(quien: String, desde: String, obligado: bool) -> void:
	if quien == "" or _ya_dentro(quien):
		return
	# 1) ¿Es una cosa del mapa que se ve?
	var o: Dictionary = {}
	for c in M.mapa.get("objetos", []):
		if (str(c.get("id", "")) == quien or casa(quien, str(c.get("nombre", "")))) and M.objeto_visible(c) and str(c.get("sprite", "")).begins_with("personas/"):
			if o.is_empty() or Vector2(int(c["x"]), int(c["y"])).distance_to(Vector2(_jugador())) < Vector2(int(o["x"]), int(o["y"])).distance_to(Vector2(_jugador())):
				o = c
	var temporal := o.is_empty()
	var casa_o := Vector2i(-1, -1)
	var destino := Vector2i(-1, -1)
	var se_queda := false
	if temporal:
		var e := _del_elenco(quien, M.mapa_id)
		if e.is_empty():
			return
		o = {"x": -1, "y": -1, "tipo": "npc", "sprite": str(e["sprite"]), "nombre": str(e["nombre"]), "_temporal": true, "texto": ["..."]}
		destino = _junto_al_jugador(_jugador())
	else:
		casa_o = Vector2i(int(o["x"]), int(o["y"]))
		if _cerca(o):
			if not obligado:
				return
			destino = casa_o   # su sitio está al lado: llega andando a su sitio y se queda
			se_queda = true
		else:
			destino = _junto_al_jugador(casa_o)
	if destino.x < 0:
		return  # no hay hueco junto al jugador: habla desde donde esté
	# 2) ¿Desde dónde?
	var inicio := Vector2i(-1, -1)
	var p := desde.split(",")
	if p.size() == 2 and p[0].strip_edges().is_valid_int() and p[1].strip_edges().is_valid_int():
		inicio = Vector2i(int(p[0]), int(p[1]))
	elif temporal or se_queda or desde == "borde":
		inicio = _por_donde(destino, desde)
	else:
		# Viene de su sitio: si está muy lejos, lo que se ve andar son los últimos MAX_PASOS.
		var a := _alcance(destino, casa_o)
		if not a["previo"].has(casa_o):
			inicio = _por_donde(destino, "")  # no hay camino desde su sitio (un bancal, un río): llega por otro lado
		else:
			inicio = casa_o
			while int(a["dist"][inicio]) > MAX_PASOS:
				inicio = a["previo"][inicio]
	if inicio.x < 0 or inicio == destino:
		if temporal:
			return
		inicio = destino
	# 3) A escena.
	if temporal:
		M.mapa["objetos"].append(o)
	if casa_o.x >= 0 and not o.has("_ex"):
		o["_ex"] = casa_o.x
		o["_ey"] = casa_o.y
	o["x"] = inicio.x
	o["y"] = inicio.y
	var tenia_x0: bool = o.has("_x0")
	dentro.append({"o": o, "nombre": str(o.get("nombre", quien)), "temporal": temporal, "inicio": inicio, "casa": casa_o, "se_queda": se_queda, "tenia_x0": tenia_x0})
	print("ESCENA entra ", str(o.get("id", o.get("nombre", ""))), " ", inicio, " -> ", destino)
	M.queue_redraw()
	if inicio != destino:
		await M._andar_cosa(o, destino)
	# El jugador se vuelve hacia quien llega, si lo tiene al lado.
	for d in M.VEC:
		if _jugador() + M.VEC[d] == destino:
			M.dir = d
	if se_queda:
		o.erase("_ex")
		o.erase("_ey")
		if not tenia_x0:
			o.erase("_x0")  # _andar_cosa apunta ahí el puesto (para «se_aparta»): aquí sobra
			o.erase("_y0")
	M.queue_redraw()
	await M.principal.pausa(0.25)

## Se van (todos, o «quien») por donde vinieron. Quien era del mapa vuelve a su sitio.
func _salir_de(quien: String) -> void:
	for k in range(dentro.size() - 1, -1, -1):
		var d: Dictionary = dentro[k]
		if quien != "" and not (casa(quien, str(d["nombre"])) or str(d["o"].get("id", "")) == quien):
			continue
		dentro.remove_at(k)
		if bool(d["se_queda"]):
			continue
		var o: Dictionary = d["o"]
		var sigue: bool = M.mapa.get("objetos", []).has(o) and M.objeto_visible(o)
		if sigue and Vector2i(int(o["x"]), int(o["y"])) != d["inicio"]:
			print("ESCENA sale ", str(o.get("id", o.get("nombre", ""))))
			await M._andar_cosa(o, d["inicio"])
		devolver(M, o)
		if not bool(d["tenia_x0"]):
			o.erase("_x0")
			o.erase("_y0")
	M.queue_redraw()

## Deja una cosa como estaba antes de la escena: la temporal se quita; la del mapa, a su sitio.
static func devolver(mundo, o: Dictionary) -> void:
	if bool(o.get("_temporal", false)):
		mundo.mapa.get("objetos", []).erase(o)
		return
	if o.has("_ex"):
		o["x"] = int(o["_ex"])
		o["y"] = int(o["_ey"])
		o.erase("_ex")
		o.erase("_ey")

## Al cargar un mapa: por si una escena se quedó a medias (se cerró el juego, se cambió de mapa).
static func limpiar(mundo) -> void:
	var objetos: Array = mundo.mapa.get("objetos", [])
	for k in range(objetos.size() - 1, -1, -1):
		var o: Dictionary = objetos[k]
		if bool(o.get("_temporal", false)) or o.has("_ex"):
			devolver(mundo, o)
