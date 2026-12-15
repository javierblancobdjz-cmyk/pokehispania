extends RefCounted
## El Viejo del Risco, difícil de encontrar (D-POKEHISPANIA-LINCE-DIFICIL, 15-12-2026, decisión de Javier del 14-12).
##
## 1. La Dra. Blanco, en el arroyo, presta una segunda cámara trampa cuando ya se ha ganado al barquero (camara_lince).
## 2. En la sierra hay tres pasos con dos señales cada uno (cosas con «guion: lince_senal» y «paso: zorro|jabali|lince»).
##    Al mirar una señal con la cámara encima se puede atar allí: se duerme y sale la foto de quien pasa. Solo en el paso
##    del lince la foto es la del Viejo (pista_lince); en los otros, la Dra. Blanco explica en qué señal se falló.
##    La foto y la explicación de cada paso están en el mapa, en la cosa «lince_paso_<cuál>» («foto» y «explica»).
## 3. Con la pista, el Viejo sale como encuentro de la hierba del claro de los conejos (zona «claro_conejos»), solo al
##    amanecer o al atardecer, solo con «combates» combates ganados en la sierra desde la foto, y una de cada «uno_de»
##    veces que salta algo en esa hierba (datos/config.json, «lince»). Su combate es la cosa «viejo_risco» del mapa,
##    que lleva «aparece: encuentro» (no se ve), «red_inutil: si» (la red se gasta y nunca agarra) y «huye_turnos».
## 4. Si se va, o si se pierde, la cuenta de combates vuelve a empezar. Al ganarle no vuelve (vencido_viejo_risco).

const ZONA := "claro_conejos"
const MAPA := "sierra_san_pedro"

static func num(clave: String, defecto: int) -> int:
	var c = Datos.cfg("lince", {})
	return int(c.get(clave, defecto)) if c is Dictionary else defecto

static func combates() -> int:
	return int(Partida.datos.get("lince_combates", 0))

static func buscando() -> bool:
	return Partida.bandera("pista_lince") and not Partida.bandera("vencido_viejo_risco")

## Cada combate ganado (o captura) en la sierra, con la pista ya encontrada, cuenta.
static func tras_combate(M, res: String) -> void:
	if M != null and str(M.mapa_id) == MAPA and buscando() and (res == "victoria" or res == "captura"):
		Partida.datos["lince_combates"] = combates() + 1

static func _cosa(M, id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}

static func guion(M, o: Dictionary) -> void:
	if str(o.get("guion", "")) == "lince_dra":
		await _dra(M, o)
	else:
		await _senal(M, o)

static func _dra(M, o: Dictionary) -> void:
	var P = M.principal
	if Partida.bandera("vencido_viejo_risco"):
		await P.decir(M._trozos(o.get("texto_final", "...")))
	elif Partida.bandera("pista_lince"):
		var t: Array = M._trozos(o.get("texto_pista", "...")).duplicate()
		var hacen: int = num("combates", 30)
		t.append("Combates ganados en la sierra desde la foto: %d de %d." % [min(combates(), hacen), hacen])
		await P.decir(t)
	elif Partida.bandera("camara_lince"):
		await P.decir(M._trozos(o.get("texto_busca", "...")))
	else:
		await P.decir(M._trozos(o.get("texto", "...")))
		Partida.poner_bandera("camara_lince")
		await P.decir("Recibes la segunda cámara trampa.")
		Partida.guardar_solo()

static func _senal(M, o: Dictionary) -> void:
	var P = M.principal
	await P.decir(M._trozos(o.get("texto", "...")))
	if not Partida.bandera("camara_lince") or Partida.bandera("pista_lince"):
		return
	var k: int = await P.elegir("¿Atas aquí la cámara, mirando a este paso?", ["Sí", "No"], true, 1)
	if k != 0:
		return
	var cual := str(o.get("paso", ""))
	var p: Dictionary = _cosa(M, "lince_paso_" + cual)
	await P.decir("Atas la cámara a un tronco, a la altura de la rodilla, y te vas a dormir.")
	await M.fundido("Al día siguiente")
	await P.decir(M._trozos(p.get("foto", "...")))
	if cual == "lince":
		Partida.poner_bandera("pista_lince")
		Partida.datos["lince_combates"] = 0
	print("LINCE foto del paso ", cual)
	await P.decir(M._trozos(p.get("explica", "...")))
	Partida.guardar_solo()

## Al saltar un encuentro en la hierba: ¿es el Viejo? Si sale, se combate aquí y devuelve true.
static func al_encuentro(M, zona: String) -> bool:
	if zona != ZONA or not buscando() or not Datos.es_crepusculo() or combates() < num("combates", 30):
		return false
	if not load("res://codigo/guardianes.gd").deja_salir("viejo_risco"):
		return false  # desde el 15-12 (GUARDIANES) pide además reputación 65
	if Partida.primera_en_pie() < 0 or Partida.rng.randi() % max(1, num("uno_de", 50)) != 0:
		return false
	var o: Dictionary = _cosa(M, "viejo_risco")
	if o.is_empty():
		return false
	print("LINCE sale el Viejo del Risco")
	await M._guion_combate(o)
	if not Partida.bandera("vencido_viejo_risco"):
		Partida.datos["lince_combates"] = 0  # se fue o te ganó: la sierra tiene que volver a acostumbrarse a ti
		Partida.guardar_solo()
	return true
