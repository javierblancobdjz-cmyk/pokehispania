extends Node
## Prueba SIN CABEZUDOS (16-12; D-POKEHISPANIA-QUITAR-CABEZUDOS, decisión de Javier: «elimínalo por completo del juego»).
## Ningún fichero de datos/ ni de arte/ (mapas, misiones, textos, dibujos) nombra cabezudos, cabezudas ni cabezones,
## y no existe la Casa del cabezudo (v6_c50).
## Uso: godot --headless --path . -- --prueba=res://pruebas/sin_cabezudos.gd

var fallos := 0
var hallados: Array = []

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	_correr.call_deferred()

func _mirar(carpeta: String) -> void:
	var d := DirAccess.open(carpeta)
	if d == null:
		return
	for sub in d.get_directories():
		_mirar(carpeta.path_join(sub))
	for f in d.get_files():
		if not (f.ends_with(".json") or f.ends_with(".txt")):
			continue
		var ruta := carpeta.path_join(f)
		var texto := FileAccess.get_file_as_string(ruta).to_lower()
		if f.to_lower().contains("cabezud") or texto.contains("cabezud") or texto.contains("cabezón") or texto.contains("cabezones"):
			hallados.append(ruta)

func _correr() -> void:
	_mirar("res://datos")
	_mirar("res://arte")
	ok(hallados.is_empty(), "ningún mapa, texto ni dibujo nombra cabezudos o cabezones (salen en: %s)" % str(hallados))
	ok(not FileAccess.file_exists("res://datos/mapas/v6_c50.json"), "no existe la Casa del cabezudo (v6_c50)")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
