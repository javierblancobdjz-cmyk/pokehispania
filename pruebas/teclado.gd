extends Node
## Prueba del TECLADO DEL JUEGO en la charla (D-POKEHISPANIA-TECLADO-CHARLA, 15-12): letras, ñ, mayúsculas, tildes
## dejando pulsado, números, emojis, frases rápidas, borrar seguido, el tope de 200, el cursor y enviar. También que en
## ordenador sigue el teclado de verdad. NO toca la red: servidor simulado de pruebas/panel_beta.gd.
## Uso: godot --path . --resolution 540x1170 -- --prueba=res://pruebas/teclado.gd --tactil=1 --guardado=<copia> [--cap=<carpeta>]
## (vale con --headless; sin --tactil=1 solo comprueba el ordenador)

const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Charla = preload("res://codigo/charla.gd")
const Emojis = preload("res://codigo/emojis.gd")

var P
var fallos := 0

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

## Un dedo de verdad: pasa por la entrada del juego, en el centro de la tecla.
func dedo(p: Vector2, apretado: bool, indice: int = 0) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = indice
	ev.pressed = apretado
	ev.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func centro(t, id: String) -> Vector2:
	return t.position + (t.rect_de(id) as Rect2).get_center()

func toca(t, id: String) -> void:
	dedo(centro(t, id), true)
	await cuadros(2)
	dedo(centro(t, id), false)
	await cuadros(2)

func teclea(t, s: String) -> void:
	for c in s:
		await toca(t, "ESPACIO" if c == " " else c)

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")
	await cuadros(8)
	for i in 40:
		if P.pila.is_empty():
			break
		P.pulsar("aceptar")
		await cuadros(3)
	var nube_antes = Partida.datos.get("nube")
	var S = PB.Servidor.new()
	for n in ["lucia", "jorge"]:
		S.cuenta(n, "2222", false)
		S.adelantadas[n] = true
		S.visibles[n] = n.capitalize()
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	S.charla_enviar("jorge", "2222", {"texto": "Venga a entrenar alimañas 🦊 👍", "mapa": "valle_jerte", "sitio": "Jerte · Garganta de los Infiernos"})
	S.charla_enviar("jorge", "2222", {"texto": "Esto trae uno de fuera: 🎉", "mapa": "badajoz", "sitio": "Badajoz"})
	Charla.abrir(P, "badajoz", "Badajoz · Plaza Alta")
	await cuadros(8)
	var p = P.pila.back()
	ok(p.get_script() == Charla and p.fase == "charla", "la charla está abierta")
	ok(str(p.mensajes[1]["texto"]) == "Esto trae uno de fuera:", "un emoji que el juego no sabe pintar se quita (nada de cuadrados): «%s»" % p.mensajes[1]["texto"])
	var todos := true
	for e in Emojis.LISTA:
		todos = todos and Emojis.textura(e) != null and Emojis.textura(e).get_size() == Vector2(16, 16)
	ok(Emojis.LISTA.size() == 17 and todos, "los 17 emojis tienen su dibujo de 16 × 16")
	if P.tactil == null:
		ok(p.teclado == null and p._editor != null, "en ordenador sigue el campo con el teclado de verdad y no sale el del juego")
	else:
		await _movil(p, S)
	p.pulsar_zona("volver")
	await cuadros(4)
	ok(P.pila.is_empty() and P.tactil == null or P.tactil != null and P.tactil.get_children().filter(func(n): return n.get_script() == Charla.Teclado).is_empty(), "al volver no queda teclado en pantalla")
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.adelantado = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)

func _movil(p, S) -> void:
	ok(p.teclado != null and not p.teclado.visible and p._editor == null, "en el móvil, al abrir no tapa nada")
	p.pulsar_zona("escribir")
	await cuadros(4)
	var t = p.teclado
	ok(t.visible and t.size.y > 200, "al tocar el campo sale el teclado del juego (%s)" % str(Rect2(t.position, t.size)))
	var dentro := true
	for pag in t.PAGINAS:
		t.pagina = pag
		var rs: Array = t.teclas().filter(func(x): return not str(x["id"]).begins_with("frase:"))
		for i in rs.size():
			dentro = dentro and Rect2(Vector2.ZERO, t.size).encloses(rs[i]["r"])
			for j in i:
				dentro = dentro and not (rs[i]["r"] as Rect2).intersects(rs[j]["r"])
	t.pagina = "abc"
	ok(dentro, "en las cuatro páginas las teclas caben y no se pisan")
	ok((p.plan()["campo"] as Rect2).end.y <= p.zona().end.y and (p.plan()["lista"] as Rect2).size.y >= 60, "el campo y la charla quedan por encima")
	var v0: int = P.panel.vibraciones
	await toca(t, "MAY")
	await teclea(t, "mañana voy")
	ok(p.texto == "Mañana voy" and t.mayus == 0, "se escribe con ñ, espacio y una mayúscula: «%s»" % p.texto)
	ok(P.panel.vibraciones >= v0 + 11, "cada tecla vibra como los botones del juego")
	dedo(centro(t, "a"), true)
	await cuadros(2)
	ok(p.texto == "Mañana voya", "la letra sale al apretar")
	t._process(0.5)
	await cuadros(2)
	ok(not t.burbuja.is_empty() and t.burbuja["letras"] == "áàä", "dejando pulsada la «a» salen á à ä")
	await foto("teclado_2_tildes")
	dedo(centro(t, "a"), false)
	await cuadros(2)
	ok(p.texto == "Mañana voyá" and t.burbuja.is_empty(), "al soltar se queda la tilde: «%s»" % p.texto)
	await toca(t, "BORRAR")
	ok(p.texto == "Mañana voy", "⌫ borra una")
	dedo(centro(t, "q"), true, 0)
	dedo(centro(t, "p"), true, 1)
	await cuadros(2)
	dedo(centro(t, "q"), false, 0)
	dedo(centro(t, "p"), false, 1)
	await cuadros(2)
	ok(p.texto == "Mañana voyqp", "con los dos pulgares a la vez no se pierde ninguna letra")
	dedo(centro(t, "BORRAR"), true)
	await cuadros(2)
	t._process(0.42 + 0.07 * 4)
	await cuadros(1)
	dedo(centro(t, "BORRAR"), false)
	await cuadros(2)
	ok(p.texto.length() <= 7 and p.texto.length() > 0, "manteniendo ⌫ borra seguido («%s»)" % p.texto)
	await toca(t, "MAY")
	await toca(t, "MAY")
	p.poner_texto("")
	await teclea(t, "ab")
	ok(p.texto == "AB" and t.mayus == 2, "dos toques en ⇧ dejan la mayúscula fija")
	t.mayus = 0
	p.poner_texto("")
	await toca(t, "NUM")
	for c in ["¿", "7", "?", "@"]:
		await toca(t, c)
	await foto("teclado_3_numeros")
	await toca(t, "ABC")
	await toca(t, "EMO")
	for c in ["🦊", "❤"]:
		await toca(t, c)
	ok(p.texto == "¿7?@🦊❤" and p.texto.length() == 6, "números, signos y emojis: «%s»" % p.texto)
	await foto("teclado_4_emojis")
	await toca(t, "ABC")
	p.poner_texto("")
	await toca(t, "frase:0")
	ok(p.texto == "📍 Estoy en Badajoz · Plaza Alta", "«Aquí estoy» escribe el sitio: «%s»" % p.texto)
	await toca(t, "frase:2")
	ok(p.texto.ends_with("Plaza Alta ¡Vamos!") and S.charla.size() == 2, "otra frase se añade detrás y no se envía sola")
	p.cursor = 0
	await toca(t, "x")
	ok(p.texto.begins_with("x📍") and p.cursor == 1, "se escribe donde está el cursor")
	p.poner_texto("ñ".repeat(199))
	await teclea(t, "ab")
	ok(p.texto.length() == 200 and p.nota_texto().begins_with("QUEDA 0"), "el tope son 200 letras (%s)" % p.nota_texto())
	p.poner_texto("")
	await teclea(t, "por dónde se sale".replace("ó", "o"))
	await toca(t, "EMO")
	await toca(t, "🍒")
	await toca(t, "ABC")
	await foto("teclado_1_abc")
	var escrito: String = p.texto
	await toca(t, "ENVIAR")
	await cuadros(6)
	ok(S.charla.size() == 3 and S.charla[-1]["texto"] == escrito and p.texto == "" and t.visible, "«Enviar» lo manda, vacía el campo y deja el teclado («%s»)" % escrito)
	await foto("teclado_5_enviado")
