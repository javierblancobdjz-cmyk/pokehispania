extends Node
## Prueba del panel táctil (móvil en vertical): juega un combate tocando los botones del panel y saca capturas.
## Uso: godot --path . --resolution 540x1170 -- --prueba=res://pruebas/panel.gd --tactil=1 --guardado=<partida con equipo>

const Alimana = preload("res://codigo/alimana.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")

var P
var fallos := 0

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 4) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	await cuadros(3)
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://capturas/panel_%s.png" % nombre))

func ok(cond: bool, texto: String) -> void:
	print(("OK     " if cond else "FALLO  ") + texto)
	if not cond:
		fallos += 1

## Toca «Seguir» hasta que el panel enseñe un menú con opciones (o la pila quede vacía).
func hasta_menu() -> void:
	for i in 200:
		await cuadros(2)
		var t = P.pila.back() if not P.pila.is_empty() else null
		if t == null or t is PantallaEquipo or (t is Dialogo and not t.opciones.is_empty() and t._ultima()):
			return
		P.panel.tocar(0)

func hasta_mundo() -> void:
	for i in 60:
		await cuadros(2)
		if P.pila.is_empty():
			return
		P.pulsar("aceptar")

func _correr() -> void:
	await cuadros(8)
	ok(P.panel != null and P.panel.visible, "en vertical hay panel táctil bajo el juego")
	await foto("00_titulo")
	ok(P.panel.zonas.size() == 4 and not P.tactil.botones["aceptar"].visible, "sin botones redondos: el título se maneja con el panel")
	P.panel.tocar(3)  # Aceptar = Continuar
	await cuadros(6)
	ok(P.pila.is_empty() and P.mundo.visible, "partida cargada, en el mundo")
	await foto("0_mundo")
	var ids := []
	for z in P.panel.zonas:
		ids.append(str(z.get("id", "")))
	ok(ids.size() == 5 and ids.has("cruceta") and ids.has("hablar") and ids.has("herr1") and ids.has("herr2") and ids.has("menu"), "caminando: cruceta, Hablar · Ver, zapatillas, objeto a mano y Menú en el panel (%s)" % ", ".join(ids))
	var antes := bool(Partida.datos["corriendo"])
	P.panel.tocar(P.panel.zona_id("herr1"))  # Zapatillas
	ok(bool(Partida.datos["corriendo"]) != antes and Partida.factor_paso() > 1.0, "las zapatillas se ponen y se anda más deprisa (x%.1f)" % Partida.factor_paso())
	await foto("0b_trote")
	P.panel.zonas[P.panel.zona_id("herr2")]["largo"].call()  # mantener pulsado el objeto a mano: cambiarlo
	await cuadros(4)
	ok(P.pila.back() is Dialogo and P.pila.back().opciones.size() == 2, "el desplegable del atajo ofrece caña y prismáticos")
	await foto("0c_atajo")
	P.panel.tocar(1)  # Prismáticos
	await cuadros(4)
	ok(Partida.datos["atajo"] == "prismaticos", "el atajo cambia a prismáticos")
	P.panel.tocar(P.panel.zona_id("herr2"))  # usar
	await cuadros(4)
	ok(not P.pila.is_empty() and "viven" in str(P.pila.back().paginas[0]), "los prismáticos dicen qué vive en la zona: %s" % (str(P.pila.back().paginas[0]) if not P.pila.is_empty() else ""))
	await hasta_mundo()
	P.panel.tocar(P.panel.zona_id("menu"))  # Menú
	await cuadros(4)
	ok(not P.pila.is_empty() and P.pila.back() is Dialogo, "el botón Menú del panel abre el menú")
	await foto("1_menu")
	P.pulsar("cancelar")
	await cuadros(4)
	var mia: Dictionary = Partida.datos["equipo"][0]
	var rival: Dictionary = Alimana.crear("patirroja", 3)
	P.combatir(rival, true)
	await hasta_menu()
	var d = P.pila.back()
	ok(d is Dialogo and d.extra.get("estilo") == "acciones" and P.panel.zonas.size() == 5, "el panel enseña las cinco acciones de combate")
	await foto("2_acciones")
	P.panel.tocar(3)  # Cambiar
	await cuadros(4)
	ok(P.pila.back() is PantallaEquipo and P.panel.zonas.size() == Partida.datos["equipo"].size() + 1, "Cambiar enseña el equipo en fichas, más Volver")
	await foto("3_equipo")
	P.panel.tocar(P.panel.zonas.size() - 1)  # Volver
	await hasta_menu()
	P.panel.tocar(0)  # Luchar
	await cuadros(4)
	d = P.pila.back()
	ok(d is Dialogo and d.extra.get("estilo") == "ataques" and P.panel.zonas.size() == mia["ataques"].size() + 1, "Luchar enseña los ataques, más Volver")
	await foto("4_ataques")
	var vida_antes: int = rival["vida"]
	P.panel.tocar(0)  # primer ataque
	await cuadros(4)
	await foto("5_texto")
	await hasta_menu()
	ok(rival["vida"] < vida_antes or P.pila.is_empty(), "tocar un ataque lo lanza (vida del rival %d → %d)" % [vida_antes, rival["vida"]])
	# Terminar el combate huyendo o ganando, siempre con el panel
	for i in 40:
		if P.pila.is_empty():
			break
		var t = P.pila.back()
		if t is Dialogo and t.extra.get("estilo") == "acciones":
			P.panel.tocar(4)  # Huir
		await hasta_menu()
	ok(P.pila.is_empty() and not P.mundo.bloqueado, "el combate termina y se vuelve al mundo")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
