extends Node
## Prueba de la CHARLA DEL ACCESO ADELANTADO (D-POKEHISPANIA-CHARLA-ADELANTADO, 15-12):
##  1. el botón «Charla» solo sale a las partidas marcadas y a la de creador, en la versión que tengan puesta;
##  2. se pregunta por lo nuevo al entrar y cada 60 s, no más; globito con el número y tira con el aviso de Javier;
##  3. la pantalla: avisos fijados arriba, cada mensaje con autor, hora y sitio, los míos a la derecha; refresco cada
##     10 s solo con la pantalla abierta; escribir, con el mapa y el sitio puestos solos y un mensaje para cada fallo;
##  4. creador: «Aviso fijado» y, manteniendo pulsado un mensaje, borrar, callar, dejar hablar, pasar a sugerencias;
##  5. todo texto llano; quien no está marcado no entra aunque lo intente.
## NO toca la red: usa el servidor simulado de pruebas/panel_beta.gd.
## Uso: godot --headless --path . -- --prueba=res://pruebas/charla.gd --guardado=<copia de la partida de humo>

const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Charla = preload("res://codigo/charla.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"

var P
var M
var S
var fallos := 0
var dichos: Array = []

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

func en_lista() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

var _vistos := {}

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

func pasar_textos() -> void:
	for i in 100:
		_apuntar()
		var t = arriba()
		if t == null or not (t is Dialogo) or en_lista():
			return
		P.pulsar("aceptar")
		await cuadros()

func elige(empieza: String) -> bool:
	await pasar_textos()
	if not en_lista():
		return false
	var t = arriba()
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(empieza):
			t.sel = k
			P.pulsar("aceptar")
			await cuadros(4)
			return true
	return false

func papel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == Charla else null

func panel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == PanelBeta else null

func ids(p) -> Array:
	var r: Array = []
	for z in p.zonas():
		r.append(str(z["id"]))
	return r

func zona(p, id: String) -> bool:
	var r: bool = p.pulsar_zona(id)
	await cuadros(4)
	return r

func cuantas(funcion: String) -> int:
	return S.llamadas.count(funcion)

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	await cuadros()
	await pasar_textos()
	await cuadros(4)
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	for n in ["lucia", "jorge", "nacho"]:
		S.cuenta(n, "2222", false)
		S.adelantadas[n] = true
		S.visibles[n] = n.capitalize()
	S.visibles[NOMBRE] = "Javier"
	S.cuenta("normal", "1111", false)
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Nube.simular_web = true
	Nube._beta = -1
	Nube._poner_clave("pkh_canal", "")
	var A = P.acceso
	Partida.datos["charla_visto"] = 0

	# ---------------- 1. Quién la ve
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = false
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	A._llevar_charla(0.1)
	await cuadros(4)
	ok(not A.con_charla() and not A.zonas().has("charla") and cuantas("pkh_charla_nuevos") == 0, "una partida sin marcar no ve el botón «Charla» ni pregunta nada al servidor")
	S.charla_enviar("jorge", "2222", {"texto": "¿Alguien ha encontrado la entrada a la Alcazaba?", "mapa": "badajoz", "sitio": "Badajoz · Puerta de Palmas"})
	S.charla_enviar("nacho", "2222", {"texto": "Por la Puerta del Capitel, subiendo desde la Plaza Alta", "mapa": "badajoz", "sitio": "Badajoz · Plaza Alta"})
	S.charla_enviar(NOMBRE, PIN, {"texto": "Ya está el puente de Palmas nuevo. Decidme si os atascáis en algún sitio de Badajoz.", "mapa": "", "sitio": "", "aviso": true})
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	A._llevar_charla(0.1)
	await cuadros(4)
	var z: Dictionary = A.zonas()
	ok(Nube.canal() == "estable" and A.con_charla() and z.has("charla") and z.has("interruptor") and (z["charla"] as Rect2).position.y > (z["interruptor"] as Rect2).position.y, "la marcada la ve también en la versión normal, debajo del interruptor")
	ok(cuantas("pkh_charla_nuevos") == 1 and A.charla_nuevos == 3, "al entrar pregunta una vez y el globito dice 3 nuevos (%d)" % A.charla_nuevos)
	var rt: Rect2 = A.zona_tira()
	ok(A.charla_aviso.begins_with("Ya está el puente de Palmas nuevo") and rt.size.y > 0 and A.tira.visible and rt.end.y <= P.marco.size.y and rt.position.y > P.marco.size.y * 0.3, "y sale abajo la tira con el aviso de Javier")
	await foto("charla_1_boton_y_tira")

	# ---------------- 2. Cada 60 segundos, no más
	A._llevar_charla(30.0)
	await cuadros(3)
	ok(cuantas("pkh_charla_nuevos") == 1, "a los 30 segundos no vuelve a preguntar")
	A._llevar_charla(31.0)
	await cuadros(3)
	ok(cuantas("pkh_charla_nuevos") == 2, "a los 60 sí, una vez")
	A._llevar_charla(8.0)
	A._llevar_charla(8.0)
	await cuadros(3)
	ok(A.zona_tira().size.y == 0 and not A.tira.visible and cuantas("pkh_charla_nuevos") == 2, "la tira se va sola a los pocos segundos, y no vuelve a salir con el mismo aviso")
	Nube._poner_clave("pkh_canal", "adelantado")
	Nube._beta = -1
	await cuadros(3)
	z = A.zonas()
	ok(z.has("sugerir") and z.has("charla") and (z["charla"] as Rect2).position.y > (z["sugerir"] as Rect2).position.y, "con el acceso activado va debajo de «Sugerir aquí»")
	P.decir("Un texto cualquiera.")
	await cuadros(3)
	ok(not A.con_charla() and not A.zonas().has("charla"), "con un texto abierto se esconde")
	await pasar_textos()
	await cuadros(3)

	# ---------------- 3. La pantalla
	A.pulsar("charla")
	await cuadros(8)
	var p = papel()
	ok(p != null and p.fase == "charla" and M.bloqueado, "el botón abre la charla y para el juego")
	if p == null:
		print("RESULTADO: MAL (%d fallos)" % (fallos + 1))
		get_tree().quit(1)
		return
	ok(p.mensajes.size() == 2 and p.avisos.size() == 1 and str(p.avisos[0]["autor"]) == "Javier" and not p.soy_creador, "trae los dos mensajes y, solo arriba, el aviso de Javier fijado")
	var pl: Dictionary = p.plan()
	ok(pl["fijados"].size() == 1 and (pl["fijados"][0]["r"] as Rect2).end.y <= (pl["lista"] as Rect2).position.y, "el aviso va por encima de la lista")
	var m0: Dictionary = p.mensajes[0]
	ok(m0["autor"] == "Jorge" and m0["hora"] == "02:00" and m0["sitio"] == "Badajoz · Puerta de Palmas" and str(pl["fichas"][0]["chapa"]) == "Badajoz · Puerta de Palmas", "cada mensaje con su autor, su hora y la chapita del sitio (%s · %s)" % [m0["autor"], m0["hora"]])
	var zs: Array = ids(p)
	ok(zs.has("volver") and zs.has("enviar") and not zs.has("modo:aviso") and not zs.has("modo:mensaje"), "quien no es creador no tiene «Aviso fijado»")
	ok(int(Partida.datos["charla_visto"]) == 3 and p.ultimo_id == 3, "queda apuntado en la partida hasta dónde ha leído")
	p.poner_texto("")
	await zona(p, "enviar")
	ok(p.nota_error == Charla.FRASES["corto"] and S.charla.size() == 3, "sin escribir nada no se envía y lo dice")
	p.poner_texto("Vale, voy p'allá")
	await zona(p, "enviar")
	await cuadros(4)
	var fila: Dictionary = S.charla[-1]
	ok(S.charla.size() == 4 and fila["autor"] == "lucia" and fila["texto"] == "Vale, voy p'allá" and fila["mapa"] == str(M.mapa_id) and fila["sitio"] == A.sitio_de(M) and not fila["aviso"], "se envía con el mapa y el sitio puestos solos (%s)" % fila["sitio"])
	pl = p.plan()
	var f_mio: Dictionary = pl["fichas"][-1]
	ok(p.mensajes.size() == 3 and f_mio["mio"] and str(f_mio["autor"]) == "Lucia (tú)" and is_equal_approx((f_mio["r"] as Rect2).end.x, float(pl["wi"])) and (pl["fichas"][0]["r"] as Rect2).position.x == 0.0 and p._texto_escrito() == "", "el mío sale a la derecha, firmado «Lucia (tú)», y el campo se vacía")
	await foto("charla_2_pantalla")
	# Refresco: cada 10 s y solo con la pantalla abierta.
	var antes: int = cuantas("pkh_charla_leer")
	S.charla_enviar("jorge", "2222", {"texto": "Gracias a los dos.", "mapa": "badajoz", "sitio": "Badajoz"})
	p._process(5.0)
	await cuadros(3)
	ok(cuantas("pkh_charla_leer") == antes, "a los 5 segundos no relee")
	p._process(5.5)
	await cuadros(4)
	ok(cuantas("pkh_charla_leer") == antes + 1 and p.mensajes.size() == 4 and str(p.mensajes[-1]["texto"]) == "Gracias a los dos.", "a los 10 relee y aparece lo nuevo")
	ok(cuantas("pkh_charla_nuevos") == 2, "y con la pantalla abierta no se pregunta además por «nuevos»")
	# Cada fallo, con su mensaje, y lo escrito sigue ahí.
	S.charla_espera = true
	p.poner_texto("Otra cosa más")
	await zona(p, "enviar")
	ok(p.nota_error == Charla.FRASES["espera"] and p._texto_escrito() == "Otra cosa más", "«espera»: lo dice y no pierde lo escrito")
	S.charla_espera = false
	S.callados["lucia"] = "2026-12-16T00:50:00+00:00"
	await zona(p, "enviar")
	ok(p.nota_error.contains("16-12 a las 01:50") and p.nota_error.begins_with("Javier te ha quitado la palabra"), "«callado»: dice hasta cuándo (%s)" % p.nota_error)
	S.callados.clear()
	S.cortado = true
	await zona(p, "enviar")
	ok(p.nota_error == Charla.FRASES["sin_conexion"] and p._texto_escrito() == "Otra cosa más", "sin conexión: lo dice y no pierde lo escrito")
	S.cortado = false
	for e in ["largo", "cupo", "no_adelantado", "pin", "bloqueada", "nuevo"]:
		if not Charla.FRASES.has(e) or str(Charla.FRASES[e]).length() < 20:
			ok(false, "hay mensaje claro para «%s»" % e)
	ok(Charla.frase("cupo") != Charla.frase("espera") and Charla.frase("loquesea") == Charla.FRASES["otro"], "hay un mensaje distinto para cada respuesta del servidor")
	# Texto llano.
	p.poner_texto("[b]hola[/b] [url=http://x.y]pincha[/url]\nmás")
	await zona(p, "enviar")
	await cuadros(4)
	ok(str(p.mensajes[-1]["texto"]).contains("[b]hola[/b] [url=http://x.y]pincha[/url]") and not str(p.mensajes[-1]["texto"]).contains("\n") and p.find_children("*", "RichTextLabel", true, false).is_empty() and p.find_children("*", "LinkButton", true, false).is_empty(), "todo es texto llano: los corchetes salen tal cual y no hay enlaces que se abran")
	# No es creador: ni menú ni moderar.
	p._accion("mantener:0")
	await cuadros(2)
	var r_mod = await PanelBeta._transporte("pkh_charla_moderar", {"p_nombre": "lucia", "p_pin": "2222", "p_id": 1, "p_accion": "borrar"})
	ok(p.fase == "charla" and r_mod["estado"] == "no_creador" and not S.charla[0]["borrada"], "una partida marcada no puede borrar ni callar: ni sale el menú ni el servidor la deja")
	await zona(p, "volver")
	await cuadros(4)
	ok(papel() == null and not M.bloqueado and A.charla_nuevos == 0, "al volver se sigue jugando y el globito queda a cero")
	var leidas: int = cuantas("pkh_charla_leer")
	A._llevar_charla(20.0)
	await cuadros(3)
	ok(cuantas("pkh_charla_leer") == leidas, "con la charla cerrada ya no se relee cada 10 segundos")
	var vista: int = int(Partida.datos["charla_visto"])
	var copia: Dictionary = Partida.datos.duplicate(true)
	ok(vista == S._id_charla and Partida.aplicar(copia) and int(Partida.datos["charla_visto"]) == vista, "lo leído se guarda con la partida (%d)" % vista)

	# ---------------- 4. Quien no está marcado no entra aunque lo intente
	Nube.adelantado = false
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	Charla.abrir(P, "casa", "Casa")
	await cuadros(8)
	p = papel()
	ok(p != null and p.fase == "cerrada" and p.motivo == Charla.FRASES["no_adelantado"] and p.mensajes.is_empty() and ids(p) == ["volver"], "si una partida sin marcar llegara a abrirla, el servidor no le da nada y solo puede volver")
	if p != null:
		await zona(p, "volver")
	await cuadros(4)

	# ---------------- 5. Javier (creador)
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	Nube.creador = true
	Nube.probador = true
	Partida.datos["charla_visto"] = 0
	A._llevar_charla(0.1)
	await cuadros(4)
	z = A.zonas()
	ok(z.has("charla") and not z.has("interruptor") and A.charla_nuevos == S.charla.size(), "la cuenta de creador tiene «Charla» sin tener interruptor")
	A.pulsar("charla")
	await cuadros(8)
	p = papel()
	ok(p != null and p.soy_creador and ids(p).has("modo:aviso") and ids(p).has("modo:mensaje") and not p.como_aviso, "el creador tiene el interruptor «Mensaje / Aviso fijado», en «Mensaje»")
	if p != null:
		await zona(p, "modo:aviso")
		p.poner_texto("Mañana abro la Alcazaba por dentro.")
		await zona(p, "enviar")
		await cuadros(4)
		ok(S.charla[-1]["aviso"] and S.charla[-1]["texto"] == "Mañana abro la Alcazaba por dentro." and p.avisos.size() == 2 and str(p.avisos[0]["texto"]) == "Mañana abro la Alcazaba por dentro." and not p.como_aviso, "en «Aviso fijado» lo que envía queda fijado arriba, el más nuevo primero, y vuelve a «Mensaje»")
		S.charla_enviar("lucia", "2222", {"texto": "Yo también quiero avisar", "aviso": true})
		ok(not S.charla[-1]["aviso"], "un aviso mandado por quien no es creador se queda en mensaje normal")
		await p.leer()
		await foto("charla_3_creador")
		# Mantener pulsado el mensaje de Jorge (el primero).
		p._toque = {"activo": true, "zona": "msg:0", "y0": 0.0, "y": 0.0, "tiempo": 0.0, "arrastra": false, "en_lista": true}
		p._process(0.3)
		ok(p.fase == "charla", "un toque corto sobre un mensaje no abre nada")
		p._process(0.3)
		await cuadros(3)
		var rot: Array = []
		for b in p.plan()["menu"]["botones"]:
			rot.append(str(b["rotulo"]))
		ok(p.fase == "menu" and p.elegido == 0 and rot == ["Pasar a sugerencias", "Borrar mensaje", "Callar a Jorge 1 día", "Dejar hablar a Jorge", "Nada"], "manteniendo pulsado sale su menú: %s" % str(rot))
		await foto("charla_4_menu")
		var inst_antes: int = S.instancias.size()
		await zona(p, "hacer:a_sugerencias")
		await cuadros(4)
		ok(S.instancias.size() == inst_antes + 1 and S.instancias[-1]["canal"] == "charla" and S.instancias[-1]["sitio"] == "Badajoz · Puerta de Palmas" and p.fase == "charla" and p.nota_bien == Charla.FRASES_MODERAR["a_sugerencias"], "«Pasar a sugerencias» lo copia a Jugadores con su sitio y lo dice")
		p._accion("mantener:0")
		await zona(p, "hacer:callar")
		await cuadros(4)
		ok(S.callados.has("jorge") and S.charla_enviar("jorge", "2222", {"texto": "hola"})["estado"] == "callado", "«Callar a Jorge 1 día»: Jorge ya no puede escribir")
		p._accion("mantener:0")
		await zona(p, "hacer:descallar")
		await cuadros(4)
		ok(not S.callados.has("jorge"), "«Dejar hablar a Jorge» se lo devuelve")
		var n_antes: int = p.mensajes.size()
		p._accion("mantener:0")
		await zona(p, "hacer:borrar")
		await cuadros(4)
		ok(S.charla[0]["borrada"] and p.mensajes.size() == n_antes - 1 and str(p.mensajes[0]["autor"]) != "Jorge" and p.nota_bien == Charla.FRASES_MODERAR["borrar"], "«Borrar mensaje»: desaparece de la lista")
		# Quitar un aviso fijado: el menú de un aviso trae esa opción.
		var k_aviso := -1
		for i in p.mensajes.size():
			if p.mensajes[i]["aviso"]:
				k_aviso = i
		p._accion("mantener:%d" % k_aviso)
		await cuadros(2)
		ok(p.acciones_menu().has("desfijar"), "el menú de un aviso trae «Quitar el aviso fijado»")
		await zona(p, "hacer:desfijar")
		await cuadros(4)
		ok(p.avisos.size() == 1, "y al quitarlo deja de estar arriba")
		p._accion("mantener:0")
		await zona(p, "nada")
		ok(p.fase == "charla" and p.elegido == -1, "«Nada» cierra el menú sin hacer nada")
		await zona(p, "volver")
	await cuadros(4)
	# Lo borrado desaparece para todos: Lucía ya no lo ve.
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	A._llevar_charla(0.1)
	await cuadros(3)
	A.pulsar("charla")
	await cuadros(8)
	p = papel()
	var esta := false
	var abierta: bool = p != null
	if p != null:
		for m in p.mensajes:
			if str(m["texto"]).begins_with("¿Alguien ha encontrado"):
				esta = true
		await zona(p, "volver")
	ok(abierta and not esta, "lo borrado desaparece para todos")
	await cuadros(4)

	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.simular_web = false
	Nube._beta = -1
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = false
	Nube._recordado = 0
	Partida.datos["charla_visto"] = 0
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
