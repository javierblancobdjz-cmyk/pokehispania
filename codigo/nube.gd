extends Node
## Guardado en internet: cada jugador tiene un nombre y un PIN de 4 cifras, y su partida se sube sola.
## El servidor es un proyecto de Supabase; la dirección y la clave pública están en datos/config.json.
## El servidor solo acepta dos llamadas (guardar y cargar) y nunca devuelve una partida sin su PIN.

signal subida(estado)  ## "ok", "pin", "bloqueada", "lleno", "datos" o "sin_conexion"

var _subiendo := false
var _pendiente := false
var ultimo_estado := ""

func activa() -> bool:
	if Partida.args.has("prueba") and not Partida.args.has("nube"):
		return false  # las pruebas no tocan el servidor salvo que lo pidan
	return str(Datos.cfg("nube_url", "")) != "" and str(Datos.cfg("nube_clave", "")) != ""

func con_cuenta() -> bool:
	var n = Partida.datos.get("nube", {})
	return activa() and typeof(n) == TYPE_DICTIONARY and str(n.get("nombre", "")) != "" and str(n.get("pin", "")) != ""

## Llama a una función del servidor. Devuelve lo que conteste, o null si no hay conexión.
func llamar(funcion: String, cuerpo: Dictionary) -> Variant:
	var h := HTTPRequest.new()
	h.timeout = 12.0
	# En el navegador las respuestas ya llegan descomprimidas: si Godot intenta descomprimirlas otra vez, falla
	# (pasaba al unirse a una sala desde la web). Sin esto no se pide gzip tampoco en ordenador.
	h.accept_gzip = false
	add_child(h)
	var clave := str(Datos.cfg("nube_clave", ""))
	var err := h.request("%s/rest/v1/rpc/%s" % [str(Datos.cfg("nube_url", "")), funcion], ["apikey: " + clave, "Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(cuerpo))
	if err != OK:
		h.queue_free()
		return null
	var r: Array = await h.request_completed
	h.queue_free()
	if r[0] != HTTPRequest.RESULT_SUCCESS or int(r[1]) != 200:
		return null
	return JSON.parse_string((r[3] as PackedByteArray).get_string_from_utf8())

## Mira si un nombre con ese PIN existe. Devuelve {"estado": "ok" | "nuevo" | "pin" | "bloqueada" | "datos" | "sin_conexion", "datos": {...}}.
func cargar(nombre: String, pin: String) -> Dictionary:
	var r = await llamar("pkh_cargar", {"p_nombre": nombre, "p_pin": pin})
	if typeof(r) != TYPE_DICTIONARY:
		return {"estado": "sin_conexion"}
	return r

## Sube la partida actual y espera la respuesta.
func guardar() -> String:
	if not con_cuenta():
		return "sin_cuenta"
	var copia: Dictionary = Partida.datos.duplicate(true)
	copia.erase("nube")  # el PIN no viaja dentro de la partida
	var n: Dictionary = Partida.datos["nube"]
	var r = await llamar("pkh_guardar", {"p_nombre": n["nombre"], "p_pin": n["pin"], "p_datos": copia})
	ultimo_estado = str(r) if typeof(r) == TYPE_STRING else "sin_conexion"
	subida.emit(ultimo_estado)
	return ultimo_estado

## Sube la partida sin hacer esperar al juego. Si ya hay una subida en marcha, hace otra al acabar.
func guardar_de_fondo() -> void:
	if not con_cuenta():
		return
	if _subiendo:
		_pendiente = true
		return
	_subiendo = true
	await guardar()
	_subiendo = false
	if _pendiente:
		_pendiente = false
		guardar_de_fondo()
