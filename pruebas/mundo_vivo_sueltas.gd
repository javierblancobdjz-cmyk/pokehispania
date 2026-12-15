extends Node
## Prueba del mundo vivo, fase 3 (encargo MUNDO-VIVO, solo beta): alimañas salvajes a la vista. En la Sierra de San Pedro
## y en la Dehesa del norte salen de una a tres, de las especies de la hierba de esa zona; deambulan sin alejarse; la
## que huye se aleja si te arrimas y, si pisas su casilla, hay combate; la que persigue te ve, suelta su «!», va a por
## ti y al tocarte hay combate; con el amuleto del creador no aparecen; en otros mapas no hay; al volver a entrar salen
## otras; los encuentros de la hierba siguen como estaban. En las pruebas el mundo vivo está parado: se le da cuerda a mano.
## Uso: godot --headless --path . -- --prueba=res://pruebas/mundo_vivo_sueltas.gd --guardado=<copia de la partida de humo>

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

func ir(c: Vector2i) -> void:
	M.jx = c.x
	M.jy = c.y
	M.pos_visual = Vector2(c) * 48.0
	M.queue_redraw()

func lejos_de(s: Dictionary) -> int:
	return maxi(absi(int(s["x"]) - M.jx), absi(int(s["y"]) - M.jy))

## Deja una sola alimaña a la vista, de ese carácter, en esa casilla, deambulando.
func una(especie: String, car: String, c: Vector2i) -> Dictionary:
	Vida.sueltas.clear()
	var s := {"especie": especie, "rival": Partida.Alimana.crear(especie, 9), "x": c.x, "y": c.y, "casa": c, "caracter": car,
		"modo": "pasea", "t": 2.0, "anda": -1.0, "dur": 0.4, "de": c, "n": 0, "vuelta": false, "lleva": 0.0, "pausa": 0.0}
	Vida.sueltas.append(s)
	return s

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.rng.seed = 20261217
	Vida.cfg["pasea_persona"] = 0  # aquí solo se miran las alimañas a la vista
	Vida.cfg["pasea_animal"] = 0
	Partida.curar_equipo()
	var era_creador: bool = Nube.creador

	# ---------------- 1. Dónde salen, cuántas y cuáles
	M.cargar_mapa("sierra_san_pedro", 4, 27, "arriba")
	await cuadros(3)
	ok(Vida.sueltas.is_empty(), "en las pruebas (mundo vivo parado) no sale ninguna sola")
	var de_zona: Array = []
	for e in Datos.encuentros.get("sierra_san_pedro", []):
		de_zona.append(str(e["id"]))
	var cuentas := {}
	var raras: Array = []
	var mal_sitio := 0
	var cerca_del_jugador := 0
	var de_noche_de_dia := 0
	for vez in 40:
		Vida.soltar(M)
		cuentas[Vida.sueltas.size()] = true
		for s in Vida.sueltas:
			if not de_zona.has(str(s["especie"])):
				raras.append(str(s["especie"]))
			if str(s["especie"]) in ["anillona", "granduque"]:
				de_noche_de_dia += 1
			var c := Vector2i(int(s["x"]), int(s["y"]))
			if not M.transitable(c.x, c.y) or M._en_salida.has(c) or not (HierbaViva.zona_en(M, c.x, c.y) in ["sierra_san_pedro", "claro_conejos"]):  # el claro de los conejos (15-12) también es hierba de la sierra
				mal_sitio += 1
			if lejos_de(s) < 6:
				cerca_del_jugador += 1
	var tamanos: Array = cuentas.keys()
	tamanos.sort()
	ok(tamanos == [1, 2, 3], "en la Sierra de San Pedro salen de una a tres (en cuarenta veces: %s)" % str(tamanos))
	ok(raras.is_empty() and de_noche_de_dia == 0, "todas son de las que ya salen en la hierba de la sierra, y de día no salen las de noche %s" % str(raras))
	ok(mal_sitio == 0 and cerca_del_jugador == 0, "salen en la hierba de la zona, en casillas libres y a seis casillas o más del jugador")
	ok(Vida.caracter("hozon") == "persigue" and Vida.caracter("gazapin") == "huye" and Vida.caracter("berreon") == "huye", "el jabalí persigue; el conejo y el ciervo huyen")
	await foto("mundo_vivo_5_a_la_vista")

	# ---------------- 2. Deambulan sin alejarse y sin pisar lo que no se pisa
	Vida.soltar(M)
	var casas: Array = []
	for s in Vida.sueltas:
		casas.append(s["casa"])
	var fuera := 0
	var mal := 0
	var movidas := {}
	for k in 600:  # un minuto, con el jugador lejos
		Vida.avanzar(M, 0.1)
		for i in Vida.sueltas.size():
			var s: Dictionary = Vida.sueltas[i]
			var c := Vector2i(int(s["x"]), int(s["y"]))
			if maxi(absi(c.x - casas[i].x), absi(c.y - casas[i].y)) > 3:
				fuera += 1
			if not M.transitable(c.x, c.y) or M._en_salida.has(c):
				mal += 1
			if c != casas[i]:
				movidas[i] = true
	ok(movidas.size() == Vida.sueltas.size() and fuera == 0 and mal == 0, "en un minuto todas han deambulado, a tres casillas como mucho de donde salieron y por casillas que se pisan")

	# ---------------- 3. La que huye
	ir(Vector2i(14, 6))
	var con: Dictionary = una("gazapin", "huye", Vector2i(18, 6))
	for k in 20:
		Vida.avanzar(M, 0.1)
	ok(str(con["modo"]) == "pasea" and lejos_de(con) >= 3, "a cuatro casillas, el conejo sigue a lo suyo")
	con = una("gazapin", "huye", Vector2i(18, 6))
	ir(Vector2i(15, 6))
	var antes := lejos_de(con)
	var huyo := false
	for k in 15:
		Vida.avanzar(M, 0.1)
		huyo = huyo or str(con["modo"]) == "huye"
	ok(antes == 3 and huyo and lejos_de(con) > antes, "a tres casillas echa a correr y se aleja (de %d a %d casillas)" % [antes, lejos_de(con)])
	await foto("mundo_vivo_6_huye")
	ir(Vector2i(4, 27))
	for k in 10:
		Vida.avanzar(M, 0.1)
	ok(str(con["modo"]) == "pasea", "cuando te alejas, se calma")
	var combates: int = Vida.combates_vista
	ir(Vector2i(int(con["x"]), int(con["y"])))
	Vida.al_pisar(M)  # el jugador llega a su casilla
	await cuadros(4)
	await pasar_textos()
	var c1 = el_combate()
	ok(c1 != null and str(c1.rival.get("especie", "")) == "gazapin" and bool(c1.salvaje) and dicho("¡Has alcanzado a"), "si la alcanzas (pisas su casilla), hay combate salvaje con ella: se puede capturar")
	var res: String = await combatir()
	await cerrar_todo()
	ok(res != "" and Vida.combates_vista == combates + 1 and Vida.sueltas.is_empty(), "tras el combate ya no está a la vista (%s)" % res)
	Partida.curar_equipo()

	# ---------------- 4. Con el amuleto del creador no aparecen; en otros mapas no hay
	M.cargar_mapa("sierra_san_pedro", 4, 27, "arriba")
	await cuadros(3)
	Nube.creador = true
	Partida.datos["amuleto"] = true
	Vida.soltar(M)
	var con_amuleto: int = Vida.sueltas.size()
	Partida.datos["amuleto"] = false
	Vida.soltar(M)
	var sin_amuleto: int = Vida.sueltas.size()
	Nube.creador = era_creador
	ok(con_amuleto == 0 and sin_amuleto >= 1, "con «Alimañas salvajes» apagado no sale ninguna; encendido, sí")
	M.cargar_mapa("dehesa_norte", 15, 15, "abajo")
	await cuadros(3)
	var libre := Vector2i(-1, -1)
	for y in M.alto:
		for x in M.ancho:
			if libre.x < 0 and M.transitable(x, y) and M.objeto_en(x, y) == null and not M._en_salida.has(Vector2i(x, y)):
				libre = Vector2i(x, y)
	ir(libre)
	var de_dehesa: Array = []
	for e in Datos.encuentros.get("dehesa", []):
		de_dehesa.append(str(e["id"]))
	var bien_dehesa := true
	var hubo := 0
	for vez in 20:
		Vida.soltar(M)
		hubo += Vida.sueltas.size()
		if Vida.sueltas.size() > 3:
			bien_dehesa = false
		for s in Vida.sueltas:
			if not de_dehesa.has(str(s["especie"])):
				bien_dehesa = false
	ok(bien_dehesa and hubo >= 20, "en la Dehesa del norte también salen, de una a tres, y son de las de la dehesa")
	M.cargar_mapa("badajoz", 30, 64, "abajo")
	await cuadros(3)
	Vida.soltar(M)
	ok(Vida.sueltas.is_empty(), "en Badajoz (mapa sin apuntar) no sale ninguna")
	ok(Datos.encuentros.get("sierra_san_pedro", []).size() == 13 and str(Datos.mapa("sierra_san_pedro").get("encuentros", {}).get("j", "")) == "sierra_san_pedro", "los encuentros de la hierba de la sierra siguen en su zona (13 especies desde el reparto por tipos del 15-12)")

	# ---------------- 5. Al entrar con el mundo vivo encendido salen solas, y al volver a entrar salen otras
	Vida.activa = true
	M.cargar_mapa("sierra_san_pedro", 4, 27, "arriba")
	var primeras: int = Vida.sueltas.size()
	var sitios1: Array = []
	for s in Vida.sueltas:
		sitios1.append(Vector2i(int(s["x"]), int(s["y"])))
	M.cargar_mapa("sierra_san_pedro", 4, 27, "arriba")
	var sitios2: Array = []
	for s in Vida.sueltas:
		sitios2.append(Vector2i(int(s["x"]), int(s["y"])))
	Vida.activa = false
	ok(primeras >= 1 and primeras <= 3 and Vida.sueltas.size() >= 1 and sitios1 != sitios2, "al entrar salen solas y, al volver a entrar, salen otras en otro sitio")

	# ---------------- 6. La que persigue: te ve, «!», va a por ti y al tocarte hay combate
	await cuadros(3)
	ir(Vector2i(14, 6))
	var jab: Dictionary = una("hozon", "persigue", Vector2i(20, 6))
	for k in 20:
		Vida.avanzar(M, 0.1)
	ok(str(jab["modo"]) == "pasea", "a seis casillas, el jabalí no te ha visto")
	jab = una("hozon", "persigue", Vector2i(20, 6))
	ir(Vector2i(16, 6))
	Vida.avanzar(M, 0.1)
	ok(str(jab["modo"]) == "alerta" and lejos_de(jab) == 4, "a cuatro casillas te ve y suelta su «!»")
	await foto("mundo_vivo_7_te_ve")
	ir(Vector2i(4, 27))
	for k in 20:
		Vida.avanzar(M, 0.1)
	for k in 110:
		Vida.avanzar(M, 0.1)
	ok(str(jab["modo"]) == "pasea", "si te vas lejos, deja de perseguirte")
	jab = una("hozon", "persigue", Vector2i(20, 6))
	ir(Vector2i(16, 6))
	var se_acerca := true
	var dist_antes := lejos_de(jab)
	combates = Vida.combates_vista
	var marca := vistos.size()
	for k in 60:
		Vida.avanzar(M, 0.1)
		if Vida.combates_vista > combates:
			break
		if lejos_de(jab) > dist_antes:
			se_acerca = false
		dist_antes = lejos_de(jab)
	await cuadros(4)
	await pasar_textos()
	var c2 = el_combate()
	ok(se_acerca and Vida.combates_vista == combates + 1, "va a por ti sin alejarse nunca y, al llegar a tu lado, salta el combate")
	ok(c2 != null and str(c2.rival.get("especie", "")) == "hozon" and bool(c2.salvaje) and dicho("se te echa encima", marca), "el combate es salvaje y contra el jabalí que te ha tocado")
	res = await combatir()
	await cerrar_todo()
	ok(res != "" and Vida.sueltas.is_empty(), "tras el combate ya no está (%s)" % res)

	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
