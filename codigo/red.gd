extends Node
## Conexión entre dos jugadores. Solo transporta mensajes: {tipo, datos}. Las reglas van en principal y combate_red.
## Dos caminos, con el mismo uso desde fuera:
##  - "sala": por internet, con un código corto. Los mensajes pasan por el servidor del guardado (Supabase,
##    funciones pkh_sala_*) y se recogen preguntando cada segundo. Es el que vale en el móvil.
##  - "directa": dos ordenadores de la misma red, uno abre sala y el otro escribe su dirección (no vale en navegador).

signal cambio  ## ha llegado un mensaje o ha cambiado la conexión

const PUERTO := 24642

var activo := false          ## hay sala abierta o intento de conexión
var enlazado := false        ## el otro jugador está conectado y se ha presentado
var soy_anfitrion := false
var nombre_rival := ""
var buzon := {}

const CADA := 1.0            ## segundos entre dos preguntas al servidor (sala con código)
const FUERA := 45.0          ## segundos sin noticias del otro jugador para darlo por desconectado
var modo := ""               ## "sala" o "directa"
var codigo := ""             ## código de la sala abierta por internet
var _token := ""
var _desde := 0              ## último mensaje recibido de la sala
var _turno := 0              ## cambia en cada conexión: para que una ronda de preguntas vieja se pare sola
var _por_enviar: Array = []
var _enviando := false

func _ready() -> void:
	multiplayer.peer_connected.connect(_al_conectar)
	# Diferido: cerrar la conexión desde dentro de su propio aviso tumba el motor.
	multiplayer.peer_disconnected.connect(func(_id): cerrar.call_deferred())
	multiplayer.connection_failed.connect(func(): cerrar.call_deferred())
	multiplayer.server_disconnected.connect(func(): cerrar.call_deferred())

func crear() -> int:
	cerrar()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(PUERTO, 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	activo = true
	modo = "directa"
	soy_anfitrion = true
	return OK

func unirse(direccion: String) -> int:
	cerrar()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(direccion, PUERTO)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	activo = true
	modo = "directa"
	soy_anfitrion = false
	return OK

func cerrar() -> void:
	var estaba := activo
	if multiplayer.multiplayer_peer != null and not (multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if modo == "sala" and codigo != "":
		Nube.llamar("pkh_sala_cerrar", {"p_codigo": codigo, "p_token": _token})  # sin esperar la respuesta
	activo = false
	enlazado = false
	modo = ""
	codigo = ""
	_token = ""
	_desde = 0
	_turno += 1
	_por_enviar.clear()
	buzon.clear()
	if estaba:
		cambio.emit()

# ---------------------------------------------------------------- sala con código, por internet

func hay_salas() -> bool:
	return str(Datos.cfg("nube_url", "")) != "" and str(Datos.cfg("nube_clave", "")) != ""

## Abre una sala y devuelve "ok" (el código queda en `codigo`), "lleno" o "sin_conexion".
func crear_sala() -> String:
	cerrar()
	var r = await Nube.llamar("pkh_sala_crear", {"p_nombre": str(Partida.datos.get("nombre", "Viajero"))})
	if typeof(r) != TYPE_DICTIONARY:
		return "sin_conexion"
	if str(r.get("estado", "")) != "ok":
		return str(r.get("estado", "sin_conexion"))
	_abrir_sala(str(r["codigo"]), str(r["token"]), true)
	print("RED sala abierta ", codigo)
	return "ok"

## Entra en la sala de ese código. Devuelve "ok", "no_existe", "llena" o "sin_conexion".
func unirse_sala(cod: String) -> String:
	cerrar()
	var r = await Nube.llamar("pkh_sala_unirse", {"p_codigo": cod, "p_nombre": str(Partida.datos.get("nombre", "Viajero"))})
	if typeof(r) != TYPE_DICTIONARY:
		return "sin_conexion"
	if str(r.get("estado", "")) != "ok":
		return str(r.get("estado", "sin_conexion"))
	_abrir_sala(str(r["codigo"]), str(r["token"]), false)
	nombre_rival = str(r.get("rival", "Viajero")).substr(0, 14)
	enlazado = true
	print("RED enlazado con ", nombre_rival)
	cambio.emit()
	return "ok"

func _abrir_sala(cod: String, token: String, anfitrion: bool) -> void:
	modo = "sala"
	codigo = cod
	_token = token
	_desde = 0
	activo = true
	soy_anfitrion = anfitrion
	_turno += 1
	_preguntar(_turno)

## Pregunta al servidor cada segundo si hay mensajes nuevos, hasta que la sala se cierre.
func _preguntar(turno: int) -> void:
	var fallos := 0
	while activo and turno == _turno:
		var r = await Nube.llamar("pkh_sala_recibir", {"p_codigo": codigo, "p_token": _token, "p_desde": _desde})
		if not activo or turno != _turno:
			return
		if typeof(r) != TYPE_DICTIONARY:
			fallos += 1
			if fallos >= 6:
				cerrar()
				return
		else:
			fallos = 0
			if str(r.get("estado", "")) != "ok":
				cerrar()
				return
			var novedad := false
			if not enlazado and r.get("rival") != null:
				nombre_rival = str(r["rival"]).substr(0, 14)
				enlazado = true
				novedad = true
				print("RED enlazado con ", nombre_rival)
			if enlazado and r.get("hace") != null and float(r["hace"]) > FUERA:
				cerrar()
				return
			for m in r.get("mensajes", []):
				_desde = max(_desde, int(m.get("id", 0)))
				var tipo := str(m.get("tipo", ""))
				if not buzon.has(tipo):
					buzon[tipo] = []
				buzon[tipo].append(m.get("datos", {}))
				novedad = true
			if novedad:
				cambio.emit()
		await get_tree().create_timer(CADA).timeout

## Envía los mensajes de uno en uno y en orden; si uno no sale, lo reintenta.
func _vaciar_envios(turno: int) -> void:
	if _enviando:
		return
	_enviando = true
	var fallos := 0
	while activo and turno == _turno and not _por_enviar.is_empty():
		var m: Dictionary = _por_enviar[0]
		var r = await Nube.llamar("pkh_sala_enviar", {"p_codigo": codigo, "p_token": _token, "p_tipo": m["tipo"], "p_datos": m["datos"]})
		if turno != _turno:
			break
		if typeof(r) == TYPE_STRING and r == "ok":
			_por_enviar.pop_front()
			fallos = 0
		elif typeof(r) == TYPE_STRING:
			_enviando = false
			cerrar()  # la sala ya no existe o no admite más
			return
		else:
			fallos += 1
			if fallos >= 5:
				_enviando = false
				cerrar()
				return
			await get_tree().create_timer(CADA).timeout
	_enviando = false

func _al_conectar(_id: int) -> void:
	enviar("hola", {"nombre": Partida.datos.get("nombre", "Viajero")})

func enviar(tipo: String, datos: Dictionary = {}) -> void:
	if modo == "sala":
		if activo:
			_por_enviar.append({"tipo": tipo, "datos": datos})
			_vaciar_envios(_turno)
		return
	if activo and multiplayer.get_peers().size() > 0:
		_recibir.rpc(tipo, datos)

@rpc("any_peer", "call_remote", "reliable")
func _recibir(tipo: String, datos: Dictionary) -> void:
	if tipo == "hola":
		nombre_rival = str(datos.get("nombre", "Viajero")).substr(0, 14)
		enlazado = true
	else:
		if not buzon.has(tipo):
			buzon[tipo] = []
		buzon[tipo].append(datos)
	cambio.emit()

func hay(tipo: String) -> bool:
	return buzon.has(tipo) and not buzon[tipo].is_empty()

func sacar(tipo: String) -> Dictionary:
	return buzon[tipo].pop_front()

## Espera un mensaje de uno de esos tipos. Devuelve {tipo, datos}, o {tipo: ""} si se corta la conexión.
func esperar(tipos: Array) -> Dictionary:
	while true:
		for t in tipos:
			if hay(t):
				return {"tipo": t, "datos": sacar(t)}
		if not enlazado:
			return {"tipo": "", "datos": {}}
		await cambio
	return {"tipo": "", "datos": {}}

func direcciones() -> Array:
	var lista: Array = []
	for d in IP.get_local_addresses():
		if d.contains(".") and not d.begins_with("127.") and not d.begins_with("169.254."):
			lista.append(d)
	return lista

## El título de la guía («Gran Naturalista», codigo/estudio.gd) viaja como un mensaje más de la sala: no toca el servidor.
func enviar_titulo() -> void:
	var ti: String = load("res://codigo/estudio.gd").titulo()
	if ti != "":
		enviar("titulo", {"t": ti})

## El nombre del rival, con su título detrás si lo ha mandado.
func rival_con_titulo() -> String:
	var l: Array = buzon.get("titulo", [])
	if l.is_empty():
		return nombre_rival
	return "%s · %s" % [nombre_rival, str((l.back() as Dictionary).get("t", "")).substr(0, 24)]
