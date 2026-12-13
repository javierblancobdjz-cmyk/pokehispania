extends RefCounted
## Perfil de creador: solo cuando el servidor contesta «creador: true» al cargar la partida con nombre y PIN
## (Nube.creador, que vive en memoria y nunca se guarda en la partida). Aquí no hay nombres, claves ni códigos:
## sin la marca del servidor, nada de esto se enciende.

const Alimana = preload("res://codigo/alimana.gd")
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
		if not str(id).begins_with("_"):
			d["objetos"][str(id)] = max(1, int(d["objetos"].get(str(id), 0)))
	d["objetos"]["perras"] = 9999
	var mejor := 0
	for ind in d["equipo"]:
		mejor = max(mejor, int(ind["nivel"]))
	if mejor < 25:
		for inicial in ["pincelin", "chapotin", "ocelin"]:
			var id: String = inicial
			while str(Datos.alimanas.get(id, {}).get("evoluciona_a", "")) != "":
				id = str(Datos.alimanas[id]["evoluciona_a"])
			if d["equipo"].size() < 6 and Datos.alimanas.has(id):
				d["equipo"].append(Alimana.crear(id, 40))
				d["cuaderno"][id] = "capturada"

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

## Menú del creador. Devuelve true si ha saltado a otro mapa (y entonces el menú general se cierra).
static func menu(P) -> bool:
	var sel := 0
	while true:
		var op: int = await P.elegir("Modo creador · %s" % PERSONAJE, [
			"Ir a un mapa",
			"Amuleto contra salvajes: %s" % ("sí" if amuleto() else "no"),
			"Los entrenadores me llaman: %s" % ("no" if sin_retos() else "sí"),
			"Atrás",
		], true, sel)
		if op < 0 or op == 3:
			return false
		sel = op
		if op == 1:
			Partida.datos["amuleto"] = not amuleto()
		elif op == 2:
			Partida.datos["sin_retos"] = not sin_retos()
		elif op == 0:
			var lista: Array = mapas()
			var nombres: Array = []
			for m in lista:
				nombres.append("%s (%s)" % [m["nombre"], m["id"]])
			nombres.append("Atrás")
			var k: int = await P.elegir("¿A qué mapa?", nombres, true)
			if k >= 0 and k < lista.size():
				var m: Dictionary = lista[k]
				P.mundo.cargar_mapa(m["id"], m["x"], m["y"], m["dir"])
				Partida.guardar_solo()
				return true
	return false
