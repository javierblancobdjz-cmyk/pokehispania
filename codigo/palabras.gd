extends RefCounted
## El cuaderno de palabras (15-12, Tajo arriba): diez palabras de aquí que enseñan los vecinos. Cada una se apunta al
## hablar con quien la enseña (en su COSA del mapa: «palabra: <id>»; con «palabra_si: <bandera>» no se apunta hasta que
## esa marca esté puesta). Con las diez, Herminia da el título (datos/palabras.json).
## Se guardan en la partida como marcas «palabra_<id>»; el título, como «titulo_palabras».

static var _datos: Dictionary = {}

static func datos() -> Dictionary:
	if _datos.is_empty():
		_datos = Datos.leer_json("palabras.json")
	return _datos

static func lista() -> Array:
	return datos().get("palabras", [])

static func titulo() -> String:
	return str(datos().get("titulo", ""))

static func de(id: String) -> Dictionary:
	for p in lista():
		if str(p["id"]) == id:
			return p
	return {}

static func sabida(id: String) -> bool:
	return Partida.bandera("palabra_" + id)

static func cuantas() -> int:
	var n := 0
	for p in lista():
		if sabida(str(p["id"])):
			n += 1
	return n

static func todas() -> bool:
	return cuantas() >= lista().size()

static func con_titulo() -> bool:
	return Partida.bandera("titulo_palabras")

## Después de hablar con alguien: si enseña una palabra que no se tenía, se apunta. Devuelve true si ha apuntado.
static func al_hablar(M, o: Dictionary) -> bool:
	if str(o.get("id", "")).begins_with("herminia") and await premio(M):
		return true
	var id := str(o.get("palabra", ""))
	if id == "" or de(id).is_empty() or sabida(id):
		return false
	if str(o.get("palabra_si", "")) != "" and not Partida.bandera(str(o["palabra_si"])):
		return false
	var p := de(id)
	var primera := cuantas() == 0
	Partida.poner_bandera("palabra_" + id)
	var n := cuantas()
	print("PALABRA ", id, " (", n, " de ", lista().size(), ")")
	var texto: Array = []
	if primera:
		texto.append("Sacas el cuaderno de palabras, el de apuntar las de aquí.")
	texto.append("Palabra nueva: «%s». Quiere decir: %s. (%d de %d)" % [str(p["palabra"]), str(p["significado"]), n, lista().size()])
	if todas():
		texto.append("¡Ya tienes las diez palabras! Enséñale el cuaderno a Herminia, la guía de Monfragüe.")
	await M.principal.decir(texto)
	Partida.guardar_solo()
	return true

## Las páginas del cuaderno, para el menú.
static func paginas() -> Array:
	var r: Array = []
	var cab := "Cuaderno de palabras: %d de %d." % [cuantas(), lista().size()]
	if con_titulo():
		cab += " Título: «%s»." % titulo()
	r.append(cab)
	for p in lista():
		if sabida(str(p["id"])):
			r.append("%s: %s." % [str(p["palabra"]).capitalize(), str(p["significado"])])
	if cuantas() < lista().size():
		r.append("Faltan %d. Se apuntan hablando con la gente, de Alcántara a Monfragüe." % (lista().size() - cuantas()))
	return r

## Herminia mira el cuaderno: con las diez da el título, una sola vez. Devuelve true si lo ha dado.
static func premio(M) -> bool:
	if not todas() or con_titulo():
		return false
	Partida.poner_bandera("titulo_palabras")
	print("PALABRA titulo")
	await M.principal.decir(["Herminia: A ver ese cuaderno... Cucha, chacho, jopo... ¡Las diez!", "Herminia: Pues ya está: ya hablas como uno de aquí.", "Recibes el título «%s»." % titulo()])
	Partida.guardar_solo()
	return true
