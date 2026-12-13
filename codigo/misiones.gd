extends Node
## Misiones: se leen de datos/misiones.json, que sale de las fichas de la carpeta MISIONES/
## (python3 herramientas/misiones.py aplicar). Aquí no hay ninguna misión escrita: solo las reglas.
##
## Tipos: capturar (tener capturada una alimaña y volver a quien la dio), vencer (ganar un combate fijo del mapa
## y volver), hablar (ir a ver a alguien), llevar (lo mismo, con un objeto que se entrega) y llegar (pisar un sitio).
## Con «vuelve: si», en hablar y llevar hay que volver después a quien dio la misión.
## El progreso va en la partida: Partida.datos["misiones"] = {id: "activa" | "vuelta" | "hecha"}.

const NOMBRES := {"red": ["red de esparto", "redes de esparto"], "red_fina": ["red fina", "redes finas"], "unguento": ["ungüento", "ungüentos"], "caldo": ["caldo de la abuela", "caldos de la abuela"], "perras": ["perra", "perras"]}

func lista() -> Array:
	return Datos.misiones

func estado(id: String) -> String:
	var m = Partida.datos.get("misiones", {})
	return str(m.get(id, "")) if typeof(m) == TYPE_DICTIONARY else ""

func _poner(id: String, e: String) -> void:
	if typeof(Partida.datos.get("misiones")) != TYPE_DICTIONARY:
		Partida.datos["misiones"] = {}
	Partida.datos["misiones"][id] = e

func disponible(m: Dictionary) -> bool:
	if estado(m["id"]) != "" or not Partida.bandera("inicial_elegido"):
		return false
	var antes := str(m.get("despues_de", ""))
	return antes == "" or estado(antes) == "hecha"

## Capturar: la alimaña consta como capturada en el Cuaderno. Vencer: se ha ganado ese combate fijo.
func cumplida(m: Dictionary) -> bool:
	if m["tipo"] == "capturar":
		if str(Partida.datos["cuaderno"].get(m.get("alimana", ""), "")) != "capturada":
			return false
		if bool(m.get("suelta", false)):
			# Para marcarla y soltarla hay que traerla: no vale haberla tenido y ya no tenerla.
			for sitio in ["equipo", "caja"]:
				for ind in Partida.datos[sitio]:
					if ind["especie"] == m.get("alimana", ""):
						return true
			return false
		return true
	if m["tipo"] == "vencer":
		return Partida.bandera("vencido_" + str(m.get("rival", "")))
	return false

func paginas(texto: String) -> Array:
	var r: Array = []
	for trozo in texto.split("|", false):
		if trozo.strip_edges() != "":
			r.append(trozo.strip_edges())
	return r if not r.is_empty() else ["..."]

func _persona(id: String) -> String:
	return str(Datos.personas.get(id, {}).get("nombre", id))

## «a el pastor» -> «al pastor».
func _a(id: String) -> String:
	var n := _persona(id)
	return ("al " + n.substr(3)) if n.begins_with("el ") else ("a " + n)

## Una línea que dice qué hay que hacer: la de la ficha o, si no la trae, una hecha sola.
func resumen(m: Dictionary) -> String:
	if str(m.get("resumen", "")) != "":
		return str(m["resumen"])
	match str(m["tipo"]):
		"capturar":
			var quien := (" y vuelve a ver %s" % _a(m["la_da"])) if str(m.get("la_da", "")) != "" else ""
			return "Captura a %s%s." % [str(Datos.alimanas.get(m["alimana"], {}).get("nombre", m["alimana"])), quien]
		"vencer":
			var quien2 := (" y vuelve a ver %s" % _a(m["la_da"])) if str(m.get("la_da", "")) != "" else ""
			return "Vence %s%s." % [_a(m["rival"]), quien2]
		"hablar":
			return "Ve a hablar con %s." % _persona(m["persona"])
		"llevar":
			return "Lleva %s %s." % [m.get("objeto", "el encargo"), _a(m["persona"])]
		"llegar":
			return "Llega a %s." % str(Datos.mapa(m["lugar"]["mapa"]).get("nombre", m["lugar"]["mapa"]))
	return ""

func _texto_recompensa(m: Dictionary) -> String:
	var trozos: Array = []
	for r in m.get("recompensa", []):
		var n := int(r["cuantos"])
		var id := str(r["objeto"])
		var nombre: String
		if NOMBRES.has(id):
			nombre = NOMBRES[id][0 if n == 1 else 1]
		else:
			nombre = str(Datos.objetos.get(id, {}).get("nombre", id)).to_lower()
		trozos.append("%d %s" % [n, nombre])
	if trozos.is_empty():
		return ""
	if trozos.size() == 1:
		return trozos[0]
	return ", ".join(trozos.slice(0, trozos.size() - 1)) + " y " + trozos.back()

func _empezar(P, m: Dictionary) -> void:
	_poner(m["id"], "activa")
	if str(m.get("bandera_inicio", "")) != "":
		Partida.poner_bandera(str(m["bandera_inicio"]))  # marca que queda puesta ya al EMPEZAR (abre una puerta para poder cumplirla)
	print("MISION activa ", m["id"])
	var texto: Array = paginas(str(m.get("texto_inicio", ""))) if str(m.get("texto_inicio", "")) != "" else []
	texto.append("Misión nueva: «%s». %s" % [m["titulo"], resumen(m)])
	await P.decir(texto)
	if cumplida(m) and str(m.get("la_da", "")) == "":
		await completar(P, m)

func completar(P, m: Dictionary) -> void:
	_poner(m["id"], "hecha")
	if str(m.get("bandera", "")) != "":
		Partida.poner_bandera(str(m["bandera"]))
	for r in m.get("recompensa", []):
		Partida.sumar(str(r["objeto"]), int(r["cuantos"]))
	if m["tipo"] == "capturar" and bool(m.get("suelta", false)):
		# Capturar para marcar y soltar: la alimaña se va, pero queda en el Cuaderno con su marca.
		Partida.soltar(str(m.get("alimana", "")))
		if str(m.get("marca", "")) != "":
			Partida.poner_marca(str(m.get("alimana", "")), str(m["marca"]))
	print("MISION hecha ", m["id"])
	var texto: Array = paginas(str(m.get("texto_fin", ""))) if str(m.get("texto_fin", "")) != "" else []
	var premio := _texto_recompensa(m)
	texto.append("Misión cumplida: «%s».%s" % [m["titulo"], (" Recibes %s." % premio) if premio != "" else ""])
	await P.decir(texto)
	Partida.guardar_solo()

## Al hablar con alguien. Devuelve true si la conversación ha sido de una misión (y entonces no dice lo suyo de siempre).
func al_hablar(P, o: Dictionary) -> bool:
	var quien := str(o.get("id", ""))
	if quien == "":
		return false
	for m in lista():
		if estado(m["id"]) == "activa" and m["tipo"] in ["hablar", "llevar"] and m.get("persona", "") == quien:
			if bool(m.get("vuelve", false)):
				_poner(m["id"], "vuelta")
				print("MISION vuelta ", m["id"])
				var tp := str(m.get("texto_persona", ""))
				await P.decir(paginas(tp) if tp != "" else ["Hecho. Ahora toca volver."])
				Partida.guardar_solo()
			else:
				await completar(P, m)
				await _ofrecer(P, quien)
			return true
	for m in lista():
		if m.get("la_da", "") != quien:
			continue
		var e := estado(m["id"])
		if e == "vuelta" or (e == "activa" and cumplida(m)):
			await completar(P, m)
			await _ofrecer(P, quien)
			return true
		if e == "activa":
			var t := str(m.get("texto_pendiente", ""))
			await P.decir(paginas(t) if t != "" else [resumen(m)])
			return true
	return await _ofrecer(P, quien)

## Si esa persona tiene una misión que dar, la da. Devuelve si la ha dado.
func _ofrecer(P, quien: String) -> bool:
	for m in lista():
		if m.get("la_da", "") == quien and disponible(m):
			await _empezar(P, m)
			if cumplida(m):
				await completar(P, m)
			Partida.guardar_solo()
			return true
	return false

func _en_lugar(m: Dictionary, mapa: String, x: int, y: int) -> bool:
	var l: Dictionary = m.get("lugar", {})
	if str(l.get("mapa", "")) != mapa:
		return false
	if not l.has("x"):
		return true
	return abs(int(l["x"]) - x) <= 1 and abs(int(l["y"]) - y) <= 1

func _empieza_aqui(m: Dictionary, mapa: String, x: int, y: int) -> bool:
	if str(m.get("la_da", "")) != "" or not disponible(m):
		return false
	var l: Dictionary = m.get("empieza_en", {})
	if l.is_empty():
		return true
	if str(l.get("mapa", "")) != mapa:
		return false
	return not l.has("x") or (abs(int(l["x"]) - x) <= 1 and abs(int(l["y"]) - y) <= 1)

## ¿Pasa algo de misiones al pisar esta casilla? (misiones que empiezan solas, o sitios a los que había que llegar)
func algo_al_pisar(mapa: String, x: int, y: int) -> bool:
	for m in lista():
		if _empieza_aqui(m, mapa, x, y):
			return true
		if m["tipo"] == "llegar" and estado(m["id"]) == "activa" and _en_lugar(m, mapa, x, y):
			return true
	return false

func al_pisar(P, mapa: String, x: int, y: int) -> void:
	for m in lista():
		if _empieza_aqui(m, mapa, x, y):
			await _empezar(P, m)
	for m in lista():
		if m["tipo"] == "llegar" and estado(m["id"]) == "activa" and _en_lugar(m, mapa, x, y):
			await completar(P, m)

## Señal sobre la cabeza de una persona: "!" si tiene una misión que dar o una que se le puede entregar ya.
func marca(o: Dictionary) -> String:
	var quien := str(o.get("id", ""))
	if quien == "":
		return ""
	for m in lista():
		var e := estado(m["id"])
		if e == "activa" and m["tipo"] in ["hablar", "llevar"] and m.get("persona", "") == quien:
			return "!"
		if m.get("la_da", "") == quien and (e == "vuelta" or (e == "activa" and cumplida(m)) or disponible(m)):
			return "!"
	return ""

## Lo que se lleva encima por encargo (misiones de llevar en marcha).
func encargos() -> Array:
	var r: Array = []
	for m in lista():
		if m["tipo"] == "llevar" and estado(m["id"]) == "activa" and str(m.get("objeto", "")) != "":
			r.append("%s (para %s)" % [str(m.get("objeto", "encargo")), _persona(m["persona"])])
	return r

## Páginas del diario de misiones del menú.
func diario() -> Array:
	var activas: Array = []
	var hechas: Array = []
	for m in lista():
		match estado(m["id"]):
			"activa", "vuelta": activas.append(m)
			"hecha": hechas.append(str(m["titulo"]))
	var pags: Array = []
	if activas.is_empty():
		pags.append("No tienes ninguna misión en marcha. Habla con la gente: quien tiene algo que pedirte lleva un aviso amarillo sobre la cabeza.")
	for i in activas.size():
		var que := resumen(activas[i])
		if estado(activas[i]["id"]) == "vuelta":
			que = "Hecho lo difícil: vuelve a ver %s." % _a(activas[i]["la_da"])
		pags.append("En marcha (%d de %d): «%s». %s" % [i + 1, activas.size(), activas[i]["titulo"], que])
	if not hechas.is_empty():
		pags.append("Cumplidas (%d de %d): %s." % [hechas.size(), lista().size(), ", ".join(hechas)])
	return pags

# ---------------------------------------------------------------- dónde está el siguiente paso (flecha y mapa de la región)

## Misión «de paso»: nadie depende de ella y no abre nada (el perro del cazador). Las demás forman el camino del juego.
func _de_paso(m: Dictionary) -> bool:
	if str(m.get("bandera", "")) != "":
		return false
	for o in lista():
		if str(o.get("despues_de", "")) == str(m["id"]):
			return false
	return true

func _de_persona(id: String) -> Dictionary:
	var p: Dictionary = Datos.personas.get(id, {})
	if not p.has("mapa"):
		return {}
	return {"mapa": str(p["mapa"]), "x": int(p["x"]), "y": int(p["y"])}

func _de_lugar(l: Dictionary) -> Dictionary:
	if str(l.get("mapa", "")) == "":
		return {}
	var d := {"mapa": str(l["mapa"])}
	if l.has("x") and l.has("y"):
		d["x"] = int(l["x"])
		d["y"] = int(l["y"])
	return d

## Los mapas a los que se llega andando desde uno, por orden de cercanía: [[id, primer mapa por el que se pasa], ...].
func _mapas_desde(origen: String) -> Array:
	var vistos := {origen: ""}
	var cola: Array = [origen]
	var r: Array = [[origen, ""]]
	while not cola.is_empty():
		var id: String = cola.pop_front()
		for s in Datos.mapa(id).get("salidas", []):
			var a := str(s.get("a", ""))
			if a == "" or vistos.has(a):
				continue
			vistos[a] = a if id == origen else vistos[id]
			cola.append(a)
			r.append([a, vistos[a]])
	return r

## El mapa más cercano en cuya hierba alta sale esa alimaña, y la letra de esa hierba.
func _donde_vive(especie: String, origen: String) -> Dictionary:
	for par in _mapas_desde(origen):
		var enc: Dictionary = Datos.mapa(par[0]).get("encuentros", {})
		for letra in enc:
			for e in Datos.encuentros.get(enc[letra], []):
				if str(e.get("id", "")) == especie:
					return {"mapa": str(par[0]), "letra": str(letra)}
	return {}

func _paso_de(m: Dictionary, e: String, origen: String) -> Dictionary:
	var quien := str(m.get("la_da", ""))
	match str(m["tipo"]):
		"hablar", "llevar":
			return _de_persona(quien if e == "vuelta" else str(m.get("persona", "")))
		"capturar":
			if cumplida(m):
				return _de_persona(quien)
			return _donde_vive(str(m.get("alimana", "")), origen)
		"vencer":
			return _de_persona(quien if cumplida(m) else str(m.get("rival", "")))
		"llegar":
			return _de_lugar(m.get("lugar", {}))
	return {}

## Dónde está el siguiente paso: {"mision": ficha, "mapa": id, y si se sabe "x", "y" (o "letra": hierba donde buscar)}.
## Primero las misiones del camino del juego (la que está en marcha; si no hay, la siguiente que se puede empezar)
## y después las de paso. {} si no hay nada que señalar.
func paso_siguiente(origen: String = "") -> Dictionary:
	if origen == "":
		origen = str(Partida.datos.get("mapa", ""))
	for de_paso in [false, true]:
		for en_marcha in [true, false]:
			for m in lista():
				if _de_paso(m) != de_paso:
					continue
				var d := {}
				var e := estado(m["id"])
				if en_marcha and (e == "activa" or e == "vuelta"):
					d = _paso_de(m, e, origen)
				elif not en_marcha and disponible(m):
					if str(m.get("la_da", "")) != "":
						d = _de_persona(str(m["la_da"]))
					else:
						d = _de_lugar(m.get("empieza_en", {}))
				if not d.is_empty():
					d["mision"] = m
					return d
	return {}

## Dentro de un laberinto (region.json, «laberintos») la flecha no dice por dónde se sigue hacia dentro: eso es el acertijo.
func _es_acertijo(mapa: String, destino: String) -> bool:
	for l in Datos.region.get("laberintos", []):
		var salas: Array = l.get("salas", [])
		if salas.has(mapa) and (salas.has(destino) or (l.get("fondo", []) as Array).has(destino)):
			return true
	return false

## Hacia dónde tiene que apuntar la flecha desde la casilla x,y de ese mapa:
## {"x", "y", "clase": "meta" (persona o casilla del propio mapa), "zona" (hierba donde buscar) o "salida" (la que lleva allí)}.
func guia(mapa: String, x: int, y: int) -> Dictionary:
	var p := paso_siguiente(mapa)
	if p.is_empty():
		return {}
	var destino := str(p["mapa"])
	if destino == mapa:
		if p.has("x"):
			return {"x": int(p["x"]), "y": int(p["y"]), "clase": "meta"}
		if p.has("letra"):
			var filas: Array = Datos.mapa(mapa).get("filas", [])
			var mejor := {}
			var dist := 1 << 30
			for fy in filas.size():
				var fila := str(filas[fy])
				for fx in fila.length():
					if fila[fx] == str(p["letra"]) and abs(fx - x) + abs(fy - y) < dist:
						dist = abs(fx - x) + abs(fy - y)
						mejor = {"x": fx, "y": fy, "clase": "zona"}
			return mejor if dist > 0 else {}
		return {}
	if _es_acertijo(mapa, destino):
		return {}
	var por := ""
	for par in _mapas_desde(mapa):
		if par[0] == destino:
			por = str(par[1])
	if por == "":
		return {}
	var salida := {}
	var cerca := 1 << 30
	for s in Datos.mapa(mapa).get("salidas", []):
		if str(s.get("a", "")) == por and abs(int(s["x"]) - x) + abs(int(s["y"]) - y) < cerca:
			cerca = abs(int(s["x"]) - x) + abs(int(s["y"]) - y)
			salida = {"x": int(s["x"]), "y": int(s["y"]), "clase": "salida"}
	return salida
