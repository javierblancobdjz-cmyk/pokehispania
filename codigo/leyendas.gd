extends RefCounted
## Leyendas del cuaderno de campo (ideas de Pilar, 15-12): datos/leyendas.json. Cada leyenda se consigue al ponerse su
## bandera; el cuaderno las enseña en la fila «Leyendas» y el mapa avisa una vez («Nueva leyenda en el cuaderno»).

static func todas() -> Array:
	return Datos.leyendas

static func conseguida(l: Dictionary) -> bool:
	return Partida.bandera(str(l.get("bandera", "")))

static func cuantas() -> int:
	var n := 0
	for l in todas():
		if conseguida(l):
			n += 1
	return n

## La primera leyenda conseguida de la que todavía no se ha avisado ("" si no hay). La deja apuntada como avisada
## (bandera «leyenda_avisada_<id>», que va con la partida).
static func sin_avisar() -> String:
	for l in todas():
		var marca := "leyenda_avisada_" + str(l.get("id", ""))
		if conseguida(l) and not Partida.bandera(marca):
			Partida.poner_bandera(marca)
			return str(l.get("id", ""))
	return ""
