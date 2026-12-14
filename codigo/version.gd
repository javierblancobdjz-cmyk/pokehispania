extends RefCounted
## Versión numerada para los jugadores (v0.5, v0.6…) y hoja de «Novedades».
##  - datos/version.txt: primera línea, el sello de la publicación («14-12 19:04»); segunda, el número («v0.5»).
##    Tercera, cuántas subidas a la beta lleva ese número (la beta enseña «v0.6.3 beta»; ver codigo/novedades_beta.gd).
##    El número es el del próximo paso a todos: la beta enseña «v0.X beta» y, cuando Javier dice «pásalo a todos»,
##    ese mismo paquete pasa a ser la «v0.X» (herramientas/pasar_a_todos.sh sube luego el número del fuente).
##  - datos/novedades.json: número → de 3 a 6 líneas cortas en lenguaje de jugador. Se rellena en cada paso a todos.
##  - La hoja «En esta actualización» sale sola a todos al abrir el juego, una vez por versión y por aparato
##    (user://novedades.json), y se puede
##    volver a ver en el Menú («Novedades · v0.X»).

const RUTA := "res://datos/version.txt"
const RUTA_NOVEDADES := "res://datos/novedades.json"
const NOMBRE := "PokeHispania"

static var ruta_vistas := "user://novedades.json"  ## "" = ni se lee ni se guarda (las pruebas)
static var numero_de_prueba := ""                  ## solo para las pruebas: hace de número de este paquete
static var beta_de_prueba := -1                    ## solo para las pruebas: hace de número de subida a la beta
static var _nov = null

static func _lineas() -> PackedStringArray:
	if not FileAccess.file_exists(RUTA):
		return PackedStringArray()
	return FileAccess.get_file_as_string(RUTA).strip_edges().split("\n")

## Sello de la publicación que se está jugando («14-12 19:04»), o "".
static func sello() -> String:
	var l := _lineas()
	return l[0].strip_edges() if l.size() > 0 else ""

## Número sin la «v» («0.5»), o "" si el paquete no lo lleva.
static func numero() -> String:
	if numero_de_prueba != "":
		return numero_de_prueba
	var l := _lineas()
	return l[1].strip_edges().trim_prefix("v") if l.size() > 1 else ""

## Cuántas subidas a la beta lleva esta versión (línea 3 de datos/version.txt): la beta se llama «v0.6.3 beta».
## Lo sube herramientas/publicar_web.sh en cada publicación y vuelve a empezar con cada versión para todos.
static func beta_n() -> int:
	if beta_de_prueba >= 0:
		return beta_de_prueba
	var l := _lineas()
	return int(l[2].strip_edges()) if l.size() > 2 and l[2].strip_edges().is_valid_int() else 0

## «0.6.3»: el número con la subida a la beta ("0.6" si aún no hay ninguna).
static func numero_beta() -> String:
	return numero() + ("." + str(beta_n()) if beta_n() > 0 else "")

## «v0.5» para todos y «v0.5.3 beta» en la versión beta. "" sin número.
static func corta() -> String:
	var n := numero()
	if n == "":
		return ""
	return "v" + (numero_beta() + " beta" if Nube.en_beta() else n)

## «PokeHispania v0.5» (lo que se enseña en el título).
static func rotulo() -> String:
	return NOMBRE if corta() == "" else NOMBRE + " " + corta()

## Líneas de novedades de un número (el de este paquete si no se dice otro). [] si no hay.
static func novedades(n: String = "") -> Array:
	if _nov == null:
		_nov = {}
		if FileAccess.file_exists(RUTA_NOVEDADES):
			var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA_NOVEDADES))
			if d is Dictionary:
				_nov = d
	var l = _nov.get(n if n != "" else numero(), [])
	return l if l is Array else []

## El número más alto, sin pasar del de este paquete, que tiene novedades apuntadas ("" si ninguno). La beta lleva el
## número de la versión siguiente, que aún no las tiene: en el Menú se enseñan las de la última que salió.
static func ultima_con_novedades() -> String:
	novedades()
	var mejor := ""
	for k in _nov:
		if str(k).begins_with("_") or not (_nov[k] is Array) or (_nov[k] as Array).is_empty():
			continue
		if _orden(str(k)) <= _orden(numero()) and (mejor == "" or _orden(str(k)) > _orden(mejor)):
			mejor = str(k)
	return mejor

static func _orden(n: String) -> int:
	var p := n.split(".")
	return int(p[0]) * 1000 + (int(p[1]) if p.size() > 1 else 0)

## Última versión cuyas novedades se han visto en este aparato ("" si ninguna).
static func vista() -> String:
	if ruta_vistas == "" or not FileAccess.file_exists(ruta_vistas):
		return ""
	var d = JSON.parse_string(FileAccess.get_file_as_string(ruta_vistas))
	return str(d.get("vista", "")) if d is Dictionary else ""

static func marcar_vista() -> void:
	if ruta_vistas == "":
		return
	var f := FileAccess.open(ruta_vistas, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"vista": numero()}))

## ¿Toca enseñar la hoja al abrir? Hay novedades de esta versión y en este aparato no se han visto.
static func toca() -> bool:
	return ruta_vistas != "" and numero() != "" and not novedades().is_empty() and vista() != numero()

## La hoja del tema común (formato de Javier, 14-12 19:06): «En esta actualización», debajo y pequeño
## «PokeHispania v0.X», las novedades en lista numerada (1, 2, 3…) y el botón «¡A jugar!».
static func hoja(n: String = "") -> Dictionary:
	if n == "":
		n = numero()
	var filas: Array = []
	var k := 0
	for l in novedades(n):
		k += 1
		var s := str(l)
		var c := s.find(": ")
		# «Título corto: detalle»: el título en grande, con su número, y el detalle debajo.
		if c > 0 and c <= 30:
			filas.append({"titulo": "%d. %s" % [k, s.substr(0, c)], "sub": s.substr(c + 2, 1).to_upper() + s.substr(c + 3)})
		else:
			filas.append({"titulo": "%d. %s" % [k, s], "sub": ""})
	return {"titulo": "En esta actualización", "dato": NOMBRE + " v" + n, "filas": filas, "fila_de_pagina": [-1], "boton": "¡A jugar!"}

## Enseña la hoja y espera a «¡A jugar!».
static func ver(P) -> void:
	var n := ultima_con_novedades()
	if n == "":
		await P.decir("Esta versión no trae novedades apuntadas.")
		return
	await P.decir([" · ".join(PackedStringArray(novedades(n)))], {}, {"hoja": hoja(n)})

## Al abrir el juego, antes de entrar en la partida: la hoja, si toca. Sale a todos, una vez por versión y aparato.
static func al_abrir(P) -> void:
	if Partida.args.has("prueba") and ruta_vistas.begins_with("user://"):
		return  # las pruebas no tocan lo apuntado en el aparato (la suya pone su propio fichero)
	if not toca():
		return
	await ver(P)
	marcar_vista()
