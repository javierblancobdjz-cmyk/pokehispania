extends Node
## Prueba de la conexión entre dos jugadores, con dos procesos en el mismo ordenador.
## Uso (dos veces, una por papel): godot --headless --path . -- --prueba=res://pruebas/red.gd --guardado=<copia.json> --papel=anfitrion|invitado --accion=combate|intercambio
## Cada proceso carga su partida, se conecta y juega pulsando «aceptar»; el anfitrión propone la actividad.

const Dialogo = preload("res://codigo/dialogo.gd")
const CombateRed = preload("res://codigo/combate_red.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")

var P
var papel := ""
var accion := ""
var _resultado := ""

func _apuntar(r: String) -> void:
	_resultado = r

func _ready() -> void:
	P = get_parent()
	papel = str(Partida.args.get("papel", "anfitrion"))
	accion = str(Partida.args.get("accion", "combate"))
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	var equipo: Array = Partida.datos["equipo"]
	if equipo.is_empty():
		print("FALLO  no hay partida cargada")
		get_tree().quit(1)
		return
	Partida.datos["nombre"] = "Ana" if papel == "anfitrion" else "Luis"
	equipo[0]["mote"] = "De" + Partida.datos["nombre"]
	if Partida.args.has("sala"):
		# Sala con código, por internet: el anfitrión deja el código en un fichero y el invitado lo lee de ahí.
		var fichero := str(Partida.args.get("sala"))
		if papel == "anfitrion":
			var r: String = await Red.crear_sala()
			print("%s  anfitrion: sala creada (%s), código de %d caracteres" % ["OK    " if r == "ok" and Red.codigo.length() == 4 else "FALLO ", r, Red.codigo.length()])
			var f := FileAccess.open(fichero, FileAccess.WRITE)
			f.store_string(Red.codigo)
			f.close()
		else:
			var malo: String = await Red.unirse_sala("0000")
			print("%s  invitado: un código que no existe se rechaza (%s)" % ["OK    " if malo == "no_existe" else "FALLO ", malo])
			for i in 1200:
				if FileAccess.file_exists(fichero):
					break
				await cuadros(1)
			await cuadros(10)
			var cod := FileAccess.get_file_as_string(fichero).strip_edges().to_lower()
			var r2: String = await Red.unirse_sala(cod)
			print("%s  invitado: entra con el código, también en minúsculas (%s)" % ["OK    " if r2 == "ok" else "FALLO ", r2])
	else:
		var err: int = Red.crear() if papel == "anfitrion" else Red.unirse("127.0.0.1")
		print("%s: conexión abierta, error=%d" % [papel, err])
	for i in 3000:
		if Red.enlazado:
			break
		await cuadros(1)
	if not Red.enlazado:
		print("FALLO  %s: no se ha enlazado con el otro jugador" % papel)
		get_tree().quit(1)
		return
	print("OK     %s: enlazado con %s" % [papel, Red.nombre_rival])
	P.sala()
	var propuesto := false
	var hubo_actividad := false
	var resultado := [""]
	for i in 6000:
		await cuadros(2)
		if not Red.enlazado and not hubo_actividad:
			print("FALLO  %s: conexión cortada antes de tiempo" % papel)
			break
		var t = P.pila.back() if not P.pila.is_empty() else null
		if t == null:
			break
		for n in P.pila:  # el combate suele estar debajo de una caja de texto
			if n is CombateRed and not n.terminado.is_connected(_apuntar):
				hubo_actividad = true
				n.terminado.connect(_apuntar)
			if n is PantallaEquipo:
				hubo_actividad = true
		if _resultado != "":
			resultado[0] = _resultado
		if t is Dialogo and not t.opciones.is_empty() and t._ultima() and str(t.opciones[0]) == "Proponer combate":
			if hubo_actividad:
				break
			if papel == "anfitrion" and not propuesto:
				propuesto = true
				if accion == "intercambio":
					P.pulsar("abajo")
				P.pulsar("aceptar")
			continue
		P.pulsar("aceptar")
	var especies: Array = []
	for ind in Partida.datos["equipo"]:
		especies.append("%s«%s»" % [ind["especie"], ind["mote"]])
	if accion == "combate":
		print("%s  %s: el combate en red termina con resultado «%s»" % ["OK    " if resultado[0] in ["victoria", "derrota_amistosa"] else "FALLO ", papel, resultado[0]])
		print("%s  %s: el equipo propio no cambia tras el combate amistoso (vida %d)" % ["OK    " if Partida.datos["equipo"][0]["mote"].begins_with("De" + Partida.datos["nombre"]) else "FALLO ", papel, Partida.datos["equipo"][0]["vida"]])
	else:
		var otro := "DeLuis" if papel == "anfitrion" else "DeAna"
		print("%s  %s: tras el intercambio, la primera del equipo es la del otro jugador: %s" % ["OK    " if Partida.datos["equipo"][0]["mote"] == otro else "FALLO ", papel, str(especies)])
	print("FIN %s" % papel)
	await cuadros(240)  # deja tiempo a que el otro lado termine de leer
	get_tree().quit(0)
