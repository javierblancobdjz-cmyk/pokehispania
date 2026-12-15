extends Node
## Prueba de «Cambiar frase» (codigo/cambiar_frase.gd) y de su nota en «Tus notas» del Panel de la beta.
## NO toca la red ni el servidor de verdad: usa el servidor simulado de pruebas/panel_beta.gd (clase Servidor), que hace
## lo mismo que supabase/20261213231933_pkh_notas_creador.sql. La cuenta «de creador» solo existe en ese servidor de mentira.
## Necesita VENTANA (toca la chapa con el «dedo» en píxeles de la ventana). Parte de una partida con equipo (la de humo.gd).
## Uso: godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/cambiar_frase.gd --tactil=1 --guardado=<copia>
##      (o --resolution 960x720 sin --tactil, para el ordenador). Con --cap=<carpeta> [--pref=<prefijo>] deja capturas.
## También prueba herramientas/frases.py (buscar, y aplicar sobre una copia en pruebas/_tmp/, que se borra).

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"

var P
var M
var S
var fallos := 0
var movil := false

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or (not t.opciones.is_empty() and t._ultima()):
			return
		await pulsar("aceptar")
	await cuadros(3)

func cuadro() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == CambiarFrase else null

func dialogo() -> Variant:
	var t = arriba()
	return t if (t is Dialogo or t is MenuPausa) else null

func chapa(d) -> Control:
	return d.get_node_or_null("ChapaCambiarFrase") if d != null else null

func a_ventana(n: CanvasItem, p: Vector2) -> Vector2:
	return n.get_viewport().get_final_transform() * (n.get_global_transform_with_canvas() * p)

func clic(donde: Vector2) -> void:
	for apretar in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = apretar
		ev.position = donde
		ev.global_position = donde
		Input.parse_input_event(ev)
		await cuadros(2)

## Un dedo de verdad (toque de pantalla); el juego lo recibe como en el móvil.
func dedo(donde: Vector2) -> void:
	for apretar in [true, false]:
		var ev := InputEventScreenTouch.new()
		ev.index = 0
		ev.pressed = apretar
		ev.position = donde
		Input.parse_input_event(ev)
		await cuadros(2)

func tecla(k: Key) -> void:
	for apretar in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = apretar
		Input.parse_input_event(ev)
		await cuadros(2)

func esperar(cond: Callable, n: int = 90) -> bool:
	for i in n:
		if cond.call():
			return true
		await cuadros(1)
	return false

func esperar_libre(c) -> void:
	await esperar(func(): return not c.ocupado, 120)

## Pone al jugador junto a la cosa (en una casilla libre de al lado), mirándola, y le habla. Devuelve el diálogo.
func hablar(mapa: String, cond: Callable) -> Variant:
	await pasar_textos()
	M.cargar_mapa(mapa, 1, 1, "abajo")
	var o = null
	for q in M.mapa.get("objetos", []):
		if M.objeto_visible(q) and cond.call(q):
			o = q
			break
	if o == null:
		comprobar(false, "en %s no hay la cosa buscada" % mapa)
		return null
	for d in [["abajo", Vector2i(0, -1)], ["arriba", Vector2i(0, 1)], ["derecha", Vector2i(-1, 0)], ["izquierda", Vector2i(1, 0)]]:
		var c: Vector2i = Vector2i(int(o["x"]), int(o["y"])) + d[1]
		if c.x >= 0 and c.y >= 0 and M.transitable(c.x, c.y) and M.objeto_en(c.x, c.y) == null:
			M.cargar_mapa(mapa, c.x, c.y, d[0])
			break
	await cuadros(3)
	M.interactuar()
	await esperar(func(): return dialogo() != null)
	await cuadros(3)
	return dialogo()

func linea_de_fichero(rel: String, n: int) -> String:
	var l := FileAccess.get_file_as_string("res://" + rel).split("\n")
	return l[n - 1] if n >= 1 and n <= l.size() else ""

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	await cuadros(4)
	movil = P.panel != null and P.panel.visible
	comprobar(P.pila.is_empty() and M.visible, "partida cargada, en el mundo (%s)" % ("móvil en vertical" if movil else "ordenador"))
	comprobar(not Nube.activa(), "la prueba no tiene red: Nube.activa() es falso")
	comprobar(DisplayServer.get_name() != "headless", "la prueba va con ventana")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	await _sin_marca()
	await _con_marca()
	await _origenes()
	await _errores()
	await _pestana()
	_herramienta()
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	Red.activo = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- sin la marca: ni chapa, ni tecla, ni llamadas

func _sin_marca() -> void:
	Nube.creador = false
	var d = await hablar("badajoz", func(q): return str(q.get("id", "")) == "obrero_puente")
	comprobar(d != null and str(d.paginas[0]).begins_with("Estamos repasando la Puerta"), "sin la marca: se habla con el obrero del puente de Badajoz")
	comprobar(chapa(d) == null, "sin la marca, el bocadillo no lleva chapa (ni escondida)")
	await foto("0_sin_marca")
	await tecla(CambiarFrase.TECLA)
	await cuadros(3)
	comprobar(cuadro() == null and arriba() == d and d.i == 0, "sin la marca, F7 no abre nada ni pasa de página")
	await clic(a_ventana(d, Vector2(780, 672)))
	comprobar(cuadro() == null and arriba() == d and d.i == 0, "sin la marca, tocar donde iría la chapa no hace nada")
	await CambiarFrase.abrir(d)
	comprobar(cuadro() == null and arriba() == d, "sin la marca, CambiarFrase.abrir() no hace nada aunque se le llame")
	var r1: Dictionary = await PanelBeta.enviar_nota("frase", {"texto": "No debería salir del aparato.", "mapa": "badajoz"})
	comprobar(r1["estado"] == "apagado", "sin la marca, enviar_nota('frase') contesta «apagado»")
	await pasar_textos()
	comprobar(S.llamadas.size() == 0 and S.notas.is_empty(), "sin la marca no se ha hecho NINGUNA llamada al servidor (%d)" % S.llamadas.size())

# ---------------------------------------------------------------- con la marca

## Comprueba la chapa del diálogo d: se ve, no tapa el texto ni el triángulo, se toca con el dedo.
func _ver_chapa(d, quien: String) -> Control:
	var c := chapa(d)
	await cuadros(3)
	comprobar(c != null and c.visible, "%s: el bocadillo lleva la chapa «Cambiar frase»" % quien)
	if c == null:
		return null
	var r := Rect2(c.position, c.size)
	var tri := Rect2(CambiarFrase.TRIANGULO_X, CambiarFrase.TRIANGULO_ARRIBA, 24, 16)
	comprobar(not r.intersects(tri) and not c._texto_toca(r), "%s: no tapa el texto ni el triángulo de seguir (%s, %s)" % [quien, str(r), "dentro del bocadillo, abajo a la derecha" if c.dentro else "encima del bocadillo"])
	comprobar(r.size.y >= (64.0 if movil else 40.0) - 0.5, "%s: se puede tocar con el dedo (%d de alto)" % [quien, int(r.size.y)])
	return c

## Toca la chapa (dedo en el móvil, ratón en el ordenador): abre el cuadro sin pasar de página.
func _tocar_chapa(d, c: Control) -> Variant:
	var i0: int = d.i
	if movil:
		await dedo(a_ventana(c, c.size / 2.0))
	else:
		await clic(a_ventana(c, c.size / 2.0))
	await esperar(func(): return cuadro() != null, 30)
	var q = cuadro()
	comprobar(q != null, "tocar la chapa abre el cuadro «Cambiar frase»")
	comprobar(d.i == i0 and P.pila.has(d) and not d.is_queued_for_deletion(), "tocarla no pasa de página: el diálogo sigue debajo en la frase %d" % (i0 + 1))
	return q

func _con_marca() -> void:
	Nube.creador = true
	# 1. Una persona de Badajoz: el obrero del puente.
	var d = await hablar("badajoz", func(q): return str(q.get("id", "")) == "obrero_puente")
	var c := await _ver_chapa(d, "Badajoz, el obrero del puente")
	await foto("1_chapa_badajoz")
	# En una sala de amigos no sale.
	Red.activo = true
	await cuadros(3)
	var en_sala: bool = c.visible
	await tecla(CambiarFrase.TECLA)
	comprobar(not en_sala and cuadro() == null, "con una sala de amigos abierta: ni chapa ni tecla")
	Red.activo = false
	await cuadros(3)
	var q = await _tocar_chapa(d, c)
	if q == null:
		return
	await cuadros(3)
	comprobar(not c.visible, "con el cuadro abierto, la chapa no se ve")
	var o: Dictionary = q.origen
	comprobar(q.linea == "El obrero del puente · Badajoz · sin misión · frase 1 de 2", "quién, mapa, misión y «frase n de m»: «%s»" % q.linea)
	comprobar(q._texto_ahora() == "Ahora: «Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.»", "«Ahora:» con la frase actual: %s" % q._texto_ahora())
	comprobar(q._texto_escrito() == "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.", "«Mejor así:» empieza con la frase actual")
	comprobar(o["fichero"] == "MAPAS/badajoz.txt" and o["clave"] == "texto" and int(o["pagina"]) == 1 and int(o["paginas"]) == 2 and o["cosa"] == "COSA 17,19" and o["origen"] == "completo",
		"origen completo: %s, línea %d, clave «%s», página %d de %d, %s" % [o["fichero"], o["linea"], o["clave"], o["pagina"], o["paginas"], o["cosa"]])
	var l := linea_de_fichero(str(o["fichero"]), int(o["linea"]))
	comprobar(l.begins_with("texto:") and l.contains(str(o["frase_fichero"])), "en esa línea del fichero está la frase: «%s»" % l)
	await foto("2_cuadro")
	# Sin cambiar nada no se manda.
	var antes: int = S.llamadas.size()
	q.pulsar_zona("mandar")
	await esperar_libre(q)
	comprobar(S.llamadas.size() == antes and q.fase == "frase" and q.nota_error == CambiarFrase.TEXTOS["sin_cambios"], "sin cambios: no se manda y el cuadro lo dice")
	q.poner_texto("  Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.   ")
	q.pulsar_zona("mandar")
	await esperar_libre(q)
	comprobar(S.llamadas.size() == antes, "con solo espacios de más, tampoco")
	if q._editor != null:
		q._editor.text = "x".repeat(1200) + "\nmás"
		q._editor.text_changed.emit()
		comprobar(q._editor.text.length() == 1000 and not q._editor.text.contains("\n"), "el campo no deja pasar de 1000 letras ni meter saltos de línea")
	var nueva := "El puente hacia Elvas sigue en obras: dicen que lo abren en primavera."
	q.poner_texto(nueva)
	await foto("3_frase_editada")
	q.pulsar_zona("mandar")
	await esperar_libre(q)
	await cuadros(2)
	comprobar(S.llamadas.size() == antes + 1 and S.llamadas[-1] == "pkh_nota_enviar", "«Mandar al Mac» hace una llamada a pkh_nota_enviar")
	var n: Dictionary = S.notas[-1] if not S.notas.is_empty() else {}
	comprobar(n.get("tipo") == "frase" and n.get("texto") == nueva and n.get("decidido_por") == NOMBRE and n.get("mapa") == "badajoz" and n.get("x") == 17 and n.get("y") == 19 and n.get("sello_beta") == PanelBeta.sello_propio(),
		"el servidor la tiene: tipo «frase», la frase nueva, badajoz, casilla 17,19 (la del obrero) y el sello")
	var ctx: Dictionary = n.get("contexto", {})
	comprobar(ctx.get("fichero") == "MAPAS/badajoz.txt" and ctx.get("clave") == "texto" and int(ctx.get("pagina", 0)) == 1 and int(ctx.get("linea", 0)) == int(o["linea"]) and ctx.get("frase_actual") == "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros."
		and ctx.get("frase_fichero") == "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros." and ctx.get("personaje") == "El obrero del puente" and ctx.get("id_personaje") == "obrero_puente" and ctx.has("mision"),
		"el contexto lleva fichero, clave, página, línea, frase actual y del fichero, personaje e id")
	print("NOTA   contexto mandado: %s" % JSON.stringify(ctx))
	comprobar(q.fase == "enviada" and q.id_enviada == int(n.get("id", -2)), "el cuadro dice «Enviada al Mac» con su número (%d)" % q.id_enviada)
	comprobar(q._texto_enviada().begins_with("Hasta que el Mac la cambie, la ves tal cual en tu beta."), "y «Hasta que el Mac la cambie, la ves tal cual en tu beta»")
	await foto("4_enviada")
	q.pulsar_zona("vale")
	await cuadros(4)
	comprobar(arriba() == d and d.i == 0 and str(d.paginas[0]) == "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.", "«Vale» vuelve al diálogo donde estaba, con la frase de siempre (no se cambia en local)")
	await pulsar("aceptar")
	comprobar(arriba() == d and d.i == 1, "y se sigue: «aceptar» pasa a la frase 2")
	await pasar_textos()

	# 2. Una persona de Cáceres, en su SEGUNDA frase; por teclado (F7) en el ordenador.
	d = await hablar("caceres", func(q2): return str(q2.get("id", "")) == "turista")
	comprobar(d != null and d.paginas.size() == 2, "Cáceres: se habla con el turista")
	await pulsar("aceptar")
	c = await _ver_chapa(d, "Cáceres, el turista (frase 2)")
	await foto("5_chapa_caceres")
	if movil:
		q = await _tocar_chapa(d, c)
	else:
		await tecla(CambiarFrase.TECLA)
		await esperar(func(): return cuadro() != null, 30)
		q = cuadro()
		comprobar(q != null and d.i == 1, "en el ordenador, F7 abre el cuadro (sin pasar de página)")
	if q == null:
		return
	o = q.origen
	comprobar(q.linea.ends_with("Cáceres · sin misión · frase 2 de 2"), "la línea dice Cáceres y «frase 2 de 2»: «%s»" % q.linea)
	comprobar(o["fichero"] == "MAPAS/caceres.txt" and o["clave"] == "texto" and int(o["pagina"]) == 2 and o["origen"] == "completo" and linea_de_fichero(o["fichero"], o["linea"]).contains(str(o["frase_actual"])),
		"origen: %s línea %d, «texto», página 2 de %d, %s" % [o["fichero"], o["linea"], o["paginas"], o["cosa"]])
	var nueva2 := str(o["frase_actual"]) + " Y la de Carvajal, que es redonda."
	q.poner_texto(nueva2)
	q.pulsar_zona("mandar")
	await esperar_libre(q)
	n = S.notas[-1]
	comprobar(n.get("texto") == nueva2 and n.get("mapa") == "caceres" and int(n["contexto"].get("pagina", 0)) == 2, "mandada la de Cáceres, página 2")
	q.pulsar_zona("vale")
	await cuadros(3)
	comprobar(arriba() == d and d.i == 1, "vuelve a la frase 2 del turista")
	await pasar_textos()

	# 3. Un cartel (Cáceres, el de la entrada).
	d = await hablar("caceres", func(q3): return str(q3.get("tipo", "")) == "cartel" and int(q3["x"]) == 14 and int(q3["y"]) == 26)
	c = await _ver_chapa(d, "un cartel de Cáceres")
	await foto("6_chapa_cartel")
	q = await _tocar_chapa(d, c)
	if q != null:
		o = q.origen
		comprobar(o["personaje"] == "Cartel" and o["cosa"] == "COSA 14,26" and o["clave"] == "texto" and o["origen"] == "completo", "el cartel: «%s», %s, %s línea %d" % [o["personaje"], o["cosa"], o["fichero"], o["linea"]])
		q.pulsar_zona("cancelar")
		await cuadros(3)
		comprobar(arriba() == d and S.notas.size() == 2, "«Cancelar» vuelve al cartel sin mandar nada")
	await pasar_textos()

	# 4. Un entrenador (el niño del tirachinas, ya vencido: lo que dice después).
	Partida.poner_bandera("vencido_nino_tirachinas")
	d = await hablar("caceres", func(q4): return str(q4.get("id", "")) == "nino_tirachinas")
	c = await _ver_chapa(d, "un entrenador (el niño del tirachinas)")
	await foto("7_chapa_entrenador")
	q = await _tocar_chapa(d, c)
	if q != null:
		o = q.origen
		comprobar(o["personaje"] == "Niño" and o["id_personaje"] == "nino_tirachinas" and o["clave"] == "texto_despues" and o["origen"] == "completo" and linea_de_fichero(o["fichero"], o["linea"]).begins_with("texto_despues:"),
			"el entrenador: «%s» (%s), clave «%s», %s línea %d, %s" % [o["personaje"], o["id_personaje"], o["clave"], o["fichero"], o["linea"], o["cosa"]])
		q.pulsar_zona("cancelar")
		await cuadros(3)
	await pasar_textos()
	Partida.datos["banderas"].erase("vencido_nino_tirachinas")
	# Una frase larga (tres líneas que llegan al borde): la chapa sale encima del bocadillo, sin tapar nada.
	var antes_h := CambiarFrase.hablar_con(M, {"id": "prueba_larga", "nombre": "la de la frase larga", "x": 1, "y": 1})
	P.decir("Esta frase es larga a propósito para que ocupe tres líneas enteras del bocadillo y llegue hasta la esquina de abajo a la derecha, donde iría la chapa ocre si cupiera, que no cabe nada bien.")
	CambiarFrase.callar(antes_h)
	await cuadros(4)
	d = dialogo()
	c = await _ver_chapa(d, "una frase de tres líneas")
	comprobar(c != null and not c.dentro and c.position.y + c.size.y <= CambiarFrase.CAJA.position.y, "con tres líneas, la chapa va encima del bocadillo")
	await foto("7b_chapa_encima")
	await pasar_textos()
	# Un menú (sin nadie con quien se hable) no lleva chapa.
	P.decir("Partida guardada en este aparato.")
	await cuadros(4)
	comprobar(dialogo() != null and (chapa(dialogo()) == null or not chapa(dialogo()).visible), "un aviso del juego que no dice nadie (sin origen) no lleva chapa")
	await pasar_textos()
	comprobar(P.pila.is_empty() and not M.bloqueado, "tras las conversaciones el juego sigue en pie")

# ---------------------------------------------------------------- de dónde sale cada frase

func _origenes() -> void:
	var aldonza: Dictionary = {}
	for q in Datos.mapa("caceres")["objetos"]:
		if str(q.get("id", "")) == "cetrera_aldonza":
			aldonza = q
	var r := CambiarFrase.buscar_origen("Aldonza: ¿Tampoco? Pues aquí viene la Gorda. No es de cetrería. Vino sola y no se quiere ir. Come muchísimo.", {"_cosa": aldonza, "_mapa": "caceres"}, 1, 1)
	comprobar(r["clave"] == "texto_entre" and int(r["pagina"]) == 2 and r["origen"] == "completo" and linea_de_fichero(r["fichero"], r["linea"]).begins_with("texto_entre:"), "entre combate y combate (texto_entre): %s línea %d, página 2" % [r["fichero"], r["linea"]])
	var mi: Dictionary = {}
	for m in Datos.misiones:
		if str(m["id"]) == "cuaderno_dra_blanco":
			mi = m
	var t := str(Misiones.paginas(str(mi["texto_pendiente"]))[0])
	r = CambiarFrase.buscar_origen(t, {"_cosa": {"id": "profesora"}, "_mapa": "laboratorio"}, 1, 1)
	comprobar(r["fichero"].begins_with("MISIONES/01_") and r["clave"] == "texto_pendiente" and r["mision"] != null and r["mision"]["numero"] == "01" and r["origen"] == "completo" and linea_de_fichero(r["fichero"], r["linea"]).begins_with("texto_pendiente:"),
		"una frase de misión: %s línea %d, «%s», misión %s" % [r["fichero"], r["linea"], r["clave"], r["mision"]["numero"] if r["mision"] != null else "?"])
	r = CambiarFrase.buscar_origen("Dra. Blanco: ...ahora entiendo por qué tu Pincelín estaba tan inquieto.", {}, 1, 1)
	comprobar(r["fichero"].begins_with("MISIONES/27_") and str(r["frase_fichero"]).begins_with("{inicial=pincelin}") and r["origen"] == "completo", "una con «{inicial=…}»: la del fichero lleva su marca: «%s»" % r["frase_fichero"])
	r = CambiarFrase.buscar_origen("Se oye un cencerro.", CambiarFrase.origen_al_entrar("claro"), 1, 2)
	comprobar(r["fichero"] == "MAPAS/claro.txt" and r["clave"] == "al_entrar" and r["origen"] == "completo", "el texto de entrada de un mapa (origen dado al lanzarlo): %s línea %d" % [r["fichero"], r["linea"]])
	r = CambiarFrase.buscar_origen("Profesora Encina: ¿Qué tal va ese Cuaderno de campo?", {"_cosa": {"id": "profesora", "x": 5, "y": 3}, "_mapa": "laboratorio"}, 1, 3)
	comprobar(r["origen"] == "desconocido" and r["fichero"] == "" and r["personaje"] == "Profesora Encina", "una frase escrita en el código: «desconocido», pero con quién habla (%s)" % r["personaje"])
	var tienda_entrar := str(Datos.tienda.get("textos", {}).get("entrar", ""))
	if tienda_entrar != "":
		r = CambiarFrase.buscar_origen(tienda_entrar, {}, 1, 1)
		comprobar(r["fichero"] == "datos/tienda.json" and r["linea"] > 0, "una de la tienda: %s línea %d" % [r["fichero"], r["linea"]])

# ---------------------------------------------------------------- errores del servidor

func _errores() -> void:
	var nb := {"nombre": NOMBRE, "pin": PIN}
	var casos := [
		["pin", {"nombre": NOMBRE, "pin": "0000"}, func(): pass, func(): pass],
		["no_creador", {"nombre": "normal", "pin": "1111"}, func(): pass, func(): pass],
		["bloqueada", nb, func(): S.cuentas[NOMBRE]["bloqueada"] = true, func(): S.cuentas[NOMBRE]["bloqueada"] = false],
		["sin_conexion", nb, func(): S.cortado = true, func(): S.cortado = false],
	]
	var d = await hablar("badajoz", func(q): return str(q.get("id", "")) == "vecina_lince")
	for caso in casos:
		Partida.datos["nube"] = caso[1]
		(caso[2] as Callable).call()
		var notas_antes: int = S.notas.size()
		CambiarFrase.abrir(d)
		await esperar(func(): return cuadro() != null, 30)
		var q = cuadro()
		if q == null:
			comprobar(false, "con «%s»: no se ha abierto el cuadro" % caso[0])
			continue
		q.poner_texto("Mi abuelo contaba que el lince se dejaba ver por aquí. Ojalá vuelva pronto.")
		q.pulsar_zona("mandar")
		await esperar_libre(q)
		await cuadros(2)
		comprobar(q.fase == "frase" and q.nota_error == PanelBeta.mensaje(caso[0]) and cuadro() == q and S.notas.size() == notas_antes,
			"con «%s»: el cuadro sigue abierto con lo escrito y dice «%s»" % [caso[0], PanelBeta.mensaje(caso[0])])
		if caso[0] == "sin_conexion":
			await foto("8_error_sin_conexion")
		q.pulsar_zona("cancelar")
		await cuadros(3)
		(caso[3] as Callable).call()
	Partida.datos["nube"] = nb
	comprobar(arriba() == d and d.i == 0, "tras los errores se vuelve al diálogo, en su frase")
	await pasar_textos()
	comprobar(P.pila.is_empty() and not M.bloqueado, "y el juego sigue en pie")

# ---------------------------------------------------------------- «Tus notas»

func _pestana() -> void:
	P.abrir_menu()
	await cuadros(4)
	for paso in ["Creador", "Panel de la beta"]:
		await pasar_textos()
		var t = arriba()
		if (t is Dialogo or t is MenuPausa):
			for k in t.opciones.size():
				if str(t.opciones[k]).begins_with(paso):
					t.sel = k
					await pulsar("aceptar")
					await cuadros(3)
					break
	await cuadros(4)
	var p = arriba()
	comprobar(p != null and p.get_script() == PanelBeta, "se abre el Panel de la beta")
	if p == null or p.get_script() != PanelBeta:
		return
	await esperar(func(): return p.fase == "lista", 60)
	p.pulsar_zona("pestana:notas")
	await esperar(func(): return p.notas_estado == "ok" or p.fase == "error", 60)
	await cuadros(2)
	var textos := []
	for m in p.plan()["tarjetas"]:
		for pz in m["piezas"]:
			textos.append(str(pz["texto"]))
	comprobar(textos.has("Frase · El obrero del puente") and textos.has("El puente hacia Elvas sigue en obras: dicen que lo abren en primavera."), "«Tus notas» enseña la frase mandada: «Frase · El obrero del puente» y la frase nueva")
	comprobar(textos.has("Frase · La turista del mapa") and textos.has("ENVIADA"), "y la del turista de Cáceres, «ENVIADA»")
	await foto("9_tus_notas")
	for i in 8:
		if P.pila.is_empty():
			break
		await pulsar("cancelar")
		await cuadros(2)
		await pasar_textos()
	comprobar(P.pila.is_empty() and not M.bloqueado, "fin: todo cerrado, en el mundo")

# ---------------------------------------------------------------- herramientas/frases.py

func _herramienta() -> void:
	var raiz := ProjectSettings.globalize_path("res://")
	var salida: Array = []
	var cod := OS.execute("python3", [raiz.path_join("herramientas/frases.py"), "buscar", "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros."], salida, true)
	var s := "".join(salida)
	var n: Dictionary = {}
	for x in S.notas:
		if x["tipo"] == "frase" and str(x["contexto"].get("id_personaje", "")) == "obrero_puente":
			n = x
	var esperado := "%s:%d" % [n["contexto"]["fichero"], int(n["contexto"]["linea"])] if not n.is_empty() else "?"
	comprobar(cod == 0 and s.contains(esperado + "  texto  página 1 de 2  COSA 17,19 (id: obrero_puente)"), "frases.py buscar da el mismo fichero y línea que la nota (%s): %s" % [esperado, s.strip_edges().split("\n")[0]])
	# aplicar, sobre una copia del juego en pruebas/_tmp/
	var copia := raiz.path_join("pruebas/_tmp/copia_frases")
	DirAccess.make_dir_recursive_absolute(copia.path_join("MAPAS"))
	DirAccess.make_dir_recursive_absolute(copia.path_join("herramientas"))
	DirAccess.copy_absolute(raiz.path_join("MAPAS/badajoz.txt"), copia.path_join("MAPAS/badajoz.txt"))
	var lin := int(n["contexto"]["linea"]) if not n.is_empty() else 0
	var py := raiz.path_join("herramientas/frases.py")
	var r1: Array = []
	var c1 := OS.execute("python3", [py, "--carpeta", copia, "aplicar", "MAPAS/badajoz.txt", str(lin), "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.", str(n["texto"]) if not n.is_empty() else "x"], r1, true)
	var tras := FileAccess.get_file_as_string(copia.path_join("MAPAS/badajoz.txt")).split("\n")
	var orig := FileAccess.get_file_as_string("res://MAPAS/badajoz.txt").split("\n")
	var solo_esa := tras.size() == orig.size()
	for i in orig.size():
		if i != lin - 1 and tras[i] != orig[i]:
			solo_esa = false
	comprobar(c1 == 0 and tras[lin - 1] == "texto: El puente hacia Elvas sigue en obras: dicen que lo abren en primavera. | El puente de enfrente es de la misma época. Crúzalo andando, que no se queja." and solo_esa,
		"frases.py aplicar cambia solo esa frase en esa línea de la copia: «%s»" % tras[lin - 1])
	var r2: Array = []
	var c2 := OS.execute("python3", [py, "--carpeta", copia, "aplicar", "MAPAS/badajoz.txt", str(lin), "Estamos repasando la Puerta de Palmas: quinientos años aguantando carros.", "Otra."], r2, true)
	var r3: Array = []
	var c3 := OS.execute("python3", [py, "--carpeta", copia, "aplicar", "MAPAS/badajoz.txt", str(lin + 1), "El puente de enfrente es de la misma época. Crúzalo andando, que no se queja.", "Otra."], r3, true)
	var r4: Array = []
	var c4 := OS.execute("python3", [py, "--carpeta", copia, "aplicar", "datos/mapas/badajoz.json", "3", "a", "b"], r4, true)
	var sin_tocar := FileAccess.get_file_as_string(copia.path_join("MAPAS/badajoz.txt")).split("\n") == tras
	comprobar(c2 != 0 and c3 != 0 and c4 != 0 and sin_tocar, "y falla sin tocar nada si la frase ya no está, si está en otra línea o si el fichero se rehace solo (%d, %d, %d)" % [c2, c3, c4])
	comprobar(FileAccess.get_file_as_string("res://MAPAS/badajoz.txt").split("\n") == orig, "el MAPAS/badajoz.txt del juego no se ha tocado")
	DirAccess.remove_absolute(copia.path_join("MAPAS/badajoz.txt"))
	DirAccess.remove_absolute(copia.path_join("MAPAS"))
	DirAccess.remove_absolute(copia.path_join("herramientas"))
	DirAccess.remove_absolute(copia)
