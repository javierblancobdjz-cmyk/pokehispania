extends Node
## CURVA DE DIFICULTAD (D-POKEHISPANIA-CURVA-DIFICULTAD, Javier 16-12): ningún entrenador, jefe ni alimaña salvaje pasa en más de
## «margen» (2) el nivel con el que se llega a su mapa siguiendo la historia (datos/niveles.json). Lista los que se pasan. Y el
## primer entrenador que te reta (la chica de la Plaza Alta) lleva UNA alimaña, Crotora de nivel 3, y explica el combate.
## Uso: godot --headless --path . -- --prueba=res://pruebas/curva_dificultad.gd --guardado=<copia>
var fallos := 0
func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c: fallos += 1
func _ready() -> void:
	_correr.call_deferred()
func _correr() -> void:
	var t: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://datos/niveles.json"))
	var margen := int(t["margen"])
	var sin_nivel: Array = []
	var pasados: Array = []
	var salvajes: Array = []
	var flojos: Array = []
	var n := 0
	for f in DirAccess.get_files_at("res://datos/mapas"):
		if not f.ends_with(".json"): continue
		var id := f.get_basename()
		var m: Dictionary = Datos.mapa(id)
		var combates: Array = m.get("objetos", []).filter(func(o): return int(o.get("nivel", 0)) > 0 and str(o.get("especie", "")) != "")
		if combates.is_empty() and (m.get("encuentros", {}) as Dictionary).is_empty(): continue
		if not t["mapas"].has(id):
			sin_nivel.append(id)
			continue
		for o in combates:
			var quien := str(o.get("id", ""))
			if (t["aparte"] as Array).has(quien): continue
			var llega := int(t["personas"].get(quien, t["mapas"][id]))
			var alto := int(o["nivel"])
			for e in (o["equipo"] if o.get("equipo") is Array else str(o.get("equipo", "")).split("|", false)):
				alto = maxi(alto, int(str(e).split(":")[1]))
			n += 1
			if alto > llega + margen: pasados.append("%s (%s): %d, se llega con %d" % [quien, id, alto, llega])
			if alto < llega - 2: flojos.append("%s (%s): %d, se llega con %d" % [quien, id, alto, llega])
		for letra in m.get("encuentros", {}):
			for e in Datos.encuentros.get(m["encuentros"][letra], []):
				if int(e["nivel_max"]) > int(t["mapas"][id]) + margen: salvajes.append("%s en %s: %d, se llega con %d" % [e["id"], id, int(e["nivel_max"]), int(t["mapas"][id])])
	ok(sin_nivel.is_empty(), "todos los mapas con combates están en datos/niveles.json %s" % str(sin_nivel))
	ok(n > 50 and pasados.is_empty(), "ningún entrenador ni jefe pasa en más de %d el nivel de su mapa (%d mirados) %s" % [margen, n, str(pasados)])
	ok(salvajes.is_empty(), "ninguna salvaje tampoco %s" % str(salvajes))
	print("AVISO  más de 2 por debajo de la curva (no es fallo): %s" % str(flojos))
	var chica := {}
	for o in Datos.mapa("vegas")["objetos"]:
		if str(o.get("id", "")) == "chica_plaza_alta": chica = o
	ok(str(chica.get("especie", "")) == "crotora" and int(chica.get("nivel", 0)) == 3 and str(chica.get("equipo", "")) == "", "la chica de la Plaza Alta lleva solo una Crotora de nivel 3")
	ok(str(chica.get("texto", "")).contains("Luchar") and str(chica.get("texto", "")).contains("por turnos"), "y explica cómo va el combate")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
