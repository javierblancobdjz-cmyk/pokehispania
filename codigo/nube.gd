extends Node
const Creador = preload("res://codigo/creador.gd")
## Guardado en internet: cada jugador tiene un nombre y un PIN de 4 cifras, y su partida se sube sola.
## El servidor es un proyecto de Supabase; la dirección y la clave pública están en datos/config.json.
## El servidor solo acepta dos llamadas (guardar y cargar) y nunca devuelve una partida sin su PIN.

signal subida(estado)  ## "ok", "pin", "bloqueada", "lleno", "datos" o "sin_conexion"

var _subiendo := false
var _pendiente := false
var ultimo_estado := ""
var probador := false  ## cuenta que ve la versión beta (creador o probador, dicho por el servidor). Solo en memoria.
var creador := false  ## el servidor ha dicho «creador: true» para la partida cargada. Solo en memoria: nunca se guarda.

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
	if str(r.get("estado", "")) in ["ok", "nuevo"]:
		creador = str(r.get("estado", "")) == "ok" and typeof(r.get("creador")) == TYPE_BOOL and r["creador"] == true
		probador = _es_probador(r)
	return r

## Canal de la web: «pruebas» (versión beta, solo para las cuentas probadoras) o «estable» (la de todos).
## La página elige el paquete del juego según la clave «pkh_canal» del navegador, antes de arrancar.
func canal() -> String:
	if not OS.has_feature("web"):
		return "estable"
	var v = JavaScriptBridge.eval("(function(){try{return localStorage.getItem('pkh_canal')||''}catch(e){return ''}})()", true)
	return "pruebas" if str(v) == "pruebas" else "estable"

var _beta := -1
## ¿Se está jugando la versión beta? (se mira una vez)
func en_beta() -> bool:
	if _beta < 0:
		_beta = 1 if canal() == "pruebas" else 0
	return _beta == 1

## Tras contestar el servidor: la cuenta probadora pasa a la versión beta y las demás vuelven a la de todos.
## La marca viene solo del servidor (creador o probador); aquí no hay nombres ni claves.
func ajustar_canal(probador: bool) -> void:
	if not OS.has_feature("web"):
		return
	var quiero := "pruebas" if probador else "estable"
	if canal() == quiero:
		return
	JavaScriptBridge.eval("(function(){try{localStorage.setItem('pkh_canal','%s')}catch(e){}})()" % quiero, true)
	if canal() != quiero:
		return  # el navegador no deja guardar la clave: no se recarga, para no dar vueltas
	JavaScriptBridge.eval("window.location.reload()", true)

func _es_probador(r) -> bool:
	if typeof(r) != TYPE_DICTIONARY or str(r.get("estado", "")) != "ok":
		return false
	return (typeof(r.get("creador")) == TYPE_BOOL and r["creador"] == true) or (typeof(r.get("probador")) == TYPE_BOOL and r["probador"] == true)

## Al continuar una partida con cuenta guardada en el aparato: pregunta al servidor si es la de creador.
## No cambia la partida: solo mira la marca.
func comprobar_creador() -> void:
	creador = false
	if not con_cuenta():
		return
	var n: Dictionary = Partida.datos["nube"]
	var nombre := str(n["nombre"])
	var r = await llamar("pkh_cargar", {"p_nombre": nombre, "p_pin": n["pin"]})
	if not con_cuenta() or str(Partida.datos["nube"]["nombre"]) != nombre:
		return  # mientras tanto se ha cambiado de partida
	creador = typeof(r) == TYPE_DICTIONARY and str(r.get("estado", "")) == "ok" and typeof(r.get("creador")) == TYPE_BOOL and r["creador"] == true
	if creador:
		Creador.preparar()
	if typeof(r) == TYPE_DICTIONARY and str(r.get("estado", "")) == "ok":
		ajustar_canal(_es_probador(r))  # solo si el servidor ha contestado bien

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
