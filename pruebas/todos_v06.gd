extends Node
## La versión de todos v0.6: entra en TODOS sus mapas, sin avisos de cosas que faltan; ningún mapa nuevo de la beta se
## ha colado; y las partidas de la v0.5 (--guardado=…) abren donde estaban y con todo lo suyo.
var P
var fallos := 0
func ok(c: bool, t: String) -> void:
	print("OK   " if c else "FALLO ", t)
	if not c: fallos += 1
func cuadros(n: int = 4) -> void:
	for i in n: await get_tree().process_frame
func _ready() -> void:
	P = get_tree().current_scene
	_correr()
func _correr() -> void:
	var antes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(str(Partida.args["guardado"])))
	await cuadros(8)
	for i in 60:
		if P.mundo.visible and P.pila.is_empty(): break
		if not P.pila.is_empty(): P.pulsar("aceptar")
		await cuadros(3)
	ok(P.mundo.visible, "entra en el juego")
	ok(Partida.datos["mapa"] == antes["mapa"] and int(Partida.datos["x"]) == int(antes["x"]) and int(Partida.datos["y"]) == int(antes["y"]), "amanece donde estaba: %s %d,%d (antes %s %d,%d)" % [Partida.datos["mapa"], Partida.datos["x"], Partida.datos["y"], antes["mapa"], antes["x"], antes["y"]])
	var dif := []
	for k in antes:
		if not Partida.datos.has(k): dif.append(k)
		elif typeof(antes[k]) == TYPE_DICTIONARY:
			for j in antes[k]:
				if not Partida.datos[k].has(j) and k != "objetos": dif.append("%s.%s" % [k, j])
				elif k == "objetos" and int(Partida.datos[k].get(j, 0)) < int(antes[k][j]): dif.append("%s.%s" % [k, j])
		elif typeof(antes[k]) == TYPE_ARRAY and antes[k].size() != Partida.datos[k].size(): dif.append(k)
	ok(dif.is_empty(), "no se pierde nada: %s" % str(dif))
	for i in antes["equipo"].size():
		var a: Dictionary = antes["equipo"][i]
		var b: Dictionary = Partida.datos["equipo"][i]
		ok(str(a.get("especie")) == str(b.get("especie")) and int(a.get("nivel", 0)) == int(b.get("nivel", 0)), "sigue %s nivel %s" % [a.get("especie"), a.get("nivel")])
	ok(not Partida.bandera("badajoz_a11"), "Badajoz queda pendiente de mudar para cuando llegue el nuevo")
	P.mundo.bloqueado = true
	var n := 0
	for f in DirAccess.get_files_at("res://datos/mapas"):
		var id := f.get_basename()
		var m: Dictionary = Datos.mapa(id)
		P.mundo.cargar_mapa(id, 4, 4, "abajo")
		await cuadros(2)
		ok(P.mundo.mapa_id == id, "carga %s" % id)
		n += 1
	ok(n == 67, "hay 67 mapas (%d)" % n)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
