extends RefCounted
## Los cuatro guardianes (15-12, solo beta; D-POKEHISPANIA-GUARDIANES). Textos aprobados por Javier el 14-12, en
## datos/guardianes.json. El grabado del museo de la Alcazaba se lee con el 75 % de la guía y abre la búsqueda. Cada
## guardián es un combate del mapa que no se puede capturar («red_inutil: si») y se va a los seis turnos («huye_turnos»),
## como el Viejo del Risco; lleva «guardian: <id>» y solo se ve con la búsqueda abierta, la reputación mínima y lo que pida.
## Al ganarle deja un poder para siempre (bandera poder_…): Desde arriba, Vista larga, Rastreo y Vadear.

const Rep = preload("res://codigo/reputacion.gd")
const RAREZA := {"comun": 0, "poco_comun": 1, "rara": 2, "muy_rara": 3, "legendaria": 4}

static var _cfg: Dictionary = {}
static var _enc: Dictionary = {}
static var _brillos: Array = []      ## casillas de objetos escondidos que brillan (Vista larga)
static var _brillos_fin := 0
static var _pasos: Array = []        ## pasos ocultos a la vista (Desde arriba)
static var _pasos_fin := 0
static var _huellas: Array = []      ## camino de huellas (Rastreo)
static var _huellas_fin := 0

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://datos/guardianes.json"))
	return _cfg

static func lista() -> Array:
	return cfg()["guardianes"]

static func de(id: String) -> Dictionary:
	for g in lista():
		if str(g["id"]) == id:
			return g
	return {}

static func abierta() -> bool:
	return Partida.bandera("guardianes_abierta")

static func vencido(g: Dictionary) -> bool:
	return Partida.bandera("vencido_" + str(g["id"]))

static func hoy() -> String:
	return Time.get_date_string_from_system()

static func asustado(g: Dictionary) -> bool:
	return str(Partida.datos.get("guardian_susto_" + str(g["id"]), "")) == hoy()

## Lo que le falta al jugador para que salga ("" = nada).
static func falta(g: Dictionary) -> String:
	if Rep.valor() < int(g["reputacion"]):
		return "reputación %d" % int(g["reputacion"])
	for b in g.get("necesita", []):
		if not Partida.bandera(str(b)):
			return str(g.get("falta", "algo por hacer"))
	return ""

## ¿Se ve en el mapa la cosa «guardian: id»? (mundo.objeto_visible)
static func visible(o: Dictionary) -> bool:
	var g := de(str(o.get("guardian", "")))
	if g.is_empty():
		return true
	return abierta() and not vencido(g) and not asustado(g) and falta(g) == ""

## El Viejo del Risco no lleva «guardian:» (sale como encuentro de la hierba): su reputación mínima se pregunta aquí.
static func deja_salir(id: String) -> bool:
	var g := de(id)
	return g.is_empty() or Rep.valor() >= int(g["reputacion"])

# ---------------------------------------------------------------- el grabado del museo

static func guion_grabado(M, _o: Dictionary) -> void:
	var P = M.principal
	var c := cfg()
	if abierta():
		await P.decir(str(c["grabado_despues"]))
		return
	if load("res://codigo/estudio.gd").porcentaje() < float(c.get("guia_minima", 75)):
		await P.decir(str(c["grabado_antes"]))
		return
	await P.decir(c["grabado"])
	Partida.poner_bandera("guardianes_abierta")
	print("GUARDIANES se abre la búsqueda")
	# A quien ya conoció al Viejo del Risco antes de leer el grabado, su poder le llega ahora.
	for g in lista():
		if vencido(g) and not Partida.bandera(str(g["poder"])):
			Partida.poner_bandera(str(g["poder"]))
			await P.decir("Ya conocías a %s. %s" % [str(g["nombre"]), str(g["texto_poder"])])
	await P.decir("Misión nueva: «Los cuatro guardianes». En Menú → Misiones sale cada uno con la reputación que pide.")
	Partida.guardar_solo()

# ---------------------------------------------------------------- al ganar

## Lo que se añade a lo que se dice al ganar el combate de la cosa «o» (mundo._guion_combate).
static func al_vencer(o: Dictionary) -> Array:
	var g := de(str(o.get("guardian", o.get("id", ""))))
	if g.is_empty() or Partida.bandera(str(g["poder"])):
		return []
	if not abierta() and str(g["id"]) == "viejo_risco":
		return []  # sin haber leído el grabado, el lince es solo el lince; el poder llega al leerlo
	var t: Array = []
	for x in g.get("texto_ganar", []):
		t.append(str(x))
	Partida.poner_bandera(str(g["poder"]))
	t.append(str(g["texto_poder"]))
	print("GUARDIANES poder ", g["poder"])
	if todos() and not Partida.bandera("guardianes_cierre"):
		Partida.poner_bandera("guardianes_cierre")
		for x in cfg()["cierre"]:
			t.append(str(x))
	return t

static func todos() -> bool:
	for g in lista():
		if not Partida.bandera(str(g["poder"])):
			return false
	return true

## Quien da noticia de un guardián desde otro sitio (Cipriano, de la Reina): «avisa_guardian: id» y «texto_avisa:».
static func avisa(M, o: Dictionary) -> void:
	var g := de(str(o.get("avisa_guardian", "")))
	if g.is_empty() or not abierta() or vencido(g):
		return
	await M.principal.decir(M._trozos(o.get("texto_avisa", "")))

# ---------------------------------------------------------------- no se llega corriendo

static func al_pisar(M) -> void:
	if not abierta():
		return
	for o in M.mapa.get("objetos", []):
		var g := de(str(o.get("guardian", "")))
		if g.is_empty() or not bool(g.get("sin_correr", false)) or not M.objeto_visible(o):
			continue
		if M.modo_de_ir() == "despacio" or absi(int(o["x"]) - M.jx) + absi(int(o["y"]) - M.jy) > 5:
			continue
		Partida.datos["guardian_susto_" + str(g["id"])] = hoy()
		print("GUARDIANES se asusta ", g["id"])
		M.bloqueado = true
		await M.principal.decir(str(g["texto_susto"]))
		M.bloqueado = false
		M.queue_redraw()
		Partida.guardar_solo()

# ---------------------------------------------------------------- los poderes

static func _ahora() -> int:
	return Time.get_ticks_msec()

## Al entrar en un mapa: Vista larga (brillan los objetos escondidos) y Rastreo (huellas hacia la alimaña más rara).
static func al_cargar(M) -> void:
	_brillos.clear()
	_pasos.clear()
	_huellas.clear()
	if Partida.bandera("poder_vista_larga"):
		for o in M.mapa.get("objetos", []):
			if str(o.get("tipo", "")) == "objeto" and str(o.get("oculto", "")) == "si" and M.objeto_visible(o):
				_brillos.append(Vector2i(int(o["x"]), int(o["y"])))
		_brillos_fin = _ahora() + 3000
	if Partida.bandera("poder_rastreo"):
		_huellas = rastro(M)
		_huellas_fin = _ahora() + 7000

## La alimaña más rara que sale en este mapa y la letra de su hierba: [especie, letra] o [].
static func mas_rara(M) -> Array:
	if _enc.is_empty():
		_enc = JSON.parse_string(FileAccess.get_file_as_string("res://datos/encuentros.json"))
	var mejor: Array = []
	var nota := -1.0
	var zonas = M.mapa.get("encuentros", {})
	if not (zonas is Dictionary):
		return []
	for letra in zonas:
		for e in _enc.get(str(zonas[letra]), []):
			var esp := str(e.get("id", ""))
			if not Datos.alimanas.has(esp):
				continue
			var n := float(RAREZA.get(str(Datos.alimanas[esp].get("rareza", "comun")), 0)) + 1.0 / (2.0 + float(e.get("peso", 1)))
			if n > nota:
				nota = n
				mejor = [esp, str(letra)]
	return mejor

## Camino de casillas, andando, desde el jugador hasta la hierba donde vive la más rara (una huella cada dos pasos).
static func rastro(M) -> Array:
	var m := mas_rara(M)
	if m.is_empty():
		return []
	var ini := Vector2i(M.jx, M.jy)
	# Lo que estorba se mira una sola vez (preguntar casilla a casilla por las cosas del mapa era lento).
	var tapado := {}
	for o in M.mapa.get("objetos", []):
		if str(o.get("oculto", "")) != "si" and M.objeto_visible(o):
			tapado[Vector2i(int(o["x"]), int(o["y"]))] = true
	var vadea_ya := vadea()
	var de_donde := {ini: ini}
	var cola: Array = [ini]
	var fin := Vector2i(-1, -1)
	var i := 0
	while i < cola.size() and i < 3000:
		var p: Vector2i = cola[i]
		i += 1
		if M.letra(p.x, p.y) == str(m[1]):
			fin = p
			break
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if de_donde.has(q) or tapado.has(q) or M.letra(q.x, q.y) == "":
				continue
			var ca: Dictionary = M.casilla(q.x, q.y)
			if ca.get("solido", false) or (ca.get("vadear", false) and not vadea_ya):
				continue
			de_donde[q] = p
			cola.append(q)
	if fin.x < 0:
		return []
	var camino: Array = []
	var c := fin
	while c != ini:
		camino.push_front(c)
		c = de_donde[c]
	var r: Array = []
	for k in camino.size():
		if k % 2 == 1 or k == camino.size() - 1:
			r.append(camino[k])
	return r

## Al cerrar el Mapa del Menú: Desde arriba (se ven un rato los pasos ocultos del sitio).
static func tras_mapa(M) -> void:
	if not Partida.bandera("poder_desde_arriba"):
		return
	_pasos.clear()
	for o in M.mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "paso_oculto" and M.objeto_visible(o):
			_pasos.append(Vector2i(int(o["x"]), int(o["y"])))
	_pasos_fin = _ahora() + 7000
	var n := _pasos.size()
	Rep._avisos.append(["Desde arriba: %s" % ("ningún paso oculto por aquí" if n == 0 else ("%d paso%s oculto%s por aquí" % [n, "" if n == 1 else "s", "" if n == 1 else "s"])), 0, "sin_hoja"])
	M.queue_redraw()

## ¿Se pisan las pasaderas? (mundo.transitable: casilla con «vadear»)
static func vadea() -> bool:
	return Partida.bandera("poder_vadear")

static func pintar(M, cam: Vector2) -> void:
	var t := _ahora()
	var T: float = M.T
	if not _brillos.is_empty() and t < _brillos_fin:
		var late := 0.5 + 0.5 * sin(float(t) / 110.0)
		for p in _brillos:
			var c: Vector2 = Vector2(p) * T - cam + Vector2(T, T) * 0.5
			var r := T * (0.16 + 0.12 * late)
			M.draw_line(c - Vector2(r, 0), c + Vector2(r, 0), Color("fff3b0"), 3.0)
			M.draw_line(c - Vector2(0, r), c + Vector2(0, r), Color("fff3b0"), 3.0)
			M.draw_circle(c, T * 0.05, Color("ffffff"))
	if not _pasos.is_empty() and t < _pasos_fin:
		for p in _pasos:
			var c2: Vector2 = Vector2(p) * T - cam + Vector2(T, T) * 0.5
			M.draw_arc(c2, T * (0.36 + 0.06 * sin(float(t) / 160.0)), 0.0, TAU, 24, Color("f8f6ee"), 3.0)
	if not _huellas.is_empty() and t < _huellas_fin:
		var alfa := clampf(float(_huellas_fin - t) / 1500.0, 0.0, 1.0)
		for k in _huellas.size():
			var c3: Vector2 = Vector2(_huellas[k]) * T - cam + Vector2(T, T) * 0.5
			var lado := -1.0 if k % 2 == 0 else 1.0
			var h: Vector2 = c3 + Vector2(lado * T * 0.13, 0)
			M.draw_circle(h, T * 0.13, Color(0.97, 0.95, 0.88, 0.7 * alfa))
			M.draw_circle(h, T * 0.1, Color(0.2, 0.14, 0.09, 0.85 * alfa))
			for dd in [Vector2(-0.09, -0.15), Vector2(0.0, -0.19), Vector2(0.09, -0.15)]:
				M.draw_circle(h + dd * T, T * 0.04, Color(0.2, 0.14, 0.09, 0.85 * alfa))

## ¿Hay algo de los poderes pintándose? (mundo._process: mientras dure, se repinta cada cuadro. No se pide el repintado
## desde el propio dibujo: eso dejaba el juego parado hasta que caducaba el efecto.)
static func activo() -> bool:
	var t := _ahora()
	return (t < _brillos_fin and not _brillos.is_empty()) or (t < _pasos_fin and not _pasos.is_empty()) or (t < _huellas_fin and not _huellas.is_empty())

# ---------------------------------------------------------------- el diario

static func diario() -> Array:
	if not abierta():
		return []
	var l: Array = []
	for g in lista():
		if Partida.bandera(str(g["poder"])):
			l.append("%s: conocido. Poder «%s»" % [str(g["nombre"]), str(g["poder_nombre"])])
		else:
			l.append("%s (%s): pide reputación %d" % [str(g["nombre"]), str(g["sitio"]), int(g["reputacion"])])
	return ["«Los cuatro guardianes» (tu reputación: %d). %s." % [Rep.valor(), ". ".join(l)]]
