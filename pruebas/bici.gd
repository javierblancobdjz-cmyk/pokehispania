extends Node
## Prueba de la BICI (15-12, solo beta; D-POKEHISPANIA-DENSIDAD-Y-BICI): la regala un mozo en las Vegas; se monta y
## se baja con el botón del calzado; va más deprisa que las zapatillas; no rueda por la hierba alta, las cuevas ni
## dentro de las casas (se baja sola); dibujos propios con ruedas que giran y timbre al montar.
## Uso: godot --headless --path . -- --prueba=res://pruebas/bici.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	Nube.creador = false
	var objetos0: Dictionary = Partida.datos["objetos"].duplicate(true)
	Partida.datos["objetos"].erase("bici")
	Partida.datos["objetos"].erase("zapatillas")
	Partida.datos["banderas"].erase("bici_regalada")
	Partida.datos["en_bici"] = false
	Partida.datos["corriendo"] = false
	await en("vegas", 10, 7, "arriba")
	var pila0: int = P.pila.size()

	# ---------------- 1. Los dibujos, el icono, el objeto y el timbre
	var faltan: Array = []
	for d in ["lado", "abajo", "arriba"]:
		for n in [1, 2]:
			var t: Texture2D = Arte.textura("personas/jugador_bici_%s_paso%d" % [d, n])
			if t == null or t.get_width() != 16 or t.get_height() != 16:
				faltan.append("%s%d" % [d, n])
	ok(faltan.is_empty() and Arte.textura("iconos/bici") != null, "el jugador en bici tiene dibujo en las tres direcciones, con dos pasos de rueda, y la bici su icono (%s)" % str(faltan))
	var a1: Image = Arte.textura("personas/jugador_bici_lado_paso1").get_image()
	var a2: Image = Arte.textura("personas/jugador_bici_lado_paso2").get_image()
	var distintos := 0
	var cabeza_igual := true
	for y in 16:
		for x in 16:
			if a1.get_pixel(x, y) != a2.get_pixel(x, y):
				distintos += 1
				if y < 12:
					cabeza_igual = false
	ok(distintos >= 6 and cabeza_igual, "entre un paso y otro solo cambian las ruedas y el pedal (%d puntos)" % distintos)
	ok(str(Datos.objetos["bici"]["clase"]) == "montura" and Sonido.EFECTOS.has("timbre") and Sonido.onda_efecto("timbre") != null, "la bici es un objeto del juego y tiene su timbre")
	ok(M.modos_de_ir() == ["despacio"] and M.modo_de_ir() == "despacio", "sin bici ni zapatillas solo se va a pie")
	var paso_a_pie: float = Partida.factor_paso()

	# ---------------- 2. La regala el mozo de las Vegas, y se monta en el momento
	var mozo = M.objeto_en(10, 6)
	ok(mozo != null and str(mozo.get("id", "")) == "mozo_bici" and str(mozo.get("guion", "")) == "regalo", "el mozo de la bici está junto al camino de las Vegas")
	var marca := vistos.size()
	await hablar("arriba")
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Toma, llévate esta bici.", marca) and dicho("Recibes: Bici.", marca) and dicho("Se monta y se baja con el botón de las zapatillas", marca), "te la da y explica cómo va")
	ok(Partida.cuantos("bici") == 1 and Partida.bandera("bici_regalada") and Partida.en_bici() and M.modo_de_ir() == "bici" and P.pila.size() == pila0, "la tienes y vas montado")
	ok(M.dibujo_jugador() == "personas/jugador_bici_arriba_paso1", "parado se ve el dibujo en bici (%s)" % M.dibujo_jugador())
	await cuadros(2)
	await foto("1_en_bici")
	var paso_bici: float = Partida.factor_paso()
	ok(paso_bici > paso_a_pie * 2.0 and is_equal_approx(paso_bici, Partida.factor_bici()), "en bici se va a más del doble que a pie (× %.2f)" % (paso_bici / paso_a_pie))
	marca = vistos.size()
	await hablar("arriba")
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Dale aire a las ruedas", marca) and Partida.cuantos("bici") == 1, "la segunda vez no da otra")

	# ---------------- 3. Por el camino rueda; el botón pasa de un modo a otro
	await andar("derecha", 3)
	ok(aqui("vegas", 13, 7) and Partida.en_bici() and M.dibujo_jugador().begins_with("personas/jugador_bici_lado_paso"), "por el camino se sigue en bici")
	var vistos_d := {}
	M.mover("derecha")
	for i in 40:
		await cuadros(1)
		vistos_d[M.dibujo_jugador()] = true
		if not M.moviendo:
			break
	ok(vistos_d.has("personas/jugador_bici_lado_paso1") and vistos_d.has("personas/jugador_bici_lado_paso2"), "al andar, las ruedas giran: se ven los dos pasos")
	for i in 120:
		if not M.moviendo:
			break
		await cuadros(1)
	M.alternar_calzado()
	ok(M.modo_de_ir() == "despacio" and not Partida.en_bici() and M.aviso_corto == "A pie" and M.dibujo_jugador().begins_with("personas/jugador_lado"), "el botón baja de la bici (sin zapatillas: a pie)")
	M.alternar_calzado()
	ok(M.modo_de_ir() == "bici" and M.aviso_corto == "En bici", "y otra vez, vuelve a montar")
	Partida.datos["objetos"]["zapatillas"] = 1
	ok(M.modos_de_ir() == ["despacio", "trote", "bici"], "con zapatillas hay tres modos: despacio, al trote y en bici")
	M.alternar_calzado()
	var m1: String = M.modo_de_ir()
	M.alternar_calzado()
	var m2: String = M.modo_de_ir()
	M.alternar_calzado()
	var m3: String = M.modo_de_ir()
	ok([m1, m2, m3] == ["despacio", "trote", "bici"], "el botón da la vuelta por los tres (%s)" % str([m1, m2, m3]))
	Partida.datos["corriendo"] = true
	Partida.datos["en_bici"] = false
	var paso_zap: float = Partida.factor_paso()
	Partida.datos["en_bici"] = true
	ok(Partida.factor_paso() > paso_zap, "la bici va más deprisa que las zapatillas")

	# ---------------- 4. Hierba alta: se baja sola; y allí no se monta
	var donde_h := Vector2i(-1, -1)
	var hacia := ""
	for y in M.alto:
		for x in M.ancho:
			if donde_h.x >= 0 or not M.transitable(x, y) or bool(M.casilla(x, y).get("encuentro", false)) or M.objeto_en(x, y) != null:
				continue
			for d in ["derecha", "izquierda", "abajo", "arriba"]:
				var v: Vector2i = M.VEC[d]
				if M.transitable(x + v.x, y + v.y) and bool(M.casilla(x + v.x, y + v.y).get("encuentro", false)) and M.objeto_en(x + v.x, y + v.y) == null and M.destino_paso(x, y, d) == Vector2i(x + v.x, y + v.y):
					donde_h = Vector2i(x, y)
					hacia = d
					break
	ok(donde_h.x >= 0, "hay hierba alta junto a hierba corta en las Vegas (%s hacia %s)" % [str(donde_h), hacia])
	await en("vegas", donde_h.x, donde_h.y, hacia)
	M.poner_modo("bici")
	ok(Partida.en_bici() and M.no_bici(donde_h.x, donde_h.y) == "", "en la hierba corta se monta")
	await andar(hacia, 1)
	var en_hierba: bool = bool(M.casilla(M.jx, M.jy).get("encuentro", false))
	ok(en_hierba and not Partida.en_bici() and M.aviso_corto == "Te bajas de la bici. Por la hierba alta la bici no rueda." and M.dibujo_jugador().begins_with("personas/jugador_") and not M.dibujo_jugador().contains("bici"), "al entrar en la hierba alta se baja sola y sigue a pie («%s»)" % M.aviso_corto)
	await cuadros(2)
	await foto("2_se_baja_en_la_hierba")
	Partida.datos["corriendo"] = true
	M.alternar_calzado()
	ok(not Partida.en_bici() and M.aviso_corto == "Por la hierba alta la bici no rueda." and M.modo_de_ir() == "despacio", "dentro de la hierba alta el botón no monta: lo dice y sigue a pie")
	M.poner_modo("bici")
	ok(not Partida.en_bici(), "ni pidiéndolo por el desplegable")

	# ---------------- 5. Casas y cuevas
	await en("vegas", 10, 7, "abajo")
	M.poner_modo("bici")
	ok(Partida.en_bici(), "otra vez montado en el camino")
	M.cargar_mapa("casa", 4, 4, "abajo")
	await cuadros(3)
	ok(not Partida.en_bici() and M.aviso_corto == "Te bajas de la bici. Aquí dentro no se va en bici.", "al entrar en una casa se baja sola («%s»)" % M.aviso_corto)
	M.poner_modo("bici")
	ok(not Partida.en_bici() and M.aviso_corto == "Aquí dentro no se va en bici.", "y dentro no se monta")
	var cueva := {}
	for s in Datos.mapa("sierra_san_pedro")["salidas"]:
		if str(s["a"]).contains("cueva"):
			cueva = s
	ok(not cueva.is_empty(), "la sierra tiene su cueva")
	await en("sierra_san_pedro", int(cueva["x"]), int(cueva["y"]) + 1, "arriba")
	M.poner_modo("bici")
	var montado_fuera: bool = Partida.en_bici()
	M.cargar_mapa(str(cueva["a"]), int(cueva["ax"]), int(cueva["ay"]), "arriba")
	await cuadros(3)
	ok(not Partida.en_bici() and (not montado_fuera or M.aviso_corto == "Te bajas de la bici. Por la cueva la bici no rueda."), "en la cueva tampoco rueda (%s)" % M.aviso_corto)
	M.poner_modo("bici")
	ok(not Partida.en_bici() and M.aviso_corto == "Por la cueva la bici no rueda.", "ni se monta dentro")
	Partida.datos["objetos"] = objetos0
	Partida.datos["en_bici"] = false
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
