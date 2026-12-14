extends Node
## Prueba de andar y de saltar muritos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/andar.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
##  - los dibujos del jugador cambian al andar (dos pasos por dirección) y al parar vuelve el quieto;
##  - andar seguido encadena las casillas en el mismo cuadro: ni un cuadro parado entre una y otra;
##  - personas y animales que andan tienen sus dos pasos (sacados de su dibujo o de ficheros propios), y las ovejas siguen andando;
##  - el bancal (U) y los muritos de lado (< y >) se saltan en su sentido, en arco, sin poder cortarse, y no en los demás;
##  - cada murito puesto en los mapas se salta bien y cae en una casilla que se pisa.
## Con ventana y --fotos=<carpeta> (móvil: --resolution 540x1170 --tactil=1 --ritmo=1) saca además tiras de fotogramas.

const DIRS := ["arriba", "abajo", "izquierda", "derecha"]
const CONTRA := {"arriba": "abajo", "abajo": "arriba", "izquierda": "derecha", "derecha": "izquierda"}

var P
var M
var fallos := 0
var fotos := ""

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func soltar() -> void:
	for d in DIRS:
		Input.action_release(d)

## Espera a que el mundo esté quieto y sin nada abierto.
func quieto() -> void:
	for i in 600:
		await cuadros(1)
		if not M.moviendo and not M.bloqueado and P.pila.is_empty():
			return

# ---------------------------------------------------------------- fotos (solo con ventana y --fotos)

## Recorte de la pantalla alrededor de un punto del mapa (en unidades del mapa), ampliado al doble.
func recorte(centro: Vector2, ancho_c: float = 3.0, alto_c: float = 3.0) -> Image:
	await RenderingServer.frame_post_draw
	var img: Image = get_viewport().get_texture().get_image()
	var tr: Transform2D = M.get_viewport_transform() * M.get_global_transform()
	var c: Vector2 = tr * (centro - M.camara())
	var lado: float = (tr * Vector2(M.T, 0) - tr * Vector2.ZERO).x
	var r := Rect2i(Vector2i((c - Vector2(ancho_c, alto_c) * lado / 2.0).round()), Vector2i((Vector2(ancho_c, alto_c) * lado).round()))
	r = r.intersection(Rect2i(Vector2i.ZERO, img.get_size()))
	var trozo := img.get_region(r)
	trozo.resize(trozo.get_width() * 2, trozo.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return trozo

func guardar_tira(nombre: String, imgs: Array) -> void:
	if imgs.is_empty():
		return
	var w: int = imgs[0].get_width()
	var h: int = imgs[0].get_height()
	var tira := Image.create((w + 4) * imgs.size() - 4, h, false, Image.FORMAT_RGBA8)
	tira.fill(Color("14201b"))
	for i in imgs.size():
		var im: Image = imgs[i]
		im.convert(Image.FORMAT_RGBA8)
		tira.blit_rect(im, Rect2i(0, 0, mini(w, im.get_width()), mini(h, im.get_height())), Vector2i(i * (w + 4), 0))
	tira.save_png(fotos.path_join(nombre + ".png"))
	print("FOTO ", fotos.path_join(nombre + ".png"))

func foto_entera(nombre: String) -> void:
	if fotos == "":
		return
	await cuadros(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(fotos.path_join(nombre + ".png"))
	print("FOTO ", fotos.path_join(nombre + ".png"))

func centro_jugador() -> Vector2:
	return M.pos_visual + Vector2(M.T, M.T) / 2.0 - Vector2(0, M.T * 0.15)

# ---------------------------------------------------------------- andar

## Anda n casillas seguidas hacia d con la flecha apretada, como un jugador. Devuelve lo visto cuadro a cuadro.
func andar_seguido(d: String, n: int, tira: String = "") -> Dictionary:
	var ini := Vector2i(M.jx, M.jy)
	var v: Vector2i = M.VEC[d]
	var fin := ini + v * n
	var vistos := {}
	var parados := 0      # cuadros con el jugador parado en mitad del recorrido
	var sin_avanzar := 0  # cuadros en los que el dibujo no se ha movido
	var quietos_andando := 0
	var total := 0
	var antes: Vector2 = M.pos_visual
	var imgs: Array = []
	var marca := -1
	var foto_hecha := false
	if tira != "" and fotos != "":
		Engine.time_scale = 0.1
	Input.action_press(d)
	for i in 4000:
		await cuadros(1)
		if Vector2i(M.jx, M.jy) == fin:
			Input.action_release(d)  # ya va hacia la última casilla: se suelta la flecha
		if not M.moviendo:
			if Vector2i(M.jx, M.jy) == fin:
				break
			if i > 0 and total > 0:  # antes de arrancar no cuenta: parado y mirando a otro lado, primero gira (GIRO_MS)
				parados += 1
		else:
			total += 1
			vistos[M.dibujo_jugador()] = true
			if total > 1 and not foto_hecha and M.pos_visual.distance_to(antes) < 0.0001:
				sin_avanzar += 1  # (el primer cuadro no cuenta: es el de echar a andar desde parado)
			if tira != "" and fotos != "":
				var hecho: float = (M.pos_visual - Vector2(ini) * M.T).length() / M.T
				if int(hecho * 4.0) != marca and imgs.size() < 8:
					marca = int(hecho * 4.0)
					imgs.append(await recorte(centro_jugador()))
					foto_hecha = true  # sacar la foto se come un cuadro: ese no se mide
					antes = M.pos_visual
					continue
		foto_hecha = false
		antes = M.pos_visual
	soltar()
	Engine.time_scale = 1.0
	await quieto()
	if tira != "" and fotos != "":
		imgs.append(await recorte(centro_jugador()))  # el último, ya parado
		guardar_tira(tira, imgs)
	return {"llega": Vector2i(M.jx, M.jy) == fin, "vistos": vistos.keys(), "parados": parados, "sin_avanzar": sin_avanzar, "cuadros": total}

## Un salto con su animación, apretando la flecha. Devuelve lo visto.
func saltar(d: String, tira: String = "") -> Dictionary:
	var ini := Vector2i(M.jx, M.jy)
	var r := {"altura": 0.0, "en_el_aire": 0, "menu": false, "guardado_a_medias": false, "polvo": false, "sombra_abajo": true, "dibujos": {}}
	var imgs: Array = []
	var marca := -1
	if tira != "" and fotos != "":
		Engine.time_scale = 0.1
	Input.action_press(d)
	await cuadros(1)
	Input.action_release(d)
	for i in 4000:
		if not M.moviendo:
			break
		if M._saltando:
			r["en_el_aire"] += 1
			r["altura"] = maxf(r["altura"], M.altura_salto())
			r["dibujos"][M.dibujo_jugador()] = true
			# A medias no entra nada: ni el menú, ni hablar, ni otra flecha; y lo apuntado en la partida no es una casilla a medias.
			P.pulsar("menu")
			P.pulsar("aceptar")
			if not P.pila.is_empty() or M.activo():
				r["menu"] = true
			var ap := Vector2i(int(Partida.datos["x"]), int(Partida.datos["y"]))
			if ap != ini and ap != Vector2i(M.jx, M.jy):
				r["guardado_a_medias"] = true
			if tira != "" and fotos != "" and int(M._salto_t * 5.0) != marca:
				marca = int(M._salto_t * 5.0)
				imgs.append(await recorte(M.pos_visual + Vector2(M.T, M.T) / 2.0 - Vector2(0, M.T * 0.4), 3.0, 3.4))
		await cuadros(1)
	r["polvo"] = M._polvo_t >= 0.0
	if tira != "" and fotos != "":
		imgs.append(await recorte(M.pos_visual + Vector2(M.T, M.T) / 2.0 - Vector2(0, M.T * 0.4), 3.0, 3.4))  # recién caído: polvillo
		Engine.time_scale = 0.1
		await cuadros(6)
		imgs.append(await recorte(M.pos_visual + Vector2(M.T, M.T) / 2.0 - Vector2(0, M.T * 0.4), 3.0, 3.4))
		guardar_tira(tira, imgs)
	Engine.time_scale = 1.0
	await quieto()
	return r

func distintas(a: Texture2D, b: Texture2D) -> bool:
	return a != null and b != null and a.get_image().get_data() != b.get_image().get_data()

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	fotos = str(Partida.args.get("fotos", ""))
	if DisplayServer.get_name() == "headless":
		fotos = ""
	if fotos != "":
		DirAccess.make_dir_recursive_absolute(fotos)
	Datos._noche_forzada = 0  # de día, para que las fotos se vean
	Partida.datos["corriendo"] = false
	ok(P.pila.is_empty() and M.visible and not Nube.creador, "partida cargada, en el mundo, sin perfil de creador")

	# ---- dibujos
	var faltan: Array = []
	for d in ["abajo", "arriba", "lado"]:
		for n in [1, 2]:
			var t := Arte.textura("personas/jugador_%s_paso%d" % [d, n])
			if t == null or t.get_size() != Vector2(16, 16) or not distintas(t, Arte.textura("personas/jugador_" + d)):
				faltan.append("%s_paso%d" % [d, n])
		if not distintas(Arte.textura("personas/jugador_%s_paso1" % d), Arte.textura("personas/jugador_%s_paso2" % d)):
			faltan.append(d + ": los dos pasos son iguales")
	ok(faltan.is_empty(), "el jugador tiene dos pasos propios por dirección, de 16 × 16 y distintos del quieto y entre sí %s" % str(faltan))

	# ---- andar seguido en las cuatro direcciones (los Llanos: campo abierto, sin hierba alta por medio)
	M.cargar_mapa("llanos", 19, 17, "derecha")
	await cuadros(3)
	ok(M.dibujo_jugador() == "personas/jugador_lado" and M.fase_paso() == 0, "parado: el dibujo quieto (%s)" % M.dibujo_jugador())
	var casos := [["derecha", 8, "lado", "01_andar_derecha"], ["abajo", 2, "abajo", ""], ["arriba", 8, "arriba", "04_andar_arriba"], ["abajo", 8, "abajo", "03_andar_abajo"], ["izquierda", 8, "lado", "02_andar_izquierda"]]
	for c in casos:
		var antes_n: int = M._paso_n
		var r: Dictionary = await andar_seguido(c[0], c[1], c[3])
		var base := "personas/jugador_" + str(c[2])
		var v: Array = r["vistos"]
		ok(r["llega"] and v.has(base + "_paso1") and v.has(base + "_paso2") and v.has(base) and v.size() == 3, "andando %d casillas hacia %s se ven los dos pasos y, entre uno y otro, los pies juntos %s" % [c[1], c[0], str(v)])
		ok(M._paso_n - antes_n == c[1], "cada casilla es un paso y cambia de pierna (%d pasos en %d casillas)" % [M._paso_n - antes_n, c[1]])
		ok(r["parados"] == 0 and r["sin_avanzar"] == 0, "andar seguido hacia %s no da tirones: ningún cuadro parado entre casillas ni sin avanzar (%d parados, %d sin avanzar, de %d cuadros)" % [c[0], r["parados"], r["sin_avanzar"], r["cuadros"]])
		ok(not M.moviendo and M.dibujo_jugador() == base and M.fase_paso() == 0, "al parar vuelve el dibujo quieto (%s)" % M.dibujo_jugador())
	# Dentro de una casilla: primero la pierna, luego los pies juntos; la casilla siguiente, la otra pierna.
	var orden: Array = []
	Input.action_press("derecha")
	for i in 4000:
		await cuadros(1)
		if M.moviendo and (orden.is_empty() or orden.back() != M.fase_paso()):
			orden.append(M.fase_paso())
		if M.jx >= 24:
			break
	soltar()
	await quieto()
	var alterna := orden.size() >= 8
	for i in range(0, orden.size() - 3, 4):
		if orden[i + 1] != 0 or orden[i + 3] != 0 or orden[i] == orden[i + 2] or orden[i] == 0 or orden[i + 2] == 0:
			alterna = false
	ok(alterna, "las piernas alternan: paso, pies juntos, el otro paso, pies juntos... %s" % str(orden))
	# Al trote va igual, más deprisa.
	Partida.datos["corriendo"] = true
	if Partida.factor_paso() > 1.0:
		var rt: Dictionary = await andar_seguido("izquierda", 4)
		ok(rt["llega"] and rt["vistos"].size() == 3 and rt["parados"] == 0, "al trote (x%.1f) también alternan los pasos y no hay tirones %s" % [Partida.factor_paso(), str(rt["vistos"])])
	else:
		print("NOTA   esta partida no tiene zapatillas: el trote no se prueba")
	Partida.datos["corriendo"] = false

	# ---- personas y animales que andan
	var gen: Array = []
	for s in ["personas/guarda", "personas/pastor", "personas/perro", "personas/vaquero", "personas/furtivo"]:
		var q := Arte.textura(s)
		if not (distintas(Arte.paso(s, 1), q) and distintas(Arte.paso(s, 2), q) and distintas(Arte.paso(s, 1), Arte.paso(s, 2)) and Arte.paso(s, 1).get_size() == q.get_size()):
			gen.append(s)
	ok(gen.is_empty(), "a quien no tiene pasos dibujados se le sacan del dibujo quieto: dos pasos distintos, del mismo tamaño %s" % str(gen))
	ok(Arte.textura("personas/oveja_paso1") != null and Arte.textura("personas/oveja_paso2") != null and Arte.textura("personas/oveja_pie") != null and is_same(Arte.paso("personas/oveja", 1), Arte.textura("personas/oveja_paso1")), "la oveja tiene sus pasos propios (patas alternando) y su dibujo de pie; mandan sobre los sacados")
	# Una persona que se acerca andando (la pastora de la dehesa): alterna sus pasos casilla a casilla.
	M.cargar_mapa("dehesa_norte", 13, 4, "abajo")
	await cuadros(2)
	var pastora = M.objeto_en(8, 5)
	var n0: int = M._anda_n
	var pasos_vistos := {}
	var imgs: Array = []
	if fotos != "":
		Engine.time_scale = 0.1
	var hecho := [false]
	var anda := func():
		await M._andar_cosa(pastora, Vector2i(12, 5))
		hecho[0] = true
	anda.call()
	var marca := -1
	for i in 6000:
		if hecho[0]:
			break
		if M._anda_cosa != null:
			pasos_vistos[M._fase(1.0 - M._anda_f, M._anda_n)] = true
			if fotos != "" and int((M._anda_n - n0 - 1 + M._anda_f) * 4.0) != marca and imgs.size() < 9:
				marca = int((M._anda_n - n0 - 1 + M._anda_f) * 4.0)
				imgs.append(await recorte(M._anda_pos + Vector2(M.T, M.T) / 2.0))
		await cuadros(1)
	Engine.time_scale = 1.0
	guardar_tira("05_persona_se_acerca", imgs)
	ok(pastora != null and int(pastora["x"]) == 12 and int(pastora["y"]) == 5 and M._anda_n - n0 == 4 and M._anda_cosa == null, "una persona que anda (la pastora, de 8,5 a 12,5) da un paso por casilla y llega (%d pasos; fases vistas %s)" % [M._anda_n - n0, str(pasos_vistos.keys())])
	M._recolocar_cosas()
	ok(int(pastora["x"]) == 8 and int(pastora["y"]) == 5, "y vuelve a su puesto al recolocar el mapa")
	# Una oveja que sigue (sierra de San Pedro): va una casilla por detrás, andando con el jugador.
	var guardadas: Dictionary = Partida.datos["banderas"].duplicate(true)
	M.cargar_mapa("sierra_san_pedro", 28, 11, "izquierda")
	Partida.poner_bandera("ovejas_buscadas")
	var oveja = null
	for o in M.mapa.get("objetos", []):
		if str(o.get("sigue", "")) == "si" and oveja == null:
			oveja = o
	ok(oveja != null and str(oveja.get("sprite", "")) == "personas/oveja", "en la sierra hay ovejas que siguen")
	if oveja != null:
		Partida.poner_bandera(str(oveja.get("bandera", "")))
		ok(M._seguidores().size() == 1, "recogida una oveja, va detrás del jugador")
		var ro: Dictionary = await andar_seguido("izquierda", 2)
		if fotos != "":
			var io: Array = []
			Engine.time_scale = 0.1
			Input.action_press("izquierda")
			var m2 := -1
			var x_ini: float = M.pos_visual.x
			for i in 4000:
				await cuadros(1)
				var av: float = (x_ini - M.pos_visual.x) / M.T
				if int(av * 4.0) != m2 and io.size() < 8:
					m2 = int(av * 4.0)
					io.append(await recorte(centro_jugador() + Vector2(M.T * 0.5, 0), 3.4, 2.6))
				if av >= 1.99:
					break
			soltar()
			Engine.time_scale = 1.0
			await quieto()
			io.append(await recorte(centro_jugador() + Vector2(M.T * 0.5, 0), 3.4, 2.6))
			guardar_tira("06_oveja_sigue", io)
			await andar_seguido("derecha", 2)
			await foto_entera("06b_oveja_sigue_pantalla")
		ok(ro["llega"] and M._estela.size() >= 2 and M._seguidores().size() == 1, "andando con la oveja detrás no hay fallos y la estela la lleva")
	Partida.datos["banderas"] = guardadas

	# ---- saltos: letras
	var c: Dictionary = Datos.casillas
	ok(c.has("<") and c.has(">") and c["<"].get("solido", false) and c[">"].get("solido", false) and str(c["<"].get("salto", "")) == "izquierda" and str(c[">"].get("salto", "")) == "derecha" and Arte.textura("casillas/murito_izquierda") != null and Arte.textura("casillas/murito_derecha") != null, "letras nuevas: < y > son muritos de lado, sólidos, con su dibujo")
	var hacia_arriba: Array = []
	for l in c:
		if c[l] is Dictionary and str(c[l].get("salto", "")) == "arriba":
			hacia_arriba.append(l)
	ok(hacia_arriba.is_empty(), "ninguna letra se salta hacia arriba %s" % str(hacia_arriba))

	# ---- el bancal: saltito en arco de 10,17 a 10,19 en la dehesa; desde abajo, muro
	M.cargar_mapa("dehesa_norte", 10, 17, "abajo")
	await cuadros(2)
	M.sin_encuentros = 99
	var s: Dictionary = await saltar("abajo", "07_salto_bancal")
	ok(M.jx == 10 and M.jy == 19 and s["en_el_aire"] >= 3, "el bancal se salta hacia abajo con su animación: de 10,17 a 10,19 (%d cuadros en el aire)" % s["en_el_aire"])
	ok(s["altura"] > M.T * 0.4 and s["altura"] <= M.T * 0.5 + 0.01, "el salto es un arco que sube media casilla (%.1f de %d)" % [s["altura"], M.T])
	ok(not s["menu"] and not s["guardado_a_medias"], "en el aire no entra el menú ni se habla, y la partida no apunta una casilla a medias")
	ok(s["polvo"], "al caer hay polvillo")
	ok(Vector2i(int(Partida.datos["x"]), int(Partida.datos["y"])) == Vector2i(10, 19) and not M._saltando and not M.moviendo, "y la partida apunta la casilla de caída")
	ok(not M.mover("arriba") and M.jx == 10 and M.jy == 19 and M.destino_paso(10, 19, "arriba").x < 0, "el bancal no se sube: desde abajo es un muro")
	await quieto()

	# ---- cada murito de los mapas: se salta en su sentido y no en los demás
	var mapas: Array = []
	var dd := DirAccess.open("res://datos/mapas")
	for f in dd.get_files():
		if f.ends_with(".json"):
			mapas.append(f.get_basename())
	mapas.sort()
	var de_lado := 0
	var bancales := 0
	var mal: Array = []
	var sitios: Array = []
	for id in mapas:
		M.cargar_mapa(id, 0, 0, "abajo")
		for y in M.alto:
			for x in M.ancho:
				var d: String = M.salto_de(x, y)
				if d == "":
					continue
				var v: Vector2i = M.VEC[d]
				var o := Vector2i(x, y) - v
				var t := Vector2i(x, y) + v
				var aqui := "%s %d,%d (%s)" % [id, x, y, M.letra(x, y)]
				if d == "abajo":
					bancales += 1
				else:
					de_lado += 1
					sitios.append(aqui)
				if M.transitable(x, y):
					mal.append(aqui + " se pisa")
				for otra in DIRS:
					# Desde los otros tres lados no se cruza ni se entra.
					if otra != d and M.transitable(x - M.VEC[otra].x, y - M.VEC[otra].y) and M.destino_paso(x - M.VEC[otra].x, y - M.VEC[otra].y, otra).x >= 0:
						mal.append(aqui + " se cruza hacia " + otra)
				if d != "abajo" and not (M.transitable(o.x, o.y) and M.transitable(t.x, t.y)):
					mal.append(aqui + " no tiene casilla libre a los dos lados")
				if not M.transitable(o.x, o.y) or not M.transitable(t.x, t.y):
					continue  # un bancal sin paso por esta columna (un árbol encima o debajo): ahí es solo muro
				if M.destino_paso(o.x, o.y, d) != t:
					mal.append(aqui + " no se salta hacia " + d)
				if d != "abajo" or id == "alcantara":
					# Los nuevos, saltándolos de verdad.
					M.cargar_mapa(id, o.x, o.y, d)
					M.sin_encuentros = 99
					var movido: bool = await M.paso(d)
					await quieto()
					if not movido or Vector2i(M.jx, M.jy) != t or M.mapa_id != id:
						mal.append(aqui + " saltando no se cae en %d,%d" % [t.x, t.y])
					elif M.mover(CONTRA[d]):
						mal.append(aqui + " se vuelve a cruzar al revés")
					await quieto()
					M.cargar_mapa(id, 0, 0, "abajo")
	ok(mal.is_empty() and de_lado >= 6 and bancales > 30, "los %d muritos de lado y los %d bancales de los mapas se saltan en su sentido y por los demás lados son muro %s" % [de_lado, bancales, str(mal)])
	print("MURITOS ", ", ".join(sitios))

	# ---- un murito de lado con su animación: sierra, de 6,15 a 8,15 hacia la derecha
	M.cargar_mapa("sierra_san_pedro", 6, 15, "derecha")
	await cuadros(2)
	M.sin_encuentros = 99
	var sl: Dictionary = await saltar("derecha", "08_salto_murito_derecha")
	ok(M.jx == 8 and M.jy == 15 and sl["en_el_aire"] >= 3 and sl["altura"] > M.T * 0.4 and sl["polvo"] and not sl["menu"] and not sl["guardado_a_medias"], "el murito > se salta hacia la derecha en arco, de 6,15 a 8,15, sin poder cortarlo y con polvillo (altura %.1f)" % sl["altura"])
	ok(not M.mover("izquierda") and M.jx == 8 and M.destino_paso(8, 15, "izquierda").x < 0, "desde el otro lado es un muro")
	await quieto()
	M.cargar_mapa("sierra_san_pedro", 6, 26, "izquierda")
	await cuadros(2)
	M.sin_encuentros = 99
	var sz: Dictionary = await saltar("izquierda", "09_salto_murito_izquierda")
	ok(M.jx == 4 and M.jy == 26 and sz["en_el_aire"] >= 3 and sz["polvo"], "el murito < se salta hacia la izquierda, de 6,26 a 4,26 en la sierra")
	ok(not M.mover("derecha") and M.jx == 4, "y desde la izquierda es un muro")
	await quieto()
	# Saltar con la flecha apretada sigue andando al caer, sin quedarse a medias.
	M.cargar_mapa("alcantara", 14, 12, "abajo")
	await cuadros(2)
	var ra: Dictionary = await andar_seguido("abajo", 4)
	ok(ra["parados"] == 0 and Vector2i(M.jx, M.jy) == Vector2i(14, 16) and not M._saltando and not M.moviendo and M.pos_visual == Vector2(14, 16) * M.T, "con la flecha apretada: anda, salta el bancal nuevo de Alcántara (14,13 → 14,15) y sigue andando hasta 14,16 (%s)" % str(Vector2i(M.jx, M.jy)))

	# ---- fotos de cada sitio
	if fotos != "":
		for sitio in [["dehesa_norte", 7, 7, "derecha", "10_dehesa_muritos"], ["sierra_san_pedro", 6, 26, "izquierda", "11_sierra_murito_vuelta"], ["sierra_san_pedro", 6, 16, "derecha", "12_sierra_murito_granito"], ["alcantara", 14, 13, "abajo", "13_alcantara_bancal"]]:
			M.cargar_mapa(sitio[0], sitio[1], sitio[2], sitio[3])
			M.rotulo_t = 0.0
			await foto_entera(sitio[4])
	soltar()
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
