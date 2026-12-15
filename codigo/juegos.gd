extends Node
## Juegos de moverse DENTRO del mapa, con la cruceta y el muñeco de siempre (15-12-2026, D-POKEHISPANIA-CANADA-MONTANERA).
## No son los minijuegos a pantalla completa. Dos:
##  · CRUZAR LA CAÑADA (mapa «canada_real», al este de la Sierra de San Pedro): seis filas de ovejas que pasan sin
##    parar, cada fila en su sentido y a su ritmo. Si una te toca: balido, fundido corto y vuelta al hueco de la valla
##    de abajo. Al llegar arriba, el pastor da su premio (una sola vez; se puede repetir sin premio).
##  · LA MONTANERA (mapa «montanera», al este de la Dehesa del norte): 30 segundos para coger bellotas entre las encinas.
##    Los jabalíes van y vienen en línea recta; el que te ve en su línea, a cuatro casillas o menos, suelta un «!» y
##    embiste. Si te topa pierdes la mitad de las bellotas y te quedas un instante aturdido.
## Todo se ajusta en datos/juegos_mapa.json. En las pruebas está parado: le dan cuerda con Juegos.avanzar(M, delta).
## Lo llama codigo/mundo.gd: al_cargar, al_pisar, pintar, pintar_encima, pintar_hud y los guiones «canada» y «montanera».

const T := 48

var activa := true
var cfg := {}
var _mapa_visto := ""
var _ocupado := false        ## hay un fundido o un texto del juego en marcha

# --- la cañada
var ovejas: Array = []       ## cada una: {"y": fila, "x": columna con decimales, "sentido": 1 o -1, "vel": casillas por segundo}
var intentos := 0            ## veces que una oveja te ha devuelto a la valla desde la última vez que llegaste arriba
var toques := 0              ## toques de oveja en total (lo miran las pruebas)
var cruces := 0              ## veces que se ha llegado arriba (lo miran las pruebas)
var _abajo := false          ## se viene de la parte de abajo (hay un cruce en marcha)
var _reloj := 0.0

# --- la montanera
var en_juego := false
var queda := 0.0             ## segundos que quedan
var bellotas := 0            ## bellotas que se llevan
var suelo: Array = []        ## casillas (Vector2i) con una bellota por coger
var jabalies: Array = []     ## cada uno: {"eje": "x" o "y", "fijo": la otra coordenada, "p": por dónde va, "de", "a", "sentido", "modo", "t"}
var topes := 0               ## veces que un jabalí te ha topado (lo miran las pruebas)
var partidas := 0            ## montaneras terminadas (lo miran las pruebas)
var _aturdido := 0.0
var _inmune := 0.0

func _ready() -> void:
	var d = Datos.leer_json("juegos_mapa.json")
	cfg = d if d is Dictionary else {}
	activa = not Partida.args.has("prueba")

func _mundo():
	var P = get_tree().current_scene
	return P.get("mundo") if P != null else null

func canada() -> Dictionary:
	return cfg.get("canada", {})

func montanera() -> Dictionary:
	return cfg.get("montanera", {})

func en_canada(M) -> bool:
	return str(M.mapa_id) == str(canada().get("mapa", "-"))

func en_montanera(M) -> bool:
	return str(M.mapa_id) == str(montanera().get("mapa", "-"))

func _casilla(s: String) -> Vector2i:
	var t := s.split(" ")[0].split(",")
	return Vector2i(int(t[0]), int(t[1])) if t.size() == 2 else Vector2i.ZERO

# ---------------------------------------------------------------- al cargar un mapa

## «y» es la fila en la que va a aparecer el jugador (mundo aún no lo ha colocado cuando llama).
func al_cargar(M, y: int = -1) -> void:
	_mapa_visto = str(M.mapa_id)
	_ocupado = false
	ovejas.clear()
	_parar_montanera(M)
	if en_canada(M):
		var c := canada()
		for f in c.get("filas", []):
			for x in f.get("ovejas", []):
				ovejas.append({"y": int(f["y"]), "x": float(x), "sentido": int(f.get("sentido", 1)), "vel": float(f.get("vel", 2.0))})
		intentos = 0
		_abajo = (y if y >= 0 else int(M.jy)) >= int(c.get("abajo_y", 11))  # quien aparece abajo ya tiene un cruce por delante

func _parar_montanera(M) -> void:
	if en_juego and _aturdido > 0.0 and M != null:
		M.bloqueado = false
	en_juego = false
	queda = 0.0
	suelo.clear()
	jabalies.clear()
	_aturdido = 0.0
	_inmune = 0.0

# ---------------------------------------------------------------- el reloj

func _process(delta: float) -> void:
	var M = _mundo()
	if M == null or not M.visible or not activa or Vida.pausada:
		return
	if not (en_canada(M) or en_juego):
		return
	if M.principal == null or not M.principal.pila.is_empty():
		return  # con un texto o un menú abierto, el reloj no corre
	avanzar(M, delta)
	M.queue_redraw()

## Hace correr el reloj de los juegos (las pruebas lo llaman a mano).
func avanzar(M, delta: float) -> void:
	if _mapa_visto != str(M.mapa_id):
		al_cargar(M)
	_reloj += delta
	if en_canada(M):
		_avanzar_canada(M, delta)
	elif en_juego:
		_avanzar_montanera(M, delta)

# ---------------------------------------------------------------- la cañada

func _avanzar_canada(M, delta: float) -> void:
	var c := canada()
	var ancho := float(M.ancho)
	for o in ovejas:
		o["x"] = float(o["x"]) + float(o["vel"]) * float(o["sentido"]) * delta
		if float(o["x"]) > ancho:
			o["x"] = float(o["x"]) - (ancho + 1.0)  # sale por un lado y vuelve por el otro
		elif float(o["x"]) < -1.0:
			o["x"] = float(o["x"]) + (ancho + 1.0)
	if _ocupado or M.bloqueado:
		return
	if oveja_que_toca(M) != null:
		_tocado(M)

## La oveja que está tocando al jugador ahora mismo, o null.
func oveja_que_toca(M) -> Variant:
	var cerca := float(canada().get("toca_a", 0.7))
	for o in ovejas:
		if int(o["y"]) == int(M.jy) and absf(float(o["x"]) - float(M.jx)) < cerca:
			return o
	return null

func _tocado(M) -> void:
	_ocupado = true
	toques += 1
	intentos += 1
	print("CANADA tocado, intentos ", intentos)
	M.bloqueado = true
	Sonido.efecto("balido")
	for k in 40:  # que acabe el paso que estaba dando
		if not M.moviendo:
			break
		await get_tree().process_frame
	if not en_canada(M):
		M.bloqueado = false
		_ocupado = false
		return
	await M.funde(1.0, 0.16)
	var ini := str(canada().get("inicio", "6,12 arriba"))
	var a := _casilla(ini)
	M.jx = a.x
	M.jy = a.y
	M.dir = ini.split(" ")[1] if ini.split(" ").size() > 1 else "arriba"
	M.pos_visual = Vector2(a.x, a.y) * T
	M.moviendo = false
	M._estela.clear()  # quien venga detrás (la alimaña que te sigue) reaparece al dar un paso
	_abajo = true
	M.queue_redraw()
	await M.funde(0.0, 0.16)
	M.bloqueado = false
	_ocupado = false

## Mundo lo llama al acabar cada paso. Devuelve true si ha pasado algo (un texto del pastor).
func al_pisar(M) -> bool:
	if en_canada(M):
		return await _pisar_canada(M)
	if en_juego and en_montanera(M):
		_coger(M)
	return false

func _pisar_canada(M) -> bool:
	var c := canada()
	if int(M.jy) >= int(c.get("abajo_y", 11)):
		_abajo = true
		return false
	if int(M.jy) > int(c.get("meta_y", 4)) or not _abajo or _ocupado:
		return false
	# Ha llegado arriba viniendo de abajo.
	_abajo = false
	_ocupado = true
	cruces += 1
	var P = M.principal
	var b := str(c.get("bandera", "canada_cruzada"))
	var fallos := intentos
	intentos = 0
	print("CANADA cruzada, con ", fallos, " toques")
	if not Partida.bandera(b):
		var texto: Array = (c.get("texto_premio", ["Pastor: ¡Has cruzado!"]) as Array).duplicate()
		await P.decir(texto)
		var dicho: Array = []
		var perras := int(c.get("premio_perras", 0))
		if perras > 0:
			Partida.sumar("perras", perras)
			Sonido.efecto("perras")
			dicho.append("Recibes %d perras." % perras)
		var obj := str(c.get("premio_objeto", ""))
		var n := int(c.get("premio_cuantos", 1))
		if obj != "" and n > 0:
			Partida.sumar(obj, n)
			dicho.append("Recibes %s." % Misiones._texto_recompensa({"recompensa": [{"objeto": obj, "cuantos": n}]}))
		Partida.poner_bandera(b)
		print("CANADA premio")
		if not dicho.is_empty():
			await P.decir(dicho)
		Partida.guardar_solo()
	elif fallos == 0:
		await P.decir(c.get("texto_limpio", ["Pastor: ¡Ni un roce!"]))
	else:
		await P.decir(c.get("texto_otra", ["Pastor: Otra vez arriba."]))
	_ocupado = false
	return true

## Hablar con el pastor de arriba.
func guion_canada(M, o: Dictionary) -> void:
	var c := canada()
	if Partida.bandera(str(c.get("bandera", "canada_cruzada"))):
		await M.principal.decir(o.get("texto_despues", ["Pastor: Cruza las veces que quieras."]))
	else:
		await M.principal.decir(o.get("texto", ["Pastor: ¡Cruza sin que te toque ninguna!"]))

# ---------------------------------------------------------------- la montanera

## Hablar con quien lleva la montanera: explica y pregunta si se empieza.
func guion_montanera(M, o: Dictionary) -> void:
	var P = M.principal
	var m := montanera()
	if en_juego:
		await P.decir(["%s: ¡No te pares, que corre el reloj!" % str(m.get("quien", "Porquero"))])
		return
	if Partida.bandera(str(m.get("bandera", "montanera_pasada"))):
		await P.decir(o.get("texto_despues", ["..."]))
	else:
		await P.decir(o.get("texto", ["..."]))
	var que: int = await P.elegir("¿Empiezas la montanera?", ["Sí, ¡a por bellotas!", "Ahora no"], true, 0)
	if que != 0:
		return
	empezar(M)

## Empieza la partida: reparte las bellotas y suelta los jabalíes.
func empezar(M) -> void:
	var m := montanera()
	_parar_montanera(M)
	en_juego = true
	queda = float(m.get("segundos", 30))
	bellotas = 0
	var j := Vector2i(int(M.jx), int(M.jy))
	for b in m.get("bellotas", []):
		var c := Vector2i(int(b[0]), int(b[1]))
		if c != j and M.transitable(c.x, c.y):
			suelo.append(c)
	for d in m.get("jabalies", []):
		jabalies.append({"eje": str(d.get("eje", "x")), "fijo": int(d["fijo"]), "p": float(d.get("sale", d["de"])), "de": int(d["de"]), "a": int(d["a"]),
			"sentido": int(d.get("sentido", 1)), "modo": "pasea", "t": 0.0})
	print("MONTANERA empieza: ", suelo.size(), " bellotas, ", jabalies.size(), " jabalíes")
	M.queue_redraw()

func casilla_de(jab: Dictionary) -> Vector2i:
	var p := int(round(float(jab["p"])))
	return Vector2i(p, int(jab["fijo"])) if str(jab["eje"]) == "x" else Vector2i(int(jab["fijo"]), p)

## ¿Ve ese jabalí al jugador? En su línea, por delante, a «ve_a» casillas o menos y sin una encina en medio.
func lo_ve(M, jab: Dictionary) -> bool:
	var m := montanera()
	var eje_x := str(jab["eje"]) == "x"
	var mio := int(M.jx) if eje_x else int(M.jy)
	var otro := int(M.jy) if eje_x else int(M.jx)
	if otro != int(jab["fijo"]):
		return false
	var d := float(mio) - float(jab["p"])
	if d * float(jab["sentido"]) <= 0.0 or absf(d) > float(m.get("ve_a", 4)) + 0.01:
		return false
	var desde := int(round(float(jab["p"])))
	var k := desde + int(jab["sentido"])
	while k != mio:
		var c := Vector2i(k, otro) if eje_x else Vector2i(otro, k)
		if not M.transitable(c.x, c.y):
			return false
		k += int(jab["sentido"])
	return true

func _avanzar_montanera(M, delta: float) -> void:
	var m := montanera()
	if _aturdido > 0.0:
		_aturdido -= delta
		if _aturdido <= 0.0:
			M.bloqueado = false
	if _inmune > 0.0:
		_inmune -= delta
	for jab in jabalies:
		var modo := str(jab["modo"])
		if modo == "aviso":
			jab["t"] = float(jab["t"]) - delta
			if float(jab["t"]) <= 0.0:
				jab["modo"] = "embiste"
			continue
		var vel := float(m.get("embiste", 5.5)) if modo == "embiste" else float(m.get("paso", 2.0))
		jab["p"] = float(jab["p"]) + vel * float(jab["sentido"]) * delta
		if float(jab["p"]) >= float(jab["a"]):
			jab["p"] = float(jab["a"])
			jab["sentido"] = -1
			jab["modo"] = "pasea"
		elif float(jab["p"]) <= float(jab["de"]):
			jab["p"] = float(jab["de"])
			jab["sentido"] = 1
			jab["modo"] = "pasea"
		if str(jab["modo"]) == "pasea" and _aturdido <= 0.0 and _inmune <= 0.0 and lo_ve(M, jab):
			jab["modo"] = "aviso"
			jab["t"] = float(m.get("aviso_s", 0.35))
			Sonido.efecto("alerta")
			print("MONTANERA te ve")
	if _aturdido <= 0.0 and _inmune <= 0.0 and not _ocupado:
		for jab in jabalies:
			if _toca(M, jab):
				_tope(M, jab)
				break
	_coger(M)
	queda -= delta
	if queda <= 0.0 and not _ocupado:
		queda = 0.0
		_final(M)

func _toca(M, jab: Dictionary) -> bool:
	var eje_x := str(jab["eje"]) == "x"
	var mio := float(M.jx) if eje_x else float(M.jy)
	var otro := int(M.jy) if eje_x else int(M.jx)
	return otro == int(jab["fijo"]) and absf(mio - float(jab["p"])) < float(montanera().get("toca_a", 0.7))

func _tope(M, jab: Dictionary) -> void:
	var m := montanera()
	topes += 1
	var pierde := int(ceil(bellotas / 2.0))
	bellotas -= pierde
	print("MONTANERA tope: pierde ", pierde, ", quedan ", bellotas)
	Sonido.efecto("choque")
	Sonido.grito("hozon")
	jab["modo"] = "pasea"
	jab["sentido"] = -int(jab["sentido"])
	_aturdido = float(m.get("aturdido_s", 0.7))
	_inmune = _aturdido + float(m.get("inmune_s", 1.0))
	M.bloqueado = true
	M.queue_redraw()

func _coger(M) -> void:
	var j := Vector2i(int(M.jx), int(M.jy))
	if suelo.has(j):
		suelo.erase(j)
		bellotas += 1
		Sonido.efecto("clic")
		M.queue_redraw()

func _final(M) -> void:
	_ocupado = true
	var m := montanera()
	var n := bellotas
	if _aturdido > 0.0:
		M.bloqueado = false
	en_juego = false
	suelo.clear()
	jabalies.clear()
	_aturdido = 0.0
	_inmune = 0.0
	partidas += 1
	print("MONTANERA fin: ", n, " bellotas")
	M.bloqueado = true
	for k in 40:
		if not M.moviendo:
			break
		await get_tree().process_frame
	M.bloqueado = false
	M.queue_redraw()
	var P = M.principal
	var quien := str(m.get("quien", "Porquero"))
	var umbral := int(m.get("umbral", 8))
	var b := str(m.get("bandera", "montanera_pasada"))
	var mejor := int(Partida.datos.get("montanera_mejor", 0))
	var marca := n > mejor
	if marca:
		Partida.datos["montanera_mejor"] = n
	var dicho: Array = ["¡Tiempo! Has cogido %d %s." % [n, "bellota" if n == 1 else "bellotas"]]
	if n < umbral:
		dicho.append("%s: Con menos de %d no se ceba ni un lechón. Habla conmigo y lo intentas otra vez." % [quien, umbral])
		await P.decir(dicho)
	elif not Partida.bandera(b):
		dicho.append("%s: ¡%d! Eso ya es una montanera como Dios manda. Prueba pasada." % [quien, n])
		await P.decir(dicho)
		var premio: Array = []
		var perras := int(m.get("premio_perras", 0))
		if perras > 0:
			Partida.sumar("perras", perras)
			Sonido.efecto("perras")
			premio.append("Recibes %d perras." % perras)
		Partida.poner_bandera(b)
		print("MONTANERA premio")
		if not premio.is_empty():
			await P.decir(premio)
	else:
		dicho.append("%s: %s" % [quien, "¡Tu mejor montanera!" if marca else "Bien cogidas. Tu mejor marca son %d." % mejor])
		await P.decir(dicho)
	# El premio gordo, una sola vez: llegar a la marca «oro».
	var oro := int(m.get("oro", 0))
	var bo := str(m.get("bandera_oro", "montanera_oro"))
	var obj := str(m.get("premio_oro", ""))
	if oro > 0 and n >= oro and obj != "" and not Partida.bandera(bo):
		Partida.sumar(obj, int(m.get("premio_oro_cuantos", 1)))
		Partida.poner_bandera(bo)
		print("MONTANERA oro")
		await P.decir(["%s: ¡%d o más! Esto no lo veía yo desde chico. Toma, te lo has ganado." % [quien, oro],
			"Recibes %s." % Misiones._texto_recompensa({"recompensa": [{"objeto": obj, "cuantos": int(m.get("premio_oro_cuantos", 1))}]})])
	Partida.guardar_solo()
	_ocupado = false

# ---------------------------------------------------------------- pintar

func _en_pantalla(M, rc: Rect2) -> bool:
	return rc.intersects(Rect2(Vector2.ZERO, M.pantalla))

## Después de las cosas del mapa: las ovejas de la cañada, las bellotas y los jabalíes.
func pintar(M, cam: Vector2) -> void:
	if _mapa_visto != str(M.mapa_id):
		return
	for o in ovejas:
		var n := 1 + (int(floor(float(o["x"]) * 2.0)) & 1)
		var tex: Texture2D = Arte.paso("personas/oveja", n)
		if tex == null:
			continue
		var rc := Rect2(Vector2(float(o["x"]), float(o["y"])) * T - cam, Vector2(T, T))
		if not _en_pantalla(M, rc):
			continue
		if int(o["sentido"]) > 0:  # el dibujo mira a la izquierda
			M.draw_set_transform(Vector2(rc.position.x * 2.0 + rc.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		M.draw_texture_rect(tex, rc, false)
		M.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if not en_juego:
		return
	var tb: Texture2D = Arte.textura("iconos/bellota")
	if tb != null:
		for c in suelo:
			var bote := sin(_reloj * 5.0 + float(c.x + c.y)) * T / 24.0
			var rb := Rect2(Vector2(c.x, c.y) * T - cam + Vector2(T * 0.2, T * 0.2 + bote), Vector2(T * 0.6, T * 0.6))
			if _en_pantalla(M, rb):
				M.draw_texture_rect(tb, rb, false)
	var tj: Texture2D = Arte.textura("alimanas/hozon")
	if tj == null:
		return
	for jab in jabalies:
		var eje_x := str(jab["eje"]) == "x"
		var p := Vector2(float(jab["p"]), float(jab["fijo"])) if eje_x else Vector2(float(jab["fijo"]), float(jab["p"]))
		var rj := Rect2(p * T - cam, Vector2(T, T))
		if str(jab["modo"]) != "aviso" and (int(floor(float(jab["p"]) * 3.0)) & 1) == 1:
			rj.position.y -= T / 16.0
		if not _en_pantalla(M, rj):
			continue
		if int(jab["sentido"]) > 0 and eje_x:
			M.draw_set_transform(Vector2(rj.position.x * 2.0 + rj.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))
		M.draw_texture_rect(tj, rj, false)
		M.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Por encima de las copas: el «!» del jabalí que te ha visto y las estrellas del aturdimiento.
func pintar_encima(M, cam: Vector2) -> void:
	if not en_juego or _mapa_visto != str(M.mapa_id):
		return
	for jab in jabalies:
		if str(jab["modo"]) != "aviso" and str(jab["modo"]) != "embiste":
			continue
		var eje_x := str(jab["eje"]) == "x"
		var p := (Vector2(float(jab["p"]), float(jab["fijo"])) if eje_x else Vector2(float(jab["fijo"]), float(jab["p"]))) * T - cam
		var ca := p + Vector2(T / 2.0, -T * 0.3)
		M.draw_rect(Rect2(ca - Vector2(T * 0.24, T * 0.34), Vector2(T * 0.48, T * 0.68)), M.UI.TINTA)
		M.draw_rect(Rect2(ca - Vector2(T * 0.18, T * 0.28), Vector2(T * 0.36, T * 0.56)), M.UI.PAPEL)
		M.draw_rect(Rect2(ca + Vector2(-T * 0.05, -T * 0.21), Vector2(T * 0.1, T * 0.26)), M.UI.ROJO)
		M.draw_rect(Rect2(ca + Vector2(-T * 0.05, T * 0.11), Vector2(T * 0.1, T * 0.1)), M.UI.ROJO)
	if _aturdido > 0.0:
		var centro: Vector2 = M.pos_visual - cam + Vector2(T / 2.0, -T * 0.1)
		for k in 3:
			var ang := _reloj * 9.0 + float(k) * TAU / 3.0
			var e := centro + Vector2(cos(ang) * T * 0.36, sin(ang) * T * 0.12)
			M.draw_rect(Rect2(e - Vector2(4, 4), Vector2(8, 8)), M.UI.TINTA)
			M.draw_rect(Rect2(e - Vector2(2, 2), Vector2(4, 4)), Color("f2c230"))

## Los letreros de arriba, con el tema crema (ya con la escala de los rótulos puesta): «Intentos: N» en la cañada;
## el reloj y «Bellotas: N» en la montanera. Van pegados a la derecha: a la izquierda está el rótulo del sitio.
func pintar_hud(M) -> void:
	if _mapa_visto != str(M.mapa_id):
		return
	var UI = M.UI
	var ancho: float = M.pantalla.x * M.scale.x
	var x := ancho - 16.0
	if en_canada(M):
		x = _letrero(M, x, "Intentos: %d" % intentos)
		var fijo: bool = M.principal != null and M.principal.panel != null and M.principal.panel.visible
		if not (fijo or M.rotulo_t > 0.0):  # sin el rótulo del sitio puesto, el nombre de la cañada
			_letrero(M, -1.0, str(canada().get("nombre", "Cañada real")))
	elif en_juego:
		x = _letrero(M, x, "Bellotas: %d" % bellotas)
		var s := int(ceil(maxf(queda, 0.0)))
		_letrero(M, x, "%d:%02d" % [s / 60, s % 60], queda <= 5.0)

## Una tarjeta con un texto; «derecha» es su borde derecho (o -1 para pegarla a la izquierda). Devuelve dónde va la siguiente.
func _letrero(M, derecha: float, s: String, rojo: bool = false) -> float:
	var UI = M.UI
	var tam := 34
	var w: float = UI.ancho_t(s, tam, 900) + 48.0
	var x0 := 16.0 if derecha < 0.0 else derecha - w
	UI.caja(M, Rect2(x0, 16, w, 72), UI.TARJETA, 18.0, 5.0, 4.5)
	UI.texto_t(M, Vector2(x0 + 24.0, 28), s, tam, UI.ROJO if rojo else UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	return x0 - 14.0
