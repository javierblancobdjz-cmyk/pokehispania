extends Node
## Prueba de «Nuevo en tu beta» (D-POKEHISPANIA-NOVEDADES-BETA, 14-12). Con datos de mentira, no con los de verdad:
##  1. la beta lleva su número de subida («v9.9.3 beta») y los jugadores no lo ven;
##  2. dos subidas seguidas sin abrir salen juntas, la más nueva arriba; con la hoja vista no vuelve a salir;
##  3. sin la marca de creador, o fuera de la beta, no sale;
##  4. la hoja: título, cada punto con qué es, dónde y qué mirar, «Ver en el Panel» y «¡A probar!»;
##  5. «Llévame allí» deja en el mapa del punto; un punto sin mapa dice desde dónde se prueba;
##  6. se vuelve a ver en Modo creador > Decidir y corregir > «Novedades de la beta»;
##  7. las líneas de verdad de la subida que toca están escritas y caben.
## Uso: godot --headless --path . -- --prueba=res://pruebas/novedades_beta.gd --guardado=<copia de la partida de humo>
##      con ventana (--resolution 540x1170 --tactil=1) y --cap=<carpeta> deja capturas.

const Dialogo = preload("res://codigo/dialogo.gd")
const Version = preload("res://codigo/version.gd")
const NB = preload("res://codigo/novedades_beta.gd")
const Creador = preload("res://codigo/creador.gd")
const TMP := "res://pruebas/_tmp/novedades_beta_vistas.json"

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 3) -> void:
	for i in n:
		await get_tree().process_frame

func ok(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func hoja_abierta() -> bool:
	var t = arriba()
	return t is Dialogo and t.extra.has("creador") and str(t.extra["creador"]["titulo"]).begins_with("Nuevo en tu beta")

func cerrar_todo() -> void:
	for i in 20:
		if arriba() == null:
			return
		P.pulsar("atras")
		await cuadros(3)

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	await cuadros(6)
	for i in 30:
		if arriba() == null:
			break
		P.pulsar("aceptar")
		await cuadros()
	M.sin_encuentros = 99999
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pruebas/_tmp"))
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	var mapa0: String = M.mapa_id

	# Datos de mentira: versión 9.9, tres subidas (la 2 sin apuntar nada no cuenta).
	Version.numero_de_prueba = "9.9"
	Version.beta_de_prueba = 1
	NB.ruta_vistas = TMP
	NB.datos_de_prueba = {
		"9.9.1": [{"que": "Cosa uno", "donde": "En la plaza de Olivenza.", "mirar": "Que se vea bien.", "mapa": "olivenza 17,3"}],
		"9.9.3": [{"que": "Cosa tres", "donde": "En el Menú, arriba.", "mirar": "Que no se corte."},
			{"que": "Cosa tres bis", "donde": "En las Vegas.", "mirar": "En el móvil de verdad.", "mapa": "vegas 19,6"}],
		"9.8.5": [{"que": "De otra versión", "donde": "x", "mirar": "y"}],
	}

	# 1. El número.
	Nube._beta = 1
	Version.beta_de_prueba = 3
	ok(Version.corta() == "v9.9.3 beta" and Version.numero_beta() == "9.9.3", "la beta se llama «%s»" % Version.corta())
	Nube._beta = 0
	ok(Version.corta() == "v9.9", "y para todos, «%s»: los jugadores no ven el tercer número" % Version.corta())

	# 3. Sin marca o fuera de la beta no sale.
	Nube._beta = 1
	Nube.creador = false
	ok(not NB.toca(), "sin la marca de creador no toca")
	NB.al_entrar(P)
	await cuadros(8)
	ok(not hoja_abierta(), "y no sale")
	Nube.creador = true
	Nube._beta = 0
	ok(not NB.toca(), "con la marca pero en la versión de todos, tampoco")
	Nube._beta = 1

	# 2. Varias subidas sin abrir: juntas, la más nueva arriba.
	ok(NB.subidas(true) == ["9.9.3", "9.9.1"], "dos subidas sin ver (la 2 no traía nada y la 9.8.5 es de otra versión): %s" % str(NB.subidas(true)))
	ok(NB.toca(), "con la marca, en la beta y sin haberla visto: toca")
	NB.al_entrar(P)
	for i in 40:
		await cuadros(2)
		if hoja_abierta():
			break
	ok(hoja_abierta(), "al entrar en la partida sale sola la hoja")
	var t = arriba()
	if hoja_abierta():
		var h: Dictionary = t.extra["creador"]
		var fl: Array = h["filas"]
		# 4. La hoja.
		ok(str(h["titulo"]) == "Nuevo en tu beta · v9.9.3", "título: «%s»" % str(h["titulo"]))
		ok(fl.size() == 7 and str(fl[0]["titulo"]) == "Cosa tres" and str(fl[2]["titulo"]) == "Cosa tres bis" and str(fl[4]["titulo"]) == "Cosa uno",
			"los tres puntos, los de la subida más nueva arriba")
		ok(str(fl[0]["ayuda"]) == "Dónde: En el Menú, arriba." and str(fl[1]["titulo"]) == "Qué mirar" and str(fl[1]["ayuda"]) == "Que no se corte.", "cada punto dice dónde probarlo y qué mirar")
		ok(str(fl[0]["bloque"]) == "v9.9.3 · 1 de 2" and str(fl[2]["bloque"]) == "v9.9.3 · 2 de 2" and str(fl[4]["bloque"]) == "v9.9.1 · 1 de 1", "numerados por subida (1 de 2, 2 de 2…)")
		ok(str(fl[6]["titulo"]) == "Ver en el Panel" and str(t.opciones.back()) == "¡A probar!", "abajo, «Ver en el Panel» y el botón «¡A probar!»")
		ok(M.bloqueado, "mientras se lee, el juego espera")
		await foto("novedades_beta_1_hoja")
		# 5. Punto sin mapa: dice desde dónde.
		t.sel = 0
		P.pulsar("aceptar")
		await cuadros(6)
		var d = arriba()
		ok(d is Dialogo and not d.paginas.is_empty() and str(d.paginas[0]).contains("En el Menú, arriba"), "un punto sin sitio en el mapa dice desde dónde se prueba")
		P.pulsar("aceptar")
		await cuadros(6)
		# «Llévame allí».
		ok(hoja_abierta(), "y vuelve a la hoja")
		arriba().sel = 2
		P.pulsar("aceptar")
		await cuadros(6)
		d = arriba()
		ok(d is Dialogo and d.opciones.size() == 2 and str(d.opciones[0]) == "Llévame allí", "un punto con sitio ofrece «Llévame allí»")
		await foto("novedades_beta_2_llevame")
		P.pulsar("aceptar")
		await cuadros(10)
		ok(M.mapa_id == "vegas" and arriba() == null and not M.bloqueado, "y deja en el sitio, con el juego andando (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
		ok(M.transitable(M.jx, M.jy) and M.objeto_en(M.jx, M.jy) == null, "en una casilla que se pisa")
	ok(NB.vista() == "9.9.3" and not NB.toca(), "queda apuntada en el aparato: no vuelve a salir")
	NB.al_entrar(P)
	await cuadros(10)
	ok(not hoja_abierta(), "al entrar otra vez, no sale")
	# Una subida más: sale solo la nueva.
	Version.beta_de_prueba = 4
	NB.datos_de_prueba["9.9.4"] = [{"que": "Cosa cuatro", "donde": "Aquí.", "mirar": "Esto."}]
	ok(NB.subidas(true) == ["9.9.4"] and NB.toca(), "con otra subida, toca otra vez y trae solo la nueva")
	NB.al_entrar(P)
	for i in 40:
		await cuadros(2)
		if hoja_abierta():
			break
	ok(hoja_abierta() and str(arriba().extra["creador"]["filas"][0]["titulo"]) == "Cosa cuatro" and arriba().extra["creador"]["filas"].size() == 3, "sale con su único punto")
	# «¡A probar!» la cierra.
	if hoja_abierta():
		arriba().sel = arriba().opciones.size() - 1
		P.pulsar("aceptar")
		await cuadros(8)
	ok(arriba() == null and not M.bloqueado, "«¡A probar!» la cierra y se sigue jugando")

	# 6. En el modo creador.
	var filas_c: Array = Creador.filas_menu(P)
	var k := -1
	for i in filas_c.size():
		if str(filas_c[i]["id"]) == "novedades_beta":
			k = i
	ok(k >= 0 and str(filas_c[k]["bloque"]) == "Decidir y corregir" and str(filas_c[k]["titulo"]) == "Novedades de la beta", "en Modo creador > Decidir y corregir está «Novedades de la beta»")
	ok(NB.subidas(false) == ["9.9.4", "9.9.3", "9.9.1"], "y desde ahí se ven todas las de esta versión, vistas o no")
	Creador.menu(P)
	await cuadros(8)
	var mc = arriba()
	if mc is Dialogo and k >= 0:
		mc.sel = k
		P.pulsar("aceptar")
		await cuadros(8)
	ok(hoja_abierta() and arriba().extra["creador"]["filas"].size() == 8 and str(arriba().extra["creador"]["filas"][6]["titulo"]) == "Ver las siguientes", "se abre desde el modo creador: son cuatro puntos, salen tres y «Ver las siguientes»")
	if hoja_abierta():
		arriba().sel = 6
		P.pulsar("aceptar")
		await cuadros(8)
		ok(hoja_abierta() and arriba().extra["creador"]["filas"].size() == 4 and str(arriba().extra["creador"]["filas"][0]["titulo"]) == "Cosa uno" and str(arriba().extra["creador"]["filas"][2]["titulo"]) == "Volver a las primeras", "al pasar sale el cuarto y «Volver a las primeras»")
	await foto("novedades_beta_3_desde_creador")
	await cerrar_todo()
	M.bloqueado = false

	# 7. Las de verdad.
	NB.datos_de_prueba = null
	Version.numero_de_prueba = ""
	Version.beta_de_prueba = -1
	var real := Version.numero()
	var sig := "%s.%d" % [real, Version.beta_n() + 1]
	var con := "%s.%d" % [real, maxi(1, Version.beta_n())]
	var l: Array = NB.puntos(con)
	ok(not l.is_empty() or not NB.puntos(sig).is_empty(), "datos/novedades_beta.json lleva las líneas de la subida v%s (o de la siguiente, v%s)" % [con, sig])
	if l.is_empty():
		l = NB.puntos(sig)
	var mal := 0
	for p in l:
		if str(p.get("que", "")).length() > 34 or str(p.get("donde", "")).length() > 100 or str(p.get("mirar", "")).length() > 100 or str(p.get("donde", "")) == "" or str(p.get("mirar", "")) == "":
			mal += 1
		if str(p.get("mapa", "")) != "" and NB.destino(str(p["mapa"])).is_empty():
			mal += 1
	ok(mal == 0, "cada punto con qué, dónde y qué mirar, que caben, y con un mapa que existe (%d mal de %d)" % [mal, l.size()])
	if Partida.args.has("cap") and not l.is_empty():
		NB.ver(P, [con if not NB.puntos(con).is_empty() else sig])   # la hoja de verdad, para verla en la captura
		await cuadros(8)
		await foto("novedades_beta_4_la_de_verdad")
		await cerrar_todo()
		M.bloqueado = false
	Nube.creador = false
	Nube._beta = 0
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	if M.mapa_id != mapa0:
		pass
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
