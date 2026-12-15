extends RefCounted
## El herbario de la Profesora Encina y su jardín (15-12, solo beta; D-POKEHISPANIA-GUIA-HERBARIO). Las plantas no
## combaten: se APUNTAN al mirarlas (la casilla o la cosa) o al coger las que se cogen. Datos en datos/herbario.json.
## Una planta apuntada pone la bandera planta_<id> (así el jardín enseña su dibujo); su foto, planta_<id>_foto.

const Estudio = preload("res://codigo/estudio.gd")

static var _cfg: Dictionary = {}

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://datos/herbario.json"))
	return _cfg

static func plantas() -> Array:
	return cfg()["plantas"]

static func planta(id: String) -> Dictionary:
	for p in plantas():
		if str(p["id"]) == id:
			return p
	return {}

static func apuntada(id: String) -> bool:
	return Partida.bandera("planta_" + id)

static func en_foto(id: String) -> bool:
	return Partida.bandera("planta_" + id + "_foto")

## Lo que dice la chapa de la planta en el Cuaderno.
static func etiqueta(p: Dictionary) -> String:
	if not apuntada(str(p["id"])):
		return "SIN VER"
	match str(p["etiqueta"]):
		"coge":
			return "SE COGE"
		"protegida":
			return "PROTEGIDA · FOTO"
		"venenosa":
			return "VENENOSA · SOLO MIRAR"
	return "APUNTADA"

static func cuenta() -> Dictionary:
	var c := {"apuntadas": 0, "fotos": 0, "total": plantas().size()}
	for p in plantas():
		if apuntada(str(p["id"])):
			c["apuntadas"] += 1
		if en_foto(str(p["id"])):
			c["fotos"] += 1
	return c

static func porcentaje() -> float:
	var c := cuenta()
	return 100.0 * float(c["apuntadas"]) / maxf(1.0, float(c["total"]))

## Apunta la planta. Devuelve true si es nueva. Enganche de la reputación: +2 por planta nueva.
static func apuntar(id: String) -> bool:
	if planta(id).is_empty() or apuntada(id) or not Partida.tiene_cuaderno():
		return false
	Partida.poner_bandera("planta_" + id)
	Estudio.reputacion(2, "Planta nueva apuntada")
	print("HERBARIO apuntada ", id)
	return true

## Al coger un objeto (Partida.sumar): las que se cogen se apuntan solas.
static func al_coger(objeto: String) -> void:
	for p in plantas():
		if (p["objetos"] as Array).has(objeto):
			apuntar(str(p["id"]))

## Después de mirar una casilla (mundo.interactuar): si es una planta del herbario, se apunta y se dice.
static func al_mirar(M, x: int, y: int) -> void:
	var sp := str(M.casilla(x, y).get("sprite", ""))
	for p in plantas():
		if (p["casillas"] as Array).has(sp) and apuntar(str(p["id"])):
			await M.principal.decir("Apuntas en el herbario: %s." % str(p["nombre"]))
			Partida.guardar_solo()

## Una planta puesta en el mapa como cosa («guion: planta», «planta: orquidea»): la protegida y la venenosa.
static func guion_planta(M, o: Dictionary) -> void:
	var P = M.principal
	var p := planta(str(o.get("planta", "")))
	if p.is_empty():
		return
	var id := str(p["id"])
	await P.decir("%s. %s" % [str(p["nombre"]), str(p["texto"])])
	if apuntar(id):
		await P.decir("Apuntas en el herbario: %s." % str(p["nombre"]))
	if str(p["etiqueta"]) != "protegida":
		Partida.guardar_solo()
		return
	var ops: Array = []
	# Con la misión «La orquídea» en marcha, la Profesora presta la cámara para esa foto.
	if (Partida.bandera("camara") or Partida.bandera("campo_orquidea_dada")) and not en_foto(id):
		ops.append("Hacerle una foto")
	ops.append("Arrancarla")
	ops.append("Dejarla estar")
	var k: int = await P.elegir("¿Qué haces?", ops, true, ops.size() - 1)
	if k >= 0 and ops[k] == "Hacerle una foto":
		Partida.poner_bandera("planta_" + id + "_foto")
		Estudio.reputacion(5, "Planta protegida fotografiada")
		print("HERBARIO foto ", id)
		await P.decir("Te agachas, enfocas y… clic. La foto va al herbario. La orquídea ni se ha enterado.")
	elif k >= 0 and ops[k] == "Arrancarla":
		# No se arranca: aparece la Profesora Encina y lo explica sin regañar. Enganche de la reputación: −20.
		Estudio.reputacion(-20, "Has querido arrancar una planta protegida")
		print("HERBARIO arrancar ", id)
		await P.decir(["Alargas la mano… y alguien carraspea detrás.", "Profesora Encina: Espera, espera. Esa no. | Es de las protegidas: quedan pocas y, arrancada, se muere en dos días. | Mírala cuanto quieras y, si tienes cámara, hazle una foto. Así te la llevas sin llevártela.", "La orquídea se queda en su sitio."])
		await load("res://codigo/campo.gd").al_arrancar(P)  # la tarea de las bellotas, que devuelve +10
	Partida.guardar_solo()

# ---------------------------------------------------------------- el jardín

const PREMIOS := {
	25: ["Profesora Encina: Ya llevas una cuarta parte del herbario. | Toma: cinco bellotas, de mis encinas.", "premio_herbario_25"],
	50: ["Profesora Encina: ¡Medio herbario! | Te he puesto ahí una maceta de poleo. Coge una mata cada día: vuelve a brotar.", "maceta_poleo"],
	75: ["Profesora Encina: Tres cuartas partes. Esto ya es saber de plantas. | Desde hoy eres «Botánica de la Encina». O Botánico, como prefieras: el título es el mismo.", "botanica_encina"],
	100: ["Profesora Encina: El herbario entero. No pensé que lo vería tan pronto. | Toma la llave del invernadero. Ahí guardo las raras: se miran, nada más.", "llave_invernadero"],
}

static func guion_jardin(M, _o: Dictionary) -> void:
	var P = M.principal
	if not Partida.bandera("jardin_presentado"):
		Partida.poner_bandera("jardin_presentado")
		await P.decir("Profesora Encina: Cada planta que apuntas tiene aquí su sitio. Nada se arranca del campo: esto son sus fichas. | Mira una encina, una jara, un cerezo… y verás cómo se llena un hueco.")
	var algo := false
	var pc := porcentaje()
	for umbral in cfg()["premios"]:
		var pr: Array = PREMIOS[int(umbral)]
		if pc + 0.001 >= float(umbral) and not Partida.bandera(str(pr[1])):
			await P.decir(str(pr[0]))
			Partida.poner_bandera(str(pr[1]))
			if int(umbral) == 25:
				Partida.sumar("bellota", 5)
			print("HERBARIO premio ", int(umbral))
			algo = true
	if not algo:
		var c := cuenta()
		await P.decir("Profesora Encina: Llevas %d plantas apuntadas de %d%s. | Las protegidas, solo en foto. Y lo que es venenoso, ni tocarlo." % [int(c["apuntadas"]), int(c["total"]), (", y %d en foto" % int(c["fotos"])) if int(c["fotos"]) > 0 else ""])
	Partida.guardar_solo()

## La maceta de poleo del jardín (premio del 50 %): una mata al día (día del calendario).
static func guion_maceta(M, _o: Dictionary) -> void:
	var hoy := Time.get_date_string_from_system()
	if str(Partida.datos.get("maceta_dia", "")) == hoy:
		await M.principal.decir("La maceta de poleo. Hoy ya has cogido tu mata: mañana habrá brotado otra.")
		return
	Partida.datos["maceta_dia"] = hoy
	Partida.sumar("poleo", 1)
	await M.principal.decir("Cortas una mata de poleo de la maceta. Huele a ribera. | Mañana habrá brotado otra.")
	Partida.guardar_solo()
