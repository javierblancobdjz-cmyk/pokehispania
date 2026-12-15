extends RefCounted
## Plantas de la región (15-12, Tajo arriba): tomillo, romero, poleo, cantueso, bellota, madroño y miel. Están en
## datos/objetos.json con «clase: planta». Sirven de dos formas:
##   - desde la Mochila se le dan de comer a una alimaña (las que curan), o
##   - se le da a una alimaña para que LA LLEVE (ind["lleva"] = id): se la come sola en mitad del combate cuando le
##     hace falta. Cada alimaña lleva una.
## Los efectos son de juego, inspirados en la planta: no prometen nada de medicina.

const Alimana = preload("res://codigo/alimana.gd")

static func es_planta(id: String) -> bool:
	var o = Datos.objetos.get(id, {})
	return o is Dictionary and str(o.get("clase", "")) == "planta"  # «_leeme» es una nota, no un objeto

static func lista() -> Array:
	var r: Array = []
	for id in Datos.objetos:
		if es_planta(str(id)):
			r.append(str(id))
	return r

static func nombre(id: String) -> String:
	return str(Datos.objetos.get(id, {}).get("nombre", id))

static func tengo() -> Array:
	var r: Array = []
	for id in lista():
		if Partida.cuantos(id) > 0:
			r.append(id)
	return r

static func llevan() -> Array:
	var r: Array = []
	for ind in Partida.datos["equipo"]:
		if str(ind.get("lleva", "")) != "":
			r.append(ind)
	return r

static func _gastar(id: String) -> void:
	Partida.datos["objetos"][id] = max(0, Partida.cuantos(id) - 1)  # también en la partida de creador: las plantas se gastan

## Cuánta vida devuelve al comérsela.
static func cura_de(id: String, ind: Dictionary) -> int:
	return int(ceil(Alimana.vida_max(ind) * float(Datos.objetos.get(id, {}).get("cura", 0.0))))

## Desde la Mochila. Pregunta qué planta y qué hacer con ella, hasta que se dice «Ahora no».
static func usar(P) -> void:
	while not tengo().is_empty() or not llevan().is_empty():
		var ids: Array = tengo()
		var ops: Array = []
		for id in ids:
			ops.append("%s (%d)" % [nombre(id), Partida.cuantos(id)])
		var quitar := -1
		if not llevan().is_empty():
			quitar = ops.size()
			ops.append("Recoger las que llevan")
		ops.append("Ahora no")
		var k: int = await P.elegir("Plantas de la mochila. ¿Cuál?", ops, true, ops.size() - 1)
		if k == quitar and quitar >= 0:
			for ind in llevan():
				Partida.sumar(str(ind["lleva"]), 1)
				ind.erase("lleva")
			await P.decir("Recoges las plantas que llevaban tus alimañas.")
			continue
		if k < 0 or k >= ids.size():
			break
		var id := str(ids[k])
		var acciones: Array = []
		if float(Datos.objetos[id].get("cura", 0.0)) > 0.0:
			acciones.append("Dársela a comer ahora")
		acciones.append("Que la lleve una alimaña")
		acciones.append("Volver")
		var a: int = await P.elegir("%s. %s" % [nombre(id), str(Datos.objetos[id].get("descripcion", ""))], acciones, true, acciones.size() - 1)
		if a < 0 or acciones[a] == "Volver":
			continue
		var equipo: Array = Partida.datos["equipo"]
		var nombres: Array = []
		for ind in equipo:
			var lleva := str(ind.get("lleva", ""))
			nombres.append("%s (%d de %d%s)" % [Alimana.nombre(ind), int(ind["vida"]), Alimana.vida_max(ind), (", lleva " + nombre(lleva).to_lower()) if lleva != "" else ""])
		nombres.append("Volver")
		var q: int = await P.elegir("¿A quién?", nombres, true, nombres.size() - 1)
		if q < 0 or q >= equipo.size():
			continue
		var ind: Dictionary = equipo[q]
		if acciones[a] == "Dársela a comer ahora":
			if not Alimana.en_pie(ind):
				await P.decir("%s está caída: eso lo arregla un caldo de la abuela, no una planta." % Alimana.nombre(ind))
			elif int(ind["vida"]) >= Alimana.vida_max(ind):
				await P.decir("%s está en plena forma." % Alimana.nombre(ind))
			else:
				_gastar(id)
				ind["vida"] = min(Alimana.vida_max(ind), int(ind["vida"]) + cura_de(id, ind))
				print("PLANTA come ", id, " ", str(ind["especie"]))
				await P.decir("%s se come %s. Se recupera." % [Alimana.nombre(ind), _articulo(id)])
		else:
			var antes := str(ind.get("lleva", ""))
			if antes != "":
				Partida.sumar(antes, 1)
			_gastar(id)
			ind["lleva"] = id
			print("PLANTA lleva ", id, " ", str(ind["especie"]))
			await P.decir("%s lleva ahora %s. Se %s comerá sola en el combate cuando le haga falta.%s" % [Alimana.nombre(ind), _articulo(id), "lo" if id in ["tomillo", "romero", "poleo", "cantueso", "madrono"] else "la", (" Guardas %s que llevaba." % _articulo(antes)) if antes != "" else ""])
		Partida.guardar_solo()

static func _articulo(id: String) -> String:
	return {"tomillo": "el tomillo", "romero": "el romero", "poleo": "el poleo", "cantueso": "el cantueso", "bellota": "la bellota", "madrono": "el madroño", "miel": "la miel"}.get(id, nombre(id).to_lower())

## ¿Le hace falta ahora? ind: la alimaña; e: su estado en el combate ({ataque, defensa, precision, aturdida}).
static func le_hace_falta(ind: Dictionary, e: Dictionary) -> bool:
	var id := str(ind.get("lleva", ""))
	if id == "" or not es_planta(id) or int(ind["vida"]) <= 0:
		return false
	match str(Datos.objetos[id].get("cuando", "")):
		"vida_baja":
			return int(ind["vida"]) * 3 <= Alimana.vida_max(ind)
		"golpeada":
			return int(ind["vida"]) < Alimana.vida_max(ind) and int(e.get("defensa", 0)) < Alimana.tope_etapas()
		"bajada":
			return int(e.get("ataque", 0)) < 0 or int(e.get("defensa", 0)) < 0 or int(e.get("precision", 0)) < 0
		"aturdida":
			return bool(e.get("aturdida", false))
	return false

## Se come la planta que lleva. Devuelve lo que hay que decir. rng: para el madroño.
static func comer(ind: Dictionary, e: Dictionary, rng: RandomNumberGenerator) -> Array:
	var id := str(ind.get("lleva", ""))
	var o: Dictionary = Datos.objetos[id]
	var quien := Alimana.nombre(ind)
	ind.erase("lleva")
	print("PLANTA sola ", id, " ", str(ind["especie"]))
	var frases: Array = ["%s se come %s que llevaba." % [quien, _articulo(id)]]
	if float(o.get("cura", 0.0)) > 0.0:
		ind["vida"] = min(Alimana.vida_max(ind), int(ind["vida"]) + cura_de(id, ind))
		frases.append("Recupera vida.")
	match str(o.get("efecto", "")):
		"sube_defensa":
			e["defensa"] = min(Alimana.tope_etapas(), int(e.get("defensa", 0)) + 1)
			frases.append("Le sube la defensa.")
		"quita_bajadas":
			for k in ["ataque", "defensa", "precision"]:
				e[k] = max(0, int(e.get(k, 0)))
			frases.append("Se le pasa lo que le habían bajado.")
		"despeja":
			e["aturdida"] = false
			frases.append("Se despeja: ya no está aturdida.")
	if float(o.get("achispa", 0.0)) > 0.0 and rng.randf() < float(o["achispa"]):
		e["aturdida"] = true
		frases.append("Estaba muy maduro: %s se queda achispada." % quien)
	return frases

## En el combate, después del ataque del rival: si la mía lleva una planta y le hace falta, se la come.
static func en_combate(C) -> void:
	var ind: Dictionary = C.mia()
	var e: Dictionary = C.estados["mia"]
	if not le_hace_falta(ind, e):
		return
	var frases: Array = comer(ind, e, Partida.rng)
	C.queue_redraw()
	await C.principal.decir(frases)
