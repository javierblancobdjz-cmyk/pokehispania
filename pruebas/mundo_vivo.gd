extends Node
## Prueba del mundo vivo, fase 1 (encargo MUNDO-VIVO, solo beta): la gente y los animales se giran cada 2 a 5 segundos y
## respiran; lo que es cosa (miliarios, carteles) no; el entrenador que gira ve en su nueva dirección y, si al girarse
## te ve, te reta; el que mira arriba o abajo no gira solo; los buitres aletean, alzan el vuelo si te arrimas a dos
## casillas y vuelven cuando te alejas. En las pruebas el mundo vivo está parado: aquí se le da cuerda a mano.
## Uso: godot --headless --path . -- --prueba=res://pruebas/mundo_vivo.gd --guardado=<copia de la partida de humo>

const UI = preload("res://codigo/ui.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntadas := {}

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
		var clave := "%d:%d" % [t.get_instance_id(), t.i]
		if not _apuntadas.has(clave):
			_apuntadas[clave] = true
			vistos.append(str(t.paginas[t.i]))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Pasa textos hasta que no quede nada, haya que elegir o se abra un combate. foto_en: trozo de texto ante el que sacar foto.
func pasar_textos(foto_en: String = "", nombre_foto: String = "") -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if foto_en != "" and not vistos.is_empty() and str(vistos.back()).contains(foto_en):
			await foto(nombre_foto)
			foto_en = ""
		if con_opciones() or el_combate() != null:
			return
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

func elige(k: int) -> void:
	var t = arriba()
	t.sel = k
	t.cerrado.emit(k)
	await cuadros(3)

## Habla hacia d desde donde está.
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Lleva el combate abierto hasta el final. acciones: opciones del menú del combate que se prueban antes de luchar
## (1 = red, 4 = huir); después siempre Luchar con el primer ataque. Devuelve el resultado.
func combatir(acciones: Array = [], fotos: Dictionary = {}) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var pendientes := acciones.duplicate()
	for i in 8000:
		if res[0] != "":
			break
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if c.intro != "":
			c.saltar_entrada()
			await cuadros(1)
			continue
		if con_opciones():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar" and not pendientes.is_empty():
				await elige(int(pendientes.pop_front()))
			else:
				await elige(0)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

func andar(d: String, n: int = 1) -> void:
	for i in n:
		var mapa_antes: String = M.mapa_id
		M.mover(d)
		for k in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
		if M.mapa_id != mapa_antes:
			await cuadros(3)
			return

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func en(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await cerrar_todo()

func habla(d: String) -> int:
	var marca := vistos.size()
	await hablar(d)
	await cerrar_todo()
	return marca

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

func cosa_id(id: String) -> Variant:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return null

func numero(o) -> int:
	var objetos: Array = M.mapa.get("objetos", [])
	for i in objetos.size():
		if is_same(objetos[i], o):
			return i
	return -1

## Primera casilla pisable y libre que está justo a esa distancia (en casillas, contando diagonales) de ox,oy.
func casilla_a(ox: int, oy: int, dist: int) -> Vector2i:
	for y in range(oy - dist, oy + dist + 1):
		for x in range(ox - dist, ox + dist + 1):
			if x < 0 or y < 0 or x >= M.ancho or y >= M.alto or maxi(absi(x - ox), absi(y - oy)) != dist:
				continue
			if M.transitable(x, y) and M.objeto_en(x, y) == null:
				return Vector2i(x, y)
	return Vector2i(-1, -1)

## Lleva al jugador a esa casilla sin recargar el mapa (recargarlo deja el mundo vivo como al entrar).
func ir(c: Vector2i) -> void:
	M.jx = c.x
	M.jy = c.y
	M.pos_visual = Vector2(c) * 48.0
	M.queue_redraw()

func cuerda(segundos: float, paso: float = 0.25) -> void:
	var t := 0.0
	while t < segundos - 0.0001:
		Vida.avanzar(M, paso)
		t += paso

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	ok(not Vida.activa, "en las pruebas el mundo vivo está parado (las demás pruebas no cambian)")
	Vida.rng.seed = 20261215
	Vida.cfg["pasea_persona"] = 0  # aquí se mide la fase 1 (girarse, respirar, volar) con todos en su sitio;
	Vida.cfg["pasea_animal"] = 0   # los paseos tienen su prueba: pruebas/mundo_vivo_paseos.gd

	# ---------------- 1. La gente de la Plaza de los Vecinos se gira y respira
	M.cargar_mapa("badajoz", 30, 64, "abajo")
	await cuadros(3)
	var objetos: Array = M.mapa.get("objetos", [])
	var vivos := {}      # número de cosa -> estaba en espejo
	var mal_clase: Array = []
	for i in objetos.size():
		var o: Dictionary = objetos[i]
		var c: String = Vida.clase(o)
		var s := str(o.get("sprite", ""))
		if c != "" and c != "coche" and not o.has("nada") and M.objeto_visible(o) and int(o.get("vista", 0)) == 0:  # los coches no se giran ni respiran
			vivos[i] = false
		if (str(o.get("tipo", "")) in ["cartel", "invisible", "objeto"] or s.begins_with("casillas/farola") or s == "casillas/banderin") and c != "":
			mal_clase.append(s)
	ok(vivos.size() >= 10, "en Badajoz hay personas y animales con vida a la vista (%d)" % vivos.size())
	ok(mal_clase.is_empty(), "los carteles, las cosas invisibles y los adornos no tienen vida %s" % str(mal_clase))
	ok(Vida.pinta(M, vivos.keys()[0], objetos[vivos.keys()[0]]).is_empty(), "antes de darle cuerda, todo se pinta como siempre")
	var ultimo := {}
	var girados := {}
	var corto := 99.0
	var largo := 0.0
	var arriba_visto := {}
	var abajo_visto := {}
	var saltos_raros := 0
	var t := 0.0
	for k in 80:  # veinte segundos, de cuarto en cuarto
		Vida.avanzar(M, 0.25)
		t += 0.25
		for i in vivos:
			var pv: Dictionary = Vida.pinta(M, i, objetos[i])
			var sube: float = -float(pv["mueve"].y)
			if is_equal_approx(sube, 3.0):
				arriba_visto[i] = true
			elif is_zero_approx(sube):
				abajo_visto[i] = true
			else:
				saltos_raros += 1
			if bool(pv["espejo"]) != bool(vivos[i]):
				vivos[i] = bool(pv["espejo"])
				if ultimo.has(i):
					corto = minf(corto, t - float(ultimo[i]))
					largo = maxf(largo, t - float(ultimo[i]))
				ultimo[i] = t
				girados[i] = true
	ok(girados.size() == vivos.size(), "en veinte segundos se han girado todos (%d de %d)" % [girados.size(), vivos.size()])
	ok(corto >= 1.74 and largo <= 5.26, "entre un giro y el siguiente pasan de 2 a 5 segundos (medido: de %.2f a %.2f)" % [corto, largo])
	ok(arriba_visto.size() == vivos.size() and abajo_visto.size() == vivos.size() and saltos_raros == 0, "todos respiran: suben y bajan justo un punto del dibujo (3 de 48)")
	await foto("mundo_vivo_1_plaza")
	var reloj_antes: float = Vida.reloj
	var giros_antes: int = Vida.giros
	Vida.activa = true  # un rato encendido de verdad, con su propio reloj y pintando
	await cuadros(40)
	Vida.activa = false
	ok(Vida.reloj > reloj_antes and Vida.giros >= giros_antes and aqui("badajoz", 30, 64) and el_combate() == null, "encendido de verdad, el reloj corre solo y el juego sigue como estaba")

	# ---------------- 2. Lo que es cosa no se mueve
	M.cargar_mapa("merida", 27, 10, "arriba")
	await cuadros(3)
	var mil = M.objeto_en(27, 8)
	cuerda(8.0)
	ok(mil != null and str(mil.get("sprite", "")) == "personas/miliario" and Vida.clase(mil) == "" and Vida.pinta(M, numero(mil), mil).is_empty(), "un miliario (dibujo de la carpeta personas) no se gira ni respira")
	var estatua := {"tipo": "cosa", "sprite": "personas/nino", "vida": "no"}
	ok(Vida.clase(estatua) == "" and Vida.clase({"tipo": "cosa", "sprite": "personas/nino"}) == "persona", "una cosa con «vida: no» se queda quieta")
	ok(Vida.clase({"tipo": "cosa", "sprite": "personas/oveja"}) == "animal" and Vida.clase({"tipo": "cosa", "sprite": "alimanas/berreon"}) == "animal" and Vida.clase({"tipo": "cosa", "sprite": "casillas/buitre"}) == "pajaro", "ovejas y alimañas son animales; el buitre, pájaro")

	# ---------------- 3. El entrenador que gira ve en su nueva dirección
	Partida.datos["banderas"].erase("vencido_furtivo_charca")
	Partida.datos["banderas"].erase("vencido_furtivo_granito")
	for ind in Partida.datos["equipo"]:
		ind["ps"] = maxi(int(ind.get("ps", 1)), 1)
	M.cargar_mapa("sierra_san_pedro", 14, 9, "izquierda")
	await cuadros(3)
	var fur = cosa_id("furtivo_charca")
	var gra = cosa_id("furtivo_granito")
	ok(fur != null and gra != null and int(fur["vista"]) == 5 and str(fur["mira"]) == "derecha" and str(gra["mira"]) == "abajo", "en la Sierra de San Pedro hay un guarda que mira a la derecha y otro que mira abajo")
	ok(Vida.direcciones(fur) == ["derecha", "izquierda"] and Vida.direcciones(gra).is_empty(), "el que mira a un lado alterna derecha e izquierda; el que mira abajo no gira solo")
	ok(Vida.direcciones({"mira": "derecha", "gira": "no"}).is_empty() and Vida.direcciones({"mira": "abajo", "gira": "arriba, abajo, izquierda"}) == ["arriba", "abajo", "izquierda"], "«gira: no» lo deja fijo y «gira: arriba, abajo, izquierda» le da esas direcciones")
	ok(is_same(M.quien_me_ve(), fur), "mirando a la derecha, te ve a su derecha (a dos casillas)")
	var vueltas := 0
	while Vida.mira_de(M, fur) != "izquierda" and vueltas < 80:
		M.jx = 16
		M.jy = 20  # lejos de todos mientras se le da cuerda
		Vida.avanzar(M, 0.25)
		vueltas += 1
	M.jx = 14
	M.jy = 9
	ok(Vida.mira_de(M, fur) == "izquierda" and vueltas * 0.25 <= 5.26, "antes de 5 segundos se ha girado a la izquierda (%.2f s)" % (vueltas * 0.25))
	ok(M.quien_me_ve() == null, "girado a la izquierda, ya no te ve a su derecha")
	M.jx = 11
	ok(is_same(M.quien_me_ve(), fur), "y sí te ve a su izquierda: la vista va con la mirada")
	ok(bool(Vida.pinta(M, numero(fur), fur)["espejo"]), "su dibujo se pinta en espejo: se ve hacia dónde mira")
	# 15-12: ya no se mira su «espejo». Este guarda no tiene «vista» (reta hablando), así que de vez en cuando se da la vuelta
	# como cualquier persona parada (al azar): con más cosas en el mapa el azar cae distinto y la comprobación fallaba a ratos.
	ok(Vida.mira_de(M, gra) == "abajo" and Vida.direcciones(gra).is_empty(), "el guarda que mira abajo sigue mirando abajo")
	await foto("mundo_vivo_2_guarda_girado")

	# ---------------- 4. Los buitres: aletean, alzan el vuelo y vuelven
	var lejos := casilla_a(27, 1, 6)  # a cinco o más de los dos buitres (26,1 y 28,1)
	M.cargar_mapa("sierra_san_pedro", lejos.x, lejos.y, "arriba")
	await cuadros(3)
	var bui = M.objeto_en(26, 1)
	var nb := numero(bui)
	ok(bui != null and str(bui.get("sprite", "")) == "casillas/buitre" and Arte.textura("casillas/buitre_b") != null, "hay un buitre posado en la roca y tiene su dibujo con las alas abiertas")
	var aleteo := false
	var se_fue := false
	for k in 120:  # doce segundos, lejos
		Vida.avanzar(M, 0.1)
		var pv: Dictionary = Vida.pinta(M, nb, bui)
		aleteo = aleteo or bool(pv["b"])
		se_fue = se_fue or bool(pv["fuera"]) or float(pv["alfa"]) < 1.0
	ok(aleteo and not se_fue, "a cinco casillas se queda posado y aletea de vez en cuando")
	var a3 := casilla_a(26, 1, 3)
	ir(a3)
	cuerda(1.0, 0.1)
	ok(not Vida.volando(M, bui) and float(Vida.pinta(M, nb, bui)["alfa"]) == 1.0, "a tres casillas todavía no se asusta")
	var cerca := casilla_a(26, 1, 2)
	ir(cerca)
	await cuadros(3)
	cuerda(0.4, 0.1)
	var subiendo: Dictionary = Vida.pinta(M, nb, bui)
	ok(not bool(subiendo["fuera"]) and float(subiendo["mueve"].y) < -48.0 and float(subiendo["alfa"]) < 1.0, "a dos casillas alza el vuelo: sube y se va perdiendo")
	await foto("mundo_vivo_3_buitre_alza_el_vuelo")
	cuerda(0.5, 0.1)
	ok(bool(Vida.pinta(M, nb, bui)["fuera"]) and Vida.volando(M, bui), "en menos de un segundo ya no está en la roca")
	cuerda(12.0)
	ok(Vida.volando(M, bui), "mientras sigas cerca, no vuelve")
	ir(lejos)
	cuerda(0.3, 0.1)
	var bajando: Dictionary = Vida.pinta(M, nb, bui)
	ok(not bool(bajando["fuera"]) and float(bajando["mueve"].y) < 0.0, "al alejarte, baja a posarse")
	cuerda(1.0, 0.1)
	var posado: Dictionary = Vida.pinta(M, nb, bui)
	ok(not bool(posado["fuera"]) and float(posado["alfa"]) == 1.0 and absf(float(posado["mueve"].y)) <= 3.01 and not Vida.volando(M, bui), "y vuelve a estar posado en su roca")
	ok(not M.transitable(26, 1), "su roca no se pisa en ningún momento")

	# ---------------- 5. Si al girarse te ve parado, te reta
	M.jx = 16
	M.jy = 20
	vueltas = 0
	while Vida.mira_de(M, fur) != "derecha" and vueltas < 80:
		Vida.avanzar(M, 0.25)
		vueltas += 1
	M.cargar_mapa("sierra_san_pedro", 11, 9, "derecha")
	await cuadros(3)
	ok(Vida.mira_de(M, fur) == "derecha" and M.quien_me_ve() == null and el_combate() == null, "a su espalda, parado, no te ve")
	vueltas = 0
	var giro := false
	while not giro and vueltas < 80:
		giro = Vida.avanzar(M, 0.25)
		vueltas += 1
	await cuadros(4)
	await pasar_textos()  # el «!», lo que dice antes y, al final, el combate
	ok(giro and el_combate() != null, "al girarse te ve sin que te muevas, y hay combate")
	var res: String = await combatir()
	await cerrar_todo()
	ok(res != "" and el_combate() == null, "el combate acaba como siempre (%s)" % res)

	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
