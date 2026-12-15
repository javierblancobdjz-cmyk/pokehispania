extends Node
## Prueba de las versiones numeradas y de la hoja de Novedades (decisión de Javier, 14-12 19:05).
##  1. datos/version.txt lleva el sello y el número; el título y el Menú lo enseñan («PokeHispania v0.5», «v0.5 beta»);
##  2. hay novedades de este número: de 3 a 6 líneas cortas y sin jerga;
##  3. la hoja sale al abrir una vez por versión y por aparato, y no a quien empieza de cero;
##  4. se puede volver a ver en el Menú.
## Uso: godot --headless --path . -- --prueba=res://pruebas/novedades.gd --guardado=<copia de la partida de humo>

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Version = preload("res://codigo/version.gd")
const TMP := "res://pruebas/_tmp/novedades_vistas.json"

var P
var fallos := 0

func _ready() -> void:
	P = get_parent()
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
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func _correr() -> void:
	await cuadros(6)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://pruebas/_tmp"))
	if FileAccess.file_exists(TMP):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	# 1. Número y sello.
	var n := Version.numero()
	ok(n.is_valid_float() and n.contains("."), "datos/version.txt lleva el número de versión (v%s)" % n)
	ok(Version.sello().length() == 11 and Version.sello()[2] == "-", "y el sello de la publicación en su primera línea (%s)" % Version.sello())
	Nube._beta = 0
	ok(Version.corta() == "v" + n and Version.rotulo() == "PokeHispania v" + n, "para todos se llama «%s»" % Version.rotulo())
	Nube._beta = 1
	Version.beta_de_prueba = 0
	ok(Version.corta() == "v" + n + " beta", "en la versión beta, «%s»" % Version.corta())
	Version.beta_de_prueba = 3
	ok(Version.corta() == "v" + n + ".3 beta" and Version.numero_beta() == n + ".3", "y con su número de subida: «%s»" % Version.corta())
	Nube._beta = 0
	ok(Version.corta() == "v" + n, "que los jugadores no ven: para todos sigue siendo «%s»" % Version.corta())
	Version.beta_de_prueba = -1
	Nube._beta = 0
	await foto("novedades_1_titulo")
	# 2. Novedades. El fuente lleva el número de la versión siguiente, que no tiene novedades hasta que se va a pasar:
	# lo demás se prueba con la última versión que las tiene, como si este paquete fuera ella.
	if Version.novedades().is_empty():
		ok(not Version.toca() and Version.ultima_con_novedades() != "", "la v%s aún no tiene novedades apuntadas: al abrir no sale nada, y el Menú enseña las de la v%s" % [n, Version.ultima_con_novedades()])
		Version.numero_de_prueba = Version.ultima_con_novedades()
		n = Version.numero()
	var l: Array = Version.novedades()
	ok(l.size() >= 3 and l.size() <= 6, "hay %d novedades de la v%s (de 3 a 6)" % [l.size(), n])
	var largas := 0
	var jerga := 0
	for x in l:
		if str(x).length() > 110:
			largas += 1
		for mal in ["D-POKEHISPANIA", "pkh_", "sello", "Supabase", ".gd", "commit", "beta", "creador"]:
			if str(x).contains(mal):
				jerga += 1
	ok(largas == 0, "todas cortas (110 letras como mucho)")
	var sin_titulo := 0
	for x in l:
		var k2 := str(x).find(": ")
		if k2 <= 0 or k2 > 30:
			sin_titulo += 1
	ok(sin_titulo == 0, "cada una con su título corto delante («Título: detalle»), para que se lea en grande")
	ok(jerga == 0, "en lenguaje de jugador: sin nombres técnicos ni cosas del creador")
	ok(Version.novedades("99.9").is_empty(), "de una versión sin apuntar no hay novedades")
	# 3. Al abrir: una vez por versión y por aparato.
	Version.ruta_vistas = TMP
	ok(Version.toca(), "aparato que no ha visto las de la v%s: toca enseñarlas" % n)
	Version.al_abrir(P)
	await cuadros(6)
	var t = arriba()
	ok((t is Dialogo or t is MenuPausa) and t.extra.has("hoja") and str(t.extra["hoja"]["titulo"]) == "En esta actualización" and str(t.extra["hoja"]["dato"]) == "PokeHispania v" + n, "al abrir el juego sale la hoja «En esta actualización», con «PokeHispania v%s» en pequeño" % n)
	if (t is Dialogo or t is MenuPausa) and t.extra.has("hoja"):
		var filas: Array = t.extra["hoja"]["filas"]
		var numeradas := filas.size() == l.size()
		for i in filas.size():
			if not str(filas[i]["titulo"]).begins_with("%d. " % (i + 1)):
				numeradas = false
		ok(numeradas and str(t.extra["hoja"].get("boton", "")) == "¡A jugar!", "en lista numerada del 1 al %d y con el botón «¡A jugar!»" % l.size())
		ok(P.mundo.visible == false, "sale antes de entrar en la partida (sobre la pantalla de título)")
	await foto("novedades_2_hoja")
	P.pulsar("aceptar")
	await cuadros(6)
	ok(not ((arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("hoja")), "«¡A jugar!» la cierra")
	ok(Version.vista() == n and not Version.toca(), "queda apuntado en el aparato: no vuelve a salir")
	Version.al_abrir(P)
	await cuadros(4)
	ok(not ((arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("hoja")), "al abrir otra vez, no sale")
	# Quien empieza de cero en este aparato no la ve, y queda apuntada.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	var ruta: String = Partida.ruta_guardado
	Partida.ruta_guardado = "res://pruebas/_tmp/no_hay_partida.json"
	Version.al_abrir(P)
	await cuadros(4)
	ok((arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("hoja"), "sale a todos: también en un aparato sin partida guardada")
	P.pulsar("aceptar")
	await cuadros(6)
	ok(Version.vista() == n, "y queda apuntada")
	Partida.ruta_guardado = ruta
	# 4. En el Menú.
	P.pulsar("aceptar")  # Continuar
	await cuadros(6)
	for i in 30:
		if arriba() == null:
			break
		P.pulsar("aceptar")
		await cuadros()
	P.pulsar("menu")
	await cuadros(6)
	var menu = arriba()
	var k := -1
	if (menu is Dialogo or menu is MenuPausa):
		for i in menu.opciones.size():
			if str(menu.opciones[i]).begins_with("Novedades"):
				k = i
	ok(k >= 0 and str(menu.opciones[k]) == "Novedades · v" + n, "en el Menú está «Novedades · v%s»" % n)
	await foto("novedades_3_menu")
	if k >= 0:
		menu.sel = k
		P.pulsar("aceptar")
		await cuadros(6)
		ok((arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("hoja") and arriba() != menu, "y desde ahí se vuelve a ver la hoja")
		P.pulsar("aceptar")
		await cuadros(6)
	Version.ruta_vistas = ""
	Version.numero_de_prueba = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
