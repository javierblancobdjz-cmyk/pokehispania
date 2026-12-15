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
## Mundo la llama en tres sitios: pinta() al dibujar cada cosa, y mira_de() en quien_me_ve() y _vigilancia().
## Tiene su propio azar (sale de --semilla). En las pruebas (--prueba) está parada salvo que la prueba ponga activa = true
## y llame a avanzar() a mano: así las demás pruebas no cambian.

const T := 48
const LADOS := ["izquierda", "derecha"]
const OPUESTA := {"izquierda": "derecha", "derecha": "izquierda", "arriba": "abajo", "abajo": "arriba"}
const VIVOS := ["npc", "cosa", "prueba", "recoger"]
const VUELO_DUR := 0.7      ## segundos que tarda un pájaro en alzar el vuelo, y otro tanto en posarse
const ALETEO_DUR := 0.6     ## segundos que aletea posado
const ALETEO_PASO := 0.12   ## segundos por dibujo al aletear

var activa := true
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
		_est[i] = {"espera": _nueva_espera(), "vuelta": false, "fase": rng.randf() * float(cfg.get("respira_periodo", 2.4)), "mira": "", "vuela": 0, "vt": 0.0, "aleteo": 0.0}
	return _est[i]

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
	if M == null or not M.visible or not activa:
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
		if c == "pajaro":
			_pajaro(M, o, e, delta)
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
		else:
			e["vuelta"] = not bool(e["vuelta"])
		giros += 1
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
## {"fuera": no se pinta, "mueve": Vector2 que se suma a su sitio, "espejo": bool, "b": usa el dibujo <sprite>_b, "alfa": 0..1}
func pinta(M, i: int, o: Dictionary) -> Dictionary:
	if _mapa_visto != str(M.mapa_id) or not _est.has(i) or is_same(o, M._anda_cosa):
		return {}
	var e: Dictionary = _est[i]
	var r := {"fuera": false, "mueve": Vector2(0, -sube(e)), "espejo": _en_espejo(o, e), "b": false, "alfa": 1.0}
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
