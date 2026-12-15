extends Control
## MINIJUEGOS A PANTALLA COMPLETA (15-12, solo beta; D-POKEHISPANIA-MINIJUEGOS, decisión de Javier del 14-12: «Los cuatro
## jugables»). Reglas, ritmo y textos de la maqueta jugable de Javier (Drive, POKEHISPANIA/minijuegos_2026-12-14):
##   tajo       Vuelo del Tajo: buitre visto desde arriba, tres carriles; rocas, bandadas de grajillas y el águila.
##   termicas   Térmicas: planear de la Sierra de San Pedro a la Vera; Vuelo gasta fuerza, las corrientes suben y recargan.
##   escobazos  Los Escobazos de Jarandilla: tocar las escobas que asoman para que Raposín las encienda; vecinos y gatos, no.
##   cueva      La cueva: un murciélago aletea entre estalactitas y coge mosquitos.
## Ocupa TODA la pantalla del móvil (va en su propia capa, por encima del mapa y del panel táctil): sin cruceta ni botones,
## solo «Menú» arriba a la derecha. Con el dedo; en teclado, flechas y espacio. Pantalla «Toca para empezar» y, al acabar,
## panel con puntos, récord y «Otra vez» / «Salir». Récord por minijuego en la partida (Partida.datos["minijuegos"]) y
## premio pequeño la primera vez y por récord. De prueba (laboratorio del creador) no guarda nada ni da premio.
## Todo se mide en puntos de maqueta: 360 de ancho; el alto, el que dé la pantalla.

signal cerrado(resultado)

const UI = preload("res://codigo/ui.gd")
const Vuelo = preload("res://codigo/vuelo.gd")

const ORDEN := ["tajo", "termicas", "escobazos", "cueva"]
const JUEGOS := {
	"tajo": {"nombre": "Vuelo del Tajo", "hace_falta": "vuelo",
		"instr": ["Vuelo del Tajo", "Montas en el buitre por el cañón.", "Toca a un lado o desliza", "para cambiar de carril.", "Ojo con el «!»: el águila", "se tira a por ti.", "Toca para volar"]},
	"termicas": {"nombre": "Térmicas", "hace_falta": "vuelo",
		"instr": ["De San Pedro a la Vera", "Planeas solo y vas bajando.", "Toca para usar Vuelo", "(gasta fuerza).", "Métete en las corrientes:", "te suben y te recargan.", "Toca para despegar"]},
	"escobazos": {"nombre": "Los Escobazos", "hace_falta": "fuego",
		"instr": ["Los Escobazos", "Noche del 7 de diciembre", "en Jarandilla de la Vera.", "Toca las escobas para que", "Raposín las encienda.", "¡A los vecinos y gatos no!", "Toca para empezar"]},
	"cueva": {"nombre": "La cueva", "hace_falta": "noche",
		"instr": ["La cueva de Castañar", "El murciélago cruza la cueva.", "Toca para aletear.", "No toques techo ni suelo", "ni las estalactitas.", "Coge mosquitos de propina.", "Toca para empezar"]},
}
const PREMIO_PRIMERA := 50   ## perras la primera vez que se juega cada uno
const PREMIO_RECORD := 20    ## perras por cada récord nuevo después
const PREMIO_VERA := 100     ## perras la primera vez que se llega a La Vera en Térmicas
const FIN_TERMICAS := 6000.0
const SITIOS := [[0.0, "Sierra de San Pedro"], [1300.0, "Cáceres"], [2700.0, "Llanos"], [3900.0, "Monfragüe"], [4900.0, "Plasencia"], [6000.0, "La Vera"]]

## Dibujos de la maqueta para lo que el juego no tiene como alimaña (buitre, águila, grajilla, murciélago, mosquito).
const PAL := {"k": "2a2a2a", "b": "6b4a2f", "B": "8f6b45", "w": "efe6d2", "y": "e0b030", "t": "3d2a1c", "o": "e07a2a", "O": "f3a64a", "r": "c8402a", "f": "ffd34a", "g": "7a7a7a", "G": "b8b8b0", "p": "e8b896", "n": "4a3a5a", "N": "6e5a80", "s": "9a7348", "e": "fff7d0", "v": "3f6b3a"}
const VUL_A := ["...kk...........", "...kbk..........", "....kbbk........", ".....kbBbk......", "..kk..kbBBbk.ww.", ".kttbbbbbbbbwwwk", "kttkbbbbbbbbbwyy", "....kkkkkkkk...."]
const VUL_B := ["................", "................", "................", "..............w.", "..kk.........ww.", ".kttbbbbbbbbwwwk", "kttkbbBBBBbbbwyy", "....kbBBBbk.....", ".....kbBbk......", "......kbk......."]
const VUL_T := [".......ww.......", "......wwww......", "......kwwk......", "kbbbbbbbbbbbbbbk", "tbBBBbbbbbbBBBbt", ".tbbbbbbbbbbbbt.", "..tt..bbbb..tt..", "......bbbb......", ".......tt.......", "......tttt......"]
const VUL_T2 := [".......ww.......", "......wwww......", "......kwwk......", "..kbbbbbbbbbbk..", ".tbBBbbbbbbBBbt.", "tbbbbbbbbbbbbbbt", "t.tt..bbbb..tt.t", "......bbbb......", ".......tt.......", "......tttt......"]
const AGU := ["......kkkk......", ".......nn.......", "..nn..nnnn..nn..", ".nNNNnnnnnnNNNn.", "nNNNnnnnnnnnNNNn", "......kyyk......", ".......yy......."]
const GRA := ["..kk..", "kkkkkk", ".kgk..", "..k..."]
const PLU := ["...w", "..ww", ".wGw", "ww..", "w..."]
const BAT_A := ["k.........k.", "kk..k.k..kk.", "knnnkkkknnnk", ".knnnkkknnk.", "..k.keek.k..", "....k..k...."]
const BAT_B := ["....k.k.....", "...kkkkk....", "..nkkeekn...", ".nnnkkknnn..", "nnk.....knn.", "k.........k."]
const ESC := ["y.y.y.y", "yyyyyyy", "ysysysy", "yyyyyyy", ".yyyyy.", "...s...", "...s...", "...s...", "...s...", "...s..."]
const MOS := ["G.G", ".k.", "G.G"]

var P
var id := "tajo"
var de_prueba := false
var manual := false          ## pruebas: el tiempo no corre solo (se llama a avanzar)
var sobre_el_mapa := true    ## Principal: no poner el telón de las pantallas completas (esta ya lo tapa todo)
var capa: CanvasLayer
var azar := RandomNumberGenerator.new()
var estado := "listo"        ## listo (toca para empezar) · jugando · fin
var W := 360.0
var H := 640.0
var S := 1.0
var ox := 0.0
var g := {}                  ## lo que lleva la partida del minijuego
var fin := {}                ## titulo, puntos, linea, unidad, record, premio, nuevo
var vibraciones := 0
var _pend = null             ## Vuelo del Tajo: dedo apoyado (al soltar se decide si es toque o deslizar)
var _t_fin := 0.0

# ---------------------------------------------------------------- abrir y cerrar

## Abre el minijuego y devuelve su pantalla (las pruebas la manejan a mano). Para jugarlo y esperar, «jugar».
static func abrir(P_, id_: String, de_prueba_: bool = false, semilla: int = -1) -> Control:
	var mj: Control = (load("res://codigo/minijuegos.gd") as GDScript).new()
	mj.P = P_
	mj.id = id_ if JUEGOS.has(id_) else "tajo"
	mj.de_prueba = de_prueba_
	if semilla >= 0:
		mj.azar.seed = semilla
	else:
		mj.azar.randomize()
	mj.capa = CanvasLayer.new()
	mj.capa.layer = 20  # por encima del mapa, de las pantallas y del panel táctil
	P_.add_child(mj.capa)
	mj.capa.add_child(mj)
	P_.pila.append(mj)  # mientras está abierto, el mapa no recibe nada
	P_.mundo.queue_redraw()
	return mj

static func jugar(P_, id_: String, de_prueba_: bool = false) -> Dictionary:
	var mj: Control = abrir(P_, id_, de_prueba_)
	var r: Dictionary = await mj.cerrado
	return r

static func record(id_: String) -> int:
	var r = Partida.datos.get("minijuegos", {})
	return int((r.get(id_, {}) as Dictionary).get("record", 0)) if typeof(r) == TYPE_DICTIONARY else 0

## ¿Lleva el equipo lo que pide el minijuego? ("" = sí; si no, la frase que lo explica).
static func falta(id_: String) -> String:
	var hace: String = str(JUEGOS.get(id_, {}).get("hace_falta", ""))
	for ind in Partida.datos.get("equipo", []):
		if hace == "vuelo" and Vuelo.sabe_volar(ind):
			return ""
		if hace != "vuelo" and str(Datos.alimanas.get(str(ind.get("especie", "")), {}).get("tipo", "")) == hace:
			return ""
	match hace:
		"vuelo": return "Para esto hace falta llevar una alimaña que sepa Vuelo."
		"fuego": return "Para esto hace falta llevar una alimaña de tipo fuego."
		"noche": return "Para esto hace falta llevar una alimaña de tipo noche."
	return ""

## Guion «minijuego» de una persona del mapa (línea «juego: tajo»): dice lo suyo, mira si se lleva lo que hace falta y ofrece jugar.
static func guion(M, o: Dictionary) -> void:
	var P_ = M.principal
	var id_ := str(o.get("juego", ""))
	if not JUEGOS.has(id_):
		await P_.decir(o.get("texto", ["..."]))
		return
	await P_.decir(o.get("texto", ["..."]))
	var f := falta(id_)
	if f != "":
		await P_.decir(o.get("texto_falta", [f]))
		return
	var rec := record(id_)
	var k: int = await P_.elegir("«%s»%s" % [str(JUEGOS[id_]["nombre"]), (". Tu récord: %d." % rec) if rec > 0 else ""], ["Jugar", "Ahora no"], true)
	if k != 0:
		return
	await jugar(P_, id_)

## Lista de los cuatro para el laboratorio del creador: se prueban sin ir al sitio, sin premio y sin tocar la partida.
static func menu_prueba(P_) -> void:
	var sel := 0
	while true:
		var ops: Array = []
		for i in ORDEN:
			ops.append(str(JUEGOS[i]["nombre"]))
		ops.append("Atrás")
		var k: int = await P_.elegir("Minijuegos, de prueba: no dan premio ni guardan récord.", ops, true, sel)
		if k < 0 or k >= ORDEN.size():
			return
		sel = k
		await jugar(P_, str(ORDEN[k]), true)

func salir() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	P.pila.erase(self)
	P.mundo.queue_redraw()
	var r := {"id": id, "puntos": int(fin.get("puntos", 0)), "record": record(id), "premio": int(fin.get("premio_total", 0)), "jugado": not fin.is_empty()}
	cerrado.emit(r)
	capa.queue_free()

# ---------------------------------------------------------------- vida de la pantalla

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_medir()
	iniciar()

func _medir() -> void:
	var v: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = v  # en su capa no hay padre que la estire: se mide con la pantalla
	S = minf(v.x / 360.0, v.y / 560.0)
	W = 360.0
	H = v.y / S
	ox = (v.x - W * S) / 2.0

func _process(dt: float) -> void:
	var v: Vector2 = get_viewport_rect().size
	if size != v:
		_medir()  # la pantalla ha cambiado de tamaño (giro, barra del navegador)
	if not manual:
		avanzar(minf(dt, 0.05))
	queue_redraw()

func iniciar() -> void:
	estado = "listo"
	fin = {}
	_pend = null
	_t_fin = 0.0
	match id:
		"tajo":
			g = {"carril": 1, "px": W / 2.0, "vidas": 3, "t": 0.0, "dist": 0.0, "sp": 170.0, "obs": [], "sale": 0.6, "plumas": 0, "inv": 0.0, "pasa": 0.0}
		"termicas":
			g = {"cx": 0.0, "y": H * 0.4, "vy": 0.0, "fuerza": 100.0, "t": 0.0, "aleteo": 0.0, "corrientes": [], "dentro": false, "llego": false}
			var x := 260.0
			while x < FIN_TERMICAS:
				var w: float = x / FIN_TERMICAS
				g["corrientes"].append({"x": x, "w": 70.0 - w * 10.0})
				x += azar.randf_range(260.0, 360.0) + w * 160.0
		"escobazos":
			g = {"t": 0.0, "queda": 45.0, "pts": 0, "racha": 1, "cosas": [], "sale": 0.4, "fx": [], "encendidas": 0, "sustos": 0, "huecos": []}
			for r in [0.27, 0.47]:
				for c in [0.2, 0.5, 0.8]:
					g["huecos"].append(Vector2(W * c, H * r))
			for c in [0.2, 0.5, 0.8]:
				g["huecos"].append(Vector2(W * c, H * 0.67))
		"cueva":
			g = {"y": H * 0.45, "vy": 0.0, "cols": [], "sig": 0.0, "pts": 0, "mosq": 0, "t": 0.0, "dx": 0.0}

func empezar() -> void:
	if estado != "listo":
		return
	estado = "jugando"
	if id == "cueva":
		g["vy"] = -265.0

func vibrar(ms: int) -> void:
	vibraciones += 1
	if P != null and P.panel != null:
		P.panel.vibrar(ms)

# ---------------------------------------------------------------- dedo y teclas

func _input(ev: InputEvent) -> void:
	var baja := false
	if ev is InputEventScreenTouch:
		baja = ev.pressed
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_index != MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			return
		baja = ev.pressed
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion or ev is InputEventMouseButton:
		get_viewport().set_input_as_handled()  # nada de lo de debajo (mapa, panel táctil) se entera
		return
	else:
		return
	get_viewport().set_input_as_handled()
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	p = Vector2((p.x - ox) / S, p.y / S)
	if baja:
		dedo_baja(p)
	else:
		dedo_sube(p)

func _en_menu(p: Vector2) -> bool:
	return p.x > W - 82.0 and p.y < 52.0

func _botones_fin() -> Array:
	var an := minf(W * 0.88, 320.0)
	var x0 := (W - an) / 2.0
	var y := H * 0.5 + 62.0
	var ab := (an - 36.0 - 10.0) / 2.0
	return [Rect2(x0 + 18.0, y, ab, 44.0), Rect2(x0 + 18.0 + ab + 10.0, y, ab, 44.0)]  # [Salir, Otra vez]

## Un dedo se apoya en p (puntos de maqueta).
func dedo_baja(p: Vector2) -> void:
	if estado == "fin":
		if _t_fin < 0.35:
			return  # el panel acaba de salir: un toque de más no lo cierra
		var b := _botones_fin()
		if (b[1] as Rect2).has_point(p):
			iniciar()
		elif (b[0] as Rect2).has_point(p) or _en_menu(p):
			salir()
		return
	if _en_menu(p):
		salir()
		return
	if estado == "listo":
		empezar()
		return
	if id == "tajo":
		_pend = p
	else:
		toque(p)

func dedo_sube(p: Vector2) -> void:
	if estado != "jugando" or id != "tajo" or _pend == null:
		_pend = null
		return
	var dx: float = p.x - (_pend as Vector2).x
	if absf(dx) > 28.0:
		mover_carril(1 if dx > 0.0 else -1)  # deslizar
	else:
		mover_carril(-1 if (_pend as Vector2).x < W / 2.0 else 1)  # tocar un lado
	_pend = null

## Teclado (Principal.pulsar): flechas y espacio.
func entrada(a: String) -> void:
	if estado == "fin":
		if a == "aceptar" and _t_fin >= 0.35:
			iniciar()
		elif a == "cancelar" or a == "menu":
			salir()
		return
	if a == "cancelar" or a == "menu":
		salir()
		return
	if estado == "listo":
		empezar()
		return
	match a:
		"izquierda":
			if id == "tajo": mover_carril(-1)
		"derecha":
			if id == "tajo": mover_carril(1)
		"aceptar", "arriba":
			if id != "tajo" and id != "escobazos": toque(Vector2(W / 2.0, H / 2.0))

func mover_carril(d: int) -> void:
	if estado == "jugando" and id == "tajo":
		g["carril"] = clampi(int(g["carril"]) + d, 0, 2)

## Un toque de juego en p (térmicas: Vuelo; escobazos: bola de fuego; cueva: aletazo).
func toque(p: Vector2) -> void:
	if estado != "jugando":
		return
	match id:
		"termicas":
			if float(g["fuerza"]) >= 12.0:
				g["vy"] = -150.0
				g["fuerza"] = float(g["fuerza"]) - 12.0
				g["aleteo"] = 0.25
				vibrar(10)
		"cueva":
			g["vy"] = -265.0
			vibrar(8)
		"escobazos":
			var dado = null
			var dm := 40.0
			for c in g["cosas"]:
				if str(c["estado"]) != "fuera":
					continue
				var h: Vector2 = g["huecos"][int(c["h"])]
				var d: float = p.distance_to(Vector2(h.x, h.y - 12.0))
				if d < dm:
					dm = d
					dado = c
			var fx := {"de": Vector2(W / 2.0, H * 0.9), "a": p, "t": 0.18, "txt": ""}
			if dado != null:
				var h2: Vector2 = g["huecos"][int(dado["h"])]
				fx["a"] = Vector2(h2.x, h2.y - 20.0)
				if str(dado["k"]) == "esc":
					dado["estado"] = "ardiendo"
					dado["vida"] = 0.6
					g["pts"] = int(g["pts"]) + 10 * int(g["racha"])
					fx["txt"] = "+%d" % (10 * int(g["racha"]))
					g["racha"] = mini(5, int(g["racha"]) + 1)
					g["encendidas"] = int(g["encendidas"]) + 1
					vibrar(15)
				else:
					dado["estado"] = "ay"
					dado["vida"] = 0.7
					g["racha"] = 1
					g["pts"] = maxi(0, int(g["pts"]) - 15)
					fx["txt"] = "¡Que me chamuscas!" if str(dado["k"]) == "vec" else "¡Miau!"
					g["sustos"] = int(g["sustos"]) + 1
					vibrar(120)
			g["fx"].append(fx)

# ---------------------------------------------------------------- el tiempo

func avanzar(dt: float) -> void:
	if estado == "fin":
		_t_fin += dt
		return
	if estado != "jugando":
		return
	match id:
		"tajo": _av_tajo(dt)
		"termicas": _av_termicas(dt)
		"escobazos": _av_escobazos(dt)
		"cueva": _av_cueva(dt)

func carril_x(l: int) -> float:
	return W * (0.2 + 0.3 * l)

func _av_tajo(dt: float) -> void:
	g["t"] = float(g["t"]) + dt
	var t: float = g["t"]
	var sp: float = 170.0 + t * 4.0
	g["sp"] = sp
	g["dist"] = float(g["dist"]) + sp * dt
	g["pasa"] = float(g["pasa"]) + sp * dt
	g["inv"] = maxf(0.0, float(g["inv"]) - dt)
	g["px"] = float(g["px"]) + (carril_x(int(g["carril"])) - float(g["px"])) * minf(1.0, dt * 14.0)
	g["sale"] = float(g["sale"]) - dt
	if float(g["sale"]) <= 0.0:
		g["sale"] = maxf(0.42, 0.95 - t * 0.012)
		var r := azar.randf()
		var l := azar.randi_range(0, 2)
		if r < 0.16:
			g["obs"].append({"k": "plu", "l": l, "y": -20.0})
		elif r < 0.36 and t > 5.0:
			g["obs"].append({"k": "agu", "l": int(g["carril"]), "y": -30.0, "aviso": 0.8})
		elif r < 0.5 and t > 12.0:
			g["obs"].append({"k": "band", "hueco": l, "y": -20.0})
		else:
			g["obs"].append({"k": "roca", "l": l, "y": -30.0})
	var py := H * 0.78
	var mio: int = roundi((float(g["px"]) - W * 0.2) / (W * 0.3))
	for o in g["obs"]:
		var k := str(o["k"])
		if k == "agu" and float(o["aviso"]) > 0.0:
			o["aviso"] = float(o["aviso"]) - dt
			continue
		o["y"] = float(o["y"]) + sp * dt * (1.9 if k == "agu" else 1.0)
		if absf(float(o["y"]) - py) >= 24.0 or bool(o.get("hecho", false)):
			continue
		if k == "plu":
			if int(o["l"]) == mio:
				o["hecho"] = true
				g["plumas"] = int(g["plumas"]) + 1
			continue
		var choca: bool = (mio != int(o["hueco"])) if k == "band" else (int(o["l"]) == mio)
		if choca and float(g["inv"]) <= 0.0:
			o["hecho"] = true
			g["vidas"] = int(g["vidas"]) - 1
			g["inv"] = 1.3
			vibrar(80)
			if int(g["vidas"]) <= 0:
				var m: int = int(float(g["dist"]) / 10.0)
				terminar(m + int(g["plumas"]) * 10, "metros + plumas", "%d m volados y %d plumas" % [m, int(g["plumas"])], "¡Fin del vuelo!")
				return
	g["obs"] = (g["obs"] as Array).filter(func(o2): return float(o2["y"]) < H + 40.0 and not (bool(o2.get("hecho", false)) and str(o2["k"]) == "plu"))

## Alto del suelo en x (Monfragüe y Gredos, más altos).
func suelo(x: float) -> float:
	var r := 0.0
	if x > 3500.0 and x < 4400.0:
		r = 90.0 * sin((x - 3500.0) / 900.0 * PI)
	if x > 5300.0:
		r = minf(150.0, (x - 5300.0) * 0.35)
	return H * 0.88 - 30.0 * (0.5 + 0.5 * sin(x / 170.0)) - 22.0 * (0.5 + 0.5 * sin(x / 61.0 + 1.0)) - r

func sitio_de(x: float) -> String:
	var s := str(SITIOS[0][1])
	for q in SITIOS:
		if x >= float(q[0]):
			s = str(q[1])
	return s

func _av_termicas(dt: float) -> void:
	g["t"] = float(g["t"]) + dt
	g["cx"] = float(g["cx"]) + 78.0 * dt
	g["aleteo"] = maxf(0.0, float(g["aleteo"]) - dt)
	var bx: float = float(g["cx"]) + 100.0
	var dentro := false
	for c in g["corrientes"]:
		if absf(bx - float(c["x"])) < float(c["w"]) / 2.0:
			dentro = true
			break
	g["dentro"] = dentro
	var vy: float = g["vy"]
	if dentro:
		vy = maxf(vy - 320.0 * dt, -115.0)
		g["fuerza"] = minf(100.0, float(g["fuerza"]) + 32.0 * dt)
	else:
		vy = minf(vy + 70.0 * dt, 52.0)
	var y: float = float(g["y"]) + vy * dt
	if y < 100.0:
		y = 100.0
		vy = maxf(0.0, vy)
	g["vy"] = vy
	g["y"] = y
	if y > suelo(bx) - 10.0:
		terminar(int(bx / 50.0), "km", "Te has tenido que posar cerca de %s." % sitio_de(bx), "Te posaste")
		return
	if bx >= FIN_TERMICAS:
		g["llego"] = true
		terminar(int(FIN_TERMICAS / 50.0) + int(float(g["fuerza"])), "km + fuerza", "¡Llegaste a La Vera con %d de fuerza!" % int(float(g["fuerza"])), "¡Llegaste!")

func _av_escobazos(dt: float) -> void:
	g["t"] = float(g["t"]) + dt
	var t: float = g["t"]
	g["queda"] = float(g["queda"]) - dt
	if float(g["queda"]) <= 0.0:
		terminar(int(g["pts"]), "puntos", "%d escobas encendidas, %d sustos a vecinos y gatos." % [int(g["encendidas"]), int(g["sustos"])], "¡Se acabó la noche!")
		return
	g["sale"] = float(g["sale"]) - dt
	var ocupados := {}
	for c in g["cosas"]:
		ocupados[int(c["h"])] = true
	if float(g["sale"]) <= 0.0 and ocupados.size() < 4:
		g["sale"] = maxf(0.35, 0.8 - t * 0.01)
		var h := azar.randi_range(0, 8)
		while ocupados.has(h):
			h = azar.randi_range(0, 8)
		var r := azar.randf()
		g["cosas"].append({"h": h, "k": "esc" if r < 0.66 else ("vec" if r < 0.87 else "gat"), "estado": "fuera", "vida": maxf(0.75, 1.5 - t * 0.017), "edad": 0.0})
	for c in g["cosas"]:
		c["edad"] = float(c["edad"]) + dt
		c["vida"] = float(c["vida"]) - dt
		if float(c["vida"]) <= 0.0 and str(c["estado"]) == "fuera" and str(c["k"]) == "esc":
			g["racha"] = 1  # una escoba que se va sin encender corta la racha
	g["cosas"] = (g["cosas"] as Array).filter(func(c2): return float(c2["vida"]) > 0.0)
	for f in g["fx"]:
		f["t"] = float(f["t"]) - dt
	g["fx"] = (g["fx"] as Array).filter(func(f2): return float(f2["t"]) > -0.6)

func _av_cueva(dt: float) -> void:
	g["t"] = float(g["t"]) + dt
	var t: float = g["t"]
	var sp: float = 150.0 + minf(60.0, t * 1.5)
	g["dx"] = float(g["dx"]) + sp * dt
	g["vy"] = float(g["vy"]) + 900.0 * dt
	g["y"] = float(g["y"]) + float(g["vy"]) * dt
	var y: float = g["y"]
	g["sig"] = float(g["sig"]) - sp * dt
	if float(g["sig"]) <= 0.0:
		g["sig"] = 215.0
		var hueco: float = maxf(140.0, 175.0 - t * 0.8)
		g["cols"].append({"x": W + 40.0, "gy": azar.randf_range(H * 0.22, H * 0.78 - hueco) + hueco / 2.0, "hueco": hueco, "m": true, "p": false})
	for c in g["cols"]:
		c["x"] = float(c["x"]) - sp * dt
		var cx: float = c["x"]
		if not bool(c["p"]) and cx < 90.0:
			c["p"] = true
			g["pts"] = int(g["pts"]) + 1
		if bool(c["m"]) and absf(cx - 90.0) < 18.0 and absf(float(c["gy"]) - y) < 20.0:
			c["m"] = false
			g["mosq"] = int(g["mosq"]) + 1
		if absf(cx - 90.0) < 30.0 and (y - 10.0 < float(c["gy"]) - float(c["hueco"]) / 2.0 or y + 10.0 > float(c["gy"]) + float(c["hueco"]) / 2.0):
			_pum()
			return
	g["cols"] = (g["cols"] as Array).filter(func(c2): return float(c2["x"]) > -60.0)
	if y < 26.0 or y > H - 26.0:
		_pum()

func _pum() -> void:
	vibrar(150)
	terminar(int(g["pts"]) + int(g["mosq"]) * 2, "puntos", "%d pasos y %d mosquitos." % [int(g["pts"]), int(g["mosq"])], "¡Pum, contra la piedra!")

## Fin de la partida: puntos, récord y premio (nada de esto si es de prueba).
func terminar(puntos: int, unidad: String, linea: String, titulo: String) -> void:
	if estado == "fin":
		return
	estado = "fin"
	_t_fin = 0.0
	var antes := record(id)
	var premio := 0
	var motivo := ""
	var nuevo := puntos > antes
	if not de_prueba:
		if typeof(Partida.datos.get("minijuegos")) != TYPE_DICTIONARY:
			Partida.datos["minijuegos"] = {}
		var mio: Dictionary = Partida.datos["minijuegos"].get(id, {"record": 0, "veces": 0})
		if int(mio.get("veces", 0)) == 0:
			premio = PREMIO_PRIMERA
			motivo = "por estrenarlo"
		elif nuevo:
			premio = PREMIO_RECORD
			motivo = "por el récord"
		if id == "termicas" and bool(g.get("llego", false)) and not Partida.bandera("termicas_llegada"):
			Partida.poner_bandera("termicas_llegada")
			premio += PREMIO_VERA
			motivo = "por llegar a La Vera"
		mio["veces"] = int(mio.get("veces", 0)) + 1
		mio["record"] = maxi(antes, puntos)
		Partida.datos["minijuegos"][id] = mio
		if premio > 0:
			Partida.sumar("perras", premio)
			Sonido.efecto("perras")
		Partida.guardar()
	fin = {"titulo": titulo, "puntos": puntos, "linea": linea, "unidad": unidad, "record": maxi(antes, puntos), "nuevo": nuevo and not de_prueba, "premio": premio, "motivo": motivo,
		"premio_total": int(fin.get("premio_total", 0)) + premio}
	print("MINIJUEGO %s %d" % [id, puntos])

# ---------------------------------------------------------------- pintar

func _c(h: String, a: float = 1.0) -> Color:
	var c := Color(h)
	c.a = a
	return c

func _r(x: float, y: float, w: float, h: float, c: Color) -> void:
	draw_rect(Rect2(x, y, w, h), c)

## Un dibujo de la maqueta (filas de letras), centrado en (cx, cy), con puntos de lado s.
func _dib(filas: Array, cx: float, cy: float, s: float, espejo: bool = false, otros: Dictionary = {}) -> void:
	var w := 0
	for f in filas:
		w = maxi(w, str(f).length())
	var x0 := cx - w * s / 2.0
	var y0 := cy - filas.size() * s / 2.0
	for j in range(filas.size()):
		var f := str(filas[j])
		for i in range(f.length()):
			var ch := f[i]
			if ch == ".":
				continue
			var ii := (w - 1 - i) if espejo else i
			draw_rect(Rect2(x0 + ii * s, y0 + j * s, s + 0.3, s + 0.3), Color(str(otros.get(ch, PAL[ch]))))

## Texto: se pinta a su tamaño de pantalla (sin estirar), centrado en x si alin es centro.
func _txt(s: String, x: float, y: float, tam: float, col: Color, alin: int = HORIZONTAL_ALIGNMENT_CENTER, borde: bool = false) -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var t := maxi(8, roundi(tam * S))
	var an := UI.ancho_t(s, t, 900)
	var px := ox + x * S
	if alin == HORIZONTAL_ALIGNMENT_CENTER:
		px -= an / 2.0
	elif alin == HORIZONTAL_ALIGNMENT_RIGHT:
		px -= an
	var py := y * S - t * 0.62
	if borde:
		for d in [Vector2(-2, 0), Vector2(2, 0), Vector2(0, -2), Vector2(0, 2)]:
			UI.texto_t(self, Vector2(px, py) + d * maxf(1.0, S * 0.7), s, t, UI.T_TINTA, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 900)
	UI.texto_t(self, Vector2(px, py), s, t, col, -1.0, HORIZONTAL_ALIGNMENT_LEFT, 900)
	draw_set_transform(Vector2(ox, 0.0), 0.0, Vector2(S, S))

## Pastilla crema con borde y sombra plana (el tema de los paneles).
func _pastilla(x: float, y: float, w: float, h: float, fondo: Color = UI.TARJETA) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = UI.T_TINTA
	sb.set_corner_radius_all(9)
	draw_style_box(sb, Rect2(x, y + 3.0, w, h))
	sb.bg_color = fondo
	sb.border_color = UI.T_TINTA
	sb.set_border_width_all(3)
	draw_style_box(sb, Rect2(x, y, w, h))

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(Vector2.ZERO, size), Color("2a2a2a"))  # tapa todo lo de debajo: mapa y mandos
	draw_set_transform(Vector2(ox, 0.0), 0.0, Vector2(S, S))
	match id:
		"tajo": _pinta_tajo()
		"termicas": _pinta_termicas()
		"escobazos": _pinta_escobazos()
		"cueva": _pinta_cueva()
	# «Menú», arriba a la derecha: lo único que hay además del juego
	_pastilla(W - 78.0, 12.0, 66.0, 34.0)
	_txt("Menú", W - 45.0, 29.0, 15.0, UI.T_TINTA)
	if estado == "listo":
		_pinta_listo()
	elif estado == "fin":
		_pinta_fin()
	if ox > 0.0:  # pantalla ancha (ordenador): bandas oscuras a los lados
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		draw_rect(Rect2(0, 0, ox, size.y), Color("2a2a2a"))
		draw_rect(Rect2(size.x - ox, 0, ox, size.y), Color("2a2a2a"))

func _pinta_listo() -> void:
	var lin: Array = JUEGOS[id]["instr"]
	_r(0, 0, W, H, Color(0.08, 0.08, 0.08, 0.45))
	_pastilla(24.0, H * 0.32, W - 48.0, 40.0 + lin.size() * 26.0, UI.FONDO)
	for i in range(lin.size()):
		_txt(str(lin[i]), W / 2.0, H * 0.32 + 30.0 + i * 26.0, 22.0 if i == 0 else 16.0, UI.T_TINTA)
	if de_prueba:
		_txt("De prueba: no da premio ni guarda récord", W / 2.0, H * 0.32 + 58.0 + lin.size() * 26.0, 12.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)

func _pinta_fin() -> void:
	_r(0, 0, W, H, Color(0.08, 0.08, 0.08, 0.55))
	var an := minf(W * 0.88, 320.0)
	var x0 := (W - an) / 2.0
	var y0 := H * 0.5 - 130.0
	_pastilla(x0, y0, an, 250.0, UI.FONDO)
	_txt(str(fin["titulo"]), W / 2.0, y0 + 30.0, 22.0, UI.T_TINTA)
	_txt(str(int(fin["puntos"])), W / 2.0, y0 + 74.0, 40.0, UI.T_TINTA)
	_txt(str(fin["linea"]), W / 2.0, y0 + 112.0, 13.0 if str(fin["linea"]).length() > 38 else 15.0, UI.T_TINTA)
	_txt("%s · récord %d%s" % [str(fin["unidad"]), int(fin["record"]), " ¡nuevo!" if bool(fin["nuevo"]) else ""], W / 2.0, y0 + 136.0, 14.0, UI.LETRA_SUAVE)
	if de_prueba:
		_txt("De prueba: no cuenta", W / 2.0, y0 + 160.0, 14.0, UI.TEJA)
	elif int(fin["premio"]) > 0:
		_txt("+%d perras %s" % [int(fin["premio"]), str(fin["motivo"])], W / 2.0, y0 + 160.0, 14.0, UI.TEJA)
	var b := _botones_fin()
	_pastilla((b[0] as Rect2).position.x, (b[0] as Rect2).position.y, (b[0] as Rect2).size.x, 44.0)
	_txt("Salir", (b[0] as Rect2).get_center().x, (b[0] as Rect2).get_center().y, 17.0, UI.T_TINTA)
	_pastilla((b[1] as Rect2).position.x, (b[1] as Rect2).position.y, (b[1] as Rect2).size.x, 44.0, Color("e0b85a"))
	_txt("Otra vez", (b[1] as Rect2).get_center().x, (b[1] as Rect2).get_center().y, 17.0, UI.T_TINTA)

func _pinta_tajo() -> void:
	var sc: float = g["pasa"]
	var t: float = g["t"]
	_r(0, 0, W, H, Color("3f7a8c"))
	for i in range(-1, int(H / 40.0) + 2):
		var y := i * 40.0 + fmod(sc, 40.0)
		_r(W * 0.3 + posmod(i * 37, 50), y, 40, 3, Color("5b93a3"))
		_r(W * 0.6 - posmod(i * 23, 40), y + 18.0, 30, 3, Color("5b93a3"))
	for lado in [0, 1]:
		_r(W - 34.0 if lado == 1 else 0.0, 0, 34, H, Color("9c8462"))
		for i in range(-1, int(H / 30.0) + 2):
			var y := i * 30.0 + fmod(sc, 30.0)
			_r((W - 34.0 + posmod(i * 7, 12)) if lado == 1 else float(posmod(i * 11, 14)), y, 18, 12, Color("7d6648"))
		for i in range(-1, int(H / 55.0) + 2):
			draw_circle(Vector2(W - 10.0 if lado == 1 else 10.0, i * 55.0 + fmod(sc, 55.0)), 9.0, Color("5f7f3e"))
	for x in [W * 0.35, W * 0.65]:
		var y := fmod(sc, 24.0) - 24.0
		while y < H:
			_r(x - 1.0, y, 2, 10, Color(1, 1, 1, 0.18))
			y += 24.0
	for o in g["obs"]:
		var k := str(o["k"])
		if bool(o.get("hecho", false)) and k != "band":
			continue
		var oy: float = o["y"]
		match k:
			"roca":
				var x := carril_x(int(o["l"]))
				_r(x - 24.0, oy - 18.0, 48, 36, Color("6d5a48"))
				_r(x - 18.0, oy - 16.0, 30, 18, Color("8c7660"))
				draw_circle(Vector2(x + 12.0, oy + 8.0), 8.0, Color("4f6f35"))
			"plu":
				_dib(PLU, carril_x(int(o["l"])), oy, 4.0)
			"agu":
				if float(o["aviso"]) > 0.0:
					_txt("!", carril_x(int(o["l"])), 78.0, 34.0, Color("c8402a"), HORIZONTAL_ALIGNMENT_CENTER, true)
				else:
					_dib(AGU, carril_x(int(o["l"])), oy, 3.0)
			"band":
				for l in range(3):
					if l != int(o["hueco"]):
						for q in range(5):
							_dib(GRA, carril_x(l) - 26.0 + q * 13.0 + (q % 2) * 4.0, oy + (8.0 if q % 2 == 1 else -6.0) + sin(t * 12.0 + q) * 2.0, 3.0)
	if not (float(g["inv"]) > 0.0 and int(t * 12.0) % 2 == 1):
		_dib(VUL_T if int(t * 6.0) % 2 == 1 else VUL_T2, float(g["px"]), H * 0.78, 3.4)
	for i in range(3):
		draw_circle(Vector2(24.0 + i * 24.0, 30.0), 8.0, Color("c8402a") if i < int(g["vidas"]) else Color(0, 0, 0, 0.3))
	_pastilla(W / 2.0 - 62.0, 12.0, 124.0, 34.0)
	_txt("%d m · %d pl" % [int(float(g["dist"]) / 10.0), int(g["plumas"])], W / 2.0, 29.0, 15.0, UI.T_TINTA)

func _pinta_termicas() -> void:
	var cx: float = g["cx"]
	var t: float = g["t"]
	for i in range(16):  # cielo: de azul a crema
		_r(0, H * i / 16.0, W, H / 16.0 + 1.0, Color("7fb3d8").lerp(Color("f3d9a6"), i / 15.0))
	for i in range(6):
		var x := fposmod(i * 170.0 - cx * 0.3, 1020.0) - 80.0
		_r(x - 40.0, 54.0 + (i * 23) % 80, 80, 12, Color(1, 1, 1, 0.8))
		_r(x - 26.0, 48.0 + (i * 23) % 80, 52, 24, Color(1, 1, 1, 0.8))
	var lejos := PackedVector2Array([Vector2(0, H)])
	var xx := 0.0
	while xx <= W:
		var X := xx + cx * 0.4
		lejos.append(Vector2(xx, H * 0.62 - 30.0 * sin(X / 120.0) - 18.0 * sin(X / 47.0)))
		xx += 8.0
	lejos.append(Vector2(W, H))
	draw_colored_polygon(lejos, Color("b9a7c8"))
	for c in g["corrientes"]:
		var sx: float = float(c["x"]) - cx
		if sx < -60.0 or sx > W + 60.0:
			continue
		var gy := suelo(float(c["x"]))
		var w: float = c["w"]
		_r(sx - w / 2.0, 40.0, w, gy - 40.0, Color(1, 0.94, 0.78, 0.22))
		for q in range(9):
			var yy := gy - fmod(t * 90.0 + q * 57.0, gy - 40.0)
			_r(sx + sin(yy / 18.0 + q) * w * 0.35 - 2.0, yy - 2.0, 4, 4, Color(1, 1, 1, 0.7))
		var ang := t * 1.6 + float(c["x"])
		_dib(VUL_B, sx + cos(ang) * 22.0, 90.0 + fmod(float(c["x"]) / 7.0, 60.0) + sin(ang) * 8.0, 1.4, cos(ang) < 0.0)
	var tierra := PackedVector2Array([Vector2(0, H)])
	xx = 0.0
	while xx <= W:
		tierra.append(Vector2(xx, suelo(xx + cx)))
		xx += 4.0
	tierra.append(Vector2(W, H))
	draw_colored_polygon(tierra, Color("7d8f4a"))
	xx = -fmod(cx, 26.0)
	while xx < W:
		var gy2 := suelo(xx + cx)
		draw_circle(Vector2(xx, gy2 - 4.0), 7.0, Color("4f6b33"))
		_r(xx - 1.0, gy2 - 4.0, 3, 8, Color("4f6b33"))
		xx += 26.0
	for q in SITIOS:
		var sx2: float = float(q[0]) - cx + 100.0
		if sx2 < -80.0 or sx2 > W + 80.0:
			continue
		var gy3 := suelo(float(q[0]) + 100.0)
		var n := str(q[1])
		_r(sx2 - 2.0, gy3 - 30.0, 4, 30, Color("6b4a2f"))
		_pastilla(sx2 - n.length() * 4.0 - 10.0, gy3 - 56.0, n.length() * 8.0 + 20.0, 26.0)
		_txt(n, sx2, gy3 - 43.0, 13.0, UI.T_TINTA)
	_dib(VUL_A if float(g["aleteo"]) > 0.0 else VUL_B, 100.0, float(g["y"]), 2.6)
	if bool(g["dentro"]):
		_txt("¡corriente!", 100.0, float(g["y"]) - 30.0, 13.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	# barra de recorrido, con sus seis sitios
	_pastilla(12.0, 12.0, W - 104.0, 34.0)
	_r(22, 22, W - 124.0, 14, Color("d9d4c0"))
	_r(22, 22, (W - 124.0) * minf(1.0, (cx + 100.0) / FIN_TERMICAS), 14, Color("e0b030"))
	for q in SITIOS:
		_r(22.0 + (W - 124.0) * float(q[0]) / FIN_TERMICAS - 1.0, 20, 3, 18, UI.T_TINTA)
	_pastilla(12.0, 54.0, 118.0, 28.0)
	_txt("Vuelo", 36.0, 68.0, 13.0, UI.T_TINTA)
	_r(58, 62, 62, 12, Color("d9d4c0"))
	_r(58, 62, 62.0 * float(g["fuerza"]) / 100.0, 12, Color("c8402a") if float(g["fuerza"]) < 12.0 else Color("6f8a3a"))

func _pinta_escobazos() -> void:
	var t: float = g["t"]
	_r(0, 0, W, H, Color("1d2140"))
	for i in range(30):
		_r((i * 97) % int(W), (i * 53) % int(H * 0.15), 2, 2, Color("fff7d0"))
	draw_circle(Vector2(W * 0.82, H * 0.07), 16.0, Color("e9e2c4"))
	# casas de la Vera: entramado de madera y balcones
	for casa in [[0.0, 0.14, 0.36], [0.34, 0.12, 0.32], [0.67, 0.15, 0.33]]:
		var X: float = W * float(casa[0])
		var Y: float = H * float(casa[1])
		var an: float = W * float(casa[2]) + 2.0
		_r(X, Y, an, H * 0.62 - Y, Color("d9cfb4"))
		_r(X, Y, an, 5, Color("5a3b25"))
		for q in range(4):
			_r(X + q * an / 3.0 - 2.0, Y, 4, H * 0.62 - Y, Color("5a3b25"))
		_r(X, H * 0.37, an, 4, Color("5a3b25"))
		draw_colored_polygon(PackedVector2Array([Vector2(X - 6.0, Y + 2.0), Vector2(X + an / 2.0, Y - 24.0), Vector2(X + an + 6.0, Y + 2.0)]), Color("8a3d2a"))
	_r(0, H * 0.62, W, H * 0.38, Color("6d6a60"))
	var yy := H * 0.62
	var fila := 0
	while yy < H:
		var xx := (fila % 2) * 10.0
		while xx < W:
			_r(xx, yy, 17, 11, Color("7f7b70"))
			xx += 20.0
		yy += 14.0
		fila += 1
	for i in range(9):
		var h: Vector2 = g["huecos"][i]
		if i < 6:
			_r(h.x - 26.0, h.y - 46.0, 52, 50, Color("2b2236"))
		else:
			_r(h.x - 32.0, h.y - 2.0, 64, 14, Color(0, 0, 0, 0.35))
	for c in g["cosas"]:
		var h: Vector2 = g["huecos"][int(c["h"])]
		var sube: float = minf(1.0, float(c["edad"]) * 7.0)
		var y: float = h.y - 8.0 - sube * 14.0
		match str(c["k"]):
			"esc":
				_dib(ESC, h.x, y, 4.0)
				if str(c["estado"]) == "ardiendo":
					for q in range(7):
						_r(h.x - 12.0 + q * 4.0, y - 30.0 - (q * 7) % 12 + sin(t * 30.0 + q) * 4.0, 5, 14, Color(["ffd34a", "f3a64a", "c8402a"][q % 3]))
			"vec":
				var tv: Texture2D = Arte.textura("personas/vecino")
				if tv != null:
					draw_texture_rect(tv, Rect2(h.x - 22.0, y - 26.0, 44, 44), false)
			"gat":
				var tg: Texture2D = Arte.textura("personas/gato")
				if tg != null:
					draw_texture_rect(tg, Rect2(h.x - 20.0, y - 20.0, 40, 40), false)
	for i in range(6):  # la baranda de cada balcón va por delante de lo que asoma
		var h: Vector2 = g["huecos"][i]
		_r(h.x - 34.0, h.y + 2.0, 68, 6, Color("5a3b25"))
		for q in range(6):
			_r(h.x - 32.0 + q * 13.0, h.y - 14.0, 3, 16, Color("5a3b25"))
	for f in g["fx"]:
		var ft: float = f["t"]
		var a: Vector2 = f["a"]
		if ft > 0.0:
			var p: Vector2 = (f["de"] as Vector2).lerp(a, 1.0 - ft / 0.18)
			draw_circle(p, 8.0, Color("ffd34a"))
			draw_circle(p, 4.0, Color("c8402a"))
		elif str(f["txt"]) != "":
			_txt(str(f["txt"]), clampf(a.x, 70.0, W - 70.0), a.y - 30.0 + ft * 40.0, 15.0 if str(f["txt"]).length() > 4 else 20.0, Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, true)
	var tr: Texture2D = Arte.textura("alimanas/raposin")  # Raposín, el zorro de fuego del juego (32×32)
	if tr != null:
		draw_texture_rect(tr, Rect2(W / 2.0 - 40.0, H * 0.88 - 44.0, 80, 80), false)
	_pastilla(12.0, 12.0, 150.0, 34.0)
	_txt("%d pts  x%d" % [int(g["pts"]), int(g["racha"])], 87.0, 29.0, 15.0, UI.T_TINTA)
	_pastilla(W / 2.0 + 4.0, 12.0, 70.0, 34.0)
	_txt("%d s" % ceili(float(g["queda"])), W / 2.0 + 39.0, 29.0, 15.0, UI.T_TINTA)

func _pinta_cueva() -> void:
	var t: float = g["t"]
	for i in range(16):
		var q: float = absf(i - 7.5) / 7.5
		_r(0, H * i / 16.0, W, H / 16.0 + 1.0, Color("33283a").lerp(Color("1b1622"), q))
	for i in range(8):
		var x := fposmod(i * 80.0 - float(g["dx"]) * 0.3, 640.0) - 60.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 30.0, H * 0.16), Vector2(x + 60.0, 0)]), Color("2a2230"))
		draw_colored_polygon(PackedVector2Array([Vector2(x + 20.0, H), Vector2(x + 50.0, H * 0.86), Vector2(x + 80.0, H)]), Color("2a2230"))
	_r(0, 0, W, 22, Color("4a3d33"))
	_r(0, H - 22.0, W, 22, Color("4a3d33"))
	for c in g["cols"]:
		var cx: float = c["x"]
		var arriba: float = float(c["gy"]) - float(c["hueco"]) / 2.0
		var abajo: float = float(c["gy"]) + float(c["hueco"]) / 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0, 0), Vector2(cx + 30.0, 0), Vector2(cx + 20.0, arriba - 24.0), Vector2(cx, arriba), Vector2(cx - 20.0, arriba - 24.0)]), Color("8a7560"))
		draw_colored_polygon(PackedVector2Array([Vector2(cx - 30.0, H), Vector2(cx - 20.0, abajo + 24.0), Vector2(cx, abajo), Vector2(cx + 20.0, abajo + 24.0), Vector2(cx + 30.0, H)]), Color("8a7560"))
		if arriba - 30.0 > 0.0:
			_r(cx - 6.0, 0, 5, arriba - 30.0, Color("b19a80"))
		if H - abajo - 30.0 > 0.0:
			_r(cx - 6.0, abajo + 30.0, 5, H - abajo - 30.0, Color("b19a80"))
		if bool(c["m"]):
			_dib(MOS, cx + sin(t * 9.0) * 4.0, float(c["gy"]) + cos(t * 7.0) * 4.0, 3.0)
	_dib(BAT_A if int(t * 10.0) % 2 == 1 else BAT_B, 90.0, float(g["y"]), 3.0, false, {"k": "9b8ab0", "n": "c9b8dc"})  # más claro que en la maqueta: sobre la cueva oscura no se veía
	_pastilla(W / 2.0 - 60.0, 12.0, 120.0, 34.0)
	_txt("%d · %d mosq." % [int(g["pts"]), int(g["mosq"])], W / 2.0, 29.0, 15.0, UI.T_TINTA)
