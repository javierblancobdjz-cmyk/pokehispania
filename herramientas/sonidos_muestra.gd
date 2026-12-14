extends Node
## Saca a ficheros .wav todo lo que el juego sintetiza, para oírlo fuera: todas las músicas (las cinco de siempre y las de comarca; voces mezcladas, una
## vuelta), los efectos y el grito de cada alimaña. El juego NO usa estos ficheros: lo monta todo al arrancar.
## Uso: godot --headless --path . -- --prueba=res://herramientas/sonidos_muestra.gd --guardado=/dev/null --muestras=<carpeta>

func _ready() -> void:
	var carpeta := str(Partida.args.get("muestras", ""))
	if carpeta == "":
		print("Falta --muestras=<carpeta>")
		get_tree().quit(1)
		return
	for sub in ["musica", "efectos", "alimanas"]:
		DirAccess.make_dir_recursive_absolute(carpeta.path_join(sub))
	var n := 0
	for m in Sonido.nombres_musicas():
		Sonido.mezcla(m).save_to_wav(carpeta.path_join("musica/%s.wav" % m))
		n += 1
	for e in Sonido.EFECTOS:
		Sonido.onda_efecto(e).save_to_wav(carpeta.path_join("efectos/%s.wav" % e))
		n += 1
	for id in Datos.orden_alimanas:
		Sonido.onda_grito(id).save_to_wav(carpeta.path_join("alimanas/%s.wav" % id))
		n += 1
	print("MUESTRAS ", n, " ficheros en ", carpeta)
	get_tree().quit()
