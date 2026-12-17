extends Node
## Prueba de las tres velocidades y del regalo de las zapatillas (decisión de Javier, 14-12 18:16).
##  1. una partida nueva empieza SIN zapatillas, y al recibir la inicial tampoco se las dan;
##  2. quien ya las tenía las conserva;
##  3. la Fermina ya no está: las zapatillas las pone Jorge (zapateria_jorge.gd);
##  4. orden de velocidades: a pie (4) < con zapatillas (7) < en bici (9).
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/velocidades.gd --guardado=<copia de la partida de humo>

const Dialogo = preload("res://codigo/dialogo.gd")

var P
var M
var fallos := 0
var dichos: Array = []
var _vistos := {}

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not _vistos.has(t.get_instance_id()):
		_vistos[t.get_instance_id()] = true
		for pg in t.paginas:
			dichos.append(str(pg))

func dicho(trozo: String, desde: int = 0) -> bool:
	for i in range(desde, dichos.size()):
		if str(dichos[i]).contains(trozo):
			return true
	return false

func pasar_textos(con_foto: String = "") -> void:
	var hecha := false
	for i in 100:
		_apuntar()
		var t = arriba()
		if t == null or not (t is Dialogo):
			if M.bloqueado:
				await cuadros(2)
				continue
			return
		if con_foto != "" and not hecha:
			hecha = true
			await foto(con_foto)
		P.pulsar("aceptar")
		await cuadros()

func vel() -> float:
	return M.VEL * Partida.factor_paso()

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros()
	await pasar_textos()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	Nube.creador = false
	var guardada: Dictionary = Partida.datos.duplicate(true)
	# 1. Partida nueva.
	Partida.nueva()
	ok(Partida.cuantos("zapatillas") == 0 and not Partida.tiene_calzado(), "una partida nueva empieza sin zapatillas")
	var dados: Array = Partida.dar_especiales()
	ok(Partida.cuantos("zapatillas") == 0 and not dados.has("Zapatillas"), "con la inicial no se reparten las zapatillas (se dan: %s)" % str(dados))
	ok(Partida.cuantos("cana") == 1, "lo demás (la caña) se sigue dando")
	ok(is_equal_approx(vel(), 4.0), "a pie y sin zapatillas: %.1f casillas por segundo, la de serie" % vel())
	# 2. Quien ya las tenía.
	Partida.datos = guardada.duplicate(true)
	ok(Partida.cuantos("zapatillas") == 1, "la partida que ya tenía zapatillas las conserva")
	Partida.dar_especiales()
	ok(Partida.cuantos("zapatillas") == 1, "y no se le quitan ni se le duplican")
	# 4. Orden de velocidades.
	Partida.datos["corriendo"] = false
	var lenta := vel()
	Partida.datos["corriendo"] = true
	var zap := vel()
	Partida.datos["objetos"]["bici"] = 1
	Partida.datos["en_bici"] = true
	var bici := vel()
	ok(is_equal_approx(lenta, 4.0) and is_equal_approx(zap, 7.0) and is_equal_approx(bici, 9.0), "a pie %.1f, con zapatillas %.1f y en bici %.1f casillas por segundo" % [lenta, zap, bici])
	ok(lenta < zap and zap < bici, "orden: lento < zapatillas < bici")
	ok(bici >= 6.0, "la bici va igual o más deprisa que el paso normal de antes (6)")
	Partida.datos["en_bici"] = false
	ok(is_equal_approx(vel(), 7.0), "sin montar, aunque se tenga la bici, se va con las zapatillas")
	Partida.datos["objetos"].erase("bici")
	Partida.datos.erase("en_bici")
	Nube.creador = true
	Partida.datos["rapido"] = true
	ok(is_equal_approx(vel(), 18.0), "el creador con «Andar rápido» sigue a %.0f" % vel())
	Partida.datos["rapido"] = false
	ok(is_equal_approx(vel(), 7.0), "el creador con «Andar rápido» quitado y zapatillas puestas: %.0f, la que probó Javier" % vel())
	Nube.creador = false
	# 3. Desde el 16-12 las zapatillas las pone Jorge en su tienda (lo prueba zapateria_jorge.gd): la Fermina ya no está.
	M.cargar_mapa("badajoz", 34, 66, "arriba")
	await cuadros(4)
	await pasar_textos()
	ok(not M.mapa.get("objetos", []).any(func(o): return str(o.get("id", "")) == "vecina_zapatillas"), "la Fermina ya no está en Badajoz")
	Partida.datos = guardada
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
