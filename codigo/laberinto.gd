extends RefCounted
## Laberintos de salas (16-12, «Mejorar el laberinto de las jaras»; solo beta). Lo que pasa al cambiar de sala dentro de
## un laberinto de region.json («laberintos»), si trae «entrada»:
##  - Senda equivocada: te devuelve a la entrada y sale una frase de «perdido» (por turno). Como es un texto, al
##    cerrarlo con la flecha apretada no se echa a andar solo (_esperar_soltar): ya no te sacan las jaras de golpe.
##    Tras «pista.vueltas» vueltas seguidas se añade la pista (la botánica está en la sala de la entrada).
##  - Senda buena (de una sala a la siguiente de «camino»): suena el cencerro, más fuerte cuanto más cerca del fondo,
##    mientras no esté la bandera «cencerro.si_no_bandera».
##  - Al llegar al fondo sin ninguna vuelta desde que se entró: «sin_perderse» (texto y premio una sola vez).
## Cuenta de vueltas del intento: Partida.datos["lab_vueltas"] (se pone a 0 al entrar desde fuera).

static func _de(mapa: String) -> Dictionary:
	for l in Datos.region.get("laberintos", []):
		if l.has("entrada") and (mapa in l.get("salas", []) or mapa in l.get("fondo", [])):
			return l
	return {}

## Llamar justo después de cargar el mapa nuevo por una salida: «de» = mapa de donde se viene, «s» = la salida.
static func al_cambiar(mundo, de: String, s: Dictionary) -> void:
	var a := str(s["a"])
	var l := _de(a)
	if l.is_empty():
		return
	var e: Dictionary = l["entrada"]
	var de_dentro: bool = de in l.get("salas", [])
	var a_la_entrada: bool = a == str(e["mapa"]) and int(s["ax"]) == int(e["x"]) and int(s["ay"]) == int(e["y"])
	if a_la_entrada and not de_dentro:
		Partida.datos["lab_vueltas"] = 0  # se entra desde fuera: intento nuevo
		return
	if a_la_entrada and de_dentro:
		var v := int(Partida.datos.get("lab_vueltas", 0)) + 1
		Partida.datos["lab_vueltas"] = v
		var frases: Array = l.get("perdido", [])
		var texto: Array = Misiones.paginas(str(frases[(v - 1) % frases.size()])) if not frases.is_empty() else []
		var p: Dictionary = l.get("pista", {})
		if not p.is_empty() and v >= int(p.get("vueltas", 3)) and (v - int(p.get("vueltas", 3))) % 3 == 0:
			texto += Misiones.paginas(str(p.get("texto", "")))  # a la 3.ª vuelta, y otra vez cada 3 más
		if not texto.is_empty():
			mundo.bloqueado = true
			await mundo.principal.decir(texto)
			mundo.bloqueado = false
		return
	var cam: Array = l.get("camino", [])
	var i_de := cam.find(de)
	var i_a := cam.find(a)
	if i_de < 0 or i_a != i_de + 1:
		return
	var c: Dictionary = l.get("cencerro", {})
	var ef: Array = c.get("efectos", [])
	if not ef.is_empty() and not Partida.bandera(str(c.get("si_no_bandera", ""))):
		Sonido.efecto(str(ef[clampi(int(round(float(i_a - 1) / maxf(1.0, cam.size() - 2) * (ef.size() - 1))), 0, ef.size() - 1)]))
	var sp: Dictionary = l.get("sin_perderse", {})
	if a in l.get("fondo", []) and not sp.is_empty() and int(Partida.datos.get("lab_vueltas", 0)) == 0 and not Partida.bandera(str(sp["bandera"])):
		Partida.poner_bandera(str(sp["bandera"]))
		for trozo in str(sp.get("premio", "")).split("|", false):
			var pz := trozo.strip_edges().split(":")
			if pz.size() == 2:
				Partida.sumar(pz[0], int(pz[1]))
		mundo.bloqueado = true
		await mundo.principal.decir(Misiones.paginas(str(sp.get("texto", ""))))
		mundo.bloqueado = false
