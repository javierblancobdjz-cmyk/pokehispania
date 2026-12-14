extends RefCounted
## Perfil de creador: solo cuando el servidor contesta «creador: true» al cargar la partida con nombre y PIN
## (Nube.creador, que vive en memoria y nunca se guarda en la partida). Aquí no hay nombres, claves ni códigos:
## sin la marca del servidor, nada de esto se enciende.

const Alimana = preload("res://codigo/alimana.gd")
const Laboratorio = preload("res://codigo/laboratorio.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")  ## pantalla aparte: decidir qué pasa a todos y qué se corrige
const EditorMapas = preload("res://codigo/editor_mapas.gd")  ## editor de mapas de la beta: solo manda una nota al Mac
const PERSONAJE := "Anton van Leeuwenhoek"

static func activo() -> bool:
	return Nube.creador

static func amuleto() -> bool:
	return Nube.creador and bool(Partida.datos.get("amuleto", true))

## Los entrenadores que te ven no te llaman (interruptor del creador).
static func sin_retos() -> bool:
	return Nube.creador and bool(Partida.datos.get("sin_retos", true))

## Deja la partida de creador al día: misiones publicadas hechas, caminos abiertos, mochila llena y un equipo decente.
## Se puede llamar las veces que haga falta (al entrar y al abrir el menú): así recoge las misiones nuevas.
static func preparar() -> void:
	if not Nube.creador:
		return
	var d: Dictionary = Partida.datos
	d["nombre"] = PERSONAJE
	d["banderas"]["inicial_elegido"] = true
	d["banderas"]["cuaderno"] = true
	for m in Datos.misiones:
		d["misiones"][str(m["id"])] = "hecha"
		for k in ["bandera", "bandera_inicio"]:
			if str(m.get(k, "")) != "":
				d["banderas"][str(m[k])] = true
		if str(m.get("tipo", "")) == "vencer" and str(m.get("rival", "")) != "":
			d["banderas"]["vencido_" + str(m["rival"])] = true
		if str(m.get("tipo", "")) == "capturar" and str(m.get("alimana", "")) != "":
			d["cuaderno"][str(m["alimana"])] = "capturada"
	for s in Datos.region.get("sitios", {}):
		if str(Datos.region["sitios"][s].get("mapa", "")) != "":
			d["visitados"][str(s)] = true
	for id in ["red", "red_fina", "unguento", "caldo"]:
		d["objetos"][id] = 99
	for id in Datos.objetos:
		if not str(id).begins_with("_") and str(Datos.objetos[id].get("clase", "")) != "recuerdo":
			d["objetos"][str(id)] = max(1, int(d["objetos"].get(str(id), 0)))
	d["objetos"]["perras"] = 9999
	equipo_vuelo()
	if bool(d["banderas"].get(BANDERA_VUELO, false)):
		return  # equipo ya puesto (Lincandela + Zancanegra): la regla de las iniciales no vuelve a meter nada
	var mejor := 0
	for ind in d["equipo"]:
		mejor = max(mejor, int(ind["nivel"]))
	if mejor < 25:
		for inicial in ["raposin", "chapotin", "ocelin"]:
			var id: String = inicial
			while str(Datos.alimanas.get(id, {}).get("evoluciona_a", "")) != "":
				id = str(Datos.alimanas[id]["evoluciona_a"])
			if d["equipo"].size() < 6 and Datos.alimanas.has(id):
				d["equipo"].append(Alimana.crear(id, 40))
				d["cuaderno"][id] = "capturada"

const BANDERA_VUELO := "equipo_vuelo_hecho"
const EQUIPO_VUELO := ["lincandela", "zancanegra"]  ## D-POKEHISPANIA-EQUIPO-PRUEBA-VUELO: el equipo de la partida de creador
const NIVEL_VUELO := 40

## Una sola vez (bandera «equipo_vuelo_hecho»): el equipo queda en Lincandela + Zancanegra de nivel 40, con Vuelo.
## Las demás pasan al arca (no se pierde ninguna). La Lincandela que ya tenía se queda tal cual (la de más nivel,
## del equipo o del arca); si no tenía, se le pone una. La Zancanegra es nueva, sin mote, nivel 40 y con Vuelo.
## Se guarda y se sube por la vía normal (Partida.guardar_solo / Nube): aquí no se toca el servidor.
static func equipo_vuelo() -> void:
	if not Nube.creador:
		return
	var d: Dictionary = Partida.datos
	if bool(d["banderas"].get(BANDERA_VUELO, false)):
		return
	var todas: Array = d["equipo"] + d["caja"]
	var nuevo: Array = []
	for especie in EQUIPO_VUELO:
		var elegida: Dictionary = {}
		if especie == "lincandela":
			for ind in todas:
				if ind["especie"] == especie and (elegida.is_empty() or int(ind["nivel"]) > int(elegida["nivel"])):
					elegida = ind
		if elegida.is_empty():
			elegida = Alimana.crear(especie, NIVEL_VUELO)
		if especie == "zancanegra" and not elegida["ataques"].has("vuelo"):
			if elegida["ataques"].size() >= Alimana.MAX_ATAQUES:
				elegida["ataques"].pop_front()
			elegida["ataques"].append("vuelo")
		d["cuaderno"][especie] = "capturada"
		nuevo.append(elegida)
	var caja: Array = []
	for ind in todas:
		if not nuevo.any(func(n): return is_same(n, ind)):
			caja.append(ind)
	d["equipo"] = nuevo
	d["caja"] = caja
	d["banderas"][BANDERA_VUELO] = true
	Partida.guardar_solo()  # guardado de siempre: en el aparato y, con cuenta, subida de fondo

## Todos los mapas del paquete con una casilla por donde entrar: [{id, nombre, x, y, dir}].
static func mapas() -> Array:
	var ids: Array = []
	var entrada := {}
	var cola: Array = [str(Datos.cfg("mapa_inicial", "casa"))]
	entrada[cola[0]] = [int(Datos.cfg("x_inicial", 4)), int(Datos.cfg("y_inicial", 4)), "abajo"]
	var dir := DirAccess.open("res://datos/mapas")
	var sueltos: Array = []
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				sueltos.append(f.get_basename())
	for s in Datos.region.get("sitios", {}):
		var m := str(Datos.region["sitios"][s].get("mapa", ""))
		if m != "":
			sueltos.append(m)
	while not cola.is_empty() or not sueltos.is_empty():
		var id: String = cola.pop_front() if not cola.is_empty() else str(sueltos.pop_front())
		if ids.has(id):
			continue
		var m: Dictionary = Datos.mapa(id)
		if m.is_empty() or not m.has("filas"):
			continue
		ids.append(id)
		for sal in m.get("salidas", []):
			var a := str(sal.get("a", ""))
			if a != "" and not entrada.has(a):
				entrada[a] = [int(sal.get("ax", 1)), int(sal.get("ay", 1)), str(sal.get("dir", "abajo"))]
				cola.append(a)
	var r: Array = []
	for id in ids:
		var m: Dictionary = Datos.mapa(id)
		var e: Array = entrada.get(id, [])
		if e.is_empty():
			# Mapa sin enlazar todavía: su primera salida, que es una casilla que se pisa.
			for sal in m.get("salidas", []):
				e = [int(sal["x"]), int(sal["y"]), "abajo"]
				break
		if e.is_empty():
			e = [1, 1, "abajo"]
		r.append({"id": id, "nombre": str(m.get("nombre", id)), "x": e[0], "y": e[1], "dir": e[2]})
	return r

## Lista larga en páginas de 7, para que quepa en el panel del móvil. Devuelve el índice elegido o -1.
static func elegir_largo(P, titulo: String, nombres: Array) -> int:
	var pag := 0
	var total := int(ceil(nombres.size() / 7.0))
	while true:
		var trozo: Array = nombres.slice(pag * 7, pag * 7 + 7)
		var ops: Array = trozo.duplicate()
		if total > 1:
			ops.append("Más (%d de %d)" % [pag + 1, total])
		ops.append("Atrás")
		var k: int = await P.elegir(titulo, ops, true)
		if k < 0 or k == ops.size() - 1:
			return -1
		if total > 1 and k == trozo.size():
			pag = (pag + 1) % total
			continue
		return pag * 7 + k
	return -1

static func rapido() -> bool:
	return Nube.creador and bool(Partida.datos.get("rapido", true))

## Fantasma: pasa también por árboles, agua y paredes (por las cosas y personas pasa siempre).
static func fantasma() -> bool:
	return Nube.creador and bool(Partida.datos.get("fantasma", false))

static func _paginas(v) -> Array:
	var r: Array = []
	if v is Array:
		for t in v:
			r.append(str(t))
	else:
		for t in str(v).split("|", false):
			if t.strip_edges() != "":
				r.append(t.strip_edges())
	return r

const _NOMBRE_TEXTO := {"texto": "Lo que dice", "texto_despues": "Después", "texto_gana": "Al ganarle", "texto_entre": "Entre alimaña y alimaña",
	"texto_debilitado": "Si la debilitas", "texto_inicio": "al darla", "texto_pendiente": "mientras", "texto_persona": "la otra persona", "texto_fin": "al cumplirla"}

## Todos los personajes y cosas con texto del mapa en que se está, también los que ahora no se ven por sus banderas,
## para leer cualquiera de sus diálogos. Solo leer: no cambia banderas ni misiones.
static func personajes(P) -> void:
	var M = P.mundo
	var lista: Array = []
	var nombres: Array = []
	for o in M.mapa.get("objetos", []):
		var claves: Array = []
		for k in o:
			if str(k).begins_with("texto") and not _paginas(o[k]).is_empty():
				claves.append(k)
		var id := str(o.get("id", ""))
		var de_mision := false
		for m in Datos.misiones:
			if id != "" and (str(m.get("la_da", "")) == id or str(m.get("persona", "")) == id):
				de_mision = true
		if claves.is_empty() and not de_mision:
			continue
		var cuando := ""
		if o.has("si_bandera"):
			cuando += " · con «%s»" % str(o["si_bandera"])
		if o.has("si_no_bandera"):
			cuando += " · sin «%s»" % str(o["si_no_bandera"])
		var quien := str(o.get("nombre", id if id != "" else str(o.get("tipo", "cosa"))))
		lista.append(o)
		nombres.append("%s (%d,%d)%s%s" % [quien, o["x"], o["y"], cuando, "" if M.objeto_visible(o) else " · ahora no está"])
	if lista.is_empty():
		await P.decir("En este mapa no hay nadie con texto.")
		return
	while true:
		var k: int = await elegir_largo(P, "Personajes de %s (solo leer)" % str(M.mapa.get("nombre", M.mapa_id)), nombres)
		if k < 0 or k >= lista.size():
			return
		var o: Dictionary = lista[k]
		var titulos: Array = []
		var textos: Array = []
		for c in o:
			if str(c).begins_with("texto") and not _paginas(o[c]).is_empty():
				titulos.append(str(_NOMBRE_TEXTO.get(c, c)))
				textos.append(_paginas(o[c]))
		var id := str(o.get("id", ""))
		for m in Datos.misiones:
			if id == "" or (str(m.get("la_da", "")) != id and str(m.get("persona", "")) != id):
				continue
			for c in ["texto_inicio", "texto_pendiente", "texto_persona", "texto_fin"]:
				if not _paginas(m.get(c, "")).is_empty():
					titulos.append("«%s»: %s" % [m["titulo"], _NOMBRE_TEXTO[c]])
					textos.append(_paginas(m[c]))
		if textos.is_empty():
			continue
		titulos.append("Ir a su lado")
		titulos.append("Atrás")
		var s2 := 0
		while true:
			var t: int = await P.elegir(str(o.get("nombre", id)), titulos, true, s2)
			if t < 0 or t > textos.size():
				break
			s2 = t
			if t == textos.size():
				for d in [[0, 1, "arriba"], [1, 0, "izquierda"], [-1, 0, "derecha"], [0, -1, "abajo"]]:
					if not M.casilla(int(o["x"]) + d[0], int(o["y"]) + d[1]).get("solido", false):
						M.cargar_mapa(M.mapa_id, int(o["x"]) + d[0], int(o["y"]) + d[1], d[2])
						break
				return
			await P.decir(textos[t])

## Menú del creador. Devuelve true si ha saltado a otro mapa (y entonces el menú general se cierra).
static func menu(P) -> bool:
	if not Nube.creador:
		return false
	var sel := 0
	while true:
		var ops: Array = [
			"Ir a un mapa",
			"Personajes de este mapa",
			"Andar rápido: %s" % ("sí" if rapido() else "no"),
			"Fantasma (atravesar todo): %s" % ("sí" if fantasma() else "no"),
			"Amuleto contra salvajes: %s" % ("sí" if amuleto() else "no"),
			"Los entrenadores me llaman: %s" % ("no" if sin_retos() else "sí"),
			"Laboratorio de combates",
			"Panel de la beta",
		]
		if EditorMapas.se_puede_abrir(P):
			ops.append("Editor de mapas")  # solo con la marca, fuera de salas y andando por un mapa (codigo/editor_mapas.gd)
		ops.append("Atrás")
		var op: int = await P.elegir("Modo creador · %s" % PERSONAJE, ops, true, sel)
		if op < 0 or op >= ops.size() or ops[op] == "Atrás":
			return false
		sel = op
		if ops[op] == "Editor de mapas":
			EditorMapas.empezar_luego(P)  # se abre en cuanto se cierre el menú
			return true
		elif op == 6:
			await Laboratorio.menu(P)
		elif op == 7:
			await PanelBeta.abrir(P)  # sin la marca del servidor (o con una sala abierta) no hace nada
		elif op == 1:
			await personajes(P)
			return true
		elif op == 2:
			Partida.datos["rapido"] = not rapido()
		elif op == 3:
			Partida.datos["fantasma"] = not fantasma()
		elif op == 4:
			Partida.datos["amuleto"] = not amuleto()
		elif op == 5:
			Partida.datos["sin_retos"] = not sin_retos()
		elif op == 0:
			var lista: Array = mapas()
			var nombres: Array = []
			for m in lista:
				nombres.append("%s (%s)" % [m["nombre"], m["id"]])
			var k: int = await elegir_largo(P, "¿A qué mapa?", nombres)
			if k >= 0 and k < lista.size():
				var m: Dictionary = lista[k]
				P.mundo.cargar_mapa(m["id"], m["x"], m["y"], m["dir"])
				Partida.guardar_solo()
				return true
	return false
