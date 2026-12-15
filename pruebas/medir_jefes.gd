extends Node
## MEDIDA (no es una prueba de pasa/falla): cada jefe del juego contra un equipo realista de llegada, con el Combate
## de verdad (P.combatir, el mismo que usa el mapa) y el equipo del rival tal como lo arma Mundo (rival_de/_reserva_de).
## Sirve igual antes y después del cambio de progresión: solo usa cosas que ya existían.
##   godot --headless --path . -- --prueba=res://pruebas/medir_jefes.gd --guardado=pruebas/_tmp/m.json [--n=15] [--solo=id,id]
## Quien juega: el ataque que más daño espera (fuerza x puntería x tipo x afín), ungüento por debajo del 35 % de vida,
## sin cambiar por gusto. No usa ataques de solo efecto (es un jugador torpe: la medida es prudente).
## Si el combate es de captura (Barrigón de los llanos), lanza la red con el rival a media vida o menos.
## Al aprender un quinto ataque, olvida el de menos fuerza (o no aprende el nuevo si es el más flojo).

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

## [id del combate, mapa, equipo de llegada («INI» = la inicial), ungüentos, redes, nota]
const CASOS := [
	["venado_viejo", "claro", [["INI", 7], ["hozon", 5]], 3, 0, "venado viejo 8"],
	["venado_viejo", "claro", [["INI", 8], ["hozon", 6], ["patirroja", 5]], 3, 0, "venado viejo 8 (equipo mejor)"],
	["barrigon", "llanos", [["INI", 9], ["hozon", 7], ["patirroja", 6]], 3, 5, "Barrigón 10 (captura)"],
	["cetrera_aldonza", "llanos", [["INI", 9], ["hozon", 7], ["patirroja", 6]], 3, 0, "cetrera 7-8-8"],
	["cetrera_aldonza", "llanos", [["INI", 11], ["hozon", 9], ["patirroja", 8], ["pedorrin", 8]], 5, 0, "cetrera 7-8-8 (equipo mejor)"],
	["barrigon_parque", "parque", [["INI", 13], ["hozon", 10]], 3, 0, "Barrigón 14"],
	["matriarca_parque", "parque", [["INI", 13], ["hozon", 10]], 3, 0, "matriarca 12-13-15"],
	["furtivo_dehesa", "dehesa_norte", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "furtivo dehesa 9-9"],
	["furtivo_granito", "sierra_san_pedro", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "furtivo granito 9-10"],
	["furtivo_paso", "sierra_san_pedro", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "furtivo paso 9-9-10"],
	["furtivo_charca", "sierra_san_pedro", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "furtivo charca 9-10"],
	["cabecilla_furtivos", "sierra_san_pedro", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "cabecilla 10-10-10"],
	["barquero_lucio", "riberos_tajo", [["INI", 13], ["hozon", 9], ["patirroja", 8], ["rayon", 12]], 3, 0, "barquero 11-11-12"],
	# El Viejo del Risco (14-12): tras el barquero, con un equipo de cuatro a nivel 14 (la inicial ya crecida a su segunda forma).
	["viejo_risco", "sierra_san_pedro", [["INI", 14], ["hozon", 14], ["patirroja", 14], ["granduque", 14]], 3, 0, "Viejo del Risco (lince)"],
	["viejo_risco", "sierra_san_pedro", [["INI", 14], ["hozon", 14], ["granduque", 14], ["berreon", 14]], 3, 0, "Viejo del Risco (equipo con un solo tierra)"],
	# Tramo 5 «Tajo arriba» (14-12): quien llega del barquero, con lo ganado por el camino.
	["pescador_alconetar", "jaraltajo_1", [["INI", 14], ["hozon", 11], ["patirroja", 10], ["rayon", 13]], 3, 0, "pescador del puente 13-13"],
	["ayudante_herminia", "salto_gitano", [["INI", 15], ["hozon", 12], ["patirroja", 11], ["rayon", 14]], 3, 0, "ayudante de Herminia 15"],
	["herminia_buitrera", "salto_gitano", [["INI", 15], ["hozon", 12], ["patirroja", 11], ["rayon", 14]], 3, 0, "Herminia 14-14-14-15"],
	["herminia_buitrera", "salto_gitano", [["INI", 16], ["hozon", 14], ["patirroja", 13], ["rayon", 15]], 5, 0, "Herminia 14-14-14-15 (equipo mejor)"],
	# La Vieja del Cerezo (15-12): al fondo del Laberinto de los cerezos, tras seis entrenadores de 17 a 19.
	["vieja_cerezo", "laberinto_cerezos", [["INI", 19], ["hozon", 17], ["patirroja", 17], ["rayon", 18]], 3, 0, "Vieja del Cerezo (equipo justo)"],
	["vieja_cerezo", "laberinto_cerezos", [["INI", 21], ["hozon", 19], ["patirroja", 18], ["rayon", 20]], 5, 0, "Vieja del Cerezo (equipo mejor)"],
]

var P
var M
var _lanzadas := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func combate_abierto() -> Variant:
	for n in P.pila:
		if n is Combate:
			return n
	return null

func _elegir(k: int) -> void:
	var t = arriba()
	for i in t.opciones.size():
		if t.sel == k:
			break
		P.pulsar("abajo")
	P.pulsar("aceptar")
	await cuadros(2)

func _valor(c, id: String) -> float:
	var a: Dictionary = Datos.ataques[id]
	var v: float = float(a["potencia"]) * float(a["precision"]) / 100.0
	v *= Datos.eficacia(a["tipo"], Alimana.ficha(c.rival)["tipo"])
	if a["tipo"] == Alimana.ficha(c.mia())["tipo"]:
		v *= 1.3
	return v

func _mejor(c) -> int:
	var atqs: Array = c.mia()["ataques"]
	var mejor := 0
	for k in atqs.size():
		if _valor(c, atqs[k]) > _valor(c, atqs[mejor]):
			mejor = k
	return mejor

func _danio_max(at: Dictionary, de: Dictionary, id: String) -> int:
	var atq: Dictionary = Datos.ataques[id]
	var efic: float = Datos.eficacia(atq["tipo"], Alimana.ficha(de)["tipo"])
	var afin: float = 1.3 if atq["tipo"] == Alimana.ficha(at)["tipo"] else 1.0
	var bruto: float = float(atq["potencia"]) * Alimana.valor(at, "ataque") / float(Alimana.valor(de, "defensa"))
	return max(1, int(round(bruto * (at["nivel"] + 10) / 60.0 * efic * afin)))

## El ataque más fuerte que seguro no la tumba (-1 si todos pueden tumbarla).
func _seguro(c) -> int:
	var atqs: Array = c.mia()["ataques"]
	var mejor := -1
	var mejor_d := 0
	for k in atqs.size():
		if int(Datos.ataques[atqs[k]]["potencia"]) <= 0:
			continue
		var d: int = _danio_max(c.mia(), c.rival, atqs[k])
		if d < int(c.rival["vida"]) and d > mejor_d:
			mejor_d = d
			mejor = k
	return mejor

func _decidir(c, t) -> void:
	var primera := str(t.opciones[0])
	var redes: int = Partida.cuantos("red") + Partida.cuantos("red_fina")
	if primera == "Luchar":
		var m: Dictionary = c.mia()
		if c.captura_fija and redes > 0 and (float(c.rival["vida"]) <= 0.5 * Alimana.vida_max(c.rival) or _seguro(c) < 0):
			_lanzadas += 1
			await _elegir(1)
		elif float(m["vida"]) < 0.35 * Alimana.vida_max(m) and Partida.cuantos("unguento") > 0:
			await _elegir(2)
		else:
			await _elegir(0)
	elif str(t.extra.get("estilo", "")) == "ataques":
		if c.captura_fija and redes > 0 and _seguro(c) >= 0:
			await _elegir(_seguro(c))
		else:
			await _elegir(_mejor(c))
	elif t.extra.has("aprender"):
		# Quinto ataque: las cuatro primeras opciones son los que sabe; la última, no aprender.
		var ids: Array = t.extra["olvidar"] + [t.extra["aprender"]]
		var peor := 0
		for k in ids.size():
			if int(Datos.ataques[ids[k]]["potencia"]) < int(Datos.ataques[ids[peor]]["potencia"]):
				peor = k
		await _elegir(peor)
	else:
		await _elegir(0)

## Lleva lo que haya en pantalla hasta que no quede nada abierto.
func resolver(tope: int = 30000) -> void:
	for i in tope:
		await cuadros(1)
		var t = arriba()
		if t == null:
			if not M.bloqueado:
				return
			continue
		if t is Dialogo:
			if t.auto:
				continue
			if not t.opciones.is_empty() and t._ultima():
				var c = combate_abierto()
				if c != null:
					await _decidir(c, t)
				else:
					await _elegir(0)
				continue
			P.pulsar("aceptar")
			continue
		if t.get("linea") != null:
			P.pulsar("aceptar")
			continue
		if t is Combate:
			if t.intro != "":
				t.saltar_entrada()
			continue
	print("ATASCO en resolver")

func _objeto(mapa: String, id: String) -> Dictionary:
	for o in Datos.mapa(mapa).get("objetos", []):
		if str(o.get("id", "")) == id and str(o.get("guion", "")) == "combate":
			return o
	return {}

func _correr() -> void:
	await cuadros(5)
	# Partida nueva desde el título, como una persona.
	var t = arriba()
	for i in t.opciones.size():
		if t.opciones[i][1] == "nueva":
			while t.sel != i:
				P.pulsar("abajo")
	P.pulsar("aceptar")
	await resolver()
	Partida.poner_bandera("inicial_elegido")
	Datos._noche_forzada = 0
	var n := int(Partida.args.get("n", "15"))
	var solo: Array = Array(str(Partida.args.get("solo", "")).split(",", false))
	for caso in CASOS:
		if not solo.is_empty() and not solo.has(caso[0]):
			continue
		var o := _objeto(caso[1], caso[0])
		if o.is_empty():
			print("JEFE|%s|NO ESTÁ en %s" % [caso[0], caso[1]])
			continue
		if Partida.args.has("nivel_jefe"):
			o = o.duplicate()
			o["nivel"] = int(Partida.args["nivel_jefe"])  # para probar otros niveles sin tocar el mapa
		var suyos: Array = []
		for r in [M.rival_de(o)] + M._reserva_de(o):
			suyos.append("%s nv %d %s (vida %d, atq %d, def %d, vel %d)" % [r["especie"], r["nivel"], str(r["ataques"]), Alimana.vida_max(r), Alimana.valor(r, "ataque"), Alimana.valor(r, "defensa"), Alimana.valor(r, "velocidad")])
		print("RIVAL|%s|%s" % [caso[0], " + ".join(suyos)])
		for ini in ["raposin", "pincelin", "chapotin", "ocelin"]:
			var gana := 0
			var gasto := 0
			var caidas := 0
			var mias: Array = []
			for s in n:
				Partida.datos["equipo"].clear()
				for e in caso[2]:
					var esp: String = ini if e[0] == "INI" else e[0]
					while e[0] == "INI" and str(Datos.alimanas[esp].get("evoluciona_a", "")) != "" and int(e[1]) >= int(Datos.alimanas[esp]["nivel_evolucion"]):
						esp = str(Datos.alimanas[esp]["evoluciona_a"])  # la inicial, ya crecida si su nivel lo pide
					Partida.datos["equipo"].append(Alimana.crear(esp, e[1]))
				if s == 0:
					for ind in Partida.datos["equipo"]:
						mias.append("%s nv %d %s" % [ind["especie"], ind["nivel"], str(ind["ataques"])])
				Partida.datos["objetos"]["unguento"] = caso[3]
				Partida.datos["objetos"]["red"] = caso[4]
				Partida.datos["objetos"]["red_fina"] = 0
				Partida.datos["objetos"]["caldo"] = 0
				Partida.datos["banderas"].erase("vencido_" + caso[0])
				Partida.rng.seed = 1000 + s * 37
				var captura: bool = str(o.get("captura", "")) == "si"
				var out := [""]
				var f := func(): out[0] = await P.combatir(M.rival_de(o), false, "", "casa 4,4 abajo", {"reserva": M._reserva_de(o), "frases": M._trozos(o.get("texto_entre", "")), "captura": captura})
				f.call()
				await resolver()
				await cuadros(2)
				if out[0] == ("captura" if captura else "victoria"):
					gana += 1
				gasto += caso[3] - Partida.cuantos("unguento")
				for ind in Partida.datos["equipo"]:
					if out[0] != "derrota" and int(ind["vida"]) <= 0:
						caidas += 1
			print("JEFE|%s|%s|%s|gana %d de %d|ungüentos %.1f|mías caídas (si gana) %.1f|equipo: %s" % [caso[0], caso[5], ini, gana, n, float(gasto) / n, float(caidas) / maxf(1.0, gana), "; ".join(mias)])
	print("MEDIDA TERMINADA")
	get_tree().quit(0)
