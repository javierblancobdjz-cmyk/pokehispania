extends Node
## Mundo vivo, fase 1: vida en el sitio (autoload «Vida»; encargo MUNDO-VIVO, decisión de Javier del 14-12-2026).
## Toda persona y todo animal del mapa, cada 2 a 5 segundos al azar, se gira a mirar al otro lado (su dibujo se pone en
## espejo: las personas tienen un solo dibujo) y respira (sube y baja un punto del dibujo). Los pájaros posados aletean
## de vez en cuando y, si el jugador se arrima a dos casillas, alzan el vuelo y vuelven al rato, cuando se ha alejado.
## Los entrenadores con «vista» giran también, y ven hacia donde miran:
##   · «gira: izquierda, derecha» (u otra lista) en su cosa del mapa: van pasando por esas direcciones;
##   · «gira: no»: no giran nunca;
##   · sin «gira»: si miran a un lado, alternan izquierda y derecha (se ve en el espejo del dibujo); si miran arriba o
##     abajo NO giran solos, porque no hay dibujo de espaldas y sería una trampa que no se ve.
## Una cosa con «vida: no» se queda quieta (una estatua). Qué dibujos son animal, pájaro o cosa quieta: datos/vida.json.
##
## Fase 2: paseos cortos. Los animales sueltos y la gente de la calle dan un paso cada pocos segundos alrededor de su
## casilla de origen, sin alejarse más de su radio: «pasea: N» en la cosa (de 0 a 3; 0 o «no» = no pasea); sin «pasea»,
## 2 los animales y 1 la gente, y solo en mapas de exterior. No pasean: quien tiene vista, guion (tienda, curar, combate),
## prueba, cosas que se recogen, quien tapa un paso, quien comparte casilla con otra cosa, ni quien tiene una misión que
## dar o recibir (para que se le encuentre donde siempre). Nadie pisa una salida ni la casilla de al lado, ni la casilla
## del jugador, ni una casilla que sea paso obligado (la que al taparla corta el camino), ni hierba alta si no vive en
## ella; y se quedan quietos mientras el jugador está al lado. Al cargar el mapa todos vuelven a su sitio (se mueven con
## _mover_cosa de mundo.gd, que apunta el puesto en «_x0»).
## Coches (15-12, Javier: «alguno que se mueva, y otros aparcados que no parezcan abandonados»): una cosa con
## «circula: derecha|izquierda|arriba|abajo» avanza casilla a casilla por la calzada de su carril, sin salirse de
## «tramo: a-b» (columnas si va de lado, filas si va de arriba abajo). Al llegar al final del tramo sale del mapa y vuelve
## a entrar por el otro extremo. Se para si tiene delante al jugador, a otro coche o cualquier cosa, y con «para: N» se
## detiene unos segundos en esa casilla (el autobús en su parada). «ocupa: 2» = tapa dos casillas (el autobús). Los
## coches aparcados no llevan «circula»: son cosas quietas, en su sitio de aparcar.
## Mundo la llama en cuatro sitios: al_cargar() en cargar_mapa(), pinta() al dibujar cada cosa, y mira_de() en
## quien_me_ve() y _vigilancia(). El editor de mapas la para mientras está abierto (pausada).
## Tiene su propio azar (sale de --semilla). En las pruebas (--prueba) está parada salvo que la prueba ponga activa = true
## y llame a avanzar() a mano: así las demás pruebas no cambian.

const T := 48
const LADOS := ["izquierda", "derecha"]
const OPUESTA := {"izquierda": "derecha", "derecha": "izquierda", "arriba": "abajo", "abajo": "arriba"}
const VIVOS := ["npc", "cosa", "prueba", "recoger"]
const VUELO_DUR := 0.7      ## segundos que tarda un pájaro en alzar el vuelo, y otro tanto en posarse
const ALETEO_DUR := 0.6     ## segundos que aletea posado
const ALETEO_PASO := 0.12   ## segundos por dibujo al aletear
const PASEO_DUR := 0.45     ## segundos que tarda un paso de paseo (poco más de dos casillas por segundo)
const COCHE_DUR := 0.32     ## segundos que tarda un coche en pasar de una casilla a la siguiente
const COCHE_PARADA := 6.0   ## segundos que se queda el autobús en su parada
const DIRS := {"derecha": Vector2i(1, 0), "izquierda": Vector2i(-1, 0), "abajo": Vector2i(0, 1), "arriba": Vector2i(0, -1)}
const ANILLO := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const CUATRO := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]

var activa := true
var pausada := false         ## el editor de mapas está abierto: nadie se mueve
var pasos := 0               ## pasos de paseo que se han dado (lo miran las pruebas)
var cfg := {}
var rng := RandomNumberGenerator.new()
var reloj := 0.0             ## segundos que lleva corriendo (para la respiración)
var giros := 0               ## cuántas veces se ha girado alguien (lo miran las pruebas)
var _mapa_visto := ""
var _est := {}               ## número de la cosa en mapa.objetos -> su estado
var _pinta_t := 0.0

func _ready() -> void:
	var d = Datos.leer_json("vida.json")
	cfg = d if d is Dictionary else {}
	if Partida.args.has("semilla"):
		rng.seed = hash("vida:" + str(Partida.args["semilla"]))
	else:
		rng.randomize()
	activa = not Partida.args.has("prueba")

func _mundo():
	var P = get_tree().current_scene
	return P.get("mundo") if P != null else null

## Qué es esa cosa del mapa: "persona", "animal", "pajaro" o "" (no tiene vida: un cartel, un miliario, una estatua).
func clase(o: Dictionary) -> String:
	if o.has("circula") and DIRS.has(str(o["circula"])):
		return "coche"
	if not (str(o.get("tipo", "")) in VIVOS) or str(o.get("vida", "")) == "no":
		return ""
	var s := str(o.get("sprite", ""))
	if s in cfg.get("quietos", []):
		return ""
	if s in cfg.get("pajaros", []):
		return "pajaro"
	if s in cfg.get("animales", []) or s.begins_with("alimanas/"):
		return "animal"
	if s.begins_with("personas/"):
		return "persona"
	return ""

func _nueva_espera() -> float:
	return rng.randf_range(float(cfg.get("gira_min", 2)), float(cfg.get("gira_max", 5)))

func _estado(i: int, o: Dictionary) -> Dictionary:
	if not _est.has(i):
		_est[i] = {"espera": _nueva_espera(), "vuelta": false, "fase": rng.randf() * float(cfg.get("respira_periodo", 2.4)), "mira": "", "vuela": 0, "vt": 0.0, "aleteo": 0.0,
			"casa": Vector2i(int(o["x"]), int(o["y"])), "radio": -1, "pasea_t": _espera_paseo(), "anda": -1.0, "de": Vector2i.ZERO, "n": 0}
	return _est[i]

func _espera_paseo() -> float:
	return rng.randf_range(float(cfg.get("pasea_min", 3)), float(cfg.get("pasea_max", 7)))

## Al cargar un mapa (mundo.gd ya ha devuelto cada cosa a su sitio): se empieza de cero.
func al_cargar(M) -> void:
	_mapa_visto = str(M.mapa_id)
	_est.clear()
	sueltas.clear()
	if activa and not pausada:
		soltar(M)  # fase 3: alimañas a la vista (más abajo)

## Devuelve a su sitio a todo el que haya paseado (lo llama el editor de mapas antes de copiar el mapa).
func a_su_sitio(M) -> void:
	if M == null:
		return
	for o in M.mapa.get("objetos", []):
		if o.has("_x0") and not o.has("se_aparta"):
			o["x"] = o["_x0"]
			o["y"] = o["_y0"]
	_est.clear()
	M.queue_redraw()

func _dentro(M, c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < int(M.ancho) and c.y < int(M.alto)

func _cosas_en(M, c: Vector2i, menos = null) -> int:
	var n := 0
	for o in M.mapa.get("objetos", []):
		if int(o["x"]) == c.x and int(o["y"]) == c.y and not is_same(o, menos):
			n += 1
	return n

## ¿Es c un paso obligado? Mira las ocho casillas de alrededor: si las de los cuatro lados por las que se puede andar
## no están unidas entre sí rodeando c, tapar c corta el camino. «libre» cuenta como pisable (la casilla que deja quien
## va a dar el paso).
func paso_obligado(M, c: Vector2i, libre: Vector2i = Vector2i(-99, -99)) -> bool:
	var anda: Array = []
	for v in ANILLO:
		var q: Vector2i = c + v
		anda.append(_dentro(M, q) and (q == libre or q == Vector2i(int(M.jx), int(M.jy)) or M.transitable(q.x, q.y)))
	# Grupos de casillas pisables seguidas en el anillo que tienen dentro alguna de los cuatro lados (los índices pares).
	var grupos := 0
	if not anda.has(false):
		return false
	var ini := anda.find(false)
	var en_grupo := false
	var con_lado := false
	for k in range(1, 9):
		var j := (ini + k) % 8
		if anda[j]:
			en_grupo = true
			if j % 2 == 0:
				con_lado = true
		else:
			if en_grupo and con_lado:
				grupos += 1
			en_grupo = false
			con_lado = false
	return grupos > 1

## Cuántas casillas puede alejarse esa cosa de su sitio paseando (0 = no pasea).
func radio(M, o: Dictionary, e: Dictionary) -> int:
	if int(e["radio"]) >= 0:
		return int(e["radio"])
	if bool(o.get("nada", false)):
		e["radio"] = 99  # los patos del río: nadan por todo el agua
		return 99
	var r := 0
	var c := clase(o)
	var casa: Vector2i = e["casa"]
	var fijo: bool = int(o.get("vista", 0)) > 0 or str(o.get("guion", "")) != "" or str(o.get("tipo", "")) in ["prueba", "recoger"]
	fijo = fijo or o.has("se_aparta") or o.has("bloquea") or o.has("sigue") or c == "pajaro" or c == ""
	if not fijo and _cosas_en(M, casa, o) == 0 and not paso_obligado(M, casa):
		if o.has("pasea"):
			r = clampi(int(str(o["pasea"])) if str(o["pasea"]).is_valid_int() else 0, 0, 3)
		elif not bool(M.mapa.get("interior", false)):
			r = int(cfg.get("pasea_animal", 2)) if c == "animal" else int(cfg.get("pasea_persona", 1))
	e["radio"] = r
	return r

## ¿Puede esa cosa dar ahora un paso a q?
func _vale_paso(M, o: Dictionary, e: Dictionary, q: Vector2i) -> bool:
	var casa: Vector2i = e["casa"]
	var aqui := Vector2i(int(o["x"]), int(o["y"]))
	if not _dentro(M, q) or maxi(absi(q.x - casa.x), absi(q.y - casa.y)) > int(e["radio"]):
		return false
	if bool(o.get("nada", false)):  # un pato nada solo por agua libre
		return bool(M.casilla(q.x, q.y).get("agua", false)) and q != Vector2i(int(M.jx), int(M.jy)) and _cosas_en(M, q) == 0
	if q == Vector2i(int(M.jx), int(M.jy)) or not M.transitable(q.x, q.y) or _cosas_en(M, q) > 0:
		return false
	if M._en_salida.has(q) or M.salto_de(q.x, q.y) != "":
		return false
	for v in CUATRO:
		if M._en_salida.has(q + v):
			return false  # delante de una puerta o de una salida no se para nadie
	if bool(M.casilla(q.x, q.y).get("encuentro", false)) and not bool(M.casilla(casa.x, casa.y).get("encuentro", false)):
		return false  # la gente de la calle no se mete en la hierba alta
	if paso_obligado(M, q, aqui):
		return false
	# Tampoco se pone en la única casilla desde la que se llega a otra persona o a otra cosa (un cartel en un rincón).
	for v in CUATRO:
		var vecina: Vector2i = q + v
		if vecina == aqui or M.objeto_en(vecina.x, vecina.y) == null:
			continue
		var entradas := 0
		for w in CUATRO:
			var e2: Vector2i = vecina + w
			if e2 != q and _dentro(M, e2) and (e2 == aqui or e2 == Vector2i(int(M.jx), int(M.jy)) or M.transitable(e2.x, e2.y)):
				entradas += 1
		if entradas == 0:
			return false
	return true

func _pasear(M, o: Dictionary, e: Dictionary, delta: float) -> void:
	if float(e["anda"]) >= 0.0:
		e["anda"] = float(e["anda"]) + delta / PASEO_DUR
		if float(e["anda"]) >= 1.0:
			e["anda"] = -1.0
		return
	e["pasea_t"] = float(e["pasea_t"]) - delta
	if float(e["pasea_t"]) > 0.0:
		return
	e["pasea_t"] = _espera_paseo()
	if radio(M, o, e) <= 0 or M.bloqueado or is_same(o, M._anda_cosa) or is_same(o, M._alerta) or not M.objeto_visible(o):
		return
	var aqui := Vector2i(int(o["x"]), int(o["y"]))
	if maxi(absi(aqui.x - int(M.jx)), absi(aqui.y - int(M.jy))) <= 1 or Misiones.marca(o) != "":
		return  # con el jugador al lado se queda quieto; quien tiene una misión, donde siempre
	var orden := [0, 1, 2, 3]
	for k in range(3, 0, -1):
		var j := rng.randi_range(0, k)
		var tmp: int = orden[k]
		orden[k] = orden[j]
		orden[j] = tmp
	if bool(o.get("nada", false)) and e.has("rumbo") and rng.randf() < 0.85:
		orden.erase(int(e["rumbo"]))
		orden.push_front(int(e["rumbo"]))  # el pato sigue río arriba o río abajo casi siempre
	for k in orden:
		var q: Vector2i = aqui + CUATRO[k]
		if _vale_paso(M, o, e, q):
			e["rumbo"] = k
			M._mover_cosa(o, q)
			e["de"] = aqui
			e["anda"] = 0.0
			e["n"] = int(e["n"]) + 1
			if q.x != aqui.x:
				e["vuelta"] = q.x < aqui.x
			pasos += 1
			return

## Un coche avanza por su carril: una casilla cada COCHE_DUR segundos si la de delante está libre.
func _circular(M, o: Dictionary, e: Dictionary, delta: float) -> void:
	if float(e["anda"]) >= 0.0:
		e["anda"] = float(e["anda"]) + delta / COCHE_DUR
		if float(e["anda"]) >= 1.0:
			e["anda"] = -1.0
		else:
			return
	if float(e.get("parado", 0.0)) > 0.0:
		e["parado"] = float(e["parado"]) - delta
		return
	if M.bloqueado or not M.objeto_visible(o):
		return
	var v: Vector2i = DIRS[str(o["circula"])]
	var aqui := Vector2i(int(o["x"]), int(o["y"]))
	var largo := int(str(o.get("ocupa", "1"))) if str(o.get("ocupa", "1")).is_valid_int() else 1
	var lim := _tramo(M, o, v)
	var pos := aqui.x if v.x != 0 else aqui.y
	var sig := pos + (v.x if v.x != 0 else v.y)
	if sig < lim.x or sig > lim.y:
		# Final del tramo: sale del mapa y entra otra vez por el otro extremo, si allí está libre.
		var ini := lim.x if (v.x > 0 or v.y > 0) else lim.y
		var q := Vector2i(ini, aqui.y) if v.x != 0 else Vector2i(aqui.x, ini)
		if _hueco_coche(M, o, q, largo):
			M._mover_cosa(o, q)
			e["parado"] = rng.randf_range(0.5, 3.0)
		return
	var q2: Vector2i = aqui + v
	var delante: Vector2i = q2 + (Vector2i(largo - 1, 0) if v.x > 0 else Vector2i.ZERO)
	if not _hueco_coche(M, o, delante, 1):
		return  # delante hay alguien: espera
	M._mover_cosa(o, q2)
	e["de"] = aqui
	e["anda"] = 0.0
	if o.has("para") and str(o["para"]).is_valid_int() and int(str(o["para"])) == (q2.x if v.x != 0 else q2.y):
		e["parado"] = COCHE_PARADA

## Columnas (o filas) entre las que va un coche: «tramo: a-b»; sin él, todo el mapa.
func _tramo(M, o: Dictionary, v: Vector2i) -> Vector2i:
	var t := str(o.get("tramo", "")).split("-")
	if t.size() == 2 and t[0].strip_edges().is_valid_int() and t[1].strip_edges().is_valid_int():
		return Vector2i(int(t[0]), int(t[1]))
	return Vector2i(0, (int(M.ancho) if v.x != 0 else int(M.alto)) - 1)

## ¿Cabe un coche en q (y las «largo» casillas siguientes hacia la derecha)? Ni el jugador ni otra cosa.
func _hueco_coche(M, o: Dictionary, q: Vector2i, largo: int) -> bool:
	for k in largo:
		var c := q + Vector2i(k, 0)
		if not _dentro(M, c) or c == Vector2i(int(M.jx), int(M.jy)):
			return false
		if M.casilla(c.x, c.y).get("solido", false):
			return false
		var otro = M.objeto_en(c.x, c.y)
		if otro != null and not is_same(otro, o):
			return false
	return true

func _indice(M, o: Dictionary) -> int:
	var objetos: Array = M.mapa.get("objetos", [])
	for i in objetos.size():
		if is_same(objetos[i], o):
			return i
	return -1

func _al_dia(M) -> void:
	if _mapa_visto != str(M.mapa_id):
		_mapa_visto = str(M.mapa_id)
		_est.clear()

## Direcciones por las que va girando un entrenador con vista ([] = no gira).
func direcciones(o: Dictionary) -> Array:
	var g = o.get("gira", null)
	if g != null:
		if str(g).strip_edges() == "no":
			return []
		var r: Array = []
		for trozo in (g if g is Array else str(g).split(",")):
			var d := str(trozo).strip_edges()
			if OPUESTA.has(d) and not r.has(d):
				r.append(d)
		return r if r.size() > 1 else []
	var mira := str(o.get("mira", "abajo"))
	return [mira, OPUESTA[mira]] if mira in LADOS else []

## Hacia dónde mira ahora un entrenador (lo que usa mundo.gd para la vista).
func mira_de(M, o: Dictionary) -> String:
	var de_mapa := str(o.get("mira", "abajo"))
	if M == null or _mapa_visto != str(M.mapa_id):
		return de_mapa
	var i := _indice(M, o)
	if i < 0 or not _est.has(i) or str(_est[i]["mira"]) == "":
		return de_mapa
	return str(_est[i]["mira"])

## ¿Se pinta en espejo?
func _en_espejo(o: Dictionary, e: Dictionary) -> bool:
	if int(o.get("vista", 0)) > 0:
		var de_mapa := str(o.get("mira", "abajo"))
		var ahora := str(e["mira"]) if str(e["mira"]) != "" else de_mapa
		if not (ahora in LADOS):
			return false
		return ahora != de_mapa if de_mapa in LADOS else ahora == "izquierda"
	return bool(e["vuelta"])

## Respiración: cuánto sube el dibujo ahora (0 o un punto del dibujo).
func sube(e: Dictionary) -> float:
	var periodo := float(cfg.get("respira_periodo", 2.4))
	return T / 16.0 if fmod(reloj + float(e["fase"]), periodo) < periodo * 0.4 else 0.0

func _process(delta: float) -> void:
	var M = _mundo()
	if M == null or not M.visible or not activa or pausada:
		return
	if M.principal == null or not M.principal.pila.is_empty():
		return  # con un texto, un menú o un combate abierto, el reloj no corre
	avanzar(M, delta)
	_pinta_t += delta
	if _pinta_t >= 0.1:
		_pinta_t = 0.0
		M.queue_redraw()

## Hace correr el reloj (las pruebas lo llaman a mano). Devuelve si algún entrenador ha girado la vista.
func avanzar(M, delta: float) -> bool:
	_al_dia(M)
	reloj += delta
	var giro_con_vista := false
	var objetos: Array = M.mapa.get("objetos", [])
	for i in objetos.size():
		var o: Dictionary = objetos[i]
		var c := clase(o)
		if c == "":
			continue
		var e := _estado(i, o)
		if c == "coche":
			_circular(M, o, e, delta)
			continue  # un coche no se gira ni respira
		if c == "pajaro":
			_pajaro(M, o, e, delta)
		else:
			_pasear(M, o, e, delta)
		e["espera"] = float(e["espera"]) - delta
		if float(e["espera"]) > 0.0:
			continue
		e["espera"] = _nueva_espera()
		if is_same(o, M._anda_cosa) or is_same(o, M._alerta) or not M.objeto_visible(o):
			continue
		if c == "pajaro":
			if int(e["vuela"]) == 0:
				e["aleteo"] = ALETEO_DUR
			continue
		if int(o.get("vista", 0)) > 0:
			var ds := direcciones(o)
			if ds.is_empty() or M.bloqueado:
				continue  # mientras habla o pelea con el jugador no se gira
			var ahora := str(e["mira"]) if str(e["mira"]) != "" else str(o.get("mira", "abajo"))
			e["mira"] = ds[(ds.find(ahora) + 1) % ds.size()]
			giro_con_vista = true
		elif float(e["anda"]) < 0.0:
			e["vuelta"] = not bool(e["vuelta"])
		giros += 1
	_avanzar_sueltas(M, delta)
	if giro_con_vista and M.activo():
		M._vigilancia()  # quien se acaba de girar puede ver ahora al jugador, aunque esté parado
	return giro_con_vista

func _pajaro(M, o: Dictionary, e: Dictionary, delta: float) -> void:
	var lejos: int = maxi(absi(int(o["x"]) - int(M.jx)), absi(int(o["y"]) - int(M.jy)))
	e["aleteo"] = maxf(0.0, float(e["aleteo"]) - delta)
	e["vt"] = float(e["vt"]) + delta
	match int(e["vuela"]):
		0:
			if lejos <= int(cfg.get("pajaro_cerca", 2)) and M.objeto_visible(o):
				e["vuela"] = 1
				e["vt"] = 0.0
				e["lado"] = -1.0 if int(M.jx) > int(o["x"]) else 1.0  # se va hacia el lado contrario al jugador
		1:
			if float(e["vt"]) >= VUELO_DUR:
				e["vuela"] = 2
				e["vt"] = 0.0
		2:
			if float(e["vt"]) >= float(cfg.get("pajaro_vuelve_s", 8)) and lejos >= int(cfg.get("pajaro_lejos", 4)):
				e["vuela"] = 3
				e["vt"] = 0.0
		3:
			if float(e["vt"]) >= VUELO_DUR:
				e["vuela"] = 0
				e["vt"] = 0.0

## ¿Está ese pájaro fuera, volando? (su sitio se ve vacío)
func volando(M, o: Dictionary) -> bool:
	var i := _indice(M, o)
	return _mapa_visto == str(M.mapa_id) and i >= 0 and _est.has(i) and int(_est[i]["vuela"]) == 2

## Cómo se pinta ahora la cosa número i del mapa. {} = como siempre. Si no:
## {"fuera": no se pinta, "mueve": Vector2 que se suma a su sitio, "espejo": bool, "b": usa el dibujo <sprite>_b, "alfa": 0..1,
##  "paso": 0, o 1 o 2 si va andando y toca ese dibujo de paso}
func pinta(M, i: int, o: Dictionary) -> Dictionary:
	if _mapa_visto != str(M.mapa_id) or not _est.has(i) or is_same(o, M._anda_cosa):
		return {}
	var e: Dictionary = _est[i]
	if o.has("circula"):
		# Un coche: va de la casilla que deja a la suya, sin respirar; de lado mira hacia donde va (su dibujo mira a la derecha).
		var rc := {"fuera": false, "mueve": Vector2.ZERO, "espejo": str(o["circula"]) == "izquierda", "b": false, "alfa": 1.0, "paso": 0}
		if float(e["anda"]) >= 0.0:
			var fc := clampf(float(e["anda"]), 0.0, 1.0)
			var dc: Vector2i = e["de"]
			rc["mueve"] = Vector2(dc.x - int(o["x"]), dc.y - int(o["y"])) * T * (1.0 - fc)
		return rc
	var r := {"fuera": false, "mueve": Vector2(0, -sube(e)), "espejo": _en_espejo(o, e), "b": false, "alfa": 1.0, "paso": 0}
	if float(e["anda"]) >= 0.0:
		# De paseo: va de la casilla que deja a la suya, con sus dos pasos alternando (como quien anda por guion).
		var f := clampf(float(e["anda"]), 0.0, 1.0)
		var de: Vector2i = e["de"]
		r["mueve"] = Vector2(de.x - int(o["x"]), de.y - int(o["y"])) * T * (1.0 - f)
		r["paso"] = (1 + int(e["n"]) % 2) if (1.0 - f) > 0.42 else 0
		if int(r["paso"]) == 0:
			r["mueve"] += Vector2(0, -T / 16.0)
		return r
	var v := int(e["vuela"])
	if v == 2:
		r["fuera"] = true
	elif v == 1 or v == 3:
		var f := clampf(float(e["vt"]) / VUELO_DUR, 0.0, 1.0)
		if v == 3:
			f = 1.0 - f
		r["mueve"] = Vector2(float(e.get("lado", 1.0)) * f * 3.0 * T, -f * 4.0 * T)
		r["alfa"] = 1.0 - f * 0.85
		r["b"] = int(float(e["vt"]) / ALETEO_PASO) % 2 == 0
		r["espejo"] = float(e.get("lado", 1.0)) < 0.0
	elif float(e["aleteo"]) > 0.0:
		r["b"] = int(float(e["aleteo"]) / ALETEO_PASO) % 2 == 0
	return r

# ---------------------------------------------------------------- fase 3: alimañas a la vista
## En los mapas apuntados en «a_la_vista» de datos/vida.json, al entrar salen de una a tres alimañas salvajes a la vista
## (su dibujo de siempre, a tamaño de casilla), de las especies que ya salen en la hierba de esa zona. Deambulan cerca de
## donde salieron y cada especie tiene su carácter: las de la lista «persigue» te ven a ve_a casillas, sueltan un «!» y
## van a por ti (si te tocan, combate); las demás huyen si te arrimas a huye_a casillas (si las alcanzas pisando su
## casilla, combate y se pueden capturar). Se SUMAN a los encuentros de la hierba, no los quitan. No son cosas del mapa:
## no tapan el paso. Con el amuleto del creador («Alimañas salvajes» apagado) no aparecen. Al volver a entrar en el
## mapa salen otras. Mundo la llama en dos sitios más: al_pisar() al llegar a una casilla y pintar_sueltas() al dibujar.

var sueltas: Array = []      ## las que hay ahora a la vista en este mapa
var combates_vista := 0      ## combates que han salido de una alimaña a la vista (lo miran las pruebas)
var _en_contacto := false

func _cfg_mapa(M) -> Dictionary:
	var c = cfg.get("a_la_vista", {}).get(str(M.mapa_id), null)
	return c if c is Dictionary else {}

func caracter(especie: String) -> String:
	return "persigue" if especie in cfg.get("persigue", []) else "huye"

func _libre_para_suelta(M, c: Vector2i, menos = null) -> bool:
	if not _dentro(M, c) or not M.transitable(c.x, c.y) or M._en_salida.has(c) or M.salto_de(c.x, c.y) != "":
		return false
	for s in sueltas:
		if not is_same(s, menos) and Vector2i(int(s["x"]), int(s["y"])) == c:
			return false
	return true

## Suelta las alimañas a la vista de este mapa (lo llama al_cargar() con el mundo vivo encendido; las pruebas, a mano).
func soltar(M) -> void:
	sueltas.clear()
	var c := _cfg_mapa(M)
	if c.is_empty() or not HierbaViva.permitido():
		return
	var sitios: Array = []
	for y in int(M.alto):
		for x in int(M.ancho):
			if HierbaViva.zona_en(M, x, y) == "" or maxi(absi(x - int(M.jx)), absi(y - int(M.jy))) < int(cfg.get("sale_lejos", 6)):
				continue
			if _libre_para_suelta(M, Vector2i(x, y)) and _cosas_en(M, Vector2i(x, y)) == 0:
				sitios.append(Vector2i(x, y))
	var cuantas := rng.randi_range(int(c.get("min", 1)), int(c.get("max", 3)))
	for k in cuantas:
		if sitios.is_empty():
			return
		var sitio: Vector2i = sitios[rng.randi_range(0, sitios.size() - 1)]
		var lista: Array = HierbaViva.candidatas(HierbaViva.zona_en(M, sitio.x, sitio.y))
		if lista.is_empty():
			continue
		var total := 0.0
		for par in lista:
			total += float(par[0].get("peso", 1))
		var tirada := rng.randf() * total
		var elegida: Dictionary = lista[-1][0]
		for par in lista:
			tirada -= float(par[0].get("peso", 1))
			if tirada < 0.0:
				elegida = par[0]
				break
		var especie := str(elegida["id"])
		var rival: Dictionary = Partida.Alimana.crear(especie, rng.randi_range(int(elegida.get("nivel_min", 2)), int(elegida.get("nivel_max", 4))))
		sueltas.append({"especie": especie, "rival": rival, "x": sitio.x, "y": sitio.y, "casa": sitio, "caracter": caracter(especie),
			"modo": "pasea", "t": rng.randf_range(1.0, 3.0), "anda": -1.0, "dur": 0.4, "de": sitio, "n": 0, "vuelta": false, "lleva": 0.0, "pausa": 0.0})
		# Las siguientes, a tres casillas o más de esta.
		var quedan: Array = []
		for q in sitios:
			if maxi(absi(q.x - sitio.x), absi(q.y - sitio.y)) >= 3:
				quedan.append(q)
		sitios = quedan
	M.queue_redraw()

func _dar_paso(M, s: Dictionary, q: Vector2i, dur: float) -> void:
	var aqui := Vector2i(int(s["x"]), int(s["y"]))
	s["de"] = aqui
	s["x"] = q.x
	s["y"] = q.y
	s["anda"] = 0.0
	s["dur"] = dur
	s["n"] = int(s["n"]) + 1
	if q.x != aqui.x:
		s["vuelta"] = q.x < aqui.x

## Primer paso del camino más corto de «desde» a «hasta» (por casillas libres, sin alejarse más de 9); (-1,-1) si no hay.
func _hacia(M, s: Dictionary, desde: Vector2i, hasta: Vector2i) -> Vector2i:
	var previo := {desde: desde}
	var cola: Array = [desde]
	var k := 0
	while k < cola.size() and not previo.has(hasta):
		var p: Vector2i = cola[k]
		k += 1
		for v in CUATRO:
			var q: Vector2i = p + v
			if previo.has(q) or maxi(absi(q.x - desde.x), absi(q.y - desde.y)) > 9:
				continue
			if q == hasta or _libre_para_suelta(M, q, s):
				previo[q] = p
				cola.append(q)
	if not previo.has(hasta):
		return Vector2i(-1, -1)
	var paso: Vector2i = hasta
	while previo[paso] != desde:
		paso = previo[paso]
	return paso

func _avanzar_sueltas(M, delta: float) -> void:
	if sueltas.is_empty() or M.bloqueado or _en_contacto or not HierbaViva.permitido():
		return
	var j := Vector2i(int(M.jx), int(M.jy))
	for s in sueltas.duplicate():
		if float(s["anda"]) >= 0.0:
			s["anda"] = float(s["anda"]) + delta / float(s["dur"])
			if float(s["anda"]) >= 1.0:
				s["anda"] = -1.0
		s["t"] = float(s["t"]) - delta
		s["pausa"] = maxf(0.0, float(s["pausa"]) - delta)
		var aqui := Vector2i(int(s["x"]), int(s["y"]))
		var casa: Vector2i = s["casa"]
		var lejos: int = maxi(absi(aqui.x - j.x), absi(aqui.y - j.y))
		var quieta: bool = float(s["anda"]) < 0.0
		match str(s["modo"]):
			"pasea":
				if str(s["caracter"]) == "persigue" and lejos <= int(cfg.get("ve_a", 4)) and float(s["pausa"]) <= 0.0:
					s["modo"] = "alerta"
					s["t"] = 0.6
					if activa:
						Sonido.efecto("alerta")
				elif str(s["caracter"]) == "huye" and lejos <= int(cfg.get("huye_a", 3)):
					s["modo"] = "huye"
					s["t"] = 0.0
				elif float(s["t"]) <= 0.0 and quieta:
					s["t"] = rng.randf_range(1.5, 3.5)
					var k0 := rng.randi_range(0, 3)
					for k in 4:
						var q: Vector2i = aqui + CUATRO[(k0 + k) % 4]
						if q != j and maxi(absi(q.x - casa.x), absi(q.y - casa.y)) <= int(cfg.get("ronda", 3)) and _libre_para_suelta(M, q, s):
							_dar_paso(M, s, q, 0.45)
							break
			"alerta":
				if float(s["t"]) <= 0.0:
					s["modo"] = "persigue"
					s["lleva"] = 0.0
					s["t"] = 0.0
			"persigue":
				s["lleva"] = float(s["lleva"]) + delta
				if absi(aqui.x - j.x) + absi(aqui.y - j.y) <= 1:
					if M.activo():
						_contacto(M, s, "¡%s se te echa encima!" % Partida.Alimana.nombre(s["rival"]))
						return
				elif lejos > int(cfg.get("deja_a", 7)) or float(s["lleva"]) > float(cfg.get("persigue_s", 10)):
					s["modo"] = "pasea"
					s["pausa"] = 5.0
					s["t"] = 1.0
				elif float(s["t"]) <= 0.0 and quieta:
					s["t"] = float(cfg.get("paso_persigue", 0.28))
					var q: Vector2i = _hacia(M, s, aqui, j)
					if q.x >= 0 and q != j:
						_dar_paso(M, s, q, float(cfg.get("paso_persigue", 0.28)))
			"huye":
				if lejos > int(cfg.get("huye_a", 3)) + 2:
					s["modo"] = "pasea"
					s["t"] = rng.randf_range(1.5, 3.5)
				elif float(s["t"]) <= 0.0 and quieta:
					s["t"] = float(cfg.get("paso_huye", 0.3))
					var mejor := Vector2i(-1, -1)
					var mejor_d := absi(aqui.x - j.x) + absi(aqui.y - j.y)
					var k0 := rng.randi_range(0, 3)
					for k in 4:
						var q: Vector2i = aqui + CUATRO[(k0 + k) % 4]
						var dq := absi(q.x - j.x) + absi(q.y - j.y)
						if dq > mejor_d and _libre_para_suelta(M, q, s):
							mejor = q
							mejor_d = dq
					if mejor.x >= 0:
						_dar_paso(M, s, mejor, float(cfg.get("paso_huye", 0.3)))
	M.queue_redraw()

## Al llegar el jugador a una casilla: si pisa a una alimaña a la vista (o una que le persigue está pegada), combate.
func al_pisar(M) -> bool:
	if sueltas.is_empty() or _en_contacto or not HierbaViva.permitido():
		return false
	var j := Vector2i(int(M.jx), int(M.jy))
	for s in sueltas:
		var aqui := Vector2i(int(s["x"]), int(s["y"]))
		if aqui == j:
			await _contacto(M, s, "¡Has alcanzado a %s!" % Partida.Alimana.nombre(s["rival"]))
			return true
		if str(s["modo"]) == "persigue" and absi(aqui.x - j.x) + absi(aqui.y - j.y) <= 1:
			await _contacto(M, s, "¡%s se te echa encima!" % Partida.Alimana.nombre(s["rival"]))
			return true
	return false

func _contacto(M, s: Dictionary, texto: String) -> void:
	_en_contacto = true
	sueltas.erase(s)
	combates_vista += 1
	print("A_LA_VISTA combate ", s["especie"], " nivel ", s["rival"]["nivel"])
	M.sin_encuentros = 3
	var antes: bool = M.bloqueado
	M.bloqueado = true
	M.queue_redraw()
	await M.principal.decir(texto)
	await M.principal.combatir(s["rival"], true)
	M.bloqueado = antes
	_en_contacto = false
	M.queue_redraw()

## Mundo lo llama al pintar, después de las cosas del mapa.
func pintar_sueltas(M, cam: Vector2) -> void:
	if sueltas.is_empty() or _mapa_visto != str(M.mapa_id) or not HierbaViva.permitido():
		return
	for s in sueltas:
		var ruta := "alimanas/" + str(s["especie"])
		var tex: Texture2D = Arte.textura(ruta)
		if tex == null:
			tex = Arte.textura("alimanas/_generica")
		if tex == null:
			continue
		var p := Vector2(int(s["x"]), int(s["y"])) * T - cam
		if float(s["anda"]) >= 0.0:
			var f := clampf(float(s["anda"]), 0.0, 1.0)
			var de: Vector2i = s["de"]
			p += Vector2(de.x - int(s["x"]), de.y - int(s["y"])) * T * (1.0 - f)
			if (1.0 - f) <= 0.42:
				p.y -= T / 16.0  # un saltito entre paso y paso
		var rc := Rect2(p, Vector2(T, T))
		if not rc.intersects(Rect2(Vector2.ZERO, M.pantalla)):
			continue
		if bool(s["vuelta"]):
			M.draw_set_transform(Vector2(rc.position.x * 2.0 + rc.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		M.draw_texture_rect(tex, rc, false)
		M.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## El «!» rojo de la que te acaba de ver, como el de los entrenadores: se pinta al final, por encima de las copas.
func pintar_avisos(M, cam: Vector2) -> void:
	if sueltas.is_empty() or _mapa_visto != str(M.mapa_id) or not HierbaViva.permitido():
		return
	for s in sueltas:
		if str(s["modo"]) == "alerta" or (str(s["modo"]) == "persigue" and float(s["lleva"]) < 0.5):
			var p := Vector2(int(s["x"]), int(s["y"])) * T - cam
			var ca := p + Vector2(T / 2.0, -T * 0.3)
			M.draw_rect(Rect2(ca - Vector2(T * 0.24, T * 0.34), Vector2(T * 0.48, T * 0.68)), M.UI.TINTA)
			M.draw_rect(Rect2(ca - Vector2(T * 0.18, T * 0.28), Vector2(T * 0.36, T * 0.56)), M.UI.PAPEL)
			M.draw_rect(Rect2(ca + Vector2(-T * 0.05, -T * 0.21), Vector2(T * 0.1, T * 0.26)), M.UI.ROJO)
			M.draw_rect(Rect2(ca + Vector2(-T * 0.05, T * 0.11), Vector2(T * 0.1, T * 0.1)), M.UI.ROJO)
