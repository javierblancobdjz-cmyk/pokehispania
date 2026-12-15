extends Node
## Tema común de los paneles (D-POKEHISPANIA-TEMA-PANELES): abre cada panel y saca su captura.
## Necesita VENTANA. Parte de una partida con equipo y Cuaderno (la de humo.gd). No toca la red: el panel
## de la beta usa el servidor simulado de pruebas/panel_beta.gd.
## Uso: godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/tema.gd --tactil=1 --guardado=<copia> --cap=<carpeta> [--pref=<prefijo>]
##      (o --resolution 960x720 sin --tactil, para el ordenador). Sin --cap solo comprueba que cada panel se abre y se cierra.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const EntradaTexto = preload("res://codigo/entrada_texto.gd")
const UI = preload("res://codigo/ui.gd")

var P
var fallos := 0

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	await cuadros(6)
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros(3)

## Pasa textos hasta un menú con opciones o hasta que no quede nada abierto.
func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or (not t.opciones.is_empty() and t._ultima()):
			return
		await pulsar("aceptar")

func cerrar_todo() -> void:
	for i in 30:
		if arriba() == null:
			break
		var t = arriba()
		await pulsar("aceptar" if (t is Dialogo or t is MenuPausa) and t.opciones.is_empty() else "cancelar")
	await cuadros(3)

## Elige en el menú de arriba la opción que empieza por «texto».
func elige(texto: String) -> bool:
	var d = arriba()
	if not ((d is Dialogo or d is MenuPausa)):
		return false
	for k in d.opciones.size():
		if str(d.opciones[k]).begins_with(texto):
			d.sel = k
			await pulsar("aceptar")
			await cuadros(3)
			return true
	return false

func _correr() -> void:
	await cuadros(8)
	var movil: bool = P.panel != null and P.panel.visible
	print("TEMA en %s (%s)" % ["móvil en vertical" if movil else "ordenador", str(get_viewport().get_visible_rect().size)])
	await foto("cuenta_titulo")
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	comprobar(P.pila.is_empty() and P.mundo.visible, "partida cargada, en el mundo")
	await foto("mundo")

	# Menú y, dentro, los interruptores (lo que hace de «Opciones»)
	P.abrir_menu()
	await cuadros(4)
	var d = arriba()
	comprobar((d is Dialogo or d is MenuPausa) and d.opciones.has("Equipo") and d.opciones.has("Mochila"), "el menú se abre con sus opciones de siempre")
	await foto("menu")
	if (d is Dialogo or d is MenuPausa):
		for k in d.opciones.size():
			if str(d.opciones[k]).begins_with("Sonido") or str(d.opciones[k]).begins_with("Aviso de misión"):
				d.sel = k
				d.queue_redraw()
				break
	await foto("opciones")
	await pulsar("cancelar")
	comprobar(P.pila.is_empty() and not P.mundo.bloqueado, "Volver cierra el menú")

	# Mochila
	P.ver_mochila()
	await cuadros(4)
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and str(arriba().paginas[0]).begins_with("Mochila:"), "la mochila enseña lo que se lleva")
	await foto("mochila")
	await cerrar_todo()

	# Equipo
	P.ver_equipo()
	await cuadros(4)
	comprobar(arriba() is PantallaEquipo, "el equipo se abre")
	await foto("equipo")
	await cerrar_todo()

	# Cuaderno
	if Partida.tiene_cuaderno():
		P.ver_cuaderno()
		await cuadros(4)
		comprobar(arriba() is PantallaCuaderno, "el Cuaderno de campo se abre")
		await pulsar("abajo")
		await foto("cuaderno")
		await cerrar_todo()

	# Diálogo con quien habla
	P.decir(["Dra. Blanco: ¿Has visto las huellas junto al arroyo? Son de jabalí, y recientes.", "Dra. Blanco: Vamos a seguirlas."])
	await cuadros(4)
	await foto("dialogo")
	await cerrar_todo()

	# Elegir (pregunta y respuestas)
	P.elegir("Dra. Blanco: ¿Me acompañas a seguirlas?", ["Sí, vamos", "Ahora no"], true)
	await cuadros(4)
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and arriba().opciones.size() == 2, "la pregunta enseña sus dos respuestas")
	await foto("elegir")
	await cerrar_todo()

	# Tienda
	P.mundo._guion_tienda()
	await cuadros(4)
	await pasar_textos()
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and arriba().opciones.size() >= 2, "la tienda enseña sus artículos")
	await foto("tienda")
	await cerrar_todo()

	# Misiones
	var diario: Array = Misiones.diario()
	P.decir(diario, {}, {"hoja": P.hoja_misiones(diario)})  # como lo abre el menú
	await cuadros(4)
	await foto("misiones")
	await cerrar_todo()

	# Cuenta: nombre y PIN
	P.pedir_texto("Tu nombre de jugador (2 a 12 letras):", "Viajero", 12)
	await cuadros(4)
	comprobar(arriba() is EntradaTexto, "se pide el nombre de jugador")
	await foto("cuenta_nombre")
	await cerrar_todo()
	P.elegir("Sin nombre y PIN la partida solo se guarda en este aparato.", ["Poner nombre y PIN", "Jugar sin cuenta"])
	await cuadros(4)
	await foto("cuenta_elegir")
	await pulsar("aceptar")
	await cerrar_todo()

	# Creador y panel de la beta, con la cuenta de mentira del servidor simulado (sin red)
	var nube_antes = Partida.datos.get("nube")
	var S = PB.Servidor.new()
	S.cuenta("probeta", "4821", true)
	S.alta("casas-caceres", "Casas de Cáceres", "Tres casas menos; cinco con interior y misión secundaria.", "Aldonza sale en dos sitios tras ganarle.", "2026-12-13T23:08:00+00:00")
	S.alta("obstaculos", "Obstáculos sólidos", "Lo que parece sólido lo es: las piedras de adorno ya no se pisan.", "", "2026-12-13T23:30:00+00:00", 1)
	S.alta("ruta-alcantara", "Ruta de Alcántara", "Mapas con barreras, entrenadores que te ven y el barquero en el puente.", "", "2026-12-13T23:40:00+00:00")
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Partida.datos["nube"] = {"nombre": "probeta", "pin": "4821"}
	Nube.creador = true
	P.abrir_menu()
	await cuadros(4)
	comprobar(await elige("Creador"), "con la marca, el menú lleva «Creador»")
	await foto("creador")
	comprobar(await elige("Panel de la beta"), "el creador abre el panel de la beta")
	await cuadros(30)
	await foto("panel_beta")
	await cerrar_todo()
	Nube.creador = false
	PanelBeta.servidor = Callable()
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	comprobar(P.pila.is_empty(), "todo se cierra")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
