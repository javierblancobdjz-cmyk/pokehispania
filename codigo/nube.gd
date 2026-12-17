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
## ACCESO ADELANTADO (D-POKEHISPANIA-ACCESO-ADELANTADO): el servidor ha dicho «adelantado: true» para la partida cargada.
## Esa partida puede jugar el paquete de pruebas (los mapas nuevos) sin poderes de creador, con el interruptor de
## codigo/acceso.gd. Solo en memoria; en el aparato queda apuntado que la última partida lo tenía (clave
## «pkh_adelantado» del navegador) para poder enseñar el interruptor ya en la pantalla de entrada.
var adelantado := false
var _recordado := -1          ## lo apuntado en el aparato (-1 = sin mirar)
var simular_web := false      ## solo para las pruebas: hace como si hubiera navegador (claves en memoria, sin recargar)
var simulado := Callable()    ## solo para las pruebas: contesta en lugar de la red (salas de amigos)
var _claves_falsas := {}      ## fuera del navegador: hace de localStorage
signal recarga_pedida         ## fuera del navegador, en lugar de recargar la página (para las pruebas)

func activa() -> bool:
	if Partida.args.has("prueba") and not Partida.args.has("nube"):
		return false  # las pruebas no tocan el servidor salvo que lo pidan
	return str(Datos.cfg("nube_url", "")) != "" and str(Datos.cfg("nube_clave", "")) != ""

func con_cuenta() -> bool:
	var n = Partida.datos.get("nube", {})
	return activa() and typeof(n) == TYPE_DICTIONARY and str(n.get("nombre", "")) != "" and str(n.get("pin", "")) != ""

## Llama a una función del servidor. Devuelve lo que conteste, o null si no hay conexión.
func llamar(funcion: String, cuerpo: Dictionary) -> Variant:
	if simulado.is_valid():
		return await simulado.call(funcion, cuerpo)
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
		adelantado = _es_adelantado(r)
	return r

func _es_adelantado(r) -> bool:
	return typeof(r) == TYPE_DICTIONARY and str(r.get("estado", "")) == "ok" and typeof(r.get("adelantado")) == TYPE_BOOL and r["adelantado"] == true

## Claves del navegador (localStorage). Fuera del navegador, un diccionario en memoria.
func _clave(nombre: String) -> String:
	if not OS.has_feature("web"):
		return str(_claves_falsas.get(nombre, ""))
	return str(JavaScriptBridge.eval("(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % nombre, true))

func _poner_clave(nombre: String, valor: String) -> void:
	if not OS.has_feature("web"):
		_claves_falsas[nombre] = valor
		return
	if valor == "":
		JavaScriptBridge.eval("(function(){try{localStorage.removeItem('%s')}catch(e){}})()" % nombre, true)
	else:
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s','%s')}catch(e){}})()" % [nombre, valor], true)

func _recargar() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.location.reload()", true)
	else:
		_beta = -1
		recarga_pedida.emit()

## ¿Hay que enseñar el interruptor del acceso adelantado? La partida cargada lo tiene (o, antes de cargar ninguna, la
## última de este aparato lo tenía) y no es de creador ni probadora (esas van siempre a la versión de pruebas).
func con_acceso() -> bool:
	if probador:
		return false
	if _recordado < 0:
		_recordado = 1 if _clave("pkh_adelantado") == "1" else 0
	return adelantado or _recordado == 1

func _recordar_adelantado() -> void:
	_recordado = 1 if adelantado and not probador else 0
	_poner_clave("pkh_adelantado", "1" if _recordado == 1 else "")

## El interruptor: guarda la partida (en el aparato y, si tiene cuenta, en internet), cambia de versión y recarga.
## Al volver a arrancar, el juego sigue con la misma partida sin pasar por la entrada (clave «pkh_seguir»).
func cambiar_acceso() -> void:
	var quiero := "estable" if canal() == "adelantado" else "adelantado"
	if not Partida.datos["equipo"].is_empty():
		Partida.guardar()
		if con_cuenta():
			await guardar()
	_poner_clave("pkh_canal", quiero)
	if canal() != quiero:
		return  # el navegador no deja guardar la clave: no se recarga, para no dar vueltas
	if not Partida.datos["equipo"].is_empty():
		_poner_clave("pkh_seguir", "1")
	_recargar()

## ¿Hay que seguir con la partida sin pasar por la entrada? (se acaba de cambiar de versión). Se mira una vez.
func tomar_seguir() -> bool:
	if _clave("pkh_seguir") != "1":
		return false
	_poner_clave("pkh_seguir", "")
	return true

## Canal de la web: «pruebas» (versión beta, para las cuentas probadoras), «adelantado» (el mismo paquete de pruebas,
## para las partidas con acceso adelantado y el interruptor activado) o «estable» (la de todos).
## La página elige el paquete del juego según la clave «pkh_canal» del navegador, antes de arrancar.
func canal() -> String:
	if not OS.has_feature("web") and not simular_web:
		return "estable"
	var v := _clave("pkh_canal")
	return v if v in ["pruebas", "adelantado"] else "estable"

var _beta := -1
## ¿Se está jugando el paquete de pruebas? (se mira una vez)
func en_beta() -> bool:
	if _beta < 0:
		_beta = 0 if canal() == "estable" else 1
	return _beta == 1

## El canal que le toca a la partida cargada, según lo que ha dicho el servidor: la probadora, «pruebas»; la que tiene
## acceso adelantado, el que tenga elegido con el interruptor; cualquier otra, «estable».
func canal_debido() -> String:
	if probador:
		return "pruebas"
	if adelantado:
		return "adelantado" if canal() == "adelantado" else "estable"
	return "estable"

## Tras contestar el servidor: la cuenta probadora pasa a la versión beta, la que ha perdido el acceso adelantado
## vuelve a la de todos y las demás se quedan donde les toca.
## La marca viene solo del servidor (creador, probador o adelantado); aquí no hay nombres ni claves.
func ajustar_canal(_antes = null) -> void:
	_recordar_adelantado()
	if not OS.has_feature("web") and not simular_web:
		return
	var quiero := canal_debido()
	if canal() == quiero:
		return
	_poner_clave("pkh_canal", quiero)
	if canal() != quiero:
		return  # el navegador no deja guardar la clave: no se recarga, para no dar vueltas
	if not Partida.datos["equipo"].is_empty():
		_poner_clave("pkh_seguir", "1")
	_recargar()

func _es_probador(r) -> bool:
	if typeof(r) != TYPE_DICTIONARY or str(r.get("estado", "")) != "ok":
		return false
	return (typeof(r.get("creador")) == TYPE_BOOL and r["creador"] == true) or (typeof(r.get("probador")) == TYPE_BOOL and r["probador"] == true)

## Al continuar una partida con cuenta guardada en el aparato: pregunta al servidor si es la de creador.
## No cambia la partida: solo mira la marca.
func comprobar_creador() -> void:
	creador = false
	if not con_cuenta():
		# Una partida sin cuenta no puede tener acceso adelantado: si se venía de él, se vuelve a la versión de todos.
		adelantado = false
		if canal() == "adelantado":
			probador = false
			ajustar_canal()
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
		probador = _es_probador(r)
		adelantado = _es_adelantado(r)
		ajustar_canal()  # solo si el servidor ha contestado bien

## Sube la partida actual y espera la respuesta.
func guardar() -> String:
	if not con_cuenta():
		return "sin_cuenta"
	var copia: Dictionary = Partida.datos.duplicate(true)
	copia.erase("nube")  # el PIN no viaja dentro de la partida
	var n: Dictionary = Partida.datos["nube"]
	var r = await llamar("pkh_guardar", {"p_nombre": n["nombre"], "p_pin": n["pin"], "p_datos": copia})
	ultimo_estado = str(r) if typeof(r) == TYPE_STRING else "sin_conexion"
	if ultimo_estado == "ok":
		_poner_clave("pkh_copia", "%d %s" % [int(Time.get_unix_time_from_system()), str(n["nombre"])])
	subida.emit(ultimo_estado)
	return ultimo_estado

## «copia en internet: hoy 20:41»: la última que ha llegado al servidor desde este aparato, para «Mi cuenta».
func texto_copia() -> String:
	if not con_cuenta():
		return "guardada en este aparato"
	var p := _clave("pkh_copia").split(" ", false, 1)
	if p.size() < 2 or not p[0].is_valid_int() or p[1] != str(Partida.datos["nube"]["nombre"]):
		return "copia en internet: se hace sola al guardar"
	var desfase := int(Time.get_time_zone_from_system()["bias"]) * 60
	var cuando := Time.get_datetime_dict_from_unix_time(int(p[0]) + desfase)
	var hoy := Time.get_datetime_dict_from_system()
	var ayer := Time.get_datetime_dict_from_unix_time(int(Time.get_unix_time_from_system()) + desfase - 86400)
	var dia := "%d-%d" % [cuando["day"], cuando["month"]]
	if cuando["day"] == hoy["day"] and cuando["month"] == hoy["month"] and cuando["year"] == hoy["year"]:
		dia = "hoy"
	elif cuando["day"] == ayer["day"] and cuando["month"] == ayer["month"] and cuando["year"] == ayer["year"]:
		dia = "ayer"
	return "copia en internet: %s %d:%02d" % [dia, cuando["hour"], cuando["minute"]]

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

# ---------------------------------------------------------------- la feria del tío Saturio (codigo/feria.gd)

signal feria_respuesta(marca, r)  ## lo que ha contestado el servidor a una marca (null = sin conexión)
var _mandando := false

## Manda las marcas apuntadas en la partida, una a una y en orden. Va aquí, y no en la Barraca, para que siga si se cierra.
## Lo que no llega por falta de conexión se queda en la partida y se manda la próxima vez.
func feria_mandar() -> void:
	if _mandando or not con_cuenta():
		return
	_mandando = true
	while con_cuenta() and typeof(Partida.datos.get("feria")) == TYPE_DICTIONARY and not Partida.datos["feria"]["pendientes"].is_empty():
		var n: Dictionary = Partida.datos["nube"]
		var nombre := str(n["nombre"])
		var m: Dictionary = Partida.datos["feria"]["pendientes"][0]
		var r = await llamar("pkh_feria_marca", {"p_nombre": nombre, "p_pin": n["pin"], "p_juego": m["j"], "p_puntos": int(m["p"]), "p_segundos": int(m["s"])})
		if not con_cuenta() or str(Partida.datos["nube"]["nombre"]) != nombre or typeof(Partida.datos.get("feria")) != TYPE_DICTIONARY:
			break  # mientras tanto se ha cambiado de partida
		var e := str(r.get("estado", "")) if typeof(r) == TYPE_DICTIONARY else ""
		if e == "espera":  # el servidor pide 3 segundos entre marca y marca
			await get_tree().create_timer(3.2).timeout
			continue
		if e in ["ok", "rara", "juego"]:  # apuntada, o no la va a querer nunca
			Partida.datos["feria"]["pendientes"].erase(m)
			Partida.guardar()
		feria_respuesta.emit(m, r)
		if not e in ["ok", "rara", "juego"]:
			break
	_mandando = false
