extends Node2D
## SE ABRE UN PASO (D-POKEHISPANIA-LABERINTO-ATAJO-ANIMACION, Javier 16-12): escena con cartelitos al ganar un combate que abre un
## atajo. En la ficha del combate, en MAPAS/:
##   escena: abre_paso            la pide
##   escena_posa: 22,10           casilla a la que vuela quien ha perdido y donde se queda posado (sin ella, no vuela)
##   texto_escena: a | b | c | d | e   los cinco cartelitos: se posa, la voz, crujen, se apartan, se ha abierto
##   escena_fin: Atajo abierto: del claro a la salida.     el último; detrás dice solo el recuerdo conseguido
## Se abren los «paso_oculto» cuyo «pide» es la bandera de ese combate (vencido_<id>), de dos en dos (una columna cada 0,2 s;
## por filas si el paso va de arriba abajo), empezando por el lado más cercano a quien ha perdido.
## La bandera ya está puesta y la partida guardada ANTES de empezar: si se cierra a mitad, al volver el paso está abierto.
## Aquí solo se pinta: los árboles que se ven irse son dibujos (Mundo.fantasmas), las casillas ya se pisan.

const PETALOS := [Color("f7b6cf"), Color("fdeef3"), Color("e87fae"), Color("ffd5e4")]
const T := 48.0
var M
var P
var o: Dictionary
var _pet: Array = []       ## [{p, v, t, dur, c}] pétalos, en unidades del mapa
var _ave := {}             ## {tex, p, alfa, aleteo}
var _brillo := -1.0        ## 0..1 por la vereda
var _camino: Array = []    ## centros de la vereda, en el orden en que se abre
var _cosas: Array = []     ## los paso_oculto, por grupos: [[o, o], ...]
var _tiembla := false
var _llueve: Variant = null  ## Rect2 de donde caen pétalos sin parar
var _n := 0

static func pide(de: Dictionary) -> bool:
	return str(de.get("escena", "")) == "abre_paso"

## Los pasos que abre ese combate y que ahora mismo tapan. Se llama ANTES de poner la bandera.
static func pasos(mundo, de: Dictionary, bandera: String = "") -> Array:
	if bandera == "":
		bandera = "vencido_" + str(de.get("id", ""))
	var r: Array = []
	for q in mundo.mapa.get("objetos", []):
		if str(q.get("tipo", "")) == "paso_oculto" and str(q.get("pide", "")) == bandera and mundo.objeto_visible(q):
			r.append(q)
	return r

static func correr(mundo, de: Dictionary, tapaban: Array) -> void:
	var e = (load("res://codigo/abre_paso.gd") as GDScript).new()
	e.M = mundo
	e.P = mundo.principal
	e.o = de
	mundo.add_child(e)
	await e._escena(tapaban)
	e.queue_free()

## Solo los árboles que se apartan, sin nadie que vuele (la vereda sin fin, codigo/cerezal.gd). «de»: desde qué casilla se abre.
static func vereda(mundo, de: Dictionary, tapaban: Array, durante: String, despues: String) -> void:
	var e = (load("res://codigo/abre_paso.gd") as GDScript).new()
	e.M = mundo
	e.P = mundo.principal
	e.o = de
	mundo.add_child(e)
	var sin := bool(mundo.sin_escena)
	var bloq := bool(mundo.bloqueado)
	mundo.sin_escena = true
	mundo.bloqueado = true
	e._agrupar(tapaban)
	e._poner_fantasmas()
	var origen: Vector2 = mundo.centro_camara()
	mundo.mira_a = origen
	await e._abrir("", durante, despues, origen)
	mundo.mira_a = null
	mundo.fantasmas = []
	mundo.sin_escena = sin
	mundo.bloqueado = bloq
	mundo.queue_redraw()
	e.queue_free()

func _poner_fantasmas() -> void:
	M.fantasmas = []
	for g in _cosas:
		for q in g:
			M.fantasmas.append({"o": q, "alfa": 1.0, "mueve": Vector2.ZERO})

func _centro(q: Dictionary) -> Vector2:
	return Vector2(int(q["x"]) + 0.5, int(q["y"]) + 0.5) * T

func _agrupar(tapaban: Array) -> void:
	if tapaban.is_empty():
		return
	var xs: Array = tapaban.map(func(q): return int(q["x"]))
	var ys: Array = tapaban.map(func(q): return int(q["y"]))
	var eje := "x" if xs.max() - xs.min() >= ys.max() - ys.min() else "y"
	var grupos := {}
	for q in tapaban:
		var k := int(q[eje])
		if not grupos.has(k):
			grupos[k] = []
		grupos[k].append(q)
	var orden: Array = grupos.keys()
	orden.sort_custom(func(a, b): return absi(a - int(o[eje])) < absi(b - int(o[eje])))
	for k in orden:
		_cosas.append(grupos[k])
		var c := Vector2.ZERO
		for q in grupos[k]:
			c += _centro(q)
		_camino.append(c / grupos[k].size())

func _escena(tapaban: Array) -> void:
	var textos: Array = (o.get("texto_escena", []) as Array).duplicate()
	while textos.size() < 5:
		textos.append("")
	var sin := bool(M.sin_escena)
	var bloq := bool(M.bloqueado)
	M.sin_escena = true  # la voz no es de nadie del mapa: que no entre nadie andando
	M.bloqueado = true
	_agrupar(tapaban)
	_poner_fantasmas()
	# 1. Quien ha perdido vuela en arco a lo alto y se queda posado.
	var donde := str(o.get("escena_posa", "")).split(",")
	var origen: Vector2 = M.centro_camara()
	M.mira_a = origen
	if donde.size() == 2:
		var a := Vector2(int(o["x"]), int(o["y"])) * T
		var b := Vector2(int(donde[0]), int(donde[1])) * T
		_ave = {"tex": Arte.textura(str(o.get("sprite", ""))), "p": a, "alfa": 1.0, "vuela": true}
		var alto := Vector2(origen.x, minf(origen.y, b.y + T * 4.0))  # la cámara sube con el vuelo: en el móvil la copa no se vería
		await _llevar(1.4, func(f):
			var s: float = smoothstep(0.0, 1.0, f)
			M.mira_a = origen.lerp(alto, s)
			_ave["p"] = a.lerp(b, s) + Vector2(sin(f * PI) * T * 1.6, -sin(f * PI) * T * 1.2))
		_ave["vuela"] = false
		_soltar(b + Vector2(T, T) / 2.0, 14, 1.4)
		Sonido.grito(str(o.get("especie", "")))
	await _cartel(textos[0])
	# 2. La voz, con los pétalos del árbol cayendo.
	if not _ave.is_empty():
		_llueve = Rect2(_ave["p"] + Vector2(-2.0, 0.0) * T, Vector2(5.0, 1.5) * T)
	await _cartel(textos[1])
	_llueve = null
	await _abrir(textos[2], textos[3], textos[4], origen)
	M.mira_a = null
	var ultimo := str(o.get("escena_fin", ""))
	var rec := str(o.get("recuerdo", ""))
	if rec != "" and Datos.objetos.has(rec):
		var nombre := str(Datos.objetos[rec].get("nombre", rec))
		ultimo = (ultimo + " Has conseguido: %s." % nombre).strip_edges()
	await _cartel(ultimo)
	if not _ave.is_empty():
		await _llevar(0.6, func(f): _ave["alfa"] = 1.0 - f)  # y se mete en su hueco
	M.fantasmas = []
	M.sin_escena = sin
	M.bloqueado = bloq
	M.queue_redraw()

func _abrir(crujen: String, durante: String, despues: String, origen: Vector2) -> void:
	if _cosas.is_empty():
		return
	# 3. La cámara va al paso; los árboles tiemblan.
	var desde: Vector2 = M.centro_camara()
	var medio := Vector2.ZERO
	for c in _camino:
		medio += c
	medio /= _camino.size()
	await _llevar(1.6, func(f): M.mira_a = desde.lerp(medio, smoothstep(0.0, 1.0, f)))
	_tiembla = true
	Sonido.efecto("choque")
	await _cartel(crujen)
	# 4. Se apartan de dos en dos mientras se lee.
	var fin := [false]
	_apartar_todos(fin)
	await _cartel(durante)
	while not fin[0]:
		await get_tree().process_frame
	# 5. Un brillo recorre la vereda.
	await _llevar(1.5, func(f): _brillo = f)
	_brillo = -1.0
	await _cartel(despues)
	# 6. Y la cámara vuelve.
	await _llevar(1.3, func(f): M.mira_a = medio.lerp(origen, smoothstep(0.0, 1.0, f)))

func _cartel(t: String) -> void:
	if t.strip_edges() != "":
		await P.decir(t)

func _apartar_todos(fin: Array) -> void:
	for g in _cosas:
		for q in g:
			_apartar_uno(q)
		await P.pausa(0.2)
	await P.pausa(0.55)
	_tiembla = false
	M.fantasmas = []
	fin[0] = true

func _apartar_uno(q: Dictionary) -> void:
	_soltar(_centro(q) - Vector2(0, T * 0.5), 12, 1.1)
	for f in M.fantasmas:
		if is_same(f["o"], q):
			await _llevar(0.5, func(k): f["alfa"] = 1.0 - k)
			return

## Lleva «que» de 0 a 1 en «seg» segundos (al ritmo del juego; en las pruebas, casi al momento).
func _llevar(seg: float, que: Callable) -> void:
	var dur := maxf(0.01, seg * P.ritmo())
	var t := 0.0
	while t < dur:
		que.call(t / dur)
		M.queue_redraw()
		await get_tree().process_frame
		t += get_process_delta_time()
	que.call(1.0)
	M.queue_redraw()

func _soltar(c: Vector2, cuantos: int, dur: float) -> void:
	for i in cuantos:
		_n += 1
		_pet.append({"p": c + Vector2(randf_range(-0.7, 0.7), randf_range(-0.7, 0.4)) * T, "v": Vector2(randf_range(-0.9, 0.9), randf_range(-0.6, 0.5)) * T,
			"t": 0.0, "dur": dur * randf_range(0.7, 1.3), "c": PETALOS[_n % PETALOS.size()]})

func _process(d: float) -> void:
	if _llueve != null and randf() < d * 14.0:
		_soltar(_llueve.position + Vector2(randf() * _llueve.size.x, randf() * _llueve.size.y), 1, 2.2)
	if _tiembla:
		for f in M.fantasmas:
			f["mueve"] = Vector2(roundf(sin(Time.get_ticks_msec() / 38.0 + int(f["o"]["x"]) * 1.7 + int(f["o"]["y"])) * 1.2) * T / 16.0, 0.0)
		if not M.fantasmas.is_empty() and randf() < d * 16.0:
			_soltar(_centro(M.fantasmas[randi() % M.fantasmas.size()]["o"]) - Vector2(0, T * 0.5), 1, 1.6)
	var quedan: Array = []
	for p in _pet:
		p["t"] += d
		if p["t"] < p["dur"]:
			p["v"].y = minf(p["v"].y + T * 1.1 * d, T * 1.2)
			p["p"] += (p["v"] + Vector2(sin(p["t"] * 5.0) * T * 0.4, 0.0)) * d
			quedan.append(p)
	_pet = quedan
	M.queue_redraw()
	queue_redraw()

func _draw() -> void:
	var cam: Vector2 = M.camara()
	var u := T / 16.0
	if not _ave.is_empty() and _ave["tex"] != null:
		var salto := roundf(absf(sin(Time.get_ticks_msec() / 70.0)) * 2.0) * u if _ave["vuela"] else 0.0
		draw_texture_rect(_ave["tex"], Rect2(_ave["p"] - cam - Vector2(T * 0.5, T + salto), Vector2(T, T) * 2.0), false, Color(1, 1, 1, _ave["alfa"]))
	for p in _pet:
		var q: Vector2 = ((p["p"] - cam) / u).round() * u
		draw_rect(Rect2(q, Vector2(u * 2.0, u)), Color(p["c"], clampf((p["dur"] - p["t"]) / 0.4, 0.0, 1.0)))
	if _brillo >= 0.0 and not _camino.is_empty():
		for k in 4:  # una lucecita con su cola
			var f := _brillo * _camino.size() - 0.5 - k * 0.45
			if f < -0.5 or f > _camino.size() - 0.5:
				continue
			var i := clampi(int(floorf(f)), 0, _camino.size() - 1)
			var c: Vector2 = _camino[i].lerp(_camino[mini(i + 1, _camino.size() - 1)], clampf(f - i, 0.0, 1.0)) - cam
			c = (c / u).round() * u
			var a := 1.0 - k * 0.24
			var l := u * (3 if k == 0 else 1)
			draw_rect(Rect2(c - Vector2(l, u * 0.5), Vector2(l * 2.0, u)), Color("fffbe0", a))
			draw_rect(Rect2(c - Vector2(u * 0.5, l), Vector2(u, l * 2.0)), Color("fffbe0", a))
