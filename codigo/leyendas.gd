extends RefCounted
## Leyendas del cuaderno de campo (ideas de Pilar, 15-12): datos/leyendas.json. Cada leyenda se consigue al ponerse su
## bandera; el cuaderno las enseña en la fila «Leyendas» y el mapa avisa una vez («Nueva leyenda en el cuaderno»).
## El aviso no escribe nada en la partida (el laboratorio del creador promete no tocarla).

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

## La primera leyenda recién conseguida de la que todavía no se ha avisado ("" si no hay). Las apunta
## Partida.poner_bandera() en el momento de ganarlas; aquí solo se sacan de la lista: avisar no toca la partida.
static func sin_avisar() -> String:
	if Partida.leyendas_nuevas.is_empty():
		return ""
	return str(Partida.leyendas_nuevas.pop_front())
