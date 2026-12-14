extends Node
## Prueba del ACCESO ADELANTADO (D-POKEHISPANIA-ACCESO-ADELANTADO, 15-12):
##  1. el interruptor solo sale en las partidas marcadas, nunca a las de creador, y se esconde en diálogos;
##  2. tocarlo guarda, cambia de canal, pide la recarga y deja dicho que se siga con la misma partida;
##  3. si la partida pierde la marca, vuelve a la versión de todos; la probadora va siempre a «pruebas»;
##  4. «Sugerir aquí»: la hoja con el sitio puesto solo, tres asuntos, envío y los mensajes de cada fallo;
##  5. el panel: chapa del asunto, casilla, filtro y «Ir allí»;
##  6. partida segura: al abrirla con el otro paquete no se pierde nada y, si el sitio no vale, se amanece en casa.
## NO toca la red: usa el servidor simulado de pruebas/panel_beta.gd y hace de navegador con claves en memoria.
## Uso: godot --headless --path . -- --prueba=res://pruebas/acceso_adelantado.gd --guardado=<copia de la partida de humo>

const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Instancia = preload("res://codigo/instancia.gd")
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
	return t if t != null and t.get_script() == Instancia else null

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
	S.cuenta("lucia", "2222", false)
	S.cuenta("normal", "1111", false)
	S.adelantadas[S._clave("lucia")] = true
	S.adelantadas[S._clave(NOMBRE)] = true
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Nube.simular_web = true
	Nube._beta = -1
	var A = P.acceso
	ok(A != null, "el interruptor está instalado")

	# ---------------- 1. Quién lo ve
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = false
	Nube._recordado = 0
	await cuadros(3)
	ok(not A.con_interruptor() and A.zonas().is_empty() and not A.visible, "una partida sin marcar no ve ni interruptor ni «Sugerir aquí»")
	Nube.adelantado = true
	await cuadros(3)
	var z: Dictionary = A.zonas()
	ok(A.con_interruptor() and z.has("interruptor") and not z.has("sugerir") and not A.activado() and A.visible, "la partida marcada ve el interruptor, en «Desactivado», y todavía no «Sugerir aquí»")
	await foto("acceso_1_desactivado")
	var r: Rect2 = z.get("interruptor", Rect2())
	ok(r.end.x <= P.marco.size.x and r.position.y >= 0 and r.position.y < 40 and r.position.x > P.marco.size.x / 2.0, "está arriba a la derecha (%s)" % str(r))
	P.decir("Un texto cualquiera.")
	await cuadros(3)
	ok(not A.con_interruptor() and not A.visible, "con un texto abierto se esconde")
	await pasar_textos()
	await cuadros(3)
	Nube.probador = true
	await cuadros(2)
	ok(not A.con_interruptor(), "la cuenta de creador o probadora no lleva interruptor")
	Nube.probador = false

	# ---------------- 2. Tocarlo
	var recargas := [0]
	Nube.recarga_pedida.connect(func(): recargas[0] += 1)
	var pasos_antes := int(Partida.datos.get("pasos", 0))
	Partida.datos["pasos"] = pasos_antes + 7
	await A.pulsar("interruptor")
	await cuadros(2)
	var guardada = JSON.parse_string(FileAccess.get_file_as_string(Partida.ruta_guardado))
	ok(recargas[0] == 1 and Nube.canal() == "adelantado" and Nube.en_beta(), "al tocarlo cambia al canal «adelantado» y pide recargar el juego")
	ok(typeof(guardada) == TYPE_DICTIONARY and int(guardada.get("pasos", -1)) == pasos_antes + 7, "antes ha guardado la partida")
	ok(Nube.tomar_seguir() and not Nube.tomar_seguir(), "y deja dicho, una sola vez, que se siga con la misma partida sin pasar por la entrada")
	await cuadros(3)
	z = A.zonas()
	ok(A.activado() and z.has("interruptor") and z.has("sugerir") and (z["sugerir"] as Rect2).position.y > (z["interruptor"] as Rect2).position.y, "activado: el interruptor dice «Activado» y debajo sale «Sugerir aquí»")
	await foto("acceso_2_activado")
	ok(not Nube.creador and not Nube.probador, "y la partida sigue sin poderes de creador")
	await A.pulsar("interruptor")
	ok(recargas[0] == 2 and Nube.canal() == "estable" and not Nube.en_beta(), "tocarlo otra vez vuelve a la versión normal")
	Nube.tomar_seguir()

	# ---------------- 3. Lo que manda el servidor
	Nube._poner_clave("pkh_canal", "adelantado")
	Nube._beta = -1
	Nube.adelantado = true
	ok(Nube.canal_debido() == "adelantado", "partida marcada y con el acceso activado: se queda en «adelantado»")
	Nube.adelantado = false
	ok(Nube.canal_debido() == "estable", "si pierde la marca le toca la versión de todos")
	Nube.ajustar_canal()
	ok(recargas[0] == 3 and Nube.canal() == "estable" and not Nube.con_acceso(), "y al cargarla vuelve sola a la normal, ya sin interruptor")
	Nube.tomar_seguir()
	Nube.probador = true
	Nube.adelantado = true
	ok(Nube.canal_debido() == "pruebas", "la cuenta de creador sigue yendo a «pruebas», tenga o no la marca")
	Nube.probador = false
	var rc: Dictionary = {"estado": "ok", "adelantado": true}
	ok(Nube._es_adelantado(rc) and not Nube._es_adelantado({"estado": "ok"}) and not Nube._es_adelantado({"estado": "ok", "adelantado": "true"}) and not Nube._es_adelantado({"estado": "pin", "adelantado": true}), "la marca solo vale si el servidor contesta bien y dice adelantado: true")

	# ---------------- 4. «Sugerir aquí»
	Nube._poner_clave("pkh_canal", "adelantado")
	Nube._beta = -1
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	await cuadros(3)
	A.pulsar("sugerir")
	await cuadros(6)
	var p = papel()
	ok(p != null and p.modo == "sugerencia" and M.bloqueado, "«Sugerir aquí» abre la hoja y para el juego")
	if p != null:
		var zs: Array = ids(p)
		ok(p.mapa == str(M.mapa_id) and p.sx == int(M.jx) and p.sy == int(M.jy) and p.sitio != "" and p._nombre_firma() == "%s · casilla %d, %d" % [p.sitio, M.jx, M.jy], "trae puesto solo el sitio: «%s»" % p._nombre_firma())
		ok(zs.has("asunto:mapa") and zs.has("asunto:algo_falla") and zs.has("asunto:idea") and not zs.has("casilla") and p.asunto == "mapa", "tres asuntos (El mapa, Algo falla, Una idea) y sin casilla de «Anónimo»")
		ok(p.tx("entregar") == "Enviar a Javier" and p.tx("cabecera") == "SUGERIR AQUÍ", "con sus rótulos: «Enviar a Javier»")
		p.poner_texto("ab")
		await zona(p, "entregar")
		ok(p.fase == "papel" and p.nota_error == Instancia.FRASES_SUGERENCIA["corto"], "con menos de tres letras no se manda y lo dice")
		await zona(p, "asunto:algo_falla")
		p.poner_texto("En el puente me quedo atascado contra la farola y no paso.")
		var antes: int = S.instancias.size()
		await foto("acceso_3_hoja")
		await zona(p, "entregar")
		await foto("acceso_4_enviada")
		var fila: Dictionary = S.instancias[-1] if S.instancias.size() > antes else {}
		ok(p.fase == "registrada" and not fila.is_empty() and fila["asunto"] == "algo_falla" and fila["canal"] == "adelantado" and fila["mapa"] == str(M.mapa_id) and int(fila["x"]) == int(M.jx) and int(fila["y"]) == int(M.jy) and fila["sitio"] == p.sitio and fila["firma"] == S._clave("lucia"), "se envía firmada, con el asunto, el mapa, el sitio y la casilla")
		ok(str(p.ultimo_envio["p_datos"]["sello"]) == PanelBeta.sello_propio() and S.llamadas[-1] == "pkh_sugerencia_enviar", "por la función pkh_sugerencia_enviar, con el sello de la versión")
		await zona(p, "vale")
		await cuadros(4)
		ok(papel() == null and not M.bloqueado, "al cerrar se sigue jugando")
	# los fallos, cada uno con su mensaje
	for caso in [["espera", "lucia", "2222"], ["no_adelantado", "normal", "1111"], ["pin", "lucia", "0000"]]:
		S.espera_activa = caso[0] == "espera"
		Partida.datos["nube"] = {"nombre": caso[1], "pin": caso[2]}
		A.pulsar("sugerir")
		await cuadros(6)
		p = papel()
		if p == null:
			ok(false, "la hoja se abre para el caso «%s»" % caso[0])
			continue
		p.poner_texto("Que haya un pescador en el puente romano.")
		await zona(p, "entregar")
		ok(p.fase == "papel" and p.nota_error == Instancia.FRASES_SUGERENCIA[caso[0]] and p.texto_escrito_para_prueba() != "", "«%s»: no se envía, lo dice claro y lo escrito sigue ahí" % caso[0])
		await zona(p, "otro_dia")
		await cuadros(4)
	S.espera_activa = false
	S.cortado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	A.pulsar("sugerir")
	await cuadros(6)
	p = papel()
	if p != null:
		p.poner_texto("Sin conexión, a ver qué dice.")
		await zona(p, "entregar")
		ok(p.nota_error == Instancia.FRASES_SUGERENCIA["sin_conexion"], "sin conexión: lo dice y no pierde lo escrito")
		await zona(p, "otro_dia")
		await cuadros(4)
	S.cortado = false
	# una del Ayuntamiento, para el filtro
	S.instancia_entregar("normal", "1111", "me_gusta", "Me gusta el Guadiana.", "ayuntamiento", "x")

	# ---------------- 5. El panel de Javier
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	Nube.creador = true
	Nube.probador = true
	await cuadros(3)
	ok(not A.con_interruptor() and A.zonas().has("sugerir"), "la cuenta de creador, sin interruptor, sí tiene «Sugerir aquí»")
	var sitio_sug := str(S.instancias[0]["sitio"])
	var mapa_sug := str(S.instancias[0]["mapa"])
	var x_sug := int(S.instancias[0]["x"])
	var y_sug := int(S.instancias[0]["y"])
	M.cargar_mapa("casa", 4, 4, "abajo")
	await cuadros(3)
	PanelBeta.abrir(P)
	await cuadros(6)
	var pan = panel()
	ok(pan != null and pan.fase == "lista", "el creador abre el panel")
	if pan != null:
		await zona(pan, "pestana:jugadores")
		ok(pan.jug_lista.size() == 2 and pan.jug_todas.size() == 2 and ids(pan).has("filtro") and pan.nombre_filtro() == "Todas", "«Jugadores» trae las dos y la línea del filtro, en «Todas»")
		await foto("acceso_5_panel")
		var sug: Dictionary = {}
		var k_sug := -1
		for i in pan.jug_lista.size():
			if str(pan.jug_lista[i]["canal"]) == "adelantado":
				sug = pan.jug_lista[i]
				k_sug = i
		ok(not sug.is_empty() and sug["asunto"] == "algo_falla" and sug["sitio"] == sitio_sug and int(sug["x"]) == x_sug and int(sug["y"]) == y_sug, "la sugerencia llega con su asunto, su sitio y su casilla")
		var m: Dictionary = pan._medir_jugador(sug, k_sug, 800.0, 1.2)
		var textos := ""
		for pz in m["piezas"]:
			textos += str(pz.get("texto", "")) + " | "
		ok(textos.contains("ALGO FALLA") and textos.contains("casilla %d, %d" % [x_sug, y_sug]) and textos.contains("adelantado") and textos.contains(sitio_sug), "la tarjeta enseña la chapa, el sitio, la casilla y «adelantado»: %s" % textos.substr(0, 150))
		ok(PanelBeta.CHAPAS_ASUNTO["mapa"] == "EL MAPA" and PanelBeta.CHAPAS_ASUNTO["idea"] == "UNA IDEA" and PanelBeta.TEMA["chapa_mapa"] == PanelBeta.TEMA["oliva"] and PanelBeta.TEMA["chapa_idea"] == PanelBeta.TEMA["pizarra"] and PanelBeta.TEMA["chapa_algo_falla"] == PanelBeta.TEMA["teja"], "chapas: el mapa en oliva, algo falla en teja, una idea en pizarra")
		var bot: Array = []
		for b in m["botones"]:
			bot.append(str(b["id"]).split(":")[0])
		ok(bot == ["leido", "ir", "almac"], "con sus tres botones: Leído, Ir allí y Mandar al Mac (%s)" % str(bot))
		await zona(pan, "filtro")
		ok(pan.nombre_filtro() == "Acceso adelantado" and pan.jug_lista.size() == 1 and str(pan.jug_lista[0]["canal"]) == "adelantado", "filtro «Acceso adelantado»: solo la sugerencia")
		var vistos_f: Array = []
		for i in 6:
			await zona(pan, "filtro")
			vistos_f.append(pan.nombre_filtro())
			if pan.nombre_filtro() == "Todas":
				break
		ok(vistos_f.back() == "Todas" and vistos_f.size() >= 2 and pan.jug_lista.size() == 2, "después, un filtro por pueblo y vuelta a «Todas»: %s" % str(vistos_f))
		await zona(pan, "filtro")   # Acceso adelantado otra vez: la sugerencia es la 0
		pan._accion("ir:0")
		await cuadros(6)
		ok(panel() == null and str(M.mapa_id) == mapa_sug and absi(int(M.jx) - x_sug) + absi(int(M.jy) - y_sug) <= 2, "«Ir allí» cierra el panel y deja la partida en ese mapa y esa casilla (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	for i in 6:
		if P.pila.is_empty():
			break
		P.pulsar("cancelar")
		await cuadros(4)

	# ---------------- 6. Partida segura al cambiar de paquete
	Nube.creador = false
	Nube.probador = false
	Nube._poner_clave("pkh_canal", "")
	Nube._beta = -1
	var base: Dictionary = Partida.datos.duplicate(true)
	base["mapa"] = "casa"
	base["x"] = 4
	base["y"] = 4
	base["objetos"]["cosa_que_aqui_no_existe"] = 3
	base["misiones"]["mision_que_aqui_no_existe"] = "activa"
	base["banderas"]["marca_que_aqui_no_existe"] = true
	var otro_mapa := "badajoz"
	var caso1: Dictionary = base.duplicate(true)
	caso1["mapa"] = otro_mapa
	caso1["x"] = 5
	caso1["y"] = 5
	caso1["mapas_de"] = "pruebas"
	caso1["huella"] = "una huella que no es la de aquí"
	ok(Partida.aplicar(caso1) and str(Partida.datos["mapa"]) == str(Datos.cfg("mapa_inicial", "casa")) and Partida.movida_de_sitio, "guardada en el otro paquete, en un mapa que aquí tiene otra forma: amanece en casa y se avisa")
	ok(int(Partida.datos["objetos"].get("cosa_que_aqui_no_existe", 0)) == 3 and str(Partida.datos["misiones"].get("mision_que_aqui_no_existe", "")) == "activa" and Partida.bandera("marca_que_aqui_no_existe") and Partida.datos["equipo"].size() == base["equipo"].size(), "y no pierde nada: ni objetos, ni misiones, ni marcas que este paquete no conoce, ni el equipo")
	ok(str(Partida.datos["mapas_de"]) == "estable" and str(Partida.datos["huella"]) == Datos.huella(str(Partida.datos["mapa"])), "la partida queda apuntada como de este paquete")
	var caso2: Dictionary = caso1.duplicate(true)
	caso2["huella"] = Datos.huella(otro_mapa)
	ok(Partida.aplicar(caso2) and str(Partida.datos["mapa"]) == otro_mapa and not Partida.movida_de_sitio, "del otro paquete pero con el mapa igual: se queda donde estaba")
	var caso3: Dictionary = caso1.duplicate(true)
	caso3["mapas_de"] = "estable"
	ok(Partida.aplicar(caso3) and str(Partida.datos["mapa"]) == otro_mapa and not Partida.movida_de_sitio, "del mismo paquete, aunque el mapa haya cambiado: se queda (como siempre)")
	var caso4: Dictionary = caso1.duplicate(true)
	caso4["mapa"] = "mapa_que_aqui_no_existe"
	ok(Partida.aplicar(caso4) and str(Partida.datos["mapa"]) == str(Datos.cfg("mapa_inicial", "casa")), "en un mapa que aquí no existe: amanece en casa")
	var caso5: Dictionary = base.duplicate(true)
	caso5.erase("mapas_de")
	caso5.erase("huella")
	caso5["mapa"] = otro_mapa
	caso5["x"] = 5
	caso5["y"] = 5
	Partida.datos["banderas"]["badajoz_a11"] = true
	caso5["banderas"]["badajoz_a11"] = true
	ok(Partida.aplicar(caso5) and not Partida.movida_de_sitio, "una partida de antes, sin apuntar: se abre como siempre")
	Partida.aplicar(base)

	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.simular_web = false
	Nube._beta = -1
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = false
	Nube._recordado = 0
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
