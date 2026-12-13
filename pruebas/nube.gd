extends Node
## Prueba el guardado en internet contra el servidor de verdad, con un jugador de pruebas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/nube.gd --nube=1 --guardado=<partida con equipo> --jugador=zzprueba1

var fallos := 0

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	_correr.call_deferred()

func _correr() -> void:
	for i in 6:
		await get_tree().process_frame
	var jugador := str(Partida.args.get("jugador", "zzprueba1"))
	ok(Nube.activa(), "el guardado en internet está configurado")
	ok(Partida.cargar(), "se carga la partida local de partida")
	var antes: Dictionary = Partida.datos.duplicate(true)
	var r: Dictionary = await Nube.cargar(jugador, "4821")
	ok(r.get("estado") == "nuevo", "el jugador de pruebas no existe todavía (%s)" % r.get("estado"))
	Partida.datos["nube"] = {"nombre": jugador, "pin": "4821"}
	ok(await Nube.guardar() == "ok", "primera subida: crea el jugador con su PIN")
	Partida.datos["pasos"] = 777
	ok(Partida.guardar(), "guardar en el aparato lanza otra subida de fondo")
	for i in 600:
		await get_tree().process_frame
		if Nube.ultimo_estado == "ok" and not Nube._subiendo:
			break
	r = await Nube.cargar(jugador.to_upper() + " ", "4821")
	ok(r.get("estado") == "ok" and int(r["datos"].get("pasos", 0)) == 777, "en internet está la última partida, y el nombre vale con mayúsculas y espacios")
	ok(not r["datos"].has("nube"), "el PIN no viaja dentro de la partida")
	Partida.nueva()
	ok(Partida.aplicar(r["datos"]) and JSON.stringify(Partida.datos["equipo"]) == JSON.stringify(antes["equipo"]) and JSON.stringify(Partida.datos["cuaderno"]) == JSON.stringify(antes["cuaderno"]), "desde una partida vacía se recupera el mismo equipo y Cuaderno")
	r = await Nube.cargar(jugador, "0000")
	ok(r.get("estado") == "pin" and not r.has("datos"), "con el PIN equivocado no se entrega la partida")
	Partida.datos["nube"] = {"nombre": jugador, "pin": "0000"}
	ok(await Nube.guardar() == "pin", "con el PIN equivocado no se puede pisar la partida")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
