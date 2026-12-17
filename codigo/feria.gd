extends "res://codigo/minijuegos.gd"
## LA BARRACA DEL TÍO SATURIO (17-12, solo beta; D-POKEHISPANIA-FERIA-SATURIO, decisión de Javier del 16-12): un feriante en la
## plaza de seis ciudades. En cada una se juega SOLO su juego; desde cualquiera se ven las pizarras de los seis, el medallero
## general y las estadísticas de cada jugador. Mecánica, textos y pantallas de la maqueta jugable de Javier (Drive,
## POKEHISPANIA/feria_saturio_2026-12-16/minijuegos.html). De los minijuegos de antes solo se aprovecha la pantalla (medidas, letra y
## pastillas); no se cambia ninguno. Sin premios en perras ni objetos. Las marcas van al servidor por Nube.feria_mandar (se guardan
## antes en la partida: sin conexión se mandan luego). Textos PROVISIONALES los que no están en la maqueta.

const FERIA := [
	{"id": "puente", "mapa": "badajoz", "ciudad": "Badajoz", "nom": "El pilón del Puente Real", "desc": "Apila bloques del pilón. Lo que sobresale se cae al Guadiana.", "uni": "tramos", "col": "4a7fa8",
		"frase": "Aquí en Badajoz toca levantar el pilón del Puente Real. ¡Que no se os caiga ni un cacho al Guadiana!"},
	{"id": "teselas", "mapa": "merida", "ciudad": "Mérida", "nom": "Teselas del mosaico", "desc": "Fíjate en qué teselas se encienden y repítelas en orden.", "uni": "teselas", "col": "c4673f",
		"frase": "En Mérida, los romanos hacían mosaicos con piedrecitas. A ver qué memoria gastáis vosotros."},
	{"id": "ciguena", "mapa": "caceres", "ciudad": "Cáceres", "nom": "El nido de San Mateo", "desc": "Mueve la cigüeña con el dedo: coge ramitas y esquiva los plásticos.", "uni": "ramitas", "col": "7c8a4a",
		"frase": "En Cáceres hay más cigüeñas que vecinos. Ayudad a esta a hacerse el nido en la torre."},
	{"id": "escudero", "mapa": "alburquerque", "ciudad": "Alburquerque", "nom": "El escudero del Castillo de Luna", "desc": "Desliza el dedo hacia donde marca la flecha, cada vez más deprisa.", "uni": "aciertos", "col": "8a6bb0",
		"frase": "Para el Festival Medieval de Alburquerque busco escudero. Rápido de manos, que el caballero no espera."},
	{"id": "patitos", "mapa": "alcantara", "ciudad": "Alcántara", "nom": "Patitos en el Tajo", "desc": "Para el ángulo y luego la fuerza: cuantos más saltos dé la piedra, mejor.", "uni": "saltos", "col": "5b6b7a",
		"frase": "Bajo el puente romano de Alcántara, el agua está lisa como un plato. ¡A hacer patitos!"},
	{"id": "cerezas", "mapa": "cabezuela", "ciudad": "Cabezuela", "nom": "Cerezas al vuelo", "desc": "Corta las cerezas con el dedo en el aire. Ni una al suelo, y ojo con las avispas.", "uni": "cerezas", "col": "a8323a",
		"frase": "En Cabezuela del Valle las cerezas saltan solas del cesto. ¡Cortadlas al vuelo, pero dejad tranquilas a las avispas!"},
]
const SUBE := "Sube tu partida (Menú → Cuenta) para salir en la pizarra."
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const DER := HORIZONTAL_ALIGNMENT_RIGHT
const CEN := HORIZONTAL_ALIGNMENT_CENTER
const TINTA2 := Color("2a2a2a")
const GRIS2 := Color("555555")
const HUESO := Color("f8f7ef")
const MIEL2 := Color("e0b85a")
const OLIVA2 := Color("7c8a4a")
const TEJA2 := Color("c4673f")

var ciudad := ""             ## mapa en el que está la Barraca
var todos := false           ## creador (laboratorio): se abren los seis; los de otra ciudad no cuentan ni se mandan
var vista := "barraca"       ## barraca · ranking · medallero · stats · juego
var ver := ""                ## juego del ranking que se mira
var quien := ""              ## de quién son las estadísticas
var datos = null             ## lo que ha contestado el servidor para la vista (null = preguntando; {} = sin conexión)
var mias := {}               ## pkh_feria_stats de quien juega
var desp := 0.0              ## lo que se ha bajado la pantalla
var alto := 0.0              ## lo que mide lo pintado
var zonas: Array = []        ## [{r, a}] lo que se puede tocar en la última pintada
var sel := -1                ## lo señalado con el teclado
var _baja = null             ## dónde se apoyó el dedo
var _ult := Vector2.ZERO
var _movido := false
var _pide := 0
var _partidas := {}          ## cortes de párrafo ya medidos

# ---------------------------------------------------------------- abrir y cerrar

static func de(id_: String) -> Dictionary:
	for f in FERIA:
		if f["id"] == id_:
			return f
	return FERIA[0]

static func de_mapa(m: String) -> Dictionary:
	for f in FERIA:
		if f["mapa"] == m:
			return f
	return {}

static func montar(P_, ciudad_: String, todos_: bool = false, semilla: int = -1) -> Control:
	var f: Control = (load("res://codigo/feria.gd") as GDScript).new()
	f.P = P_
	f.ciudad = ciudad_
	f.todos = todos_
	if semilla >= 0:
		f.azar.seed = semilla
	else:
		f.azar.randomize()
	f.capa = CanvasLayer.new()
	f.capa.layer = 20
	P_.add_child(f.capa)
	f.capa.add_child(f)
	P_.pila.append(f)
	P_.mundo.queue_redraw()
	return f

## Guion «feria» (el tío Saturio): al hablarle se abre su Barraca.
static func visitar(P_, ciudad_: String, todos_: bool = false) -> void:
	await montar(P_, ciudad_, todos_).cerrado

func _ready() -> void:
	super()
	Nube.feria_respuesta.connect(_contesta)
	Nube.feria_mandar()
	_pedir_mias()

func iniciar() -> void:
	ir("barraca")

func salir() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	P.pila.erase(self)
	P.mundo.queue_redraw()
	cerrado.emit({})
	capa.queue_free()

func ir(v: String, que: String = "") -> void:
	vista = v
	desp = 0.0
	sel = -1
	datos = null
	zonas = []
	_pide += 1
	match v:
		"ranking":
			ver = que
			_pedir("pkh_feria_ranking", {"p_juego": que, "p_nombre": yo()})
		"medallero":
			_pedir("pkh_feria_medallero", {})
		"stats":
			quien = que
			if que != "":
				_pedir("pkh_feria_stats", {"p_nombre": que})
			else:
				datos = {}

## Nombre con el que sale en la pizarra quien juega ("" = la partida no está en internet).
func yo() -> String:
	return str(Partida.datos["nube"]["nombre"]) if Nube.con_cuenta() else ""

func _pedir(funcion: String, cuerpo: Dictionary) -> void:
	var n := _pide
	var r = await Nube.llamar(funcion, cuerpo) if Nube.activa() else null
	if n == _pide and is_inside_tree():
		datos = r if r != null else {}

func _pedir_mias() -> void:
	if not Nube.con_cuenta():
		return
	var r = await Nube.llamar("pkh_feria_stats", {"p_nombre": yo()})
	if is_inside_tree() and typeof(r) == TYPE_DICTIONARY and str(r.get("estado", "")) == "ok":
		mias = r

static func mio(id_: String) -> Dictionary:
	var f = Partida.datos.get("feria", {})
	var m = f.get("marcas", {}).get(id_, {}) if typeof(f) == TYPE_DICTIONARY else {}
	return {"mejor": int(m.get("mejor", 0)), "partidas": int(m.get("partidas", 0)), "suma": int(m.get("suma", 0)), "seg": int(m.get("seg", 0)), "rec": int(m.get("rec", 0))}

## Lo mejor que se sabe de quien juega: lo del aparato y lo del servidor (puede haber jugado en otro).
func mejor_de(id_: String) -> Dictionary:
	var m := mio(id_)
	var s: Dictionary = mias.get("juegos", {}).get(id_, {}) if typeof(mias.get("juegos", {})) == TYPE_DICTIONARY else {}
	return {"mejor": maxi(m["mejor"], int(s.get("mejor", 0))), "partidas": maxi(m["partidas"], int(s.get("partidas", 0))), "puesto": int(s.get("puesto", 0)), "de": int(s.get("de", 0))}

## ¿Cuenta esta partida? Solo en la ciudad del juego.
func cuenta() -> bool:
	return str(de(id)["mapa"]) == ciudad

# ---------------------------------------------------------------- jugar y terminar

func jugar_a(id_: String) -> void:
	id = id_
	vista = "juego"
	estado = "jugando"
	fin = {}
	_t_fin = 0.0
	zonas = []
	sel = -1
	_pide += 1
	g = {"pts": 0, "t": 0.0}
	match id:
		"puente": g.merge({"pila": [{"x": 110.0, "w": 140.0}], "mov": {"x": 0.0, "w": 140.0, "v": 150.0}, "caen": [], "cam": 0.0})
		"teselas": g.merge({"sec": [azar.randi() % 9], "k": 0, "i": 0, "fase": "muestra", "tm": 0.7, "luz": -1, "toque": -1, "tt": 0.0, "cur": 4})
		"ciguena": g.merge({"x": 180.0, "cosas": [], "cada": 0.0, "vidas": 3})
		"escudero": g.merge({"fl": "", "trampa": false, "lim": 2.2, "tl": 0.0, "vidas": 3, "flash": 0.0, "bien": 0.0})
		"patitos": g.merge({"fase": "ang", "a": 0.0, "f": 0.0, "ta": 0.0, "piedras": 5, "pied": null, "ondas": [], "ultimo": -1, "tm": 0.0})
		"cerezas": g.merge({"cosas": [], "trozos": [], "rastro": [], "cada": 1.0, "vidas": 3, "combo": 0, "msg": null})

func acabar() -> void:
	if estado == "fin":
		return
	estado = "fin"
	_t_fin = 0.0
	var pts := int(g["pts"])
	var seg := int(ceil(float(g["t"])))
	var antes: Dictionary = mejor_de(id)
	var rec: bool = pts > int(antes["mejor"])
	fin = {"puntos": pts, "record": rec, "mejor": maxi(pts, int(antes["mejor"])), "antes": antes["puesto"], "puesto": 0, "de": 0, "falta": "", "nota": ""}
	if rec:
		fin["frase"] = ["¡Récord nuevo! Lo apunto en la pizarra con tiza gorda.", "¡Ozú! Eso no lo había visto yo en toa la feria."][pts % 2]
	else:
		fin["frase"] = ["No está mal, pero tu récord sigue siendo %d." % int(fin["mejor"]) if int(fin["mejor"]) > 0 else "Na, eso ha sido el calentamiento.", "Otra vez será, que la feria dura tol año."][pts % 2]
	vibrar(60)
	print("FERIA %s %d" % [id, pts])
	if not cuenta():
		fin["nota"] = "De prueba: no cuenta ni se apunta."
		return
	if typeof(Partida.datos.get("feria")) != TYPE_DICTIONARY:
		Partida.datos["feria"] = {"marcas": {}, "pendientes": []}
	var f: Dictionary = Partida.datos["feria"]
	var m := mio(id)
	m["partidas"] += 1
	m["suma"] += pts
	m["seg"] += seg
	m["mejor"] = maxi(m["mejor"], pts)
	m["rec"] += 1 if rec else 0
	f["marcas"][id] = m
	if float(g["t"]) < 3.0:
		fin["nota"] = "Tan corta que no da tiempo ni a apuntarla."  # el servidor no las coge de menos de 3 segundos
	else:
		f["pendientes"].append({"j": id, "p": pts, "s": seg})
		while f["pendientes"].size() > 30:
			f["pendientes"].pop_front()
		if Nube.con_cuenta():
			fin["nota"] = "Apuntando en la pizarra…"
		else:
			fin["nota"] = SUBE
	Partida.guardar()
	Nube.feria_mandar()

## Ha contestado el servidor a una marca (r = null: sin conexión).
func _contesta(m: Dictionary, r) -> void:
	var hay := typeof(r) == TYPE_DICTIONARY
	var est := str(r.get("estado", "")) if hay else ""
	if est == "ok":
		_pedir_mias()
	if vista != "juego" or estado != "fin" or not cuenta() or str(m["j"]) != id or int(m["p"]) != int(fin["puntos"]) or str(fin["nota"]) != "Apuntando en la pizarra…":
		return
	match est:
		"ok":
			fin["nota"] = ""
			var y = r.get("yo")
			if typeof(y) != TYPE_DICTIONARY:
				return
			fin["puesto"] = int(y["puesto"])
			fin["de"] = int(r.get("total", 0))
			if int(y["puesto"]) == 1:
				fin["falta"] = "¡Vas en cabeza!"
			for t in r.get("top", []):
				if int(t["puesto"]) < int(y["puesto"]):
					fin["falta"] = "Te faltan %d para pasar a %s." % [int(t["mejor"]) - int(y["mejor"]) + 1, str(t["nombre"])]
		"": fin["nota"] = "Sin conexión: la apunto en cuanto vuelva."
		"cupo": fin["nota"] = "Por hoy no caben más en la pizarra."
		"espera": pass
		"pin", "bloqueada", "nuevo", "datos": fin["nota"] = "La pizarra no reconoce tu partida: mira Menú → Cuenta."
		_: fin["nota"] = "Esta marca no vale para la pizarra."

## «Salir» durante el juego: con puntos, se cuenta lo que lleve; sin puntos, a la Barraca.
func dejar() -> void:
	if estado == "jugando" and int(g["pts"]) > 0:
		acabar()
	else:
		ir("barraca")

# ---------------------------------------------------------------- dedo y teclas

func _input(ev: InputEvent) -> void:
	var que := ""
	if ev is InputEventScreenTouch:
		if ev.index != 0:
			get_viewport().set_input_as_handled()
			return
		que = "baja" if ev.pressed else "sube"
	elif ev is InputEventScreenDrag:
		que = "mueve" if ev.index == 0 else "nada"
	elif ev is InputEventMouseButton:
		que = "nada"
		if ev.device != InputEvent.DEVICE_ID_EMULATION:
			if ev.button_index == MOUSE_BUTTON_LEFT:
				que = "baja" if ev.pressed else "sube"
			elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
				bajar(40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -40.0)
	elif ev is InputEventMouseMotion:
		que = "mueve" if ev.device != InputEvent.DEVICE_ID_EMULATION else "nada"
	else:
		return
	get_viewport().set_input_as_handled()
	if que == "nada":
		return
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	p = Vector2((p.x - ox) / S, p.y / S)
	match que:
		"baja": dedo_baja(p)
		"mueve": dedo_mueve(p)
		"sube": dedo_sube(p)

func _salir_en(p: Vector2) -> bool:
	return p.x > W - 88.0 and p.y < 54.0

func dedo_baja(p: Vector2) -> void:
	_baja = p
	_ult = p
	_movido = false
	if vista != "juego" or estado != "jugando" or _salir_en(p):
		return
	match id:
		"puente": soltar()
		"teselas": tesela(_celda(p))
		"ciguena": g["x"] = clampf(p.x, 30.0, W - 30.0)
		"patitos": fijar()
		"cerezas": g["rastro"] = [{"p": p, "v": 0.25}]

func dedo_mueve(p: Vector2) -> void:
	if _baja == null:
		return
	if vista == "juego" and estado == "jugando":
		if id == "ciguena":
			g["x"] = clampf(p.x, 30.0, W - 30.0)
		elif id == "cerezas" and not g["rastro"].is_empty():
			cortar(p)
	elif vista != "juego":
		if _movido or p.distance_to(_baja) > 8.0:
			_movido = true
			bajar(_ult.y - p.y)
	_ult = p

func dedo_sube(p: Vector2) -> void:
	var b = _baja
	_baja = null
	if b == null or _movido:
		return
	if vista == "juego" and estado == "jugando":
		if _salir_en(b) and _salir_en(p):
			dejar()
		elif id == "cerezas":
			g["combo"] = 0
		elif id == "escudero":
			var d: Vector2 = p - b
			if d.length() >= 25.0:
				deslizar(("der" if d.x > 0.0 else "izq") if absf(d.x) > absf(d.y) else ("abajo" if d.y > 0.0 else "arriba"))
		return
	if vista == "juego" and _t_fin < 0.35:
		return  # el panel acaba de salir: un toque de más no lo cierra
	for i in range(zonas.size() - 1, -1, -1):
		if (zonas[i]["r"] as Rect2).has_point(p) and (zonas[i]["r"] as Rect2).has_point(b):
			Sonido.efecto("menu")
			accion(zonas[i]["a"])
			return

func bajar(cuanto: float) -> void:
	desp = clampf(desp + cuanto, 0.0, maxf(0.0, alto - H))

func accion(a: Array) -> void:
	match str(a[0]):
		"salir": salir()
		"dejar": dejar()
		"jugar": jugar_a(str(a[1]))
		"ranking", "stats": ir(str(a[0]), str(a[1]))
		"medallero", "barraca": ir(str(a[0]))

func entrada(a: String) -> void:
	if vista == "juego" and estado == "jugando":
		if a == "cancelar" or a == "menu":
			dejar()
			return
		match id:
			"puente": if a == "aceptar": soltar()
			"patitos": if a == "aceptar": fijar()
			"escudero":
				var d := {"arriba": "arriba", "abajo": "abajo", "izquierda": "izq", "derecha": "der"}
				if d.has(a): deslizar(d[a])
			"teselas":
				var c := int(g["cur"])
				match a:
					"izquierda": c = c - 1 if c % 3 > 0 else c
					"derecha": c = c + 1 if c % 3 < 2 else c
					"arriba": c = c - 3 if c > 2 else c
					"abajo": c = c + 3 if c < 6 else c
					"aceptar": tesela(c)
				g["cur"] = c
		return
	if a == "cancelar" or a == "menu":
		if vista == "barraca": salir()
		else: ir("barraca")
		return
	if zonas.is_empty() or (vista == "juego" and _t_fin < 0.35):
		return
	match a:
		"abajo", "derecha": sel = (sel + 1) % zonas.size()
		"arriba", "izquierda": sel = posmod(sel - 1, zonas.size()) if sel >= 0 else zonas.size() - 1
		"aceptar":
			if sel >= 0 and sel < zonas.size():
				accion(zonas[sel]["a"])
				return
			if vista == "juego": accion(["jugar", id])
	if sel >= 0 and sel < zonas.size() and vista != "juego":  # que se vea lo señalado
		var r: Rect2 = zonas[sel]["r"]
		if r.end.y > H - 10.0: bajar(r.end.y - H + 20.0)
		elif r.position.y < 60.0: bajar(r.position.y - 70.0)

# ---------------------------------------------------------------- las seis mecánicas

func soltar() -> void:
	var pila: Array = g["pila"]
	var top: Dictionary = pila.back()
	var m: Dictionary = g["mov"]
	var a := maxf(m["x"], top["x"])
	var b := minf(m["x"] + m["w"], top["x"] + top["w"])
	var n := pila.size()
	if b - a <= 2.0:
		g["caen"].append({"x": m["x"], "w": m["w"], "n": n, "vy": 0.0, "dy": 0.0})
		acabar()
		return
	if m["x"] < a: g["caen"].append({"x": m["x"], "w": a - m["x"], "n": n, "vy": 0.0, "dy": 0.0})
	if m["x"] + m["w"] > b: g["caen"].append({"x": b, "w": m["x"] + m["w"] - b, "n": n, "vy": 0.0, "dy": 0.0})
	var w := b - a
	var x := a
	if absf(w - float(top["w"])) < 4.0:  # encaje casi perfecto: se queda entero
		w = top["w"]
		x = top["x"]
		g["caen"].resize(g["caen"].size() - 1 if not g["caen"].is_empty() and int(g["caen"].back()["n"]) == n else g["caen"].size())
		vibrar(20)
	else:
		vibrar(8)
	pila.append({"x": x, "w": w})
	g["pts"] += 1
	var v := minf(380.0, 150.0 + g["pts"] * 9.0)
	var izq: bool = int(g["pts"]) % 2 == 1
	g["mov"] = {"x": -40.0 if izq else W - w + 40.0, "w": w, "v": v if izq else -v}

func _celda(p: Vector2) -> int:
	var c := Vector2i(floori((p.x - (W - 270.0) / 2.0) / 90.0), floori((p.y - (H / 2.0 - 115.0)) / 90.0))
	return c.y * 3 + c.x if c.x >= 0 and c.x < 3 and c.y >= 0 and c.y < 3 else -1

func tesela(c: int) -> void:
	if str(g["fase"]) != "turno" or c < 0:
		return
	g["toque"] = c
	g["tt"] = 0.25
	if c != int(g["sec"][g["i"]]):
		g["fase"] = "fallo"
		g["tm"] = 0.9
		vibrar(120)
		return
	vibrar(8)
	g["i"] += 1
	if int(g["i"]) == g["sec"].size():
		g["pts"] = g["sec"].size()
		g["fase"] = "bien"
		g["tm"] = 0.6

func _flecha() -> void:
	g["fl"] = ["arriba", "abajo", "izq", "der"][azar.randi() % 4]
	g["trampa"] = int(g["pts"]) > 8 and azar.randf() < 0.22
	g["lim"] = maxf(0.55, 2.2 - g["pts"] * 0.06)
	g["tl"] = g["lim"]

func deslizar(d: String) -> void:
	if str(g["fl"]) == "":
		return
	var buena := str(g["fl"])
	if g["trampa"]:
		buena = {"arriba": "abajo", "abajo": "arriba", "izq": "der", "der": "izq"}[buena]
	if d == buena:
		g["pts"] += 1
		g["bien"] = 0.25
		vibrar(8)
		_flecha()
	else:
		_fallo()

func _fallo() -> void:
	g["vidas"] -= 1
	g["flash"] = 0.35
	vibrar(120)
	if int(g["vidas"]) <= 0:
		acabar()
	else:
		_flecha()

func fijar() -> void:
	if str(g["fase"]) == "ang":
		g["fase"] = "fue"
	elif str(g["fase"]) == "fue":
		g["fase"] = "vuela"
		var a: float = g["a"]
		var f: float = g["f"]
		var buena := maxf(0.0, 1.0 - absf(a - 0.3) / 0.35) * (0.35 + 0.65 * f)  # bajito y fuerte
		g["pied"] = {"x": 40.0, "y": H - 205.0, "vx": 170.0 + f * 160.0, "vy": -(60.0 + a * 260.0), "saltos": roundi(buena * buena * 14.0 + azar.randf() * 1.5), "hecho": 0}
	else:
		return
	vibrar(8)

func cortar(p: Vector2) -> void:
	var a: Vector2 = g["rastro"].back()["p"]
	g["rastro"].append({"p": p, "v": 0.25})
	var n := 0
	for c in g["cosas"]:
		var cp := Vector2(c["x"], c["y"])
		if c["fuera"] or Geometry2D.get_closest_point_to_segment(cp, a, p).distance_to(cp) >= 20.0:
			continue
		c["fuera"] = true
		if c["avispa"]:
			g["msg"] = {"t": "¡Pica!", "v": 0.8, "p": cp}
			g["vidas"] -= 1
			vibrar(120)
			if int(g["vidas"]) <= 0:
				g["pts"] += n
				acabar()
				return
			continue
		n += 2 if c["par"] else 1
		var an := (p - a).angle()
		for k in [-1.0, 1.0]:
			g["trozos"].append({"x": c["x"], "y": c["y"], "vx": c["vx"] + k * 60.0 * sin(an), "vy": c["vy"] - k * 60.0 * cos(an), "v": 1.2, "k": k})
	if n > 0:
		g["pts"] += n
		g["combo"] += n
		vibrar(8)
		if int(g["combo"]) >= 3:
			g["pts"] += int(g["combo"]) - 2
			g["msg"] = {"t": "¡Racimo! +%d" % (int(g["combo"]) - 2), "v": 0.9, "p": p}

# ---------------------------------------------------------------- el tiempo

func avanzar(dt: float) -> void:
	if vista != "juego":
		return
	if estado == "fin":
		_t_fin += dt
		return
	g["t"] += dt
	match id:
		"puente":
			var m: Dictionary = g["mov"]
			m["x"] += m["v"] * dt
			if (m["x"] > W - m["w"] + 40.0 and m["v"] > 0.0) or (m["x"] < -40.0 and m["v"] < 0.0): m["v"] = -m["v"]
			for c in g["caen"]:
				c["vy"] += 900.0 * dt
				c["dy"] += c["vy"] * dt
			g["cam"] += (maxf(0.0, (g["pila"].size() - 9) * 22.0) - g["cam"]) * minf(1.0, dt * 5.0)
		"teselas": _av_teselas(dt)
		"ciguena": _av_ciguena(dt)
		"escudero":
			if str(g["fl"]) == "": _flecha()
			g["tl"] -= dt
			g["flash"] -= dt
			g["bien"] -= dt
			if g["tl"] <= 0.0: _fallo()
		"patitos": _av_patitos(dt)
		"cerezas": _av_cerezas(dt)

func _av_teselas(dt: float) -> void:
	g["tt"] -= dt
	g["tm"] -= dt
	if g["tm"] > 0.0:
		return
	match str(g["fase"]):
		"muestra":
			if int(g["luz"]) >= 0:
				g["luz"] = -1
				g["tm"] = 0.14
				g["k"] += 1
			elif int(g["k"]) < g["sec"].size():
				g["luz"] = g["sec"][g["k"]]
				g["tm"] = maxf(0.28, 0.55 - g["sec"].size() * 0.02)
			else:
				g["fase"] = "turno"
				g["i"] = 0
		"bien":
			g["sec"].append(azar.randi() % 9)
			g["k"] = 0
			g["fase"] = "muestra"
			g["tm"] = 0.35
		"fallo": acabar()

func _av_ciguena(dt: float) -> void:
	if not manual and P.pila.back() == self:
		g["x"] = clampf(g["x"] + (float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))) * 300.0 * dt, 30.0, W - 30.0)
	var t: float = g["t"]
	g["cada"] -= dt
	if g["cada"] <= 0.0:
		g["cada"] = maxf(0.35, 0.9 - t * 0.012)
		g["cosas"].append({"x": 20.0 + azar.randf() * (W - 40.0), "y": -20.0, "mala": azar.randf() < minf(0.45, 0.18 + t * 0.006), "r": azar.randf_range(-1.0, 1.0), "fuera": false})
	for c in g["cosas"]:
		c["y"] += (150.0 + t * 6.0) * dt * (1.1 if c["mala"] else 1.0)
		c["x"] += sin(t * 2.0 + c["r"] * 5.0) * 20.0 * dt
		if c["y"] > H - 150.0 and c["y"] < H - 110.0 and absf(c["x"] - g["x"]) < 34.0:
			c["fuera"] = true
			if c["mala"]:
				g["vidas"] -= 1
				vibrar(120)
				if int(g["vidas"]) <= 0:
					acabar()
					return
			else:
				g["pts"] += 1
				vibrar(8)
		elif c["y"] > H:
			c["fuera"] = true
	g["cosas"] = g["cosas"].filter(func(c): return not c["fuera"])

func _av_patitos(dt: float) -> void:
	g["ta"] += dt
	var ag := H - 180.0
	match str(g["fase"]):
		"ang": g["a"] = 0.5 + 0.5 * sin(g["ta"] * 2.6)
		"fue": g["f"] = 0.5 + 0.5 * sin(g["ta"] * 3.4)
		"vuela":
			var p: Dictionary = g["pied"]
			p["vy"] += 520.0 * dt
			p["x"] += p["vx"] * dt
			p["y"] += p["vy"] * dt
			if p["y"] >= ag:
				g["ondas"].append({"x": p["x"], "r": 2.0})
				if int(p["hecho"]) < int(p["saltos"]):
					p["hecho"] += 1
					g["pts"] += 1
					p["y"] = ag
					p["vy"] = -absf(p["vy"]) * 0.62
					p["vx"] *= 0.9
				else:
					g["ultimo"] = p["hecho"]
					g["piedras"] -= 1
					g["fase"] = "espera" if int(g["piedras"]) > 0 else "fin"
					g["tm"] = 1.1
		"espera", "fin":
			g["tm"] -= dt
			if g["tm"] <= 0.0:
				if str(g["fase"]) == "fin":
					acabar()
				else:
					g["fase"] = "ang"
					g["pied"] = null
	for o in g["ondas"]: o["r"] += 40.0 * dt
	g["ondas"] = g["ondas"].filter(func(o): return o["r"] < 40.0)

func _av_cerezas(dt: float) -> void:
	var t: float = g["t"]
	g["cada"] -= dt
	if g["cada"] <= 0.0:
		g["cada"] = maxf(0.5, 1.6 - t * 0.015)
		for i in 1 + floori(azar.randf() * minf(4.0, 1.0 + t / 12.0)):
			var x := 50.0 + azar.randf() * (W - 100.0)
			g["cosas"].append({"x": x, "y": H + 20.0, "vx": (W / 2.0 - x) * 0.5 + azar.randf_range(-30.0, 30.0), "vy": -(H * 1.05 + azar.randf() * 120.0), "par": azar.randf() < 0.3, "avispa": azar.randf() < minf(0.25, 0.06 + t * 0.004), "rot": 0.0, "fuera": false})
	for c in g["cosas"]:
		c["vy"] += H * 0.95 * dt
		c["x"] += c["vx"] * dt
		c["y"] += c["vy"] * dt
		c["rot"] += dt * 3.0
		if not c["fuera"] and c["vy"] > 0.0 and c["y"] > H + 30.0:
			c["fuera"] = true
			if not c["avispa"]:
				g["vidas"] -= 1
				g["msg"] = {"t": "¡Al suelo!", "v": 0.8, "p": Vector2(clampf(c["x"], 50.0, W - 50.0), H - 60.0)}
				vibrar(60)
				if int(g["vidas"]) <= 0:
					acabar()
					return
	g["cosas"] = g["cosas"].filter(func(c): return not c["fuera"])
	for q in g["trozos"]:
		q["vy"] += H * 0.95 * dt
		q["x"] += q["vx"] * dt
		q["y"] += q["vy"] * dt
		q["v"] -= dt
	g["trozos"] = g["trozos"].filter(func(q): return q["v"] > 0.0)
	for r in g["rastro"]: r["v"] -= dt
	if not g["rastro"].is_empty():
		var ult: Dictionary = g["rastro"].back()
		g["rastro"] = g["rastro"].filter(func(r): return r["v"] > 0.0 or (r == ult and _baja != null)).slice(-14)
	if g["msg"] != null:
		g["msg"]["v"] -= dt
		if g["msg"]["v"] <= 0.0: g["msg"] = null

# ---------------------------------------------------------------- pintar: piezas

func _base() -> void:
	draw_set_transform(Vector2(ox, 0.0), 0.0, Vector2(S, S))

func _giro(x: float, y: float, a: float) -> void:
	draw_set_transform(Vector2(ox + x * S, y * S), a, Vector2(S, S))

## Texto que encoge hasta caber en «ancho».
func _t(s: String, x: float, y: float, tam: float, col: Color = TINTA2, alin: int = IZQ, ancho: float = 0.0) -> void:
	while ancho > 0.0 and tam > 9.0 and UI.ancho_t(s, maxi(8, roundi(tam * S)), 900) > ancho * S:
		tam -= 1.0
	_txt(s, x, y, tam, col, alin)

## Párrafo cortado por palabras. Devuelve la altura de la línea siguiente.
func _parr(s: String, x: float, y: float, ancho: float, tam: float, col: Color = GRIS2, pinta: bool = true) -> float:
	var k := "%s|%d|%d|%d" % [s, roundi(ancho), roundi(tam * 10), roundi(S * 100)]
	if not _partidas.has(k):
		var lin: Array = []
		var l := ""
		for w in s.split(" "):
			var con := w if l == "" else l + " " + w
			if l != "" and UI.ancho_t(con, maxi(8, roundi(tam * S)), 900) > ancho * S:
				lin.append(l)
				l = w
			else:
				l = con
		_partidas[k] = lin + [l]
	for l in _partidas[k]:
		if pinta: _txt(l, x, y + tam * 0.6, tam, col, IZQ)
		y += tam * 1.28
	return y

func _boton(r: Rect2, s: String, a: Array, fondo: Color = HUESO, vale: bool = true) -> void:
	if vale: zonas.append({"r": r, "a": a})
	_pastilla(r.position.x, r.position.y, r.size.x, r.size.y, fondo if vale else Color("ece6cf"))
	_t(s, r.get_center().x, r.get_center().y, 14.0, TINTA2 if vale else Color("a39c86"), CEN, r.size.x - 12.0)

func _chip(r: Rect2, s: String, on: bool, a: Array) -> void:
	zonas.append({"r": r, "a": a})
	var sb := StyleBoxFlat.new()
	sb.bg_color = TINTA2 if on else HUESO
	sb.border_color = TINTA2
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	draw_style_box(sb, r)
	_t(s, r.get_center().x, r.get_center().y, 12.5, HUESO if on else TINTA2, CEN, r.size.x - 14.0)

func _medalla(n: int, x: float, y: float) -> void:
	if n >= 1 and n <= 3:
		draw_circle(Vector2(x, y), 10.0, TINTA2)
		draw_circle(Vector2(x, y), 8.0, [Color("e8c84a"), Color("c8ccd0"), Color("d09a62")][n - 1])
	_t(str(n) if n > 0 else "–", x, y, 12.0 if n <= 3 else 13.0, TINTA2, CEN)

## Cuadro con los dibujos de 16 × 16 de la maqueta: [x, y, ancho, alto, color].
func _cuadro(x: float, y: float, lado: float, n: float, fondo: String, piezas: Array) -> void:
	_r(x - 2.0, y - 2.0, lado + 4.0, lado + 4.0, TINTA2)
	_r(x, y, lado, lado, Color(fondo))
	var k := lado / n
	for q in piezas:
		_r(x + q[0] * k, y + q[1] * k, q[2] * k, q[3] * k, Color(q[4] if q.size() > 4 else "f8f7ef"))

const ICONOS := {
	"puente": [[7, 2, 2, 11], [6, 5, 4, 1], [6, 8, 4, 1], [2, 12, 12, 2, "2a2a2a"], [3, 7, 1, 1], [4, 8, 1, 1], [5, 9, 1, 1], [12, 7, 1, 1], [11, 8, 1, 1], [10, 9, 1, 1]],
	"teselas": [[3, 3, 3, 3, "e0b85a"], [7, 3, 3, 3], [11, 3, 3, 3, "7c8a4a"], [3, 7, 3, 3], [7, 7, 3, 3, "2a2a2a"], [11, 7, 3, 3, "e0b85a"], [3, 11, 3, 3, "7c8a4a"], [7, 11, 3, 3, "e0b85a"], [11, 11, 3, 3]],
	"ciguena": [[5, 4, 5, 4], [9, 5, 4, 1, "c4673f"], [5, 8, 6, 2], [6, 10, 1, 4, "c4673f"], [9, 10, 1, 4, "c4673f"], [4, 7, 2, 2, "2a2a2a"], [3, 14, 10, 1, "8a6a3a"]],
	"escudero": [[4, 3, 8, 7], [5, 10, 6, 2], [6, 12, 4, 1], [7, 4, 2, 6, "c4673f"], [5, 6, 6, 2, "c4673f"]],
	"patitos": [[0, 9, 16, 7, "4a7fa8"], [3, 8, 3, 1], [8, 8, 2, 1], [12, 8, 2, 1], [2, 4, 4, 3, "9a9a8a"]],
	"cerezas": [[4, 8, 4, 4, "e8404a"], [9, 9, 4, 4, "e8404a"], [6, 4, 1, 4, "7c8a4a"], [11, 4, 1, 5, "7c8a4a"], [6, 3, 6, 1, "7c8a4a"], [2, 13, 12, 1, "2a2a2a"], [11, 2, 3, 2, "7c8a4a"]],
}
const CARA := [[3, 2, 12, 3, "c4673f"], [2, 5, 14, 1, "c4673f"], [5, 6, 8, 7, "e9b98d"], [6, 8, 2, 1, "2a2a2a"], [10, 8, 2, 1, "2a2a2a"], [6, 11, 6, 1, "6b3e1f"], [5, 10, 1, 2, "6b3e1f"], [12, 10, 1, 2, "6b3e1f"], [4, 13, 10, 5, "7c8a4a"], [8, 13, 2, 5, "f8f7ef"]]

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(Vector2.ZERO, size), TINTA2)
	_base()
	zonas = []
	if vista == "juego":
		_pinta_juego()
	else:
		_r(0, 0, W, H, UI.FONDO)
		match vista:
			"barraca": _pinta_barraca()
			"ranking": _pinta_ranking()
			"medallero": _pinta_medallero()
			"stats": _pinta_stats()
		if alto > H:  # por dónde se va
			_r(W - 5.0, 4.0 + desp / alto * (H - 8.0), 3.0, H / alto * (H - 8.0), Color(0.16, 0.16, 0.16, 0.35))
	if sel >= 0 and sel < zonas.size():
		var sb := StyleBoxFlat.new()
		sb.draw_center = false
		sb.border_color = UI.TEJA
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(11)
		draw_style_box(sb, (zonas[sel]["r"] as Rect2).grow(4.0))
	if ox > 0.0:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(0, 0, ox, size.y), TINTA2)
		draw_rect(Rect2(size.x - ox, 0, ox, size.y), TINTA2)

# ---------------------------------------------------------------- pintar: la Barraca y sus pizarras

func _pinta_barraca() -> void:
	var y := 14.0 - desp
	_boton(Rect2(W - 80.0, y, 66.0, 34.0), "Salir", ["salir"])
	_t("La Barraca del tío Saturio", 14.0, y + 17.0, 23.0, TINTA2, IZQ, 258.0)
	y = _parr("En cada ciudad monto un juego distinto, pero en mi pizarra están los récords de todos.", 14.0, y + 44.0, W - 28.0, 13.0)
	var aqui := de_mapa(ciudad)
	var dice := "«¡Arrimarse, zagales! %s»" % str(aqui["frase"]) if not aqui.is_empty() else "«¡Arrimarse, zagales! Hoy, por ser quien eres, abro los seis. Pero de prueba, ¿eh?»"
	y += 8.0
	var h := maxf(84.0, _parr(dice, 0, 0, 226.0, 13.5, TINTA2, false) + 26.0)
	_pastilla(14.0, y, W - 28.0, h)
	_cuadro(26.0, y + 12.0, 60.0, 18.0, "e0b85a", CARA)
	_parr(dice, 98.0, y + 13.0, 226.0, 13.5, TINTA2)
	y += h + 14.0
	for f in FERIA:
		var es_aqui := str(f["mapa"]) == ciudad
		var m := mejor_de(str(f["id"]))
		var est := "Se juega aquí" if es_aqui else "Se juega en %s" % str(f["ciudad"])
		if int(m["partidas"]) > 0:
			est += " · tu récord, %d %s" % [int(m["mejor"]), str(f["uni"])]
			if int(m["puesto"]) > 0: est += " · puesto %d de %d" % [int(m["puesto"]), int(m["de"])]
		else:
			est += " · aún no has jugado"
		var y1 := _parr(str(f["nom"]), 0, 0, 164.0, 14.5, TINTA2, false)
		var y2 := _parr(str(f["desc"]), 0, y1 + 2.0, 164.0, 12.0, GRIS2, false)
		h = maxf(102.0, _parr(est, 0, y2 + 3.0, 164.0, 11.5, GRIS2, false) + 20.0)
		if y < H and y + h > 0.0:
			_pastilla(14.0, y, W - 28.0, h, Color("fff4d6") if es_aqui else HUESO)
			_cuadro(26.0, y + h / 2.0 - 22.0, 44.0, 16.0, str(f["col"]), ICONOS[f["id"]])
			_parr(str(f["nom"]), 80.0, y + 10.0, 164.0, 14.5, TINTA2)
			_parr(str(f["desc"]), 80.0, y + 12.0 + y1, 164.0, 12.0)
			_parr(est, 80.0, y + 13.0 + y2, 164.0, 11.5, Color("5d6a30"))
		_boton(Rect2(252.0, y + h / 2.0 - 41.0, 82.0, 36.0), "Jugar" if es_aqui or todos else "Cerrado", ["jugar", f["id"]], MIEL2, es_aqui or todos)
		_boton(Rect2(252.0, y + h / 2.0 + 4.0, 82.0, 36.0), "Ranking", ["ranking", f["id"]])
		y += h + 12.0
	_boton(Rect2(14.0, y + 2.0, 161.0, 44.0), "Medallero general", ["medallero"], MIEL2)
	_boton(Rect2(185.0, y + 2.0, 161.0, 44.0), "Mis estadísticas", ["stats", yo()])
	y += 58.0
	if Nube.activa() and not Nube.con_cuenta():
		y = _parr(SUBE, 14.0, y, W - 28.0, 12.5)
	alto = y + 12.0 + desp

func _cabecera(titulo: String) -> void:
	_r(0, 0, W, 58.0, UI.FONDO)
	_r(0, 58.0, W, 1.5, Color("d0cfc4"))
	_boton(Rect2(14.0, 11.0, 92.0, 34.0), "Barraca", ["barraca"])
	_t(titulo, 118.0, 28.0, 17.0, TINTA2, IZQ, W - 132.0)

## Lo que se dice mientras no hay datos. Devuelve true si no hay tabla que pintar.
func _sin_datos(y: float, vacio: bool) -> bool:
	if datos == null:
		_t("Mirando la pizarra…", W / 2.0, y + 30.0, 15.0, GRIS2, CEN)
	elif typeof(datos) == TYPE_DICTIONARY and datos.is_empty():
		_t("Sin conexión: la pizarra no se ve.", W / 2.0, y + 30.0, 15.0, GRIS2, CEN, W - 28.0)
	elif vacio:
		_t("Todavía no hay nadie apuntado.", W / 2.0, y + 30.0, 15.0, GRIS2, CEN, W - 28.0)
	else:
		return false
	alto = 0.0
	return true

## Fila de tabla: textos con su x y su alineación.
func _fila(y: float, celdas: Array, mia: bool, a: Array, h: float = 32.0, tam: float = 14.0) -> void:
	_r(14.0, y, W - 28.0, h, Color("fff0c2") if mia else HUESO)
	_r(14.0, y + h - 1.0, W - 28.0, 1.0, Color("dddccf"))
	for c in celdas:
		_t(str(c[0]), c[1], y + h / 2.0, tam, TINTA2, c[2], c[3] if c.size() > 3 else 0.0)
	if not a.is_empty() and y + h > 58.0 and y < H:
		zonas.append({"r": Rect2(14.0, y, W - 28.0, h), "a": a})

func _titulos(y: float, celdas: Array) -> float:
	_r(14.0, y, W - 28.0, 24.0, Color("e6e5da"))
	for c in celdas: _t(str(c[0]), c[1], y + 12.0, 11.0, GRIS2, c[2])
	return y + 24.0

func _pinta_ranking() -> void:
	var f := de(ver)
	var y := 70.0 - desp
	for i in FERIA.size():
		_chip(Rect2(14.0 + (i % 3) * 112.0, y + floorf(i / 3.0) * 36.0, 106.0, 29.0), str(FERIA[i]["ciudad"]), str(FERIA[i]["id"]) == ver, ["ranking", FERIA[i]["id"]])
	y = _parr("%s. Cuenta la mejor marca de cada uno. Toca un nombre para ver sus estadísticas." % str(f["nom"]), 14.0, y + 78.0, W - 28.0, 13.0) + 8.0
	var top: Array = datos.get("top", []) if typeof(datos) == TYPE_DICTIONARY and typeof(datos.get("top")) == TYPE_ARRAY else []
	if not _sin_datos(y, top.is_empty()):
		y = _titulos(y, [["#", 32.0, CEN], ["Jugador", 54.0, IZQ], ["Récord", 262.0, DER], ["Partidas", 338.0, DER]])
		var mia = datos.get("yo")
		var estoy := false
		for t in top:
			var m: bool = typeof(mia) == TYPE_DICTIONARY and str(mia["nombre"]) == str(t["nombre"])
			estoy = estoy or m
			_fila_ranking(y, t, m)
			y += 32.0
		if typeof(mia) == TYPE_DICTIONARY and not estoy:
			_t("· · ·", W / 2.0, y + 9.0, 14.0, GRIS2, CEN)
			_fila_ranking(y + 18.0, mia, true)
			y += 50.0
		y += 10.0
		if typeof(mia) != TYPE_DICTIONARY:
			y = _parr("Aún no estás: juega una vez en %s para entrar en la pizarra." % str(f["ciudad"]) if yo() != "" else SUBE, 14.0, y, W - 28.0, 12.5)
		alto = y + 16.0 + desp
	_cabecera("Ranking")

func _fila_ranking(y: float, t: Dictionary, m: bool) -> void:
	_fila(y, [[str(t["nombre"]), 54.0, IZQ, 150.0], [int(t["mejor"]), 262.0, DER], [int(t["partidas"]), 338.0, DER]], m, ["stats", str(t["nombre"])])
	_medalla(int(t["puesto"]), 32.0, y + 16.0)

func _pinta_medallero() -> void:
	var y := _parr("Oro, plata y bronce de cada uno de los seis juegos. A igualdad, gana quien tenga más puntos de feria (10 por el primer puesto, 9 por el segundo…).", 14.0, 70.0 - desp, W - 28.0, 13.0) + 8.0
	var l: Array = datos if typeof(datos) == TYPE_ARRAY else []
	if not _sin_datos(y, l.is_empty()):
		y = _titulos(y, [["#", 32.0, CEN], ["Jugador", 54.0, IZQ], ["Puntos", 338.0, DER]])
		for i in 3:
			draw_circle(Vector2(206.0 + i * 32.0, y - 12.0), 8.0, TINTA2)
			draw_circle(Vector2(206.0 + i * 32.0, y - 12.0), 6.0, [Color("e8c84a"), Color("c8ccd0"), Color("d09a62")][i])
		for i in l.size():
			var t: Dictionary = l[i]
			_fila(y, [[str(t["nombre"]), 54.0, IZQ, 130.0], [int(t["oro"]), 206.0, CEN], [int(t["plata"]), 238.0, CEN], [int(t["bronce"]), 270.0, CEN], [int(t["puntos"]), 338.0, DER]], str(t["nombre"]).to_lower() == yo().to_lower(), ["stats", str(t["nombre"])])
			_medalla(i + 1, 32.0, y + 16.0)
			y += 32.0
		alto = y + 20.0 + desp
	_cabecera("Medallero general")

func _tres(y: float, c: Array) -> float:
	for i in 3:
		_pastilla(14.0 + i * 113.0, y, 106.0, 58.0)
		_t(str(c[i][0]), 67.0 + i * 113.0, y + 21.0, 20.0, TINTA2, CEN, 96.0)
		_t(str(c[i][1]), 67.0 + i * 113.0, y + 43.0, 11.5, GRIS2, CEN, 98.0)
	return y + 72.0

func _pinta_stats() -> void:
	var soy := quien == "" or quien.to_lower() == yo().to_lower()
	var d: Dictionary = datos if typeof(datos) == TYPE_DICTIONARY else {}
	var local: bool = soy and datos != null and str(d.get("estado", "")) != "ok"  # sin cuenta o sin conexión: lo del aparato
	var y := 72.0 - desp
	if not local and _sin_datos(y, str(d.get("estado", "")) != "ok"):
		_cabecera("Mis estadísticas" if soy else "Estadísticas de " + quien)
		return
	var js := {}
	var tot := {"partidas": 0, "segundos": 0, "medallas": 0, "juegos": 0}
	if local:
		for f in FERIA:
			var m := mio(str(f["id"]))
			if m["partidas"] > 0:
				js[f["id"]] = {"mejor": m["mejor"], "media": roundi(float(m["suma"]) / m["partidas"]), "partidas": m["partidas"], "puesto": 0}
				tot["partidas"] += m["partidas"]
				tot["segundos"] += m["seg"]
				tot["juegos"] += 1
	else:
		js = d["juegos"]
		tot = d["total"]
	var gen := int(d["general"]) if d.get("general") != null else 0
	if local:
		y = _parr("Lo jugado en este aparato. " + (SUBE if yo() == "" else "Sin conexión, la pizarra no se ve."), 14.0, y, W - 28.0, 13.0) + 8.0
	else:
		y = _parr(str(d["nombre"]) + (" · %dº en el medallero general" % gen if gen > 0 else ""), 14.0, y, W - 28.0, 14.5, TINTA2) + 8.0
	y = _tres(y, [[int(tot["partidas"]), "partidas"], [int(tot["medallas"]), "medallas"], ["%dº" % gen if gen > 0 else "–", "general"]])
	y = _titulos(y, [["Juego", 22.0, IZQ], ["Récord", 176.0, DER], ["Media", 224.0, DER], ["Partidas", 286.0, DER], ["Puesto", 340.0, DER]])
	for f in FERIA:
		var s: Dictionary = js.get(f["id"], {})
		_fila(y, [[str(f["ciudad"]), 22.0, IZQ, 100.0]] + ([[int(s["mejor"]), 176.0, DER], [int(s["media"]), 224.0, DER], [int(s["partidas"]), 286.0, DER]] if not s.is_empty() else [["–", 176.0, DER], ["–", 224.0, DER], ["–", 286.0, DER]]), false, ["ranking", f["id"]], 32.0, 13.5)
		_medalla(int(s.get("puesto", 0)), 322.0, y + 16.0)
		y += 32.0
	y += 14.0
	var rec := 0
	for f in FERIA: rec += int(mio(str(f["id"]))["rec"])
	y = _tres(y, [[int(round(int(tot["segundos"]) / 60.0)), "minutos jugados"], [rec, "récords batidos"] if soy else [_mejor_puesto(js), "mejor puesto"], ["%d/6" % int(tot["juegos"]), "juegos probados"]])
	if not local:
		_t("Últimas partidas", 14.0, y + 8.0, 17.0)
		y += 24.0
		var ult: Array = d.get("ultimas", [])
		for u in ult:
			var f := de(str(u["juego"]))
			_fila(y, [[str(f["ciudad"]), 22.0, IZQ], ["%d %s" % [int(u["puntos"]), str(f["uni"])], 338.0, DER]], false, [], 28.0, 13.5)
			y += 28.0
		if ult.is_empty():
			y = _parr("Todavía ninguna.", 14.0, y, W - 28.0, 13.0)
	alto = y + 20.0 + desp
	_cabecera("Mis estadísticas" if soy else "Estadísticas de " + quien)

func _mejor_puesto(js: Dictionary) -> String:
	var b := 0
	for k in js:
		var p := int(js[k].get("puesto", 0))
		if p > 0 and (b == 0 or p < b): b = p
	return "%dº" % b if b > 0 else "–"

# ---------------------------------------------------------------- pintar: los juegos

func _cielo(a: String, b: String) -> void:
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(W, 0), Vector2(W, H), Vector2(0, H)]), PackedColorArray([Color(a), Color(a), Color(b), Color(b)]))

func _marco(x: float, y: float, w: float, h: float, grueso: float = 2.0, c: Color = TINTA2) -> void:
	draw_rect(Rect2(x, y, w, h), c, false, grueso)

func _pinta_juego() -> void:
	var f := de(id)
	match id:
		"puente": _pinta_puente()
		"teselas": _pinta_teselas()
		"ciguena": _pinta_ciguena()
		"escudero": _pinta_escudero()
		"patitos": _pinta_patitos()
		"cerezas": _pinta_cerezas()
	_pastilla(10.0, 10.0, 150.0, 40.0)
	_t("%d %s" % [int(g["pts"]), str(f["uni"])], 22.0, 30.0, 20.0, TINTA2, IZQ, 128.0)
	for i in int(g.get("vidas", 0)):
		_corazon(178.0 + i * 22.0, 30.0)
	if estado != "fin":
		_pastilla(W - 78.0, 12.0, 66.0, 34.0)  # «Salir» se mira aparte (_salir_en): no es de las zonas
		_t("Salir", W - 45.0, 29.0, 14.0, TINTA2, CEN)
		return
	_r(0, 0, W, H, Color(0.08, 0.08, 0.08, 0.55))
	var nota := str(fin["nota"])
	var frase := "Saturio: «%s»" % str(fin["frase"])
	var an := 320.0
	var alto_f := 130.0
	if nota != "": alto_f = _parr(nota, 0, alto_f, an - 36.0, 13.5, GRIS2, false) + 4.0
	if int(fin["puesto"]) > 0: alto_f += 24.0
	if str(fin["falta"]) != "": alto_f = _parr(str(fin["falta"]), 0, alto_f, an - 36.0, 13.5, GRIS2, false) + 4.0
	var h := _parr(frase, 0, alto_f, an - 36.0, 13.0, GRIS2, false) + 72.0
	var y0 := (H - h) / 2.0
	_pastilla(20.0, y0, an, h, UI.FONDO)
	_t("¡Récord!" if fin["record"] else "Fin de la partida", W / 2.0, y0 + 28.0, 21.0, TINTA2, CEN)
	_t(str(int(fin["puntos"])), W / 2.0, y0 + 70.0, 42.0, TINTA2, CEN)
	_t(str(f["uni"]), W / 2.0, y0 + 106.0, 14.0, TINTA2, CEN)
	var y := y0 + 130.0
	if nota != "": y = _parr(nota, 38.0, y, an - 36.0, 13.5, UI.TEJA) + 4.0
	if int(fin["puesto"]) > 0:
		var sube := " (subes desde el %dº)" % int(fin["antes"]) if int(fin["antes"]) > int(fin["puesto"]) else ""
		_t("Puesto %d de %d%s" % [int(fin["puesto"]), int(fin["de"]), sube], 38.0, y + 8.0, 15.0, TINTA2, IZQ, an - 36.0)
		y += 24.0
	if str(fin["falta"]) != "": y = _parr(str(fin["falta"]), 38.0, y, an - 36.0, 13.5) + 4.0
	y = _parr(frase, 38.0, y, an - 36.0, 13.0) + 14.0
	_boton(Rect2(34.0, y, 92.0, 42.0), "Otra vez", ["jugar", id], MIEL2)
	_boton(Rect2(134.0, y, 92.0, 42.0), "Ranking", ["ranking", id])
	_boton(Rect2(234.0, y, 92.0, 42.0), "Barraca", ["barraca"])

func _corazon(x: float, y: float) -> void:
	for q in [[-7, -5, 5, 4], [2, -5, 5, 4], [-8, -3, 16, 4], [-6, 1, 12, 3], [-4, 4, 8, 2], [-2, 6, 4, 2]]:
		_r(x + q[0], y + q[1], q[2], q[3], Color("a8323a"))

func _pinta_puente() -> void:
	var base: float = H - 120.0 + g["cam"]
	_cielo("bcd6e6", "efe6cf")
	_r(0, base + 22.0, W, H, Color("4a7fa8"))
	for i in 6: _r(fmod(i * 70.0 + g["t"] * 20.0, W), base + 40.0 + i * 9.0, 30.0, 3.0, Color("7ea9c6"))
	var pila: Array = g["pila"]
	var top: Dictionary = pila.back()
	var cx: float = top["x"] + top["w"] / 2.0
	for n in range(3, pila.size(), 2):
		for k in [-1.0, 1.0]: draw_line(Vector2(cx, base - n * 22.0), Vector2(cx + k * (40.0 + n * 9.0), base + 14.0), Color(0.16, 0.16, 0.16, 0.45), 1.5)
	_r(0, base + 14.0, W, 8.0, Color("b7ad92"))
	for n in pila.size():
		var y := base - n * 22.0
		if y > H or y < -22.0: continue
		_r(pila[n]["x"], y, pila[n]["w"], 22.0, Color("e8e4d8") if n % 2 == 1 else Color("d8d2c2"))
		_marco(pila[n]["x"], y, pila[n]["w"], 22.0)
	for c in g["caen"]:
		if c["dy"] < H * 2.0: _r(c["x"], base - c["n"] * 22.0 + c["dy"], c["w"], 22.0, TEJA2)
	if estado != "fin":
		_r(g["mov"]["x"], base - pila.size() * 22.0, g["mov"]["w"], 22.0, MIEL2)
		_marco(g["mov"]["x"], base - pila.size() * 22.0, g["mov"]["w"], 22.0)
	if int(g["pts"]) < 2: _t("Toca para soltar el bloque", W / 2.0, H - 40.0, 17.0, HUESO, CEN)

func _pinta_teselas() -> void:
	_cielo("e9dcc6", "d8c7a8")
	var x0 := (W - 270.0) / 2.0
	var y0 := H / 2.0 - 115.0
	_r(x0 - 12.0, y0 - 12.0, 294.0, 294.0, Color("8a6a3a"))
	for c in 9:
		var x := x0 + (c % 3) * 90.0 + 4.0
		var y := y0 + floorf(c / 3.0) * 90.0 + 4.0
		var on: bool = int(g["luz"]) == c or (int(g["toque"]) == c and g["tt"] > 0.0)
		_r(x, y, 82.0, 82.0, _c(["e0b85a", "c4673f", "7c8a4a", "4a7fa8", "f8f7ef", "8a6bb0", "2a2a2a", "d09a62", "5b6b7a"][c], 1.0 if on else 0.38))
		for k in [20.0, 40.0, 60.0]:
			_r(x, y + k, 82.0, 2.0, Color(0, 0, 0, 0.12))
			_r(x + k, y, 2.0, 82.0, Color(0, 0, 0, 0.12))
		if on: _marco(x, y, 82.0, 82.0, 5.0, HUESO if c == 6 else TINTA2)
		elif str(g["fase"]) == "turno" and int(g["cur"]) == c and Partida.manejo != "panel": _marco(x, y, 82.0, 82.0, 2.0)
	_t({"muestra": "Mira bien…", "turno": "Tu turno: %d más" % (g["sec"].size() - int(g["i"])), "bien": "¡Bien!", "fallo": "¡Esa no era!"}[g["fase"]], W / 2.0, y0 - 40.0, 20.0, TINTA2, CEN)
	_t("Mosaico romano de Mérida", W / 2.0, minf(H - 24.0, y0 + 310.0), 14.0, Color("6b5a3a"), CEN)

func _pinta_ciguena() -> void:
	_cielo("f3d9b5", "e7c79a")
	_r(120, H - 90.0, 120, 90, Color("c9b48a"))
	_r(140, H - 130.0, 80, 40, Color("c9b48a"))
	_r(170, H - 120.0, 20, 22, TINTA2)
	var nw: float = 40.0 + minf(60.0, g["pts"] * 1.2)
	_r(180.0 - nw / 2.0, H - 142.0, nw, 12, Color("8a6a3a"))
	for c in g["cosas"]:
		if c["mala"]:
			_r(c["x"] - 10.0, c["y"] - 12.0, 20, 24, Color(1, 1, 1, 0.85))
			_marco(c["x"] - 10.0, c["y"] - 12.0, 20, 24, 2.0, Color("5b6b7a"))
			_r(c["x"] - 6.0, c["y"] - 16.0, 4, 6, Color("5b6b7a"))
			_r(c["x"] + 2.0, c["y"] - 16.0, 4, 6, Color("5b6b7a"))
		else:
			_giro(c["x"], c["y"], c["r"])
			_r(-16, -2, 32, 4, Color("7a5a2a"))
			_r(4, -7, 3, 7, Color("7a5a2a"))
			_base()
	var x: float = g["x"]
	var y := H - 130.0
	for q in [[-18, -10, 30, 18, "f8f7ef"], [-18, 2, 20, 6, "2a2a2a"], [6, -26, 8, 18, "f8f7ef"], [6, -30, 12, 8, "f8f7ef"], [18, -27, 16, 4, "c4673f"], [-6, 8, 3, 14, "c4673f"], [2, 8, 3, 14, "c4673f"], [12, -28, 2, 2, "2a2a2a"]]:
		_r(x + q[0], y + q[1], q[2], q[3], Color(q[4]))
	if g["t"] < 3.0: _t("Arrastra el dedo: ramitas sí, plásticos no", W / 2.0, H / 2.0, 16.0, TINTA2, CEN, W - 24.0)

func _pinta_escudero() -> void:
	_cielo("d8d2e6", "c9b48a")
	var pie := Color("a89a7a")
	_r(40, H - 260.0, 280, 170, pie)
	for i in 7: _r(40 + i * 42.67, H - 276.0, 24, 16, pie)
	_r(140, H - 340.0, 80, 90, pie)
	for i in 3: _r(140 + i * 30, H - 356.0, 20, 16, pie)
	_r(165, H - 150.0, 30, 60, Color("6b5a3a"))
	_r(0, H - 90.0, W, 90, OLIVA2)
	var cy := H / 2.0 - 80.0
	if str(g["fl"]) != "":
		_giro(W / 2.0, cy, {"arriba": 0.0, "der": PI / 2.0, "abajo": PI, "izq": -PI / 2.0}[g["fl"]])
		var pol := PackedVector2Array([Vector2(0, -60), Vector2(45, 0), Vector2(18, 0), Vector2(18, 55), Vector2(-18, 55), Vector2(-18, 0), Vector2(-45, 0)])
		draw_colored_polygon(pol, TEJA2 if g["trampa"] else HUESO)
		pol.append(pol[0])
		draw_polyline(pol, TINTA2, 4.0)
		_base()
		var q := clampf(g["tl"] / g["lim"], 0.0, 1.0)
		_r(W / 2.0 - 80.0, cy + 80.0, 160, 10, TINTA2)
		_r(W / 2.0 - 80.0, cy + 80.0, 160.0 * q, 10, OLIVA2 if q > 0.35 else TEJA2)
		_pastilla(W / 2.0 - 110.0, cy + 100.0, 220.0, 34.0)
		_t("¡ROJA: al revés!" if g["trampa"] else "Desliza hacia la flecha", W / 2.0, cy + 117.0, 16.0, TINTA2, CEN)
	if g["flash"] > 0.0: _r(0, 0, W, H, Color(TEJA2, 0.3))
	elif g["bien"] > 0.0: _r(0, 0, W, H, Color(OLIVA2, 0.18))

func _pinta_patitos() -> void:
	var ag := H - 180.0
	_cielo("cfe0e6", "e9e1c9")
	var pied := Color("b7a27a")
	_r(0, ag - 150.0, W, 26, pied)
	for i in 4: _r(30.0 + i * 90.0, ag - 124.0, 30, 124, pied)
	for i in range(-1, 4):  # los ojos del puente: se rellena la piedra por encima del arco
		var cx := 90.0 + i * 90.0
		for k in 15:
			var dx := -30.0 + k * 4.0
			_r(cx + dx, ag - 125.0, 4.2, 33.0 - sqrt(maxf(0.0, 900.0 - pow(dx + 2.0, 2))), pied)
	_r(170, ag - 190.0, 20, 40, pied)
	_r(0, ag, W, H - ag, Color("4a7fa8"))
	for i in 5: _r(fmod(i * 90.0 + g["t"] * 12.0, W), ag + 20.0 + i * 14.0, 40, 2, Color("7ea9c6"))
	_r(0, H - 190.0, 50, 26, Color("8a7a5a"))
	for o in g["ondas"]:
		draw_set_transform(Vector2(ox + o["x"] * S, (ag + 2.0) * S), 0.0, Vector2(S, S * 0.25))
		draw_arc(Vector2.ZERO, o["r"], 0.0, TAU, 24, Color(0.97, 0.97, 0.94, 0.8), 2.0)
		_base()
	if g["pied"] != null: _r(g["pied"]["x"] - 6.0, g["pied"]["y"] - 3.0, 12, 6, Color("5b6b7a"))
	var by := H - 106.0
	for m in [["Ángulo", 20.0, 0.12, 0.32, g["a"]], ["Fuerza", 200.0, 0.7, 0.3, g["f"]]]:
		_t(m[0], m[1], by - 12.0, 14.0, HUESO)
		_r(m[1], by, 140, 14, HUESO)
		_r(m[1] + 140.0 * m[2], by, 140.0 * m[3], 14, Color(OLIVA2, 0.6))
		_marco(m[1], by, 140, 14)
		_r(m[1] + 140.0 * m[4] - 2.0, by - 4.0, 4, 22, TINTA2)
	var s := ""
	match str(g["fase"]):
		"ang": s = "Toca para fijar el ÁNGULO (bajito)"
		"fue": s = "Toca para fijar la FUERZA"
		"espera", "fin": s = "%d %s" % [int(g["ultimo"]), "salto" if int(g["ultimo"]) == 1 else "saltos"]
	_t(s, W / 2.0, H - 64.0, 16.0, HUESO, CEN, W - 24.0)
	_t("Piedras:", 120.0, H - 30.0, 14.0, HUESO)
	for i in int(g["piedras"]): draw_circle(Vector2(192.0 + i * 16.0, H - 30.0), 5.0, HUESO)

func _pinta_cerezas() -> void:
	_cielo("cfe3d6", "f3e7d2")
	draw_colored_polygon(PackedVector2Array([Vector2(0, H * 0.55), Vector2(W * 0.45, H * 0.4), Vector2(W, H * 0.58), Vector2(W, H), Vector2(0, H)]), Color("8fae6a"))
	for i in 9:
		var x := fmod(i * 47.0, W) + 10.0
		var y := H * 0.6 + (i * 53) % 120
		_r(x, y, 26, 18, Color("6f8f4e"))
		_r(x + 6, y + 5, 3, 3, Color("a8323a"))
		_r(x + 16, y + 9, 3, 3, Color("a8323a"))
	_r(W / 2.0 - 40.0, H - 60.0, 80, 40, Color("b89a6a"))
	_r(W / 2.0 - 40.0, H - 60.0, 80, 6, Color("8a6a3a"))
	for c in g["cosas"]:
		if c["avispa"]:
			_giro(c["x"], c["y"], sin(c["rot"] * 4.0) * 0.2)
			for q in [[-14, -8, 28, 16, "e0b85a"], [-6, -8, 5, 16, "2a2a2a"], [4, -8, 5, 16, "2a2a2a"], [14, -3, 5, 6, "2a2a2a"], [-6, -18, 10, 9, "f8f7ef"], [4, -16, 8, 7, "f8f7ef"]]:
				_r(q[0], q[1], q[2], q[3], Color(q[4]))
			_base()
		else:
			var p := Vector2(c["x"], c["y"])
			draw_line(p + Vector2(0, -14), p + Vector2(4, -26), Color("5d7a3a"), 2.0)
			if c["par"]:
				draw_line(p + Vector2(18, -8), p + Vector2(4, -26), Color("5d7a3a"), 2.0)
				_cereza(p + Vector2(18, 6), 12.6)
			_cereza(p, 14.0)
	for q in g["trozos"]:
		var a := clampf(q["v"], 0.0, 1.0)
		var pol := PackedVector2Array()
		for i in 9: pol.append(Vector2(q["x"], q["y"]) + Vector2.from_angle(i * PI / 8.0 + (0.0 if q["k"] > 0.0 else PI)) * 11.2)
		draw_colored_polygon(pol, _c("c8303a", a))
		_r(q["x"] - 10.0, q["y"] - 1.0, 20, 2, _c("f2d7a0", a))
	var r: Array = g["rastro"]
	for i in range(1, r.size()): draw_line(r[i - 1]["p"], r[i]["p"], Color(0.97, 0.97, 0.94, clampf(r[i]["v"] * 3.0, 0.0, 1.0)), 2.0 + i * 0.6)
	if g["msg"] != null: _t(g["msg"]["t"], clampf(g["msg"]["p"].x, 70.0, W - 70.0), g["msg"]["p"].y - 26.0, 20.0, _c("2a2a2a", clampf(g["msg"]["v"] * 2.0, 0.0, 1.0)), CEN)
	if g["t"] < 3.0: _t("Desliza el dedo para cortar las cerezas", W / 2.0, H / 2.0, 16.0, TINTA2, CEN, W - 24.0)

func _cereza(p: Vector2, r: float) -> void:
	draw_circle(p, r, Color("c8303a"))
	_r(p.x - r * 0.5, p.y - r * 0.5, 4, 4, Color(1, 1, 1, 0.55))
