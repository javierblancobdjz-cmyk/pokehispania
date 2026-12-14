extends RefCounted
## «NUEVO EN TU BETA» (D-POKEHISPANIA-NOVEDADES-BETA, 14-12): la hoja que ve el creador al entrar tras cada subida a
## la beta, con qué hay nuevo, dónde probarlo y qué mirar.
##  - Cada publicación en beta sube el tercer número (v0.6.1, v0.6.2…): línea 3 de datos/version.txt. Lo pone
##    herramientas/publicar_web.sh, que no publica si faltan las líneas de ese número en datos/novedades_beta.json.
##  - datos/novedades_beta.json: «0.6.1» → lista de puntos {que, donde, mirar, mapa (opcional: «id columna,fila»)}.
##    Los escribe el Mac en cada subida, en lenguaje de Javier.
##  - Sale sola una vez por subida y aparato (user://novedades_beta.json), solo con la marca de creador del servidor
##    y solo en la versión beta. Si hubo varias subidas sin abrir, salen juntas, la más nueva arriba.
##  - Cada punto con mapa lleva «Llévame allí». Abajo, «Ver en el Panel» y «¡A probar!».
##  - Se vuelve a ver en Modo creador > Decidir y corregir > «Novedades de la beta».

const Version = preload("res://codigo/version.gd")
const UI = preload("res://codigo/ui.gd")
const RUTA := "res://datos/novedades_beta.json"

static var ruta_vistas := "user://novedades_beta.json"   ## "" = ni se lee ni se guarda
static var datos_de_prueba = null                        ## solo para las pruebas: hace de datos/novedades_beta.json
static var _datos = null

static func todas() -> Dictionary:
	if datos_de_prueba != null:
		return datos_de_prueba
	if _datos == null:
		_datos = {}
		if FileAccess.file_exists(RUTA):
			var d = JSON.parse_string(FileAccess.get_file_as_string(RUTA))
			if d is Dictionary:
				_datos = d
	return _datos

## Puntos de una subida («0.6.2»): [{que, donde, mirar, mapa}]. [] si no hay.
static func puntos(v: String) -> Array:
	var l = todas().get(v, [])
	var r: Array = []
	if l is Array:
		for p in l:
			if p is Dictionary and str(p.get("que", "")) != "":
				r.append(p)
	return r

## El tercer número de «0.6.2» si es de la versión de este paquete («0.6»); si no, -1.
static func _n(v: String) -> int:
	var base := Version.numero() + "."
	if not v.begins_with(base) or not v.substr(base.length()).is_valid_int():
		return -1
	return int(v.substr(base.length()))

## Última subida vista en este aparato («0.6.2»), o "".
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
		f.store_string(JSON.stringify({"vista": Version.numero_beta()}))

## Las subidas de esta versión que tienen puntos, la más nueva primero. solo_nuevas: las posteriores a la última vista.
static func subidas(solo_nuevas: bool) -> Array:
	var tope := Version.beta_n()
	var desde := maxi(0, _n(vista())) if solo_nuevas else 0
	var r: Array = []
	for n in range(tope, desde, -1):
		var v := "%s.%d" % [Version.numero(), n]
		if not puntos(v).is_empty():
			r.append(v)
	return r

## ¿Toca enseñarla sola? Con la marca del servidor, en la beta, y con alguna subida sin ver.
static func toca() -> bool:
	return Nube.creador and Nube.en_beta() and ruta_vistas != "" and not subidas(true).is_empty()

const POR_PAGINA := 3   ## puntos por pantalla: la hoja del móvil no se desliza, así que se pasa de tres en tres

## Todos los puntos de esas subidas, en orden: [{v, i, de, p}].
static func lista(versiones: Array) -> Array:
	var r: Array = []
	for v in versiones:
		var l: Array = puntos(str(v))
		for i in l.size():
			r.append({"v": str(v), "i": i + 1, "de": l.size(), "p": l[i]})
	return r

## Las filas de la hoja (tema del modo creador): por cada punto, qué es y dónde, y debajo qué mirar. De tres en tres
## puntos; si hay más, una fila para pasar a los siguientes. Al final, «Ver en el Panel».
static func filas(versiones: Array, pagina: int = 0) -> Array:
	var todos: Array = lista(versiones)
	var paginas := maxi(1, int(ceil(todos.size() / float(POR_PAGINA))))
	pagina = clampi(pagina, 0, paginas - 1)
	var r: Array = []
	for k in range(pagina * POR_PAGINA, mini(todos.size(), (pagina + 1) * POR_PAGINA)):
		var e: Dictionary = todos[k]
		var p: Dictionary = e["p"]
		var bloque := "v%s · %d de %d" % [e["v"], e["i"], e["de"]]
		var mapa := str(p.get("mapa", ""))
		r.append({"id": "punto", "bloque": bloque, "titulo": str(p["que"]), "ayuda": "Dónde: " + str(p.get("donde", "")), "icono": [UI.PIZARRA, "flecha"], "tipo": "abre", "mapa": mapa, "que": str(p["que"])})
		r.append({"id": "punto", "bloque": bloque, "titulo": "Qué mirar", "ayuda": str(p.get("mirar", "")), "icono": [UI.MIEL, "visto"], "tipo": "abre", "mapa": mapa, "que": str(p["que"])})
	if paginas > 1:
		var quedan := todos.size() - (pagina + 1) * POR_PAGINA
		if quedan > 0:
			r.append({"id": "pagina", "bloque": "Y además", "titulo": "Ver las siguientes", "ayuda": "Vas por la %d de %d. Quedan %d más." % [mini(todos.size(), (pagina + 1) * POR_PAGINA), todos.size(), quedan], "icono": [UI.PIZARRA, "flecha"], "tipo": "abre"})
		else:
			r.append({"id": "pagina", "bloque": "Y además", "titulo": "Volver a las primeras", "ayuda": "Ya las has visto todas: son %d." % todos.size(), "icono": [UI.PIZARRA, "flecha"], "tipo": "abre"})
	r.append({"id": "panel", "bloque": "Y además", "titulo": "Ver en el Panel", "ayuda": "Dale «Vale» o «A corregir» a cada cosa.", "icono": [UI.OLIVA, "visto"], "tipo": "abre"})
	return r

static func titulo(versiones: Array) -> String:
	return "Nuevo en tu beta · v" + (str(versiones[0]) if not versiones.is_empty() else Version.numero_beta())

## «badajoz_v6 85,3» → [id, columna, fila], o [] si no vale.
static func destino(mapa: String) -> Array:
	var t := mapa.strip_edges().split(" ", false)
	if t.size() != 2 or Datos.mapa(t[0]).is_empty():
		return []
	var c := t[1].split(",")
	if c.size() != 2 or not c[0].is_valid_int() or not c[1].is_valid_int():
		return []
	return [t[0], int(c[0]), int(c[1])]

## Enseña la hoja. Devuelve true si ha saltado a un mapa («Llévame allí»).
static func ver(P, versiones: Array) -> bool:
	if versiones.is_empty():
		await P.decir("Todavía no hay novedades apuntadas para esta beta.")
		return false
	var sel := 0
	var pagina := 0
	var paginas := maxi(1, int(ceil(lista(versiones).size() / float(POR_PAGINA))))
	while true:
		var fl: Array = filas(versiones, pagina)
		var ops: Array = []
		for f in fl:
			ops.append(str(f["titulo"]))
		ops.append("¡A probar!")
		var sub := "Lo que ha subido el Mac desde la última vez. Toca un punto para ir a probarlo."
		var op: int = await P.elegir("", ops, true, sel, {"creador": {"titulo": titulo(versiones), "sub": sub, "filas": fl}})
		if op < 0 or op >= fl.size():
			return false
		sel = op
		var f: Dictionary = fl[op]
		if str(f["id"]) == "pagina":
			pagina = (pagina + 1) % paginas
			sel = 0
			continue
		if str(f["id"]) == "panel":
			await load("res://codigo/panel_beta.gd").abrir(P)
			continue
		var d := destino(str(f.get("mapa", "")))
		if d.is_empty():
			await P.decir("Esto no está en un sitio del mapa: se prueba desde %s." % str(fl[op - (op % 2)]["ayuda"]).trim_prefix("Dónde: ").trim_suffix("."))
			continue
		var k: int = await P.elegir(str(f["que"]), ["Llévame allí", "Atrás"], true, 0)
		if k == 0:
			P.mundo.cargar_mapa(d[0], d[1], d[2], "abajo")
			P.mundo.desatascar()
			Partida.guardar_solo()
			return true
	return false

## Al entrar en la partida: espera a que el servidor diga si es la de creador y, si toca, enseña la hoja una vez.
static func al_entrar(P) -> void:
	if Partida.args.has("prueba") and ruta_vistas.begins_with("user://"):
		return  # las pruebas no tocan lo apuntado en el aparato (la suya pone su propio fichero)
	for i in 600:  # hasta unos 20 segundos: lo que tarde en contestar el servidor
		if Nube.creador:
			break
		await P.get_tree().create_timer(0.033).timeout
	if not toca():
		return
	while not P.pila.is_empty() or P.mundo.bloqueado or not P.mundo.visible:
		await P.get_tree().create_timer(0.2).timeout   # no se pisa un diálogo ni un combate: espera a que acabe
	if not toca():
		return
	P.mundo.bloqueado = true
	var nuevas: Array = subidas(true)
	marcar_vista()
	await ver(P, nuevas)
	P.mundo.bloqueado = false
