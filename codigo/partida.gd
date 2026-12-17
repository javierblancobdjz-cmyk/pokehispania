extends Node
## La partida en curso y su guardado en disco.

const Alimana = preload("res://codigo/alimana.gd")

var rng := RandomNumberGenerator.new()
var datos := {}
var ruta_guardado := "user://partida.json"
var args := {}

var _antigua := false
var manejo := "teclado"  ## cómo se maneja ahora: teclado, botones (táctil en horizontal) o panel (táctil en vertical)

## Ayuda de manejo según cómo se esté jugando: en el móvil no se habla de teclas.
func ayuda(elegir: String, volver: String) -> String:
	match manejo:
		"panel":
			return ""
		"botones":
			return "%s%s" % [("A: %s   " % elegir) if elegir != "" else "", "B: %s" % volver]
	return "%s%s" % [("Z: %s   " % elegir) if elegir != "" else "", "X: %s" % volver]

func _ready() -> void:
	rng.randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and a.contains("="):
			var p := a.substr(2).split("=", true, 1)
			args[p[0]] = p[1]
	if args.has("guardado"):
		ruta_guardado = args["guardado"]
	if args.has("semilla"):
		rng.seed = int(args["semilla"])
	nueva()

func nueva() -> void:
	datos = {
		"version": 1,
		"nombre": "Viajero",
		"mapa": str(Datos.cfg("mapa_inicial", "casa")),
		"x": int(Datos.cfg("x_inicial", 4)),
		"y": int(Datos.cfg("y_inicial", 4)),
		"dir": "abajo",
		"equipo": [],
		"caja": [],
		"cuaderno": {},
		# Partida nueva: ya nace en el Badajoz de ahora. En la versión de todos, mientras siga con el Badajoz viejo
		# («badajoz_viejo» en datos/config.json), sin marcar: se mudará cuando le llegue el nuevo.
		"banderas": {} if bool(Datos.cfg("badajoz_viejo", false)) else {"badajoz_mudado": true, "badajoz_a11": true, "badajoz_paso1": true},
		"misiones": {},
		"visitados": {},
		"objetos": {"red": 0, "unguento": 0},
		"atajo": "",
		"corriendo": false,
		"guia": true,
		"pasos": 0,
		"charla_visto": 0,   # charla del acceso adelantado: id del último mensaje leído
	}

func hay_partida() -> bool:
	return FileAccess.file_exists(ruta_guardado)

func guardar() -> bool:
	var f := FileAccess.open(ruta_guardado, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(datos, "\t"))
	f.close()
	Nube.guardar_de_fondo()
	return true

func cargar() -> bool:
	var f := FileAccess.open(ruta_guardado, FileAccess.READ)
	if f == null:
		return false
	return aplicar(JSON.parse_string(f.get_as_text()))

## Guarda sin que nadie lo pida (al cambiar de zona y tras cada combate), si config.json lo permite.
func guardar_solo() -> void:
	if bool(Datos.cfg("guardado_automatico", true)) and not datos["equipo"].is_empty():
		guardar()

## La partida entera en un texto para copiarla a otro móvil o guardarla de reserva.
func a_codigo() -> String:
	var copia: Dictionary = datos.duplicate(true)
	copia.erase("nube")
	var bytes := JSON.stringify(copia).to_utf8_buffer()
	return "PKH1:%d:%s" % [bytes.size(), Marshalls.raw_to_base64(bytes.compress(FileAccess.COMPRESSION_GZIP))]

## Carga la partida de un texto sacado con a_codigo(). Devuelve false si el texto no vale; no toca nada en ese caso.
func de_codigo(texto: String) -> bool:
	var limpio := texto.strip_edges().replace("\n", "").replace(" ", "")
	var partes := limpio.split(":")
	if partes.size() != 3 or partes[0] != "PKH1" or not partes[1].is_valid_int():
		return false
	var tam := int(partes[1])
	if tam <= 0 or tam > 2000000:
		return false
	if partes[2].length() % 4 != 0:
		return false
	for letra in partes[2]:
		if not (letra in "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/="):
			return false
	var bytes := Marshalls.base64_to_raw(partes[2])
	if bytes.is_empty():
		return false
	var plano := bytes.decompress(tam, FileAccess.COMPRESSION_GZIP)
	if plano.size() != tam:
		return false
	var d = JSON.parse_string(plano.get_string_from_utf8())
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("equipo")) != TYPE_ARRAY or d["equipo"].is_empty():
		return false
	return aplicar(d)

## Pone en marcha una partida leída de fichero o de código, saneando lo que traiga.
## Las mudanzas de Badajoz (14-12). Primero la ciudad de la maqueta v6 pasó a ser el mapa «badajoz» y se fueron el
## Badajoz viejo y sus barrios (D-POKEHISPANIA-BADAJOZ-CIUDAD-V6); después el plano A11 sustituyó a ese mapa entero, con
## otras medidas (D-POKEHISPANIA-BADAJOZ-A11-SANTA-MARINA-ALIMANA). Una partida guardada en la calle de Badajoz o en un
## mapa que ya no existe amanece delante de su casa; la que estaba dentro de una casa que sigue, sigue allí (su puerta ya
## da al sitio nuevo). Se hace una sola vez por partida (marca «badajoz_a11»; «badajoz_mudado» es la de la primera mudanza
## y se deja puesta).
const MAPAS_IDOS := ["badajoz_v6", "vivero", "paseo_oeste", "santa_marina", "valdepasillas", "v6_alcazaba_museo", "v6_c16", "v6_c21",
	"v6_c28", "v6_c29", "v6_c39", "v6_c41", "v6_c43", "v6_c60", "v6_c65", "v6_c68", "v6_c73",
	"v6_c02", "v6_c22", "v6_c23", "v6_c24", "v6_c38", "v6_c40", "v6_c74", "v6_c75", "v6_c76", "v6_c77", "v6_c78", "alimana_inglesa_azotea"]
## Interiores que siguen pero han cambiado de forma: quien estuviera dentro también amanece delante de su casa.
const MAPAS_REHECHOS := ["alimana_inglesa", "alimana_inglesa_1", "alimana_inglesa_2", "alimana_inglesa_3"]
const DELANTE_DE_CASA := [51, 21]

## Tercera mudanza (15-12, D-POKEHISPANIA-BADAJOZ-PASO1): otro mapa, de 78x70. Quien estuviera en la calle de Badajoz
## amanece delante de su casa. Quien estuviera dentro de una casa que se ha quedado sin puerta, al salir llega ahí también.
func _mudar_badajoz() -> void:
	if not bandera("badajoz_paso1") and not bool(Datos.cfg("badajoz_viejo", false)):
		datos["banderas"]["badajoz_paso1"] = true
		if datos["visitados"].has("casa"):  # la de la abuela se queda sin puerta: el descanso de Badajoz es tu casa
			datos["visitados"]["casa_campeon"] = true
		if str(datos["mapa"]) == "badajoz":
			datos["x"] = DELANTE_DE_CASA[0]
			datos["y"] = DELANTE_DE_CASA[1]
			datos["dir"] = "abajo"
	if bandera("badajoz_a11") or bool(Datos.cfg("badajoz_viejo", false)):
		return
	datos["banderas"]["badajoz_a11"] = true
	datos["banderas"]["badajoz_mudado"] = true
	var m := str(datos["mapa"])
	if m == "badajoz" or m in MAPAS_IDOS or m in MAPAS_REHECHOS:
		datos["mapa"] = "badajoz"
		datos["x"] = DELANTE_DE_CASA[0]
		datos["y"] = DELANTE_DE_CASA[1]
		datos["dir"] = "abajo"
	for k in MAPAS_IDOS:
		if datos["visitados"].has(k):
			if k == "badajoz_v6":
				datos["visitados"]["badajoz"] = true
			datos["visitados"].erase(k)

func aplicar(d: Variant) -> bool:
	if typeof(d) != TYPE_DICTIONARY or typeof(d.get("equipo")) != TYPE_ARRAY:
		return false
	nueva()
	for k in ["nombre", "mapa", "dir", "ultima_sala"]:
		if typeof(d.get(k)) == TYPE_STRING:
			datos[k] = d[k]
	for k in ["x", "y", "pasos", "charla_visto", "reputacion"]:  # «reputacion»: 0 a 100 (codigo/reputacion.gd); si falta, vale 40
		if typeof(d.get(k)) in [TYPE_FLOAT, TYPE_INT]:
			datos[k] = int(d[k])
	for k in ["cuaderno", "banderas", "estudio"]:  # «estudio»: la guía de la Dra. Blanco (codigo/estudio.gd)
		if typeof(d.get(k)) == TYPE_DICTIONARY:
			datos[k] = d[k]
	if typeof(d.get("marcas")) == TYPE_DICTIONARY:
		datos["marcas"] = {}
		for k in d["marcas"]:
			datos["marcas"][str(k)] = str(d["marcas"][k])
	if typeof(d.get("misiones")) == TYPE_DICTIONARY:
		for k in d["misiones"]:
			if d["misiones"][k] in ["activa", "vuelta", "hecha"]:
				datos["misiones"][str(k)] = d["misiones"][k]
	elif bandera("inicial_elegido"):
		# Partidas de antes de las misiones: ya llevaban Cuaderno, así que la misión que lo da cuenta como hecha,
		# y conocen Badajoz (su casa) para poder volver por el mapa de la región.
		datos["banderas"]["cuaderno"] = true
		for mis in Datos.misiones:
			if str(mis.get("bandera", "")) == "cuaderno":
				datos["misiones"][str(mis["id"])] = "hecha"
		datos["visitados"]["badajoz"] = true
		_antigua = true
	if typeof(d.get("visitados")) == TYPE_DICTIONARY:
		for k in d["visitados"]:
			datos["visitados"][str(k)] = true
	# Carteles de sitio ya vistos enteros, y el último sitio con cartel por el que se ha pasado.
	datos["carteles"] = {}
	if typeof(d.get("carteles")) == TYPE_DICTIONARY:
		for k in d["carteles"]:
			datos["carteles"][str(k)] = true
	datos["sitio"] = str(d.get("sitio", "")) if typeof(d.get("sitio")) == TYPE_STRING else ""
	_mudar_badajoz()
	if typeof(d.get("objetos")) == TYPE_DICTIONARY:
		for k in d["objetos"]:
			if typeof(d["objetos"][k]) in [TYPE_FLOAT, TYPE_INT]:
				datos["objetos"][k] = max(0, int(d["objetos"][k]))
	for lista in ["equipo", "caja"]:
		if typeof(d.get(lista)) != TYPE_ARRAY:
			continue
		for cruda in d[lista]:
			var ind := sanear(cruda)
			if not ind.is_empty():
				datos[lista].append(ind)
	if typeof(d.get("nube")) == TYPE_DICTIONARY and typeof(d["nube"].get("nombre")) == TYPE_STRING and typeof(d["nube"].get("pin")) == TYPE_STRING:
		datos["nube"] = {"nombre": d["nube"]["nombre"], "pin": d["nube"]["pin"]}
	if typeof(d.get("atajo")) == TYPE_STRING:
		datos["atajo"] = d["atajo"]
	datos["corriendo"] = bool(d.get("corriendo", false)) if typeof(d.get("corriendo")) == TYPE_BOOL else false
	datos["guia"] = bool(d["guia"]) if typeof(d.get("guia")) == TYPE_BOOL else true  # flecha de la misión: encendida si no se dice otra cosa
	if typeof(d.get("mandos")) == TYPE_DICTIONARY and typeof(d["mandos"].get("x")) in [TYPE_FLOAT, TYPE_INT] and typeof(d["mandos"].get("y")) in [TYPE_FLOAT, TYPE_INT]:
		datos["mandos"] = {"x": clampf(float(d["mandos"]["x"]), 0.0, 1.0), "y": clampf(float(d["mandos"]["y"]), 0.0, 1.0)}  # «Colocar mandos»: dónde cae la cruceta
	if typeof(d.get("vibracion")) == TYPE_BOOL:
		datos["vibracion"] = d["vibracion"]  # botones del móvil: vibran si no se dice otra cosa
	if typeof(d.get("charla_muda")) == TYPE_BOOL:
		datos["charla_muda"] = d["charla_muda"]  # «Silenciar charla»: ni sonidito ni globito
	# Lo que se fue añadiendo después y no se leía al cargar: se perdía al volver a entrar (arreglado el 15-12). Solo se
	# coge si es del tipo que toca; si falta, cada cosa tiene su valor de siempre.
	for k in ["ahora_toca", "companera", "en_bici", "bellotas_deuda", "fantasma", "sin_retos", "amuleto", "rapido"]:
		if typeof(d.get(k)) == TYPE_BOOL:
			datos[k] = d[k]
	for k in ["lince_combates", "montanera_mejor", "nivel_cerezal_max", "nivel_cerezal_actual", "nivel_cerezal_claro"]:
		if typeof(d.get(k)) in [TYPE_FLOAT, TYPE_INT]:
			datos[k] = maxi(0, int(d[k]))
	for k in ["reputacion_dia", "maceta_dia", "entrada_salvaje"]:
		if typeof(d.get(k)) == TYPE_STRING:
			datos[k] = d[k]
	if typeof(d.get("minijuegos")) == TYPE_DICTIONARY:
		datos["minijuegos"] = d["minijuegos"]
	var fe = d.get("feria")  # la Barraca del tío Saturio: marcas propias y las que faltan por mandar (codigo/feria.gd)
	if typeof(fe) == TYPE_DICTIONARY and typeof(fe.get("marcas")) == TYPE_DICTIONARY and typeof(fe.get("pendientes")) == TYPE_ARRAY:
		datos["feria"] = fe
	# Misiones ya miradas en el menú (globito rojo). Las partidas de antes las dan todas por vistas.
	datos["misiones_vistas"] = d["misiones_vistas"] if typeof(d.get("misiones_vistas")) == TYPE_ARRAY else datos["misiones"].keys()
	if bandera("inicial_elegido"):
		dar_especiales()  # partidas guardadas antes de que existieran
	if _antigua and not datos["objetos"].has("perras"):
		datos["objetos"]["perras"] = int(Datos.cfg("perras_iniciales", 30))  # antes no había dinero
	_antigua = false
	while datos["equipo"].size() > 6:
		datos["caja"].append(datos["equipo"].pop_back())
	# PARTIDA SEGURA AL CAMBIAR DE VERSIÓN (acceso adelantado): la partida recuerda en qué paquete se guardó («mapas_de»:
	# pruebas o estable) y la huella del mapa donde estaba. Si ahora se abre con el otro paquete y ese mapa no existe
	# aquí o tiene otra forma (Badajoz), se amanece en casa: no se pierde nada, solo cambia el sitio.
	var de := str(d.get("mapas_de", "")) if typeof(d.get("mapas_de")) == TYPE_STRING else ""
	var huella := str(d.get("huella", "")) if typeof(d.get("huella")) == TYPE_STRING else ""
	var existe: bool = Datos.mapa(datos["mapa"]).has("filas")
	movida_de_sitio = false
	if not existe or (de != "" and de != mapas_de() and huella != "" and huella != Datos.huella(datos["mapa"])):
		movida_de_sitio = de != "" and de != mapas_de()
		datos["mapa"] = str(Datos.cfg("mapa_inicial", "casa"))
		datos["x"] = int(Datos.cfg("x_inicial", 4))
		datos["y"] = int(Datos.cfg("y_inicial", 4))
	anotar_paquete()
	return true

var movida_de_sitio := false  ## al cargar, la partida venía del otro paquete y su sitio no vale aquí: se ha puesto en casa

## De qué paquete son los mapas que se están jugando: «pruebas» (beta y acceso adelantado) o «estable».
func mapas_de() -> String:
	return "pruebas" if Nube.en_beta() else "estable"

## Apunta en la partida el paquete y la huella del mapa donde está (lo llama el mundo en cada casilla).
func anotar_paquete() -> void:
	datos["mapas_de"] = mapas_de()
	datos["huella"] = Datos.huella(str(datos["mapa"]))

## Deja una alimaña leída de un guardado o recibida de otro jugador en valores que el juego entiende. {} si no vale.
func sanear(ind: Variant) -> Dictionary:
	if typeof(ind) != TYPE_DICTIONARY or typeof(ind.get("especie")) != TYPE_STRING or not Datos.alimanas.has(ind["especie"]):
		return {}
	var num := func(clave: String, defecto: int) -> int:
		return int(ind[clave]) if typeof(ind.get(clave)) in [TYPE_FLOAT, TYPE_INT] else defecto
	var limpia := {"especie": ind["especie"], "mote": str(ind.get("mote", "")).substr(0, 12), "nivel": clampi(num.call("nivel", 1), 1, 100), "exp": 0, "vida": 0, "ataques": []}
	limpia["exp"] = max(0, num.call("exp", 0))
	if typeof(ind.get("ataques")) == TYPE_ARRAY:
		for a in ind["ataques"]:
			if typeof(a) == TYPE_STRING and Datos.ataques.has(a) and limpia["ataques"].size() < 4 and not limpia["ataques"].has(a):
				limpia["ataques"].append(a)
	if limpia["ataques"].is_empty():
		limpia["ataques"] = Alimana.ataques_a_nivel(limpia["especie"], limpia["nivel"])
	limpia["vida"] = clampi(num.call("vida", Alimana.vida_max(limpia)), 0, Alimana.vida_max(limpia))
	# Las guardadas antes de la tabla de ataques nueva no traen «sabe_hasta»: 0 = al subir de nivel repasa toda su lista.
	limpia["sabe_hasta"] = clampi(num.call("sabe_hasta", 0), 0, limpia["nivel"])
	return limpia

## Aparta un guardado que no se puede leer, para que no lo pise el siguiente «Guardar». Devuelve el nombre de la copia.
func apartar_guardado() -> String:
	var destino := ruta_guardado + ".ilegible-" + Time.get_datetime_string_from_system().replace(":", "").replace("-", "")
	if DirAccess.rename_absolute(ProjectSettings.globalize_path(ruta_guardado), ProjectSettings.globalize_path(destino)) != OK:
		return ""
	return destino.get_file()

## ¿Está encendida la flecha de la misión? (Menú > «Flecha de misión»; se guarda con la partida.)
func guia_activa() -> bool:
	return bool(datos.get("guia", true))

## ¿Se ve la línea «Ahora toca» arriba del mapa? (Menú > Ajustes; se guarda con la partida; encendida si no se dice otra cosa.)
func ahora_toca_activa() -> bool:
	return bool(datos.get("ahora_toca", true))

func bandera(nombre: String) -> bool:
	return bool(datos["banderas"].get(nombre, false))

## Leyendas del cuaderno recién conseguidas y todavía sin avisar (no se guarda: el mapa las avisa en cuanto queda libre).
var leyendas_nuevas: Array = []

func poner_bandera(nombre: String) -> void:
	if not bool(datos["banderas"].get(nombre, false)):
		for l in Datos.leyendas:
			if str(l.get("bandera", "")) == nombre:
				leyendas_nuevas.append(str(l.get("id", "")))
	datos["banderas"][nombre] = true
	if nombre == "cuaderno":
		# Al recibir el Cuaderno se apuntan las alimañas que ya se llevan.
		for ind in datos["equipo"] + datos["caja"]:
			if not bool(ind.get("copia_creador", false)):  # las copias del arca del creador no cuentan (codigo/arca.gd)
				datos["cuaderno"][ind["especie"]] = "capturada"

## Sin Cuaderno de campo no se apunta nada.
func tiene_cuaderno() -> bool:
	return bandera("cuaderno")

func marcar_vista(especie: String) -> void:
	load("res://codigo/estudio.gd").al_ver(especie)  # la guía: verla de día y de noche
	if tiene_cuaderno() and not datos["cuaderno"].has(especie):
		datos["cuaderno"][especie] = "vista"

func marcar_capturada(especie: String) -> void:
	if tiene_cuaderno():
		datos["cuaderno"][especie] = "capturada"
		load("res://codigo/estudio.gd").comprobar(especie)  # la guía: quizá ya tenía hecha su tarea

## Añade una alimaña: al equipo si hay hueco (6), si no a la caja del laboratorio. Devuelve dónde ha ido.
## Marca de campo de una especie en el Cuaderno («anillado», «con collar»).
func poner_marca(especie: String, marca: String) -> void:
	if not datos.has("marcas"):
		datos["marcas"] = {}
	datos["marcas"][especie] = marca

func marca_de(especie: String) -> String:
	return str(datos.get("marcas", {}).get(especie, ""))

## Suelta una alimaña de esa especie (la de menos nivel; antes las del arca que las del equipo). Devuelve si la había.
## Suelta la de menor nivel de esa especie (primero del arca). Nunca una marcada «mia» (ya era del jugador antes de la misión).
func soltar(especie: String) -> bool:
	for sitio in ["caja", "equipo"]:
		var k := -1
		for i in datos[sitio].size():
			if datos[sitio][i]["especie"] == especie and not bool(datos[sitio][i].get("mia", false)) and (k < 0 or int(datos[sitio][i]["nivel"]) < int(datos[sitio][k]["nivel"])):
				k = i
		if k >= 0 and (sitio == "caja" or datos["equipo"].size() > 1):
			datos[sitio].remove_at(k)
			return true
	return false

func aniadir(ind: Dictionary) -> String:
	marcar_capturada(ind["especie"])
	if datos["equipo"].size() < 6:
		datos["equipo"].append(ind)
		return "equipo"
	datos["caja"].append(ind)
	return "caja"

func curar_equipo() -> void:
	for ind in datos["equipo"]:
		Alimana.curar(ind)

func primera_en_pie() -> int:
	for i in datos["equipo"].size():
		if Alimana.en_pie(datos["equipo"][i]):
			return i
	return -1

## Da los objetos especiales que falten (los entrega la profesora con la inicial). Devuelve los nombres de los nuevos.
func dar_especiales() -> Array:
	var nuevos: Array = []
	for id in Datos.objetos:
		if str(id).begins_with("_") or cuantos(id) > 0 or str(Datos.objetos[id].get("clase", "")) in ["recuerdo", "calzado", "montura", "planta"]:
			continue  # un recuerdo (el pincel del lince) no se reparte: se gana. Las zapatillas se regalan en Badajoz y la bici llegará aparte.
		datos["objetos"][id] = 1
		nuevos.append(str(Datos.objetos[id].get("nombre", id)))
	if str(datos.get("atajo", "")) == "" and not especiales().is_empty():
		datos["atajo"] = especiales()[0]
	return nuevos

## Ids de los objetos especiales que se tienen y valen para el atajo rápido.
func especiales() -> Array:
	var r: Array = []
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "especial" and cuantos(id) > 0:
			r.append(id)
	return r

## Cuánto multiplica el paso lo que se lleva puesto. TRES VELOCIDADES (decisión de Javier, 14-12 18:16):
## a pie sin zapatillas 4 casillas por segundo (la de serie); con las zapatillas puestas, 7; en bici, 9.
func factor_paso() -> float:
	if Nube.creador and bool(datos.get("rapido", true)):
		return 4.5  # perfil de creador: andar rápido (18 casillas por segundo)
	if en_bici():
		return factor_bici()
	if not bool(datos.get("corriendo", false)):
		# Con las zapatillas quitadas se anda despacio (modo lento). Quien aún no tiene zapatillas, al paso de siempre.
		return clampf(float(Datos.cfg("paso_lento", 0.55)), 0.3, 1.0) if tiene_calzado() else 1.0
	var f := 1.0
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado" and cuantos(id) > 0:
			f = max(f, float(Datos.objetos[id].get("velocidad", 1.0)))
	return f

## La bici: la tercera velocidad, siempre por encima de las zapatillas (datos/config.json, «velocidad_bici»).
func factor_bici() -> float:
	var zap := 1.0
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado":
			zap = max(zap, float(Datos.objetos[id].get("velocidad", 1.0)))
	return maxf(float(Datos.cfg("velocidad_bici", 2.25)), zap + 0.25)

## ¿Va montado en la bici? (La bici todavía no se consigue en ningún sitio: llega con su encargo.)
func en_bici() -> bool:
	return bool(datos.get("en_bici", false)) and cuantos("bici") > 0

func tiene_calzado() -> bool:
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado" and cuantos(id) > 0:
			return true
	return false

func cuantos(objeto: String) -> int:
	return int(datos["objetos"].get(objeto, 0))

func sumar(objeto: String, n: int) -> void:
	if n < 0 and Nube.creador:
		return  # perfil de creador: nada se gasta
	datos["objetos"][objeto] = max(0, cuantos(objeto) + n)
	if n > 0:
		load("res://codigo/herbario.gd").al_coger(objeto)  # el herbario: las plantas que se cogen se apuntan solas
