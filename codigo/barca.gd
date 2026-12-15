extends RefCounted
## La barca del tío Lucio (15-12, Tajo arriba, pieza 8): un atajo por el río entre los embarcaderos de datos/barca.json.
## En los mapas, quien lleva «barca: <embarcadero>» (el tío Lucio en los Riberos; la barca amarrada en Garrovillas y en el
## Salto del Gitano) pregunta adónde ir, después de lo suyo, cuando ya se ha cumplido «El correo de Herminia».

static func datos() -> Dictionary:
	var f := FileAccess.open("res://datos/barca.json", FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	return d if d is Dictionary else {}

static func abierta() -> bool:
	return Partida.bandera(str(datos().get("bandera", "")))

## Los otros embarcaderos: [[id, nombre], …].
static func destinos(desde: String) -> Array:
	var r: Array = []
	var e: Dictionary = datos().get("embarcaderos", {})
	for id in e:
		if str(id) != desde:
			r.append([str(id), str(e[id].get("nombre", id))])
	return r

static func al_hablar(M, o: Dictionary) -> void:
	var aqui := str(o.get("barca", ""))
	if aqui == "" or not abierta():
		return
	var P = M.principal
	var d: Array = destinos(aqui)
	var ops: Array = []
	for x in d:
		ops.append(x[1])
	ops.append("Me quedo aquí")
	var k: int = await P.elegir("La barca del tío Lucio. ¿Adónde, por el río?", ops, true, ops.size() - 1)
	if k < 0 or k >= d.size():
		return
	var e: Dictionary = datos()["embarcaderos"][d[k][0]]
	print("BARCA ", aqui, " -> ", d[k][0])
	await P.decir("Subes a la barca. El Tajo os lleva despacio, entre riberos.")
	M.cargar_mapa(str(e["mapa"]), int(e["x"]), int(e["y"]), str(e.get("dir", "abajo")))
	Partida.guardar_solo()
	await P.decir("Bajas en %s." % str(e.get("nombre", "")))
