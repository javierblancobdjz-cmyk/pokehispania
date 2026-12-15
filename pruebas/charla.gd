extends Node
## Prueba de la CHARLA DE LA CUADRILLA (D-POKEHISPANIA-CHARLA-ADELANTADO y D-POKEHISPANIA-CHARLA-MEJOR, 15-12):
##  1. el botón «Charla» solo sale a las partidas marcadas y a la de creador, en la versión que tengan puesta;
##  2. jugando: cada 20 s se dice que se está y dónde; globito, sonidito, tira del aviso y «Silenciar charla»;
##  3. la pantalla: entera, quién está, HOY/AYER, quién escribe, lectura cada 2 s sin mover lo que se lee, los de antes;
##  4. el menú de un mensaje: reacciones, responder, ver dónde está, retar y aceptar; «+»: enseñar alimaña y mi sitio;
##  5. creador: «Aviso fijado» y moderar; 6. todo texto llano, y quien no está marcado no entra aunque lo intente.
## NO toca la red: usa el servidor simulado de pruebas/panel_beta.gd.
## Uso: godot --headless --path . -- --prueba=res://pruebas/charla.gd --guardado=<copia de la partida de humo>

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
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
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

var _vistos := {}

func _apuntar() -> void:
	var t = arriba()
	if (t is Dialogo or t is MenuPausa) and not _vistos.has(t.get_instance_id()):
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
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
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

## Espera hasta que se cumpla (los retos preguntan a la sala cada segundo).
func espera_a(cond: Callable, seg: float = 6.0) -> bool:
	var hasta := Time.get_ticks_msec() + int(seg * 1000)
	while Time.get_ticks_msec() < hasta:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()

func rotulos(p) -> Array:
	var r: Array = []
	for b in p.plan()["menu"]["botones"]:
		r.append(str(b.get("rotulo", b.get("emoji", ""))))
	return r

func id_de(texto: String) -> int:
	for m in S.charla:
		if str(m["texto"]).contains(texto):
			return m["id"]
	return -1

func abre() -> Variant:
	P.acceso.pulsar("charla")
	await cuadros(8)
	return papel()

func tiempo(p, d: float) -> void:
	p._process(d)
	await cuadros(4)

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
	Nube.simulado = S.llamar
	PanelBeta.desfase_min = 60
	Charla.ahora_fijo = float(Time.get_unix_time_from_datetime_string("2026-12-14T01:05:00"))
	Nube.simular_web = true
	Nube._beta = -1
	Nube._poner_clave("pkh_canal", "")
	var A = P.acceso
	Partida.datos["charla_visto"] = 0
	Partida.datos.erase("charla_muda")

	# ---------------- 1. Quién la ve
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = false
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	A._llevar_charla(0.1)
	await cuadros(4)
	ok(not A.con_charla() and not A.zonas().has("charla") and cuantas("pkh_charla_ping") == 0 and cuantas("pkh_charla_nuevos") == 0, "una partida sin marcar no ve el botón «Charla» ni dice nada al servidor")
	P.abrir_menu()
	await cuadros(4)
	ok(en_lista() and not arriba().opciones.any(func(o): return str(o).begins_with("Silenciar charla")), "ni tiene «Silenciar charla» en el Menú")
	P.pulsar("cancelar")
	await cuadros(4)
	S.charla_enviar("jorge", "2222", {"texto": "¿Alguien ha encontrado la entrada a la Alcazaba?", "mapa": "badajoz", "sitio": "Badajoz · Puerta de Palmas"})
	S.charla_enviar("nacho", "2222", {"texto": "Por la Puerta del Capitel, subiendo desde la Plaza Alta", "mapa": "badajoz", "sitio": "Badajoz · Plaza Alta", "responde_a": 1})
	S.charla_enviar(NOMBRE, PIN, {"texto": "Ya está el puente de Palmas nuevo. Decidme si os atascáis en algún sitio de Badajoz.", "mapa": "", "sitio": "", "aviso": true})
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	var pitidos: int = int(Sonido.cuenta.get("charla", 0))
	A._llevar_charla(0.1)
	await cuadros(4)
	var z: Dictionary = A.zonas()
	ok(Nube.canal() == "estable" and A.con_charla() and z.has("charla") and z.has("interruptor") and (z["charla"] as Rect2).position.y > (z["interruptor"] as Rect2).position.y, "la marcada la ve también en la versión normal, debajo del interruptor")
	ok(cuantas("pkh_charla_ping") == 1 and A.charla_nuevos == 3 and int(Sonido.cuenta.get("charla", 0)) == pitidos, "al entrar lo dice una vez y el globito pone 3 nuevos, sin sonar (%d)" % A.charla_nuevos)
	ok(S.pings["lucia"] == {"escribiendo": false, "mapa": str(M.mapa_id), "sitio": A.sitio_de(M), "x": int(M.jx), "y": int(M.jy)}, "y lleva el mapa, el sitio y la casilla")
	var rt: Rect2 = A.zona_tira()
	ok(A.charla_aviso.begins_with("Ya está el puente de Palmas nuevo") and rt.size.y > 0 and A.tira.visible and rt.end.y <= P.marco.size.y and rt.position.y > P.marco.size.y * 0.3, "y sale abajo la tira con el aviso de Javier")
	await foto("charla_1_boton_y_tira")

	# ---------------- 2. Jugando: cada 20 segundos, y lo que suena
	A._llevar_charla(10.0)
	await cuadros(3)
	ok(cuantas("pkh_charla_ping") == 1, "a los 10 segundos no vuelve a preguntar")
	A._llevar_charla(10.5)
	await cuadros(3)
	ok(cuantas("pkh_charla_ping") == 2 and cuantas("pkh_charla_nuevos") == 1 and int(Sonido.cuenta.get("charla", 0)) == pitidos, "a los 20 sí, una vez; sin nada nuevo no suena ni vuelve a mirar los avisos")
	ok(A.zona_tira().size.y == 0 and not A.tira.visible, "la tira se va sola a los pocos segundos")
	S.charla_enviar("jorge", "2222", {"texto": "venga a entrenar alimañas", "mapa": "badajoz", "sitio": "Badajoz"})
	A._llevar_charla(20.5)
	await cuadros(3)
	ok(A.charla_nuevos == 4 and int(Sonido.cuenta.get("charla", 0)) == pitidos + 1 and A.zona_tira().size.y == 0, "llega un mensaje jugando: suena una vez, sube el globito y la tira no repite el mismo aviso")
	P.abrir_menu()
	await cuadros(4)
	ok(en_lista() and arriba().opciones.has("Silenciar charla: no") and not A.con_charla(), "el Menú trae «Silenciar charla: no» (y con algo abierto el botón se esconde)")
	await elige("Silenciar charla")
	ok(A.muda() and en_lista() and arriba().opciones.has("Silenciar charla: sí"), "al tocarlo pasa a «sí»")
	var pingas: int = cuantas("pkh_charla_ping")
	A._llevar_charla(20.5)
	await cuadros(3)
	ok(cuantas("pkh_charla_ping") == pingas + 1, "con el Menú abierto se sigue contando como jugando")
	P.pulsar("cancelar")
	await cuadros(4)
	S.charla_enviar("jorge", "2222", {"texto": "¿quién se viene al Jerte?", "mapa": "badajoz", "sitio": "Badajoz"})
	A._llevar_charla(20.5)
	await cuadros(3)
	ok(A.charla_nuevos == 5 and int(Sonido.cuenta.get("charla", 0)) == pitidos + 1, "silenciada, no suena")
	var copia_m: Dictionary = Partida.datos.duplicate(true)
	ok(Partida.aplicar(copia_m) and A.muda(), "y se guarda con la partida")
	Partida.datos["charla_muda"] = false
	Nube._poner_clave("pkh_canal", "adelantado")
	Nube._beta = -1
	await cuadros(3)
	z = A.zonas()
	ok(z.has("sugerir") and z.has("charla") and (z["charla"] as Rect2).position.y > (z["sugerir"] as Rect2).position.y, "con el acceso activado va debajo de «Sugerir aquí»")

	# ---------------- 3. La pantalla
	S.jugando_ahora = ["lucia", "jorge"]
	S.pings["jorge"] = {"mapa": "badajoz", "sitio": "Badajoz · Puerta de Palmas", "x": 5, "y": 5}
	var marco_antes: Vector2 = P.marco.size
	var p = await abre()
	ok(p != null and p.fase == "charla" and M.bloqueado, "el botón abre la charla y para el juego")
	if p == null:
		print("RESULTADO: MAL (%d fallos)" % (fallos + 1))
		get_tree().quit(1)
		return
	var pl: Dictionary = p.plan()
	var zz: Rect2 = pl["z"]
	ok(zz.size.y >= get_viewport().get_visible_rect().size.y - 1.0 if p._vertical() else zz.size.y == P.marco.size.y, "ocupa la pantalla entera (%d de alto)" % zz.size.y)
	ok(p.mensajes.size() == 4 and p.avisos.size() == 1 and str(p.avisos[0]["autor"]) == "Javier" and not p.soy_creador, "trae los mensajes y, solo arriba, el aviso de Javier fijado")
	ok(pl["fijados"].size() == 1 and (pl["fijados"][0]["r"] as Rect2).end.y <= (pl["lista"] as Rect2).position.y, "el aviso va por encima de la lista")
	ok(p.subtitulo() == "2 jugando ahora · 4 en el acceso", "la cabecera dice cuántos juegan y cuántos hay (%s)" % p.subtitulo())
	var car: Array = p.caritas()
	ok(car.size() >= 3 and car[0]["juega"] and car[1]["juega"] and car.slice(2).all(func(x): return not x["juega"]) and car[2]["autor"] == "Nacho", "las caritas: primero los que juegan y, en gris, quien ha escrito y no está")
	var m0: Dictionary = p.mensajes[0]
	ok(m0["autor"] == "Jorge" and m0["hora"] == "02:00" and str(pl["fichas"][0]["resto"]).begins_with(" · 02:00 · Badajoz"), "cada mensaje con su autor, su hora y su sitio (%s%s)" % [m0["autor"], pl["fichas"][0]["resto"]])
	ok(pl["fichas"][0].get("dia") == "HOY" and not pl["fichas"][1].has("dia") and Charla.rotulo_dia("13-12") == "AYER" and Charla.rotulo_dia("02-12") == "02-12", "el separador dice HOY, AYER o la fecha, una vez por día")
	ok(str(pl["fichas"][1].get("cita", "")).begins_with("Jorge: ¿Alguien ha encontrado"), "una respuesta lleva arriba lo que contesta")
	var zs: Array = ids(p)
	ok(zs.has("volver") and zs.has("enviar") and zs.has("mas") and not zs.has("modo:aviso") and not zs.has("modo:mensaje"), "quien no es creador no tiene «Aviso fijado»")
	ok(int(Partida.datos["charla_visto"]) == 5 and p.ultimo_id == 5, "queda apuntado en la partida hasta dónde ha leído")
	await zona(p, "enviar")
	ok(p.nota_error == Charla.FRASES["corto"] and S.charla.size() == 5, "sin escribir nada no se envía y lo dice")
	p.poner_texto("Vale, voy p'allá")
	S.escriben = ["Nacho"]
	await tiempo(p, 2.1)
	ok(S.pings["lucia"]["escribiendo"] == true and p.nota_texto() == "Nacho está escribiendo…", "mientras escribo, los demás lo saben; y yo veo «Nacho está escribiendo…»")
	S.escriben = ["Nacho", "Jorge"]
	await tiempo(p, 2.1)
	ok(p.nota_texto() == "Nacho y Jorge están escribiendo…", "y si son dos, los dos")
	S.escriben = []
	await zona(p, "enviar")
	await cuadros(4)
	var fila: Dictionary = S.charla[-1]
	ok(fila["autor"] == "lucia" and fila["texto"] == "Vale, voy p'allá" and fila["mapa"] == str(M.mapa_id) and fila["sitio"] == A.sitio_de(M) and not fila["aviso"], "se envía con el mapa y el sitio puestos solos (%s)" % fila["sitio"])
	pl = p.plan()
	var f_mio: Dictionary = pl["fichas"][-1]
	ok(p.mensajes.size() == 5 and f_mio["mio"] and str(f_mio["autor"]) == "Lucia (tú)" and is_equal_approx((f_mio["r"] as Rect2).end.x, float(pl["wi"])) and (pl["fichas"][0]["r"] as Rect2).position.x == 0.0 and p._texto_escrito() == "", "el mío sale a la derecha, firmado «Lucia (tú)», y el campo se vacía")
	# Al momento: cada 2 s, solo lo nuevo, y solo con la pantalla abierta.
	var antes: int = cuantas("pkh_charla_leer")
	S.charla_enviar("jorge", "2222", {"texto": "Gracias a los dos.", "mapa": "badajoz", "sitio": "Badajoz"})
	await tiempo(p, 1.0)
	ok(cuantas("pkh_charla_leer") == antes, "al segundo no relee")
	await tiempo(p, 1.1)
	ok(cuantas("pkh_charla_leer") == antes + 1 and str(p.mensajes[-1]["texto"]) == "Gracias a los dos.", "a los 2 segundos sí, y aparece lo nuevo")
	# Reacción y borrado de otros, sin releer todo.
	S.charla_reaccionar("jorge", "2222", 1, "🐗")
	S.charla_moderar(NOMBRE, PIN, 2, "borrar")
	p.lecturas = 1
	await tiempo(p, 2.1)
	ok(p.mensaje(1)["reacciones"] == [{"emoji": "🐗", "n": 1, "mia": false}] and p.mensaje(2).is_empty(), "entra la reacción de otro y se va lo borrado")
	# Leyendo más arriba, lo que llega no mueve la vista.
	for i in 130:
		S.charla_enviar("nacho" if i % 2 else "jorge", "2222", {"texto": "Mensaje de relleno %d" % i, "mapa": "badajoz", "sitio": "Badajoz"})
	await p.leer(true)
	await cuadros(3)
	p.mover(300.0)
	var y_antes: float = p.plan()["y_lista"]
	S.charla_enviar("jorge", "2222", {"texto": "El último de todos", "mapa": "badajoz", "sitio": "Badajoz"})
	p.lecturas = 1
	await tiempo(p, 2.1)
	ok(str(p.mensajes[-1]["texto"]) == "El último de todos" and absf(float(p.plan()["y_lista"]) - y_antes) < 1.0 and p.nuevos_abajo == 1 and ids(p).has("abajo"), "si estoy leyendo más arriba no se mueve y sale el botón de bajar con un 1")
	await zona(p, "abajo")
	ok(p.desplazo == 0.0 and p.nuevos_abajo == 0 and not ids(p).has("abajo"), "que lleva al último")
	# Los de antes, al subir del todo.
	p.mensajes = p.mensajes.slice(p.mensajes.size() - 60)
	p._cambio += 1
	p.sin_mas = false
	var viejo: int = p.mensajes[0]["id"]
	p.mover(99999.0)
	await cuadros(4)
	ok(p.mensajes.size() == 110 and p.mensajes[0]["id"] < viejo and p.mensajes[50]["id"] == viejo, "al llegar arriba trae los 50 de antes (%d)" % p.mensajes.size())
	for i in 3:
		p.mover(99999.0)
		await cuadros(4)
	ok(p.sin_mas and p.mensajes[0]["id"] == 1, "hasta el primero de todos, y ahí para")
	S.charla = S.charla.filter(func(m): return not str(m["texto"]).begins_with("Mensaje de relleno"))
	p.desplazo = 0.0
	p.mensajes = []
	p.ultimo_id = 0
	await p.leer(true)
	await cuadros(4)

	# ---------------- 4. El menú de un mensaje
	var de_jorge := id_de("venga a entrenar")
	p._toque = {"activo": true, "zona": "msg:%d" % de_jorge, "msg": str(de_jorge), "y0": 0.0, "y": 0.0, "tiempo": 0.0, "arrastra": false, "en_lista": true}
	p._process(0.2)
	ok(p.fase == "charla", "un toque corto sobre un mensaje no abre nada")
	p._process(0.3)
	await cuadros(3)
	ok(p.fase == "menu" and p.elegido == de_jorge and rotulos(p) == ["👍", "😂", "😮", "❤️", "🐗", "🦅", "Responder", "📍 Ver dónde está Jorge", "Retar a Jorge", "Cerrar"], "manteniendo pulsado sale su menú: %s" % str(rotulos(p)))
	var dentro := true
	for b in p.plan()["menu"]["botones"]:
		dentro = dentro and (p.plan()["menu"]["r"] as Rect2).encloses(b["r"]) and (p.plan()["z"] as Rect2).encloses(b["r"])
	ok(dentro, "y cabe entero en la pantalla")
	await foto("charla_3_menu")
	await zona(p, "reac:%d:0" % de_jorge)
	await cuadros(4)
	ok(p.fase == "charla" and p.mensaje(de_jorge)["reacciones"] == [{"emoji": "👍", "n": 1, "mia": true}], "el pulgar queda puesto y marcado como mío")
	S.charla_reaccionar("nacho", "2222", de_jorge, "👍")
	S.charla_reaccionar(NOMBRE, PIN, de_jorge, "🐗")
	await p.leer(true)
	await cuadros(3)
	ok(p.mensaje(de_jorge)["reacciones"] == [{"emoji": "👍", "n": 2, "mia": true}, {"emoji": "🐗", "n": 1, "mia": false}] and ids(p).has("reac:%d:0" % de_jorge), "y se cuentan las de todos: 👍 2, 🐗 1")
	await zona(p, "reac:%d:0" % de_jorge)
	await cuadros(4)
	ok(p.mensaje(de_jorge)["reacciones"][0] == {"emoji": "👍", "n": 1, "mia": false}, "tocar la mía otra vez la quita")
	await zona(p, "reac:%d:0" % de_jorge)
	await cuadros(4)
	# Responder
	p._accion("mantener:%d" % de_jorge)
	await zona(p, "hacer:responder")
	ok(p.responde_a == de_jorge and str(p.plan().get("respuesta_t", "")).begins_with("Respondes a Jorge: venga a entrenar") and ids(p).has("no_responder"), "«Responder» deja la cita encima del campo")
	await foto("charla_4_responder")
	await zona(p, "no_responder")
	ok(p.responde_a == -1 and not p.plan().has("respuesta"), "y se puede quitar con la cruz")
	p._accion("mantener:%d" % de_jorge)
	await zona(p, "hacer:responder")
	p.poner_texto("Yo no soy capaz de pasarme el laberinto")
	p._accion("enviar")
	await cuadros(6)
	ok(S.charla[-1]["responde_a"] == de_jorge and p.mensajes[-1]["responde"] == {"id": de_jorge, "autor": "Jorge", "texto": "venga a entrenar alimañas"} and p.responde_a == -1, "la respuesta sale con su cita")
	p._abrir_teclado(false)
	p._accion("mantener:%d" % p.mensajes[-1]["id"])
	ok(rotulos(p).slice(6) == ["Responder", "Cerrar"], "en un mensaje mío no salen ni «Ver dónde» ni «Retar»")
	p._accion("nada")
	p._accion("mantener:%d" % id_de("quién se viene"))
	S.jugando_ahora = ["lucia"]
	await tiempo(p, 2.1)
	ok(not rotulos(p).has("Retar a Jorge"), "si Jorge deja de jugar, ya no se le puede retar")
	p._accion("nada")
	# «+»: enseñar una alimaña y mi sitio
	S.jugando_ahora = ["lucia", "jorge"]
	S.pings["jorge"] = {"mapa": "badajoz", "sitio": "Badajoz · Puerta de Palmas"}
	await tiempo(p, 2.1)
	await zona(p, "mas")
	ok(p.fase == "mas" and rotulos(p) == ["Enseñar alimaña", "📍 Mi sitio", "Cerrar"], "«+» ofrece enseñar una alimaña y mi sitio")
	p._accion("hacer:mas_sitio")
	await cuadros(6)
	ok(S.charla[-1]["texto"] == "📍 Estoy en %s" % A.sitio_de(M), "«Mi sitio» lo manda: %s" % S.charla[-1]["texto"])
	p.poner_texto("Mira lo que he pillado 😮")
	await zona(p, "mas")
	p._accion("hacer:mas_alimana")
	await cuadros(6)
	var cuantas_hay: int = Partida.datos["equipo"].size() + Partida.datos["caja"].size()
	ok(en_lista() and arriba().opciones.size() == cuantas_hay and p.tapada, "«Enseñar alimaña» da a elegir entre las del equipo y la caja (%d)" % cuantas_hay)
	await foto("charla_5_elegir")
	P.pulsar("aceptar")
	await cuadros(8)
	var ind: Dictionary = Partida.datos["equipo"][0]
	var adj: Dictionary = p.mensajes[-1]["adjunto"]
	ok(adj.get("especie") == ind["especie"] and adj.get("nivel") == int(ind["nivel"]) and p.mensajes[-1]["texto"] == "Mira lo que he pillado 😮" and p._texto_escrito() == "" and not p.tapada and papel() == p, "y va con su ficha y con lo que había escrito (%s nv %d)" % [adj.get("especie"), adj.get("nivel", 0)])
	S.charla_enviar("nacho", "2222", {"texto": "", "adjunto": {"tipo": "alimana", "especie": "no_existe_aqui", "nivel": 7, "mote": ""}, "sitio": "Laberinto de los cerezos", "mapa": "mapa_raro"})
	await p.leer(true)
	await cuadros(3)
	ok(p.mensajes[-1]["adjunto"]["especie"] == "no_existe_aqui", "una alimaña de otra versión no rompe nada")
	await foto("charla_2_pantalla")
	# Ver dónde está
	p._accion("mantener:%d" % de_jorge)
	p._accion("hacer:donde")
	await cuadros(6)
	var reg = arriba()
	ok(reg != p and reg.get("marcado") == "badajoz" and reg.orden[reg.sel] == "badajoz" and reg.textos("badajoz")["linea"] == "Jorge está en Badajoz · Puerta de Palmas.", "«Ver dónde está Jorge» abre el Mapa con su sitio marcado")
	await foto("charla_6_donde")
	var mapa_antes := str(M.mapa_id)
	P.pulsar("aceptar")
	await cuadros(6)
	ok(papel() == p and str(M.mapa_id) == mapa_antes, "desde ahí no se viaja: aceptar vuelve a la charla")
	p._accion("mantener:%d" % p.mensajes[-1]["id"])
	p._accion("hacer:donde")
	await cuadros(4)
	ok(papel() == p and p.nota_error == "Nacho está en «Laberinto de los cerezos», que no sale en tu mapa.", "un sitio que no está en mi mapa se dice, sin abrir nada")
	# Retar: nadie acepta
	p.poner_texto("a medias")
	p._accion("mantener:%d" % de_jorge)
	p._accion("hacer:retar")
	await cuadros(10)
	var reto: Dictionary = S.charla[-1]
	ok(reto["adjunto"] == {"tipo": "reto", "codigo": "AB2C", "para": "jorge"} and reto["texto"] == "¡Te reto a un combate, Jorge!" and S.salas.has("AB2C"), "«Retar a Jorge» abre una sala y manda el reto a la charla")
	ok(papel() == null and arriba() != null and str(arriba().get("texto")).begins_with("Esperando a que Jorge"), "y se queda esperando")
	P.pulsar("cancelar")
	await cuadros(10)
	p = papel()
	ok(p != null and p.nota_error == "Jorge no ha aceptado el reto." and p._texto_escrito() == "a medias" and S.salas["AB2C"]["cerrada"], "si me canso de esperar vuelvo a la charla, con lo escrito, y la sala se cierra")
	# Retar: Jorge acepta
	p._accion("mantener:%d" % de_jorge)
	p._accion("hacer:retar")
	await cuadros(10)
	Nube.llamar("pkh_sala_unirse", {"p_codigo": "AB3C", "p_nombre": "Jorge"})
	ok(await espera_a(func(): return (arriba() is Dialogo or arriba() is MenuPausa) and str(arriba().paginas).contains("Conectado con Jorge")), "si acepta, los dos entran en la sala")
	await pasar_textos()
	ok(en_lista() and arriba().opciones.has("Proponer combate"), "la de siempre: proponer combate")
	await elige("Desconectar")
	await pasar_textos()
	await cuadros(4)
	ok(P.pila.is_empty() and not M.bloqueado and not Red.activo, "al acabar se vuelve al juego")
	# A mí me retan
	S.charla_enviar("jorge", "2222", {"texto": "¡Te reto a un combate, Lucia!", "adjunto": {"tipo": "reto", "codigo": "AB4C", "para": "lucia"}})
	var reto_a_mi: int = S.charla[-1]["id"]
	S.charla_enviar("jorge", "2222", {"texto": "¡Te reto a un combate, Nacho!", "adjunto": {"tipo": "reto", "codigo": "AB5C", "para": "nacho"}})
	S.llamar("pkh_sala_crear", {"p_nombre": "Jorge"})
	p = await abre()
	ok(ids(p).has("aceptar_reto:%d" % reto_a_mi) and not ids(p).has("aceptar_reto:%d" % S.charla[-1]["id"]), "el reto que es para mí trae «Aceptar reto»; el que es para otro, no")
	await foto("charla_7_reto")
	await zona(p, "aceptar_reto:%d" % reto_a_mi)
	ok(await espera_a(func(): return (arriba() is Dialogo or arriba() is MenuPausa) and str(arriba().paginas).contains("Conectado con Jorge")), "«Aceptar reto» entra en su sala")
	await pasar_textos()
	await elige("Desconectar")
	await pasar_textos()
	await cuadros(4)
	p = await abre()
	ok(not ids(p).has("aceptar_reto:%d" % reto_a_mi), "un reto ya jugado no se puede volver a aceptar")
	S.charla_enviar("jorge", "2222", {"texto": "Otro", "adjunto": {"tipo": "reto", "codigo": "ZZ9Z", "para": "lucia"}})
	await p.leer(true)
	await cuadros(3)
	await zona(p, "aceptar_reto:%d" % S.charla[-1]["id"])
	await cuadros(10)
	p = papel()
	ok(p != null and p.nota_error == Charla.FRASES_RETO["no_existe"] and not ids(p).has("aceptar_reto:%d" % S.charla[-1]["id"]), "si quien reta se ha ido, se dice y el botón se quita")
	S.charla_enviar("jorge", "2222", {"texto": "Uno más", "adjunto": {"tipo": "reto", "codigo": "ZZ8Z", "para": "lucia"}})
	await p.leer(true)
	var hora: float = Charla.ahora_fijo
	Charla.ahora_fijo += 3600.0
	ok(not p.se_puede_aceptar(p.mensajes[-1]), "y a la hora un reto está pasado")
	Charla.ahora_fijo = hora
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
	p.nota_error = ""
	for i in 3:
		await tiempo(p, 2.1)
	ok(p.caido and p.nota_texto().begins_with("Sin conexión") and p.mensajes.size() > 5, "si se corta del todo lo avisa y lo leído sigue a la vista")
	S.cortado = false
	await tiempo(p, 2.1)
	ok(not p.caido, "y al volver la conexión se quita")
	for e in ["largo", "cupo", "no_adelantado", "pin", "bloqueada", "nuevo"]:
		if not Charla.FRASES.has(e) or str(Charla.FRASES[e]).length() < 20:
			ok(false, "hay mensaje claro para «%s»" % e)
	ok(Charla.frase("cupo") != Charla.frase("espera") and Charla.frase("cupo").contains("200") and Charla.frase("loquesea") == Charla.FRASES["otro"], "hay un mensaje distinto para cada respuesta del servidor")
	p.poner_texto("[b]hola[/b] [url=http://x.y]pincha[/url]\nmás")
	await zona(p, "enviar")
	await cuadros(4)
	ok(str(p.mensajes[-1]["texto"]).contains("[b]hola[/b] [url=http://x.y]pincha[/url]") and not str(p.mensajes[-1]["texto"]).contains("\n") and p.find_children("*", "RichTextLabel", true, false).is_empty() and p.find_children("*", "LinkButton", true, false).is_empty(), "todo es texto llano: los corchetes salen tal cual y no hay enlaces que se abran")
	# No es creador: ni lo ve ni el servidor le deja.
	p._accion("mantener:%d" % de_jorge)
	var acc: Array = p.acciones_menu().map(func(a): return a["accion"])
	var r_mod = await PanelBeta._transporte("pkh_charla_moderar", {"p_nombre": "lucia", "p_pin": "2222", "p_id": 1, "p_accion": "borrar"})
	ok(not acc.has("borrar") and not acc.has("callar") and not acc.has("a_sugerencias") and r_mod["estado"] == "no_creador" and not S.charla[0]["borrada"], "una partida marcada no puede borrar ni callar")
	p._accion("nada")
	await zona(p, "volver")
	await cuadros(4)
	ok(papel() == null and not M.bloqueado and A.charla_nuevos == 0 and P.marco.size == marco_antes and (P.panel == null or P.panel.visible == (Partida.manejo == "panel")), "al volver se sigue jugando, la pantalla queda como estaba y el globito a cero")
	var leidas: int = cuantas("pkh_charla_leer")
	A._llevar_charla(20.5)
	await cuadros(3)
	ok(cuantas("pkh_charla_leer") == leidas and A.charla_nuevos == 0, "con la charla cerrada ya no se relee")
	var vista: int = int(Partida.datos["charla_visto"])
	var copia: Dictionary = Partida.datos.duplicate(true)
	ok(vista == S._id_charla and Partida.aplicar(copia) and int(Partida.datos["charla_visto"]) == vista, "lo leído se guarda con la partida (%d)" % vista)

	# ---------------- Quien no está marcado no entra aunque lo intente
	Nube.adelantado = false
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	Charla.abrir(P, "casa", "Casa")
	await cuadros(8)
	p = papel()
	ok(p != null and p.fase == "cerrada" and p.motivo == Charla.FRASES["no_adelantado"] and p.mensajes.is_empty() and p.jugando.is_empty() and ids(p) == ["volver"], "si una partida sin marcar llegara a abrirla, el servidor no le da nada y solo puede volver")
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
	ok(z.has("charla") and not z.has("interruptor") and A.charla_nuevos == S.charla.filter(func(m): return not m["borrada"]).size(), "la cuenta de creador tiene «Charla» sin tener interruptor")
	p = await abre()
	ok(p != null and p.soy_creador and ids(p).has("modo:aviso") and ids(p).has("modo:mensaje") and not p.como_aviso, "el creador tiene el interruptor «Mensaje / Aviso fijado», en «Mensaje»")
	if p != null:
		await zona(p, "modo:aviso")
		p.poner_texto("Mañana abro la Alcazaba por dentro.")
		await zona(p, "enviar")
		await cuadros(4)
		ok(S.charla[-1]["aviso"] and p.avisos.size() == 2 and str(p.avisos[0]["texto"]) == "Mañana abro la Alcazaba por dentro." and not p.como_aviso, "en «Aviso fijado» lo que envía queda fijado arriba, el más nuevo primero, y vuelve a «Mensaje»")
		S.charla_enviar("lucia", "2222", {"texto": "Yo también quiero avisar", "aviso": true})
		ok(not S.charla[-1]["aviso"], "un aviso mandado por quien no es creador se queda en mensaje normal")
		await p.leer()
		p._accion("mantener:%d" % de_jorge)
		await cuadros(3)
		ok(rotulos(p).slice(6) == ["Responder", "📍 Ver dónde está Jorge", "Pasar a sugerencias", "Borrar mensaje", "Callar a Jorge 1 día", "Dejar hablar a Jorge", "Cerrar"], "su menú trae además moderar, y no retar: %s" % str(rotulos(p).slice(6)))
		dentro = true
		for b in p.plan()["menu"]["botones"]:
			dentro = dentro and (p.plan()["z"] as Rect2).encloses(b["r"])
		ok(dentro, "y cabe entero")
		await foto("charla_8_creador")
		var inst_antes: int = S.instancias.size()
		await zona(p, "hacer:a_sugerencias")
		await cuadros(4)
		ok(S.instancias.size() == inst_antes + 1 and S.instancias[-1]["canal"] == "charla" and p.fase == "charla" and p.nota_bien == Charla.FRASES_MODERAR["a_sugerencias"], "«Pasar a sugerencias» lo copia a Jugadores con su sitio y lo dice")
		p._accion("mantener:%d" % de_jorge)
		await zona(p, "hacer:callar")
		await cuadros(4)
		ok(S.callados.has("jorge") and S.charla_enviar("jorge", "2222", {"texto": "hola"})["estado"] == "callado", "«Callar a Jorge 1 día»: Jorge ya no puede escribir")
		p._accion("mantener:%d" % de_jorge)
		await zona(p, "hacer:descallar")
		await cuadros(4)
		ok(not S.callados.has("jorge"), "«Dejar hablar a Jorge» se lo devuelve")
		p._accion("mantener:1")
		await zona(p, "hacer:borrar")
		await cuadros(4)
		ok(S.charla[0]["borrada"] and p.mensaje(1).is_empty() and p.nota_bien == Charla.FRASES_MODERAR["borrar"], "«Borrar mensaje»: desaparece de la lista")
		p._accion("mantener:%d" % id_de("Mañana abro"))
		await cuadros(2)
		await zona(p, "hacer:desfijar")
		await cuadros(4)
		ok(p.avisos.size() == 1, "un aviso trae «Quitar el aviso fijado», y deja de estar arriba")
		await zona(p, "volver")
	await cuadros(4)
	# Lo borrado desaparece para todos: Lucía ya no lo ve.
	Nube.creador = false
	Nube.probador = false
	Nube.adelantado = true
	Partida.datos["nube"] = {"nombre": "lucia", "pin": "2222"}
	A._llevar_charla(0.1)
	await cuadros(3)
	p = await abre()
	ok(p != null and p.mensaje(1).is_empty() and not p.mensajes.is_empty(), "lo borrado desaparece para todos")
	if p != null:
		await zona(p, "volver")
	await cuadros(4)

	PanelBeta.servidor = Callable()
	Nube.simulado = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Charla.ahora_fijo = -1.0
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
