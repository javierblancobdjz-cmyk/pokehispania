extends RefCounted
## La guía de la Dra. Blanco (15-12, solo beta; D-POKEHISPANIA-GUIA-HERBARIO): el estado «estudiada» del Cuaderno.
## Estudiada = capturada (alguna forma de la familia) + una tarea corta, distinta según la familia (datos/estudio.json).
## Las evoluciones cuentan como la misma especie: se estudia la FAMILIA, y con ella todas sus formas.
## Se guarda en Partida.datos["estudio"][raíz] = {dia, noche, gana, ens, hecha}. Las partidas de antes empiezan vacías.

static var _cfg: Dictionary = {}
static var _raices: Dictionary = {}

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://datos/estudio.json"))
	return _cfg

## La primera forma de la familia de una especie.
static func raiz(esp: String) -> String:
	if _raices.is_empty():
		for id in Datos.orden_alimanas:
			var d := str(Datos.alimanas[id].get("evoluciona_a", ""))
			if d != "" and Datos.alimanas.has(d):
				_raices[d] = id
	var r := esp
	var tope := 0
	while _raices.has(r) and tope < 8:
		r = _raices[r]
		tope += 1
	return r

static func familia(esp: String) -> Array:
	var l: Array = [raiz(esp)]
	while str(Datos.alimanas.get(l.back(), {}).get("evoluciona_a", "")) != "" and Datos.alimanas.has(str(Datos.alimanas[l.back()]["evoluciona_a"])) and l.size() < 8:
		l.append(str(Datos.alimanas[l.back()]["evoluciona_a"]))
	return l

## La tarea de la familia: {tipo, quien}. Vacío si esa familia no entra en la guía.
static func tarea(esp: String) -> Dictionary:
	return cfg()["tareas"].get(raiz(esp), {})

static func _todo() -> Dictionary:
	if typeof(Partida.datos.get("estudio")) != TYPE_DICTIONARY:
		Partida.datos["estudio"] = {}
	return Partida.datos["estudio"]

static func _de(esp: String) -> Dictionary:
	var t := _todo()
	var r := raiz(esp)
	if typeof(t.get(r)) != TYPE_DICTIONARY:
		t[r] = {}
	return t[r]

static func estudiada(esp: String) -> bool:
	return bool(_todo().get(raiz(esp), {}).get("hecha", false))

## ¿Tiene capturada alguna forma de la familia?
static func capturada(esp: String) -> bool:
	for id in familia(esp):
		if str(Partida.datos["cuaderno"].get(id, "")) == "capturada":
			return true
	return false

## Estado para pintar: "", "vista", "capturada" o "estudiada".
static func estado(esp: String) -> String:
	var e := str(Partida.datos["cuaderno"].get(esp, ""))
	if e != "" and estudiada(esp):
		return "estudiada"
	return e

## Los pasos de la tarea, para la ficha: [[texto, hecho], …].
static func pasos(esp: String) -> Array:
	var t := tarea(esp)
	if t.is_empty():
		return []
	var d: Dictionary = _todo().get(raiz(esp), {})
	var hecha := bool(d.get("hecha", false))
	var n := str(Datos.alimanas[raiz(esp)]["nombre"])
	match str(t.get("tipo", "")):
		"vencer":
			return [["Vencerla: es de las que no se capturan", hecha]]
		"dia_noche":
			return [["Capturarla", capturada(esp)], ["Verla de día", hecha or bool(d.get("dia", false))], ["Verla de noche", hecha or bool(d.get("noche", false))]]
		"combates":
			var g: int = mini(int(d.get("gana", 0)), int(cfg()["combates"]))
			return [["Capturarla", capturada(esp)], ["Ganar %d combates con ella (%d de %d)" % [int(cfg()["combates"]), int(cfg()["combates"]) if hecha else g, int(cfg()["combates"])], hecha or g >= int(cfg()["combates"])]]
		"ensenar":
			return [["Capturarla", capturada(esp)], ["Enseñársela a %s" % str(cfg()["expertos"].get(str(t.get("quien", "")), "quien sabe de ella")), hecha or bool(d.get("ens", false))]]
		"dra":
			return [["Capturarla", capturada(esp)], ["Llevársela a la Dra. Blanco, al laboratorio de Badajoz", hecha or bool(d.get("ens", false))]]
	return []

## Mira si la familia ya lo tiene todo; si sí, la apunta como estudiada y deja el aviso para decirlo.
static func comprobar(esp: String) -> void:
	if tarea(esp).is_empty() or estudiada(esp) or not Partida.tiene_cuaderno():
		return
	for p in pasos(esp):
		if not bool(p[1]):
			return
	_de(esp)["hecha"] = true
	if typeof(Partida.datos.get("estudio_avisos")) != TYPE_ARRAY:
		Partida.datos["estudio_avisos"] = []
	Partida.datos["estudio_avisos"].append(raiz(esp))
	print("ESTUDIO estudiada ", raiz(esp))

## Cuentas del Cuaderno: {vistas, capturadas, estudiadas, total, de} («de» = formas que entran en la guía).
static func cuenta() -> Dictionary:
	var c := {"vistas": 0, "capturadas": 0, "estudiadas": 0, "total": Datos.orden_alimanas.size(), "de": 0}
	for id in Datos.orden_alimanas:
		var e := str(Partida.datos["cuaderno"].get(id, ""))
		if e != "":
			c["vistas"] += 1
		if e == "capturada":
			c["capturadas"] += 1
		if not tarea(id).is_empty():
			c["de"] += 1
			if estudiada(id):
				c["estudiadas"] += 1
	return c

static func porcentaje() -> float:
	var c := cuenta()
	return 100.0 * float(c["estudiadas"]) / maxf(1.0, float(c["de"]))

# ---------------------------------------------------------------- lo que va pasando

## Al verla en un combate (Partida.marcar_vista): de día o de noche.
static func al_ver(esp: String) -> void:
	if not Partida.tiene_cuaderno() or str(tarea(esp).get("tipo", "")) != "dia_noche" or estudiada(esp):
		return
	_de(esp)["noche" if Datos.es_de_noche() else "dia"] = true
	comprobar(esp)

## Al acabar un combate (principal.combatir): la mía que estaba en pie suma una victoria; la que no se captura, vencida.
static func tras_combate(c, res: String) -> void:
	if not Partida.tiene_cuaderno() or res != "victoria":
		return
	var mia: Dictionary = c.mia()
	if not mia.is_empty() and str(tarea(str(mia["especie"])).get("tipo", "")) == "combates" and not estudiada(str(mia["especie"])):
		var d := _de(str(mia["especie"]))
		d["gana"] = int(d.get("gana", 0)) + 1
		comprobar(str(mia["especie"]))
	var esp := str(c.rival.get("especie", ""))
	if not c.salvaje and esp != "" and str(tarea(esp).get("tipo", "")) == "vencer" and not estudiada(esp):
		_de(esp)["hecha"] = true
		if typeof(Partida.datos.get("estudio_avisos")) != TYPE_ARRAY:
			Partida.datos["estudio_avisos"] = []
		Partida.datos["estudio_avisos"].append(raiz(esp))

## Las del equipo que tienen pendiente enseñarse a «quien» ("dra" = la Dra. Blanco).
static func para(quien: String) -> Array:
	var r: Array = []
	if not Partida.tiene_cuaderno():
		return r
	for ind in Partida.datos["equipo"]:
		var esp := str(ind["especie"])
		var t := tarea(esp)
		var toca := (quien == "dra" and str(t.get("tipo", "")) == "dra") or (str(t.get("tipo", "")) == "ensenar" and str(t.get("quien", "")) == quien)
		if toca and not estudiada(esp) and not bool(_todo().get(raiz(esp), {}).get("ens", false)) and not r.has(esp):
			r.append(esp)
	return r

## Al hablar con cualquiera (mundo._guion): si es quien sabe de alguna de las que llevas, la mira antes de decir lo suyo.
static func al_hablar(M, o: Dictionary) -> void:
	var id := str(o.get("id", ""))
	if id == "" or not cfg()["frases_experto"].has(id):
		return
	for esp in para(id):
		await M.principal.decir(str(cfg()["frases_experto"][id]).replace("{n}", str(Datos.alimanas[esp]["nombre"])))
		_de(esp)["ens"] = true
		comprobar(esp)
	await avisar(M.principal)

## Dice lo que se ha estudiado desde la última vez (después de un combate o de una charla). Aquí va el enganche de la
## reputación: +2 por especie estudiada (el encargo siguiente trae codigo/reputacion.gd).
static func avisar(P) -> void:
	var l = Partida.datos.get("estudio_avisos", [])
	if typeof(l) != TYPE_ARRAY or (l as Array).is_empty():
		return
	Partida.datos["estudio_avisos"] = []
	for r in l:
		reputacion(2, "Especie estudiada")
		await P.decir("¡%s, estudiada! Queda apuntado en el Cuaderno de campo, con su ficha entera." % str(Datos.alimanas[str(r)]["nombre"]))
	Partida.guardar_solo()

static func reputacion(cambio: int, motivo: String) -> void:
	if ResourceLoader.exists("res://codigo/reputacion.gd"):
		load("res://codigo/reputacion.gd").reputacion(cambio, motivo)

# ---------------------------------------------------------------- la Dra. Blanco del laboratorio

const PREMIOS := {
	25: ["Dra. Blanco: Una cuarta parte de la guía, estudiada de verdad. | Toma: unos prismáticos buenos. Con ellos verás hasta dónde mira cada entrenador del camino.", "prismaticos_buenos"],
	50: ["Dra. Blanco: ¡La mitad! Esto ya es trabajo de campo serio. | Te dejo mi cámara de fotos. Sirve para las alimañas… y para las plantas que no se tocan.", "camara"],
	75: ["Dra. Blanco: Tres cuartas partes. Pocos llegan aquí. | Toma cinco redes finas. Y una cosa que he oído: dicen que en Extremadura hay guardianes, uno en cada rincón grande, y que solo se dejan ver por quien cuida el campo.", "premio_guia_75"],
	100: ["Dra. Blanco: La guía entera de la región. No falta ni una. | Desde hoy eres Gran Naturalista. Que se sepa allá donde combatas.", "gran_naturalista"],
}

static func guion_dra(M, o: Dictionary) -> void:
	var P = M.principal
	if not Partida.tiene_cuaderno():
		await P.decir("Dra. Blanco: Cuando tengas tu Cuaderno de campo, ven a verme: te iré diciendo qué estudiar de cada alimaña.")
		return
	var algo := false
	for esp in para("dra"):
		await P.decir("Dra. Blanco: A ver ese %s… Peso, medidas, y una foto de la huella. | Listo: ya puedes llevártelo. Gracias por traérmelo." % str(Datos.alimanas[esp]["nombre"]))
		_de(esp)["ens"] = true
		comprobar(esp)
		algo = true
	await avisar(P)
	var pc := porcentaje()
	for umbral in cfg()["premios"]:
		var pr: Array = PREMIOS[int(umbral)]
		if pc + 0.001 >= float(umbral) and not Partida.bandera(str(pr[1])):
			await P.decir(str(pr[0]))
			Partida.poner_bandera(str(pr[1]))
			if int(umbral) == 75:
				Partida.sumar("red_fina", 5)
			print("ESTUDIO premio ", int(umbral))
			algo = true
	if not algo:
		var c := cuenta()
		var sig := 0
		for umbral in cfg()["premios"]:
			if sig == 0 and pc + 0.001 < float(umbral):
				sig = int(umbral)
		await P.decir("Dra. Blanco: Llevas %d estudiadas de %d. | Capturar no basta: cada alimaña tiene su tarea. Mírala en su ficha del Cuaderno.%s" % [int(c["estudiadas"]), int(c["de"]), (" | Cuando llegues al %d %%, pásate por aquí: tengo algo para ti." % sig) if sig > 0 else ""])
	Partida.guardar_solo()

## El título que sale junto al nombre en las salas de combate.
static func titulo() -> String:
	if Partida.bandera("gran_naturalista"):
		return "Gran Naturalista"
	return "Botánica de la Encina" if Partida.bandera("botanica_encina") else ""  # el título del 75 % del herbario

## Ficha ampliada (solo estudiadas): [[rótulo, texto], …]. Lo que no se sabe no sale.
static func ficha(esp: String) -> Array:
	var f: Dictionary = Datos.alimanas[esp]
	var x: Dictionary = cfg()["fichas"].get(esp, {})
	var crece := ""
	var fam := familia(esp)
	if fam.size() == 1:
		crece = "No cambia de forma."
	else:
		var partes: Array = []
		for i in fam.size():
			var fi: Dictionary = Datos.alimanas[fam[i]]
			partes.append(str(fi["nombre"]) + ((" (hasta el nivel %d)" % int(fi["nivel_evolucion"])) if i < fam.size() - 1 else ""))
		crece = " → ".join(partes)
	var r: Array = []
	for par in [["Dónde vive", str(f.get("habitat", ""))], ["Qué come", str(x.get("come", ""))], ["Para qué sirve en el campo", str(x.get("sirve", ""))], ["Cómo crece", crece]]:
		if str(par[1]) != "":
			r.append(par)
	return r
