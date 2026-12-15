extends RefCounted
## Gente que cambia alimañas (15-12, Tajo arriba): «Yo tengo esta. Si me traes tal, te la cambio».
## En el mapa, quien cambia lleva en su COSA:
##   cambia_pide: gazapin          la especie que quiere
##   cambia_da: galapozo           la que da a cambio
##   cambia_mote: Don Pacho        el mote con el que viene
##   texto_cambio: lo que dice al hacer el cambio
## El cambio se hace una sola vez (marca «cambio_<id>»). La que se recibe llega con el nivel de la que se entrega, con
## su mote, y «criada»: gana experiencia la mitad más deprisa (codigo/alimana.gd, ganar_exp). Se pregunta justo después
## de que diga lo suyo, y solo si se lleva alguna de la especie que pide (en el equipo o en el arca).

const Alimana = preload("res://codigo/alimana.gd")

static func marca(o: Dictionary) -> String:
	return "cambio_" + str(o.get("id", ""))

## Las que se podrían entregar: [[sitio, índice], ...]. Nunca la única que queda en el equipo.
static func candidatas(o: Dictionary) -> Array:
	var r: Array = []
	var pide := str(o.get("cambia_pide", ""))
	for sitio in ["equipo", "caja"]:
		for i in Partida.datos[sitio].size():
			if str(Partida.datos[sitio][i]["especie"]) == pide:
				r.append([sitio, i])
	return r

static func ofrece(o: Dictionary) -> bool:
	return str(o.get("cambia_pide", "")) != "" and Datos.alimanas.has(str(o.get("cambia_da", ""))) and str(o.get("id", "")) != "" and not Partida.bandera(marca(o))

## Después de hablar con alguien: si cambia y se lleva lo que pide, propone el cambio. Devuelve true si se ha hecho.
static func al_hablar(M, o: Dictionary) -> bool:
	if not ofrece(o):
		return false
	var c: Array = candidatas(o)
	if c.is_empty():
		return false
	var P = M.principal
	var da := str(o["cambia_da"])
	var mote := str(o.get("cambia_mote", ""))
	var nombre_da := str(Datos.alimanas[da]["nombre"])
	var suya: String = ("%s, %s" % [mote, nombre_da]) if mote != "" else nombre_da
	var opciones: Array = []
	for s in c:
		var ind: Dictionary = Partida.datos[s[0]][s[1]]
		opciones.append("Dar a %s (nv. %d%s)" % [Alimana.nombre(ind), int(ind["nivel"]), ", en el arca" if s[0] == "caja" else ""])
	opciones.append("Ahora no")
	var k: int = await P.elegir("¿Cambias por %s?" % suya, opciones, true, opciones.size() - 1)
	if k < 0 or k >= c.size():
		return false
	var sitio := str(c[k][0])
	var i := int(c[k][1])
	var vieja: Dictionary = Partida.datos[sitio][i]
	var nueva: Dictionary = Alimana.crear(da, int(vieja["nivel"]))
	nueva["mote"] = mote
	nueva["criada"] = true
	Partida.datos[sitio][i] = nueva
	Partida.datos["cuaderno"][da] = "capturada"
	Partida.poner_bandera(marca(o))
	print("CAMBIO ", str(o["id"]), ": ", str(vieja["especie"]), " por ", da, " nv ", int(nueva["nivel"]))
	var texto: Array = Misiones.paginas(str(o.get("texto_cambio", "Hecho. Cuídala bien.")))
	texto.append("Entregas a %s y recibes a %s (%s, nivel %d). Como ya viene criada, aprende más deprisa." % [Alimana.nombre(vieja), mote if mote != "" else nombre_da, nombre_da, int(nueva["nivel"])])
	await P.decir(texto)
	Partida.guardar_solo()
	return true
