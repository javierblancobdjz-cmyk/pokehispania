extends Node
## Lee todos los ficheros de datos/. Nada del contenido del juego vive en el código.

## Los efectos que entiende el combate (codigo/alimana.gd). Columna «efecto» de datos/ataques.csv.
const EFECTOS := ["baja_ataque", "baja_defensa", "baja_precision", "sube_ataque", "sube_defensa", "primero", "cura_mitad", "aturde"]
const NUMERICAS := ["nivel_evolucion", "vida", "ataque", "defensa", "velocidad", "potencia", "precision"]

var config := {}
var alimanas := {}
var orden_alimanas: Array = []
var ataques := {}
var carteles := {}  ## carteles de presentación de cada sitio (datos/carteles.json)
var tipos := {}
var casillas := {}
var encuentros := {}
var objetos := {}
var misiones: Array = []
var tienda := {}
var region := {}
var leyendas: Array = []   ## leyendas del cuaderno de campo (datos/leyendas.json)
var personas := {}   ## id de persona -> {nombre, mapa, x, y}; sale de los mapas (herramientas/misiones.py aplicar)
var _mapas := {}

func _ready() -> void:
	cargar()

## Si junto al ejecutable hay una carpeta datos/, manda sobre la de dentro del juego:
## así se puede añadir una alimaña a una versión ya exportada.
func ruta(rel: String) -> String:
	if not OS.has_feature("editor"):
		var fuera := OS.get_executable_path().get_base_dir().path_join("datos").path_join(rel)
		if FileAccess.file_exists(fuera):
			return fuera
	return "res://datos/" + rel

func leer_json(rel: String) -> Variant:
	var f := FileAccess.open(ruta(rel), FileAccess.READ)
	if f == null:
		push_error("No se puede leer datos/" + rel)
		return {}
	var d = JSON.parse_string(f.get_as_text())
	if d == null:
		push_error("JSON mal formado: datos/" + rel)
		return {}
	return d

func leer_tabla(rel: String) -> Array:
	var filas: Array = []
	var f := FileAccess.open(ruta(rel), FileAccess.READ)
	if f == null:
		push_error("No se puede leer datos/" + rel)
		return filas
	# Excel en español guarda con punto y coma: se mira la cabecera para saber el separador.
	var primera := f.get_line()
	var sep := ";" if primera.count(";") > primera.count(",") else ","
	f.seek(0)
	var cab := f.get_csv_line(sep)
	if cab.size() > 0:
		cab[0] = cab[0].trim_prefix("\ufeff")
	while not f.eof_reached():
		var l := f.get_csv_line(sep)
		if l.size() < 2 or l[0].strip_edges() == "" or l[0].begins_with("#"):
			continue
		var d := {}
		for i in cab.size():
			var clave := cab[i].strip_edges()
			var v: String = l[i].strip_edges() if i < l.size() else ""
			if clave in NUMERICAS:
				d[clave] = int(v) if v.is_valid_int() else 0
			else:
				d[clave] = v
		filas.append(d)
	return filas

func cargar() -> void:
	config = leer_json("config.json")
	tipos = leer_json("tipos.json")
	casillas = leer_json("casillas.json")
	encuentros = leer_json("encuentros.json")
	objetos = leer_json("objetos.json")
	tienda = leer_json("tienda.json")
	region = leer_json("region.json")
	leyendas = leer_json("leyendas.json").get("leyendas", []) if FileAccess.file_exists(ruta("leyendas.json")) else []
	carteles = leer_json("carteles.json").get("sitios", {}) if FileAccess.file_exists(ruta("carteles.json")) else {}
	var mis = leer_json("misiones.json")
	misiones = mis.get("misiones", []) if typeof(mis) == TYPE_DICTIONARY else []
	personas = mis.get("personas", {}) if typeof(mis) == TYPE_DICTIONARY else {}
	ataques.clear()
	for a in leer_tabla("ataques.csv"):
		a["efecto"] = str(a.get("efecto", "")).strip_edges().to_lower()  # tablas de antes, sin la columna: sin efecto
		if a["efecto"] != "" and not (a["efecto"] in EFECTOS):
			push_warning("Efecto desconocido «%s» en el ataque %s: no hará nada" % [a["efecto"], a["id"]])
		ataques[a["id"]] = a
	# Qué es cada ataque, en una frase (fichero aparte para no tocar la tabla): menú de ataques y «?» del combate.
	if FileAccess.file_exists(ruta("ataques_descripciones.csv")):
		for fila in leer_tabla("ataques_descripciones.csv"):
			if ataques.has(fila["id"]):
				ataques[fila["id"]]["descripcion"] = str(fila.get("descripcion", ""))
	alimanas.clear()
	orden_alimanas.clear()
	for a in leer_tabla("alimanas.csv"):
		var lista: Array = []
		for trozo in str(a.get("ataques", "")).split("|", false):
			var p := trozo.split(":")
			var id_atq := p[0].strip_edges()
			if not ataques.has(id_atq):
				push_warning("Ataque desconocido «%s» en la alimaña %s" % [id_atq, a["id"]])
				continue
			lista.append({"id": id_atq, "nivel": int(p[1]) if p.size() > 1 else 1})
		if lista.is_empty():
			lista.append({"id": ataques.keys()[0], "nivel": 1})
		a["aprende"] = lista
		a["capturable"] = str(a.get("capturable", "si")).to_lower() != "no"
		for clave in ["vida", "ataque", "defensa", "velocidad"]:
			if int(a.get(clave, 0)) <= 0:
				a[clave] = 50
		alimanas[a["id"]] = a
		orden_alimanas.append(a["id"])
	_mapas.clear()

func mapa(id: String) -> Dictionary:
	if not _mapas.has(id) and id.begins_with("cerezal_"):
		_mapas[id] = load("res://codigo/cerezal.gd").genera(maxi(6, int(id.trim_prefix("cerezal_"))))  # niveles sin fin: sin fichero
	if not _mapas.has(id):
		var m = leer_json("mapas/%s.json" % id)
		for o in m.get("objetos", []):
			o["x"] = int(o["x"]); o["y"] = int(o["y"])
		for s in m.get("salidas", []):
			for k in ["x", "y", "ax", "ay"]:
				s[k] = int(s[k])
		_mapas[id] = m
	return _mapas[id]

## Huella de la forma de un mapa (sus filas de casillas): cambia si el mapa cambia de forma. "" si no existe.
var _huellas := {}
func huella(id: String) -> String:
	if not _huellas.has(id):
		var m := mapa(id)
		_huellas[id] = str(str(m["filas"]).hash()) if m.has("filas") else ""
	return _huellas[id]

## Un artículo de la tienda por su id ({} si no existe).
func articulo(id: String) -> Dictionary:
	for a in tienda.get("articulos", []):
		if a.get("id", "") == id:
			return a
	return {}

func cfg(clave: String, defecto: Variant = null) -> Variant:
	return config.get(clave, defecto)

func eficacia(tipo_ataque: String, tipo_defensor: String) -> float:
	var tabla: Dictionary = tipos.get("eficacia", {})
	return float(tabla.get(tipo_ataque, {}).get(tipo_defensor, 1.0))

func nombre_tipo(t: String) -> String:
	return str(tipos.get("nombres", {}).get(t, t.capitalize()))

func color_tipo(t: String) -> Color:
	return Color(str(tipos.get("colores", {}).get(t, "a8b5b2")))

func nombre_rareza(r: String) -> String:
	return {"comun": "Común", "rara": "Rara", "muy_rara": "Muy rara", "extinta": "Extinta"}.get(r, r)

func es_de_noche() -> bool:
	if _noche_forzada != -1:
		return _noche_forzada == 1
	var h: int = Time.get_datetime_dict_from_system()["hour"]
	return h >= int(cfg("hora_noche", 20)) or h < int(cfg("hora_dia", 7))

var _noche_forzada := -1  # -1 reloj real; 0 día; 1 noche (para pruebas)

## ¿Es ahora amanecer o atardecer? (config.json, «crepusculo»: [desde, hasta) en horas enteras del aparato)
## Sin ese apartado en config.json, cuenta como crepúsculo a cualquier hora.
func es_crepusculo() -> bool:
	var h: int = Time.get_datetime_dict_from_system()["hour"] if _hora_forzada < 0 else _hora_forzada
	var c = cfg("crepusculo", {})
	if not (c is Dictionary) or (not c.has("amanecer") and not c.has("atardecer")):
		return true
	for tramo in ["amanecer", "atardecer"]:
		var r = c.get(tramo, [])
		if r is Array and r.size() == 2 and h >= int(r[0]) and h < int(r[1]):
			return true
	return false

var _hora_forzada := -1  # -1 reloj real; 0..23 la hora que se quiera (para pruebas)

## ¿Es ahora el amanecer? (config.json, «crepusculo» > «amanecer»). Lo usan «hora: amanecer» (la Hombrera del castillo).
func es_amanecer() -> bool:
	var h: int = Time.get_datetime_dict_from_system()["hour"] if _hora_forzada < 0 else _hora_forzada
	var c = cfg("crepusculo", {})
	var r = c.get("amanecer", [6, 9]) if c is Dictionary else [6, 9]
	return r is Array and r.size() == 2 and h >= int(r[0]) and h < int(r[1])

## ¿Es verano? (config.json, «verano»: [primer mes, último mes] del calendario del aparato; de junio a septiembre).
## Lo usa «solo_verano» en datos/encuentros.json: el Abantillo (alimoche), que pasa el invierno en África.
func es_verano() -> bool:
	var m: int = Time.get_datetime_dict_from_system()["month"] if _mes_forzado < 0 else _mes_forzado
	var r = cfg("verano", [6, 9])
	return r is Array and r.size() == 2 and m >= int(r[0]) and m <= int(r[1])

var _mes_forzado := -1  # -1 calendario real; 1..12 el mes que se quiera (para pruebas)

## ¿Puede salir ahora ese encuentro de datos/encuentros.json? («solo_noche», «solo_verano»)
func encuentro_ahora(e: Dictionary) -> bool:
	if e.get("solo_noche", false) and not es_de_noche():
		return false
	if e.get("solo_verano", false) and not es_verano():
		return false
	return true
