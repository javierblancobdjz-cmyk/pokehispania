extends Node
## Comprueba la copia de partida: sacar código, cargarlo en una partida vacía, rechazar códigos rotos y el guardado automático.
## Uso: godot --headless --path . -- --prueba=res://pruebas/codigo.gd --guardado=<partida con equipo>

var fallos := 0

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	_correr.call_deferred()

func _correr() -> void:
	var P = get_parent()
	for i in 6:
		await get_tree().process_frame
	ok(Partida.cargar(), "se carga la partida de partida")
	var antes: Dictionary = Partida.datos.duplicate(true)
	var codigo: String = Partida.a_codigo()
	ok(codigo.begins_with("PKH1:") and codigo.length() < 6000, "el código sale y cabe para copiarlo (%d letras)" % codigo.length())
	Partida.nueva()
	ok(Partida.datos["equipo"].is_empty(), "partida vacía antes de recuperar")
	ok(Partida.de_codigo("  " + codigo + "\n"), "el código se acepta, aunque lleve espacios alrededor")
	var igual: bool = JSON.stringify(Partida.datos["equipo"]) == JSON.stringify(antes["equipo"]) and JSON.stringify(Partida.datos["cuaderno"]) == JSON.stringify(antes["cuaderno"]) and Partida.datos["mapa"] == antes["mapa"] and Partida.datos["x"] == antes["x"] and Partida.datos["objetos"]["red"] == antes["objetos"]["red"]
	ok(igual, "tras recuperar: mismo equipo, Cuaderno, sitio y redes")
	for malo in ["", "hola", "PKH1:10:abc", codigo.substr(0, codigo.length() / 2), codigo.replace("PKH1", "PKH9")]:
		var copia: Dictionary = Partida.datos.duplicate(true)
		var r: bool = Partida.de_codigo(malo)
		if not r:
			Partida.datos = copia
		ok(not r, "se rechaza un código roto (%s...)" % malo.substr(0, 12))
	# Guardado automático: tras un combate el fichero cambia sin pasar por el menú
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Partida.ruta_guardado))
	Partida.datos["pasos"] = 4321
	Partida.guardar_solo()
	var f := FileAccess.open(Partida.ruta_guardado, FileAccess.READ)
	ok(f != null and "4321" in f.get_as_text(), "el guardado automático escribe la partida sin pasar por el menú")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
