extends RefCounted
## EL LABERINTO DE LOS CEREZOS POR NIVELES (D-POKEHISPANIA-LABERINTO-NIVELES, Javier 16-12).
##  · Niveles 1 a 4: mapas fijos (MAPAS/laberinto_cerezos_1..4.txt, hechos con herramientas/cerezal_niveles.py).
##  · Nivel 5: MAPAS/laberinto_cerezos.txt, con Farolona. Al ganarle llega el tío Cereceño y abre la vereda sin fin.
##  · Del 6 en adelante no hay fichero: el mapa «cerezal_<n>» lo hace genera(n), siempre igual para todos (semilla del nivel).
##  · Cada cinco niveles desde el 10, un claro con el tío Cereceño y una colmena que cura: quien cae vuelve al último.
## En la partida: nivel_cerezal_max (récord), nivel_cerezal_actual y nivel_cerezal_claro (último claro pisado).
## OJO quien recorra los mapas siguiendo salidas: estos no se acaban nunca. Que se salte los que empiezan por PRE.

const PRE := "cerezal_"
const CER := "Ć"
const COPA := "ć"
const PET := "č"
const HIER := "."
const CAM := ","
const FAMILIA := ["gazapin", "patirroja", "crotora", "jaralagarto", "perdigon", "hozon"]
const GENTE := [["mozo", "el mozo del cerezal", "Mozo"], ["corchero", "el corchero perdido", "Corchero"], ["pastora", "la pastora escondida", "Pastora"], ["nino", "el niño de las cerezas", "Niño"], ["hortelano", "el hortelano callado", "Hortelano"]]
# PROVISIONALES
const DICE := ["¿Tú también buscas el final? Pues no lo hay. Hay pelea.", "¡Quieto ahí! Debajo de esta copa mando yo.", "Llevo tantos cerezos contaos que ya no sé si vengo o voy.", "Chsss... que se espantan las abejas. Peleamos bajito.",
	"Me metí a por un puñao de cerezas y mira.", "Por aquí no pasa nadie sin enseñarme lo que trae."]
const PIERDE := ["Anda, sigue. Si ves la salida, me das una voz.", "Buen combate. Aquí me quedo, a la sombra.", "Vale, vale. El camino es tuyo, hasta donde llegue.", "Pues sí que vienes fuerte. Cuidao más adentro.", "Me has ganao. Te cambio la pelea por una siesta."]

static func nivel(id: String) -> int:
	if id == "laberinto_cerezos":
		return 5
	if id.begins_with("laberinto_cerezos_"):
		return int(id.trim_prefix("laberinto_cerezos_"))
	return maxi(6, int(id.trim_prefix(PRE))) if id.begins_with(PRE) else 0

static func sin_fin(id: String) -> bool:
	return id.begins_with(PRE)

static func es_claro(n: int) -> bool:
	return n >= 10 and n % 5 == 0

static func nivel_alimanas(n: int) -> int:
	return mini(70, 12 + 2 * n)

static func medidas(n: int) -> Dictionary:
	var nc := mini(8 + n, 18)
	var nr := mini(4 + (n + 1) / 2, 11)
	@warning_ignore("integer_division")
	return {"nc": nc, "nr": nr, "ancho": 3 + nc * 3, "alto": 3 + nr * 3, "fila": 2 + (nr / 2) * 3}

## La alimaña de esa familia que toca a ese nivel: crecida si ya habría cambiado.
static func crecida(especie: String, niv: int) -> String:
	for k in 3:
		var f: Dictionary = Datos.alimanas.get(especie, {})
		var a := str(f.get("evoluciona_a", ""))
		if a == "" or not Datos.alimanas.has(a) or int(f.get("nivel_evolucion", 0)) <= 0 or niv < int(f["nivel_evolucion"]):
			break
		especie = a
	return especie

## Las alimañas de la hierba de ese nivel: las de la zona «cerezal», al nivel que toca.
static func _zona(n: int) -> String:
	var z := PRE + str(n)
	if not Datos.encuentros.has(z):
		var lista: Array = []
		for e in Datos.encuentros.get("cerezal", []):
			var c: Dictionary = e.duplicate()
			c["nivel_max"] = nivel_alimanas(n)
			c["nivel_min"] = maxi(2, nivel_alimanas(n) - 2)
			c["id"] = crecida(str(c["id"]), int(c["nivel_min"]))
			lista.append(c)
		Datos.encuentros[z] = lista
		var tipos = Datos.tipos.get("zonas", {})
		if tipos is Dictionary and tipos.has("cerezal"):
			tipos[z] = tipos["cerezal"]
	return z

static func _baraja(rng: RandomNumberGenerator, l: Array) -> void:
	for i in range(l.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = l[i]
		l[i] = l[j]
		l[j] = t

## El árbol de pasillos (recorrido en profundidad) y el camino bueno.
static func _pasillos(n: int, semilla: int) -> Dictionary:
	var md := medidas(n)
	var nc: int = md["nc"]
	var nr: int = md["nr"]
	var rng := RandomNumberGenerator.new()
	rng.seed = semilla
	var ini := Vector2i(0, nr / 2)
	var fin := Vector2i(nc - 1, nr / 2)
	var G := {}
	for r in nr:
		for c in nc:
			G[Vector2i(c, r)] = []
	var vis := {ini: true}
	var pila: Array = [ini]
	while not pila.is_empty():
		var cur: Vector2i = pila.back()
		var vs: Array = []
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if G.has(cur + d) and not vis.has(cur + d):
				vs.append(cur + d)
		if vs.is_empty():
			pila.pop_back()
			continue
		var v: Vector2i = vs[rng.randi_range(0, vs.size() - 1)]
		vis[v] = true
		pila.append(v)
		G[cur].append(v)
		G[v].append(cur)
	var bucles := maxf(0.0, 0.1 - 0.03 * n)
	for c in G.keys():
		for d in [Vector2i(1, 0), Vector2i(0, 1)]:
			if G.has(c + d) and not G[c].has(c + d) and rng.randf() < bucles:
				G[c].append(c + d)
				G[c + d].append(c)
	var claro := {}
	if es_claro(n):
		for dr in [-1, 0, 1]:
			for dc in [-1, 0, 1]:
				claro[Vector2i(nc / 2 + dc, nr / 2 + dr)] = true
		for c in claro:
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				if claro.has(c + d) and not G[c].has(c + d):
					G[c].append(c + d)
					G[c + d].append(c)
	var prev := {ini: ini}
	var cola: Array = [ini]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		for v in G[c]:
			if not prev.has(v):
				prev[v] = c
				cola.append(v)
	var sol: Array = [fin]
	while sol.back() != ini:
		sol.append(prev[sol.back()])
	sol.reverse()
	return {"G": G, "sol": sol, "claro": claro, "ini": ini, "fin": fin, "rng": rng}

static func _casillas(c: Vector2i) -> Array:
	var o := Vector2i(2 + c.x * 3, 2 + c.y * 3)
	return [o, o + Vector2i(1, 0), o + Vector2i(0, 1), o + Vector2i(1, 1)]

## ¿Se puede tapar esa casilla sin cortar el paso? Sus vecinas libres tienen que seguir unidas por las ocho de alrededor.
static func _se_puede_tapar(g: Array, p: Vector2i, tapadas: Dictionary) -> bool:
	var aro := [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
	var libre: Array = []
	for d in aro:
		var q: Vector2i = p + d
		libre.append(g[q.y][q.x] in [HIER, PET, COPA, CAM] and not tapadas.has(q))
	var grupos := 0
	var lados := 0
	for i in [0, 2, 4, 6]:
		if libre[i]:
			lados += 1
			if not (libre[(i + 7) % 8] and libre[(i + 6) % 8]):
				grupos += 1  # por este lado empieza un grupo
	return lados > 0 and grupos <= 1

static func genera(n: int) -> Dictionary:
	# De ocho semillas del nivel, la de camino más largo.
	var m := {}
	for k in 8:
		var otro := _pasillos(n, 1000 + n * 10 + k)
		if m.is_empty() or otro["sol"].size() > m["sol"].size():
			m = otro
	var md := medidas(n)
	var W: int = md["ancho"]
	var H: int = md["alto"]
	var G: Dictionary = m["G"]
	var sol: Array = m["sol"]
	var claro: Dictionary = m["claro"]
	var rng: RandomNumberGenerator = m["rng"]
	var g: Array = []
	for y in H:
		var f: Array = []
		f.resize(W)
		f.fill(CER)
		g.append(f)
	for c in G:
		for p in _casillas(c):
			g[p.y][p.x] = HIER
		for v in G[c]:
			if v.x > c.x:
				for j in 2:
					g[2 + c.y * 3 + j][4 + c.x * 3] = HIER
			elif v.y > c.y:
				for i in 2:
					g[4 + c.y * 3][2 + c.x * 3 + i] = HIER
	var estrecha := minf(0.6, 0.2 + 0.05 * n)
	var pcopa := minf(0.5, 0.2 + 0.04 * n)
	for c in G:
		if not claro.has(c) and c != m["ini"] and c != m["fin"] and rng.randf() < estrecha:
			var p: Vector2i = _casillas(c)[rng.randi_range(0, 3)]
			g[p.y][p.x] = CER
	for c in G:
		if G[c].size() == 1 and c != m["ini"] and c != m["fin"]:
			for p in _casillas(c):
				if g[p.y][p.x] == HIER and rng.randf() < 0.7:
					g[p.y][p.x] = PET
	var bajo := {}
	for c in G:
		if claro.has(c) or c == m["ini"] or c == m["fin"]:
			continue
		if rng.randf() < (pcopa if sol.has(c) else pcopa * 0.6):
			bajo[c] = true
	for c in bajo:
		for p in _casillas(c):
			if g[p.y][p.x] != CER:
				g[p.y][p.x] = COPA
		for v in G[c]:
			if bajo.has(v) and v.x > c.x:
				for j in 2:
					g[2 + c.y * 3 + j][4 + c.x * 3] = COPA
			elif bajo.has(v) and v.y > c.y:
				for i in 2:
					g[4 + c.y * 3][2 + c.x * 3 + i] = COPA
	for x in W:
		for y in [0, H - 1]:
			g[y][x] = "0" if rng.randf() < 0.25 else "9"
	for y in H:
		for x in [0, W - 1]:
			g[y][x] = "0" if rng.randf() < 0.25 else "9"
	var fila: int = md["fila"]
	for d in [-1, 0, 1]:
		for x in 3:
			g[fila + d][x] = CAM
			g[fila + d][W - 1 - x] = CAM
	var cosas: Array = []
	var tapadas := {}
	var mapa := {"nombre": "El cerezal sin fin", "rotulo": "NIVEL %d" % n, "interior": false, "region": "jerte", "encuentros": {PET: _zona(n)}, "al_perder": "laberinto_cerezos 22,18 arriba"}
	if not claro.is_empty():
		var a := Vector2i(999, 999)
		var b := Vector2i.ZERO
		for c in claro:
			for p in _casillas(c):
				a = Vector2i(mini(a.x, p.x), mini(a.y, p.y))
				b = Vector2i(maxi(b.x, p.x), maxi(b.y, p.y))
		for y in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				g[y][x] = HIER
		var mx := (a.x + b.x) / 2
		var my := (a.y + b.y) / 2
		cosas.append({"x": mx, "y": my - 1, "tipo": "npc", "sprite": "personas/abuelo", "id": "cereceno", "nombre": "el tío Cereceño", "guion": "cereceno"})
		cosas.append({"x": mx + 2, "y": my - 1, "tipo": "npc", "sprite": "casillas/colmena_corcho", "id": "colmena_claro", "nombre": "la colmena", "guion": "colmena_cura"})
		for o in cosas:
			tapadas[Vector2i(o["x"], o["y"])] = true
		mapa["claro"] = [a.x, a.y, b.x, b.y]
		mapa["sitio_claro"] = [mx, my + 1]
	# Cartel del nivel, a la entrada, donde no estorba (en la linde de arriba del camino).
	g[fila - 1][3] = HIER
	if G[m["ini"]].has(m["ini"] + Vector2i(0, -1)) and g[fila - 2][2] == CER:
		g[fila - 2][2] = HIER  # el cartel estrecha ese paso: que el otro lado quede libre
	cosas.append({"x": 3, "y": fila - 1, "tipo": "cartel", "sprite": "casillas/cartel", "texto": ["NIVEL %d. El cerezal sigue." % n]})
	tapadas[Vector2i(3, fila - 1)] = true
	# Escondidos, en el camino bueno y debajo de una copa.
	var sitios: Array = []
	for i in range(2, sol.size() - 1):
		if not claro.has(sol[i]):
			sitios.append(i)
	_baraja(rng, sitios)
	var quieren := mini(12, 2 + n / 2)
	var hay := 0
	var niv := nivel_alimanas(n)
	for i in sitios:
		if hay >= quieren:
			break
		var c: Vector2i = sol[i]
		var ps := _casillas(c)
		ps.reverse()
		for p in ps:
			if g[p.y][p.x] == CER or not _se_puede_tapar(g, p, tapadas):
				continue
			for q in ps:
				if g[q.y][q.x] != CER:
					g[q.y][q.x] = COPA
			tapadas[p] = true
			var quien: Array = GENTE[rng.randi_range(0, GENTE.size() - 1)]
			var de: Vector2i = sol[i - 1] - c
			var equipo: Array = []
			for k in (2 if n >= 15 else 1):
				equipo.append("%s:%d" % [crecida(FAMILIA[rng.randi_range(0, FAMILIA.size() - 1)], niv), niv])
			cosas.append({"x": p.x, "y": p.y, "tipo": "npc", "sprite": "personas/" + quien[0], "id": "%s%d_e%d" % [PRE, n, hay], "nombre": quien[1], "guion": "combate", "vista": 2,
				"mira": {Vector2i(1, 0): "derecha", Vector2i(-1, 0): "izquierda", Vector2i(0, 1): "abajo", Vector2i(0, -1): "arriba"}.get(de, "abajo"),
				"especie": crecida(FAMILIA[rng.randi_range(0, FAMILIA.size() - 1)], niv), "nivel": niv, "equipo": " | ".join(equipo), "perras": 15,
				"texto": ["%s: %s" % [quien[2], DICE[rng.randi_range(0, DICE.size() - 1)]]], "texto_gana": ["%s: %s" % [quien[2], PIERDE[rng.randi_range(0, PIERDE.size() - 1)]]],
				"texto_despues": ["%s: El camino sigue. Siempre sigue." % quien[2]]})
			hay += 1
			break
	mapa["objetos"] = cosas
	mapa["filas"] = g.map(func(f): return "".join(f))
	var sal: Array = []
	var sig: Dictionary = medidas(n + 1)
	for d in [-1, 0, 1]:
		if n == 6:
			sal.append({"x": 0, "y": fila + d, "a": "laberinto_cerezos", "ax": 21 + d, "ay": 31, "dir": "arriba"})
		else:
			var ant: Dictionary = medidas(n - 1)
			sal.append({"x": 0, "y": fila + d, "a": PRE + str(n - 1), "ax": int(ant["ancho"]) - 2, "ay": int(ant["fila"]) + d, "dir": "izquierda"})
		sal.append({"x": W - 1, "y": fila + d, "a": PRE + str(n + 1), "ax": 1, "ay": int(sig["fila"]) + d, "dir": "derecha"})
	mapa["salidas"] = sal
	mapa["camino"] = sol.size()
	return mapa

# ---------------------------------------------------------------- jugando

static func num(k: String) -> int:
	return int(Partida.datos.get("nivel_cerezal_" + k, 0))

static func record() -> int:
	return maxi(num("max"), 5 if Partida.bandera("vereda_sin_fin") else 0)

static func sitio_claro(n: int) -> Array:
	if n <= 5:
		return ["laberinto_cerezos", 22, 18]
	var s: Array = Datos.mapa(PRE + str(n))["sitio_claro"]
	return [PRE + str(n), int(s[0]), int(s[1])]

## Dónde se despierta quien cae en los niveles sin fin: el último claro pisado.
static func al_perder() -> String:
	var s := sitio_claro(num("claro"))
	return "%s %d,%d abajo" % s

## Al cargar el nivel 5: quien ya ganó a Farolona encuentra al tío Cereceño en el claro.
static func al_cargar(M) -> void:
	if M.mapa_id == "laberinto_cerezos" and Partida.bandera("vencido_vieja_cerezo") and not Partida.bandera("cereceno_llega") and M.fantasmas.is_empty():
		Partida.poner_bandera("cereceno_llega")

## Al cruzar una salida hacia un nivel sin fin: récord, los escondidos vuelven a retar y sale la banda del nivel.
static func al_entrar(M, de: String) -> void:
	if not sin_fin(M.mapa_id) or de == M.mapa_id:
		return
	var n := nivel(M.mapa_id)
	var b: Dictionary = Partida.datos["banderas"]
	for k in b.keys():
		if str(k).begins_with("vencido_" + PRE) or str(k).begins_with("rev_" + PRE):
			b.erase(k)
	var nuevo := n > record()
	Partida.datos["nivel_cerezal_actual"] = n
	Partida.datos["nivel_cerezal_max"] = maxi(record(), n)
	Partida.guardar_solo()
	M.rotulo_t = 0.0
	M.banda = {"nombre": "Nivel %d" % n, "subtitulo": ("¡Récord nuevo!" if nuevo else "Tu récord: nivel %d" % record()) + " · Alimañas aquí: nivel %d" % nivel_alimanas(n)}
	M.banda_t = 2.6
	M.queue_redraw()

static func al_pisar(M) -> void:
	var c: Array = M.mapa.get("claro", [])
	if c.size() == 4 and M.jx >= int(c[0]) and M.jx <= int(c[2]) and M.jy >= int(c[1]) and M.jy <= int(c[3]) and num("claro") != nivel(M.mapa_id):
		Partida.datos["nivel_cerezal_claro"] = nivel(M.mapa_id)
		M.aviso_corto = "Claro del nivel %d: si caes, vuelves aquí" % nivel(M.mapa_id)
		M.aviso_corto_t = 2.6
		Partida.guardar_solo()

## Detrás de la escena del atajo (codigo/abre_paso.gd): llega el tío Cereceño.
static func tras_farolona(M) -> void:
	Partida.poner_bandera("cereceno_llega")
	await _abrir_vereda(M, "{entra=cereceno desde 18,20}")

static func _abrir_vereda(M, orden: String = "") -> void:
	var P = M.principal
	await P.decir([orden + "Tío Cereceño: Oye, ¡que has llegado al Cerezo Abuelo! Pocos llegan.", "Tío Cereceño: Pero el camino sigue: este cerezal no se acaba nunca.", "Tío Cereceño: Sigue desde el nivel 5, a ver hasta dónde llegas."])
	var AbrePaso = load("res://codigo/abre_paso.gd")
	var tapan: Array = AbrePaso.pasos(M, {}, "vereda_sin_fin")
	Partida.poner_bandera("vereda_sin_fin")
	Partida.datos["nivel_cerezal_max"] = maxi(5, num("max"))
	Partida.guardar_solo()
	await AbrePaso.vereda(M, {"x": 21, "y": 19}, tapan, "Al sur del claro, los cerezos se hacen a un lado.", "Se ha abierto la vereda sin fin. Por ahí se va al nivel 6.")

static func guion(M, o: Dictionary) -> void:
	var P = M.principal
	if str(o.get("guion", "")) == "colmena_cura":
		await P.decir("Una colmena de corcho que gotea miel. Tus alimañas se relamen y se ponen como nuevas.")
		Partida.curar_equipo()
		al_pisar(M)
		Partida.guardar_solo()
		return
	if not Partida.bandera("vereda_sin_fin"):
		await _abrir_vereda(M)
		return
	var n := nivel(M.mapa_id)
	var ops: Array = []
	var va: Array = []
	if n == 1:
		ops.append("Al Cerezo Abuelo (nivel 5)")
		va.append(sitio_claro(5))
	if num("claro") > 5 and num("claro") != n:
		ops.append("Al claro del nivel %d" % num("claro"))
		va.append(sitio_claro(num("claro")))
	if n > 1:
		ops.append("Volver a Cabezuela")
		va.append(["cabezuela", 30, 15])
	ops.append("Me quedo aquí")
	var dice := "Tío Cereceño: Tu récord es el nivel %d. " % record()
	var k: int = await P.elegir(dice + ("Yo me sé los atajos. ¿Te llevo?" if n == 1 else "Aquí se descansa. ¿Quieres que te lleve a algún sitio?"), ops, true)
	if k < 0 or k >= va.size():
		return
	await M.funde(1.0, 0.3)
	M.cargar_mapa(str(va[k][0]), int(va[k][1]), int(va[k][2]), "abajo")
	if sin_fin(M.mapa_id):
		Partida.datos["nivel_cerezal_actual"] = nivel(M.mapa_id)
	Partida.guardar_solo()
	await M.funde(0.0, 0.3)
