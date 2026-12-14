extends Node
## Comprueba los arreglos pedidos por el verificador: guardado ilegible, guardado en casilla no pisable y tabla con punto y coma.
## Uso: godot --headless --path . -- --prueba=res://pruebas/arreglos.gd --guardado=<fichero> --caso=truncado|encerrado|tabla

func _ready() -> void:
	_correr.call_deferred()

func _correr() -> void:
	var P = get_parent()
	for i in 5:
		await get_tree().process_frame
	var caso := str(Partida.args.get("caso", ""))
	if caso == "tabla":
		print("%s  con punto y coma se leen %d alimañas y %d ataques" % ["OK    " if Datos.alimanas.size() >= 17 else "FALLO ", Datos.alimanas.size(), Datos.ataques.size()])
		get_tree().quit()
		return
	P.pulsar("aceptar")  # Continuar
	var textos: Array = []
	for i in 40:
		await get_tree().process_frame
		var t = P.pila.back() if not P.pila.is_empty() else null
		if t == null:
			break
		if t.get("paginas") != null:
			textos.append(str(t.paginas[t.i]))
		P.pulsar("aceptar")
	var M = P.mundo
	if caso == "truncado":
		var apartado := false
		for f in DirAccess.get_files_at(Partida.ruta_guardado.get_base_dir()):
			if f.begins_with(Partida.ruta_guardado.get_file() + ".ilegible-"):
				apartado = true
		print("%s  el guardado ilegible se avisa: %s" % ["OK    " if textos.size() > 0 and "no se puede leer" in textos[0] else "FALLO ", str(textos.slice(0, 2))])
		print("%s  y queda apartado en vez de pisado (existe copia .ilegible: %s; el original ya no está: %s)" % ["OK    " if apartado and not FileAccess.file_exists(Partida.ruta_guardado) else "FALLO ", apartado, not FileAccess.file_exists(Partida.ruta_guardado)])
	elif caso == "encerrado":
		# Antes se mandaba siempre a casa; ahora primero se le saca a la casilla pisable más cercana (mundo.desatascar).
		var pisable: bool = not M.casilla(M.jx, M.jy).get("solido", false) and M.objeto_en(M.jx, M.jy) == null
		print("%s  un guardado en casilla no pisable arranca en una casilla pisable (o en casa): %s (%d,%d), equipo %d" % ["OK    " if pisable and Partida.datos["equipo"].size() == 2 else "FALLO ", M.mapa_id, M.jx, M.jy, Partida.datos["equipo"].size()])
	get_tree().quit()
