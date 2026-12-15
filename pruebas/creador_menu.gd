extends Node
## Menú del modo creador en hoja (D-POKEHISPANIA-MODO-CREADOR-CLARO): tres bloques, línea de ayuda, interruptores
## que cambian al momento y «Cerrar». Comprueba que lo que guarda cada interruptor es lo de siempre.
## Necesita VENTANA. Parte de una partida con equipo (la de humo.gd). No toca la red: la marca se enciende aquí.
## Uso: godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/creador_menu.gd --tactil=1 --guardado=<copia> [--cap=<carpeta> --pref=<prefijo>]
##      (o --resolution 960x720 sin --tactil, para el ordenador).

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Creador = preload("res://codigo/creador.gd")
const Dialogo = preload("res://codigo/dialogo.gd")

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

func en_creador() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and t.extra.has("creador") and not t.opciones.is_empty()

func filas() -> Array:
	return arriba().extra["creador"]["filas"] if en_creador() else []

func fila(id: String) -> Dictionary:
	for f in filas():
		if str(f["id"]) == id:
			return f
	return {}

func indice(id: String) -> int:
	var fs := filas()
	for i in fs.size():
		if str(fs[i]["id"]) == id:
			return i
	return -1

## Elige una fila: en el móvil tocando su zona del panel; en el ordenador, bajando hasta ella y aceptando.
func tocar(id: String) -> void:
	var i := indice(id)
	if P.panel != null and P.panel.visible:
		await cuadros(3)
		P.panel.tocar(i)
	else:
		var t = arriba()
		for paso in 20:
			if t.sel == i:
				break
			await pulsar("abajo")
		await pulsar("aceptar")
	await cuadros(4)

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	for i in 40:
		if arriba() == null:
			break
		await pulsar("aceptar")
	await cuadros(4)
	var movil: bool = P.panel != null and P.panel.visible
	comprobar(P.pila.is_empty() and P.mundo.visible, "partida cargada, en el mundo (%s)" % ("móvil" if movil else "ordenador"))
	Nube.creador = false
	var r: bool = await Creador.menu(P)
	comprobar(not r and P.pila.is_empty(), "sin la marca, el menú del creador no se abre")
	Nube.creador = true
	Creador.preparar()
	for c in ["rapido", "fantasma", "amuleto", "sin_retos"]:
		Partida.datos.erase(c)
	P.abrir_menu()
	await cuadros(4)
	var t = arriba()
	t.sel = t.opciones.find("Creador")
	await pulsar("aceptar")
	await cuadros(4)
	comprobar(en_creador(), "Menú > Creador abre la hoja del modo creador")
	var h: Dictionary = arriba().extra["creador"]
	comprobar(str(h["titulo"]) == "Modo creador" and str(h["sub"]) == "Solo lo ves tú. No cambia el juego de nadie más.", "título «Modo creador» y subtítulo de la maqueta")
	var bloques: Array = []
	var titulos: Array = []
	for f in filas():
		if not bloques.has(str(f["bloque"])):
			bloques.append(str(f["bloque"]))
		titulos.append(str(f["titulo"]))
	comprobar(bloques == ["Moverte", "Probar", "Decidir y corregir"], "tres bloques: %s" % str(bloques))
	comprobar(titulos == ["Ir a un mapa", "Andar rápido", "Atravesar paredes", "Alimañas salvajes", "Entrenadores te retan", "Laboratorio de combates", "Pasar el tiempo (+100 pasos)", "Personajes de este mapa", "Panel de la beta", "Novedades de la beta", "Qué hay y qué falta", "Editor de mapas"], "las doce opciones en su orden: %s" % str(titulos))
	comprobar(arriba().opciones == titulos + ["Cerrar"], "la lista lleva esas opciones y «Cerrar»")
	var sin_ayuda := 0
	for f in filas():
		if str(f["ayuda"]).strip_edges() == "" or (f["icono"] as Array).size() != 2:
			sin_ayuda += 1
	comprobar(sin_ayuda == 0, "cada opción tiene su línea de ayuda y su icono")
	var tipos := {}
	for f in filas():
		tipos[str(f["id"])] = str(f["tipo"])
	comprobar(tipos["rapido"] == "interruptor" and tipos["fantasma"] == "interruptor" and tipos["salvajes"] == "interruptor" and tipos["retos"] == "interruptor" and tipos["mapa"] == "abre" and tipos["laboratorio"] == "abre" and tipos["personajes"] == "abre" and tipos["panel"] == "abre" and tipos["editor"] == "abre", "cuatro interruptores y cinco opciones que abren otra pantalla")
	# Valores de partida (los de siempre): rápido sí, fantasma no, amuleto puesto (no salen), sin retos.
	comprobar(fila("rapido")["on"] == true and fila("fantasma")["on"] == false and fila("salvajes")["on"] == false and fila("retos")["on"] == false, "de entrada: rápido encendido; paredes, salvajes y retos apagados")
	comprobar(str(fila("salvajes")["ayuda"]) == "Apagado: no te sale ninguna en la hierba." and str(fila("retos")["ayuda"]) == "Apagado: pasas a su lado sin pelear.", "ayudas de los apagados, como en la maqueta")
	comprobar(not bool(fila("editor").get("gris", false)), "andando por un mapa, «Editor de mapas» no está en gris")
	if movil:
		var zs: Array = P.panel.zonas
		var dentro := zs.size() == 13
		var alto: float = get_viewport().get_visible_rect().size.y
		for z in zs:
			var g: Rect2 = P.panel.get_global_transform() * (z["r"] as Rect2)
			if g.position.y < 0.0 or g.end.y > alto + 1.0 or g.size.y < 30.0:
				dentro = false
		comprobar(dentro, "móvil: las doce filas y «Cerrar» caben enteras en pantalla (%d zonas)" % zs.size())
	await foto("1_creador")
	# Interruptores: cambian al momento, el menú sigue abierto en la misma fila, y por dentro se guarda lo de siempre.
	await tocar("fantasma")
	comprobar(en_creador() and Partida.datos.get("fantasma") == true and Creador.fantasma() and fila("fantasma")["on"] == true and arriba().sel == indice("fantasma"), "«Atravesar paredes» enciende «fantasma» y el menú sigue en su fila")
	await tocar("salvajes")
	comprobar(en_creador() and Partida.datos.get("amuleto") == false and not Creador.amuleto() and fila("salvajes")["on"] == true and str(fila("salvajes")["ayuda"]).begins_with("Encendido"), "«Alimañas salvajes» encendido = amuleto quitado (salen)")
	await tocar("retos")
	comprobar(en_creador() and Partida.datos.get("sin_retos") == false and not Creador.sin_retos() and fila("retos")["on"] == true and str(fila("retos")["ayuda"]).begins_with("Encendido"), "«Entrenadores te retan» encendido = sin_retos apagado (te retan)")
	await tocar("rapido")
	comprobar(en_creador() and Partida.datos.get("rapido") == false and not Creador.rapido() and fila("rapido")["on"] == false, "«Andar rápido» apaga «rapido»")
	await foto("2_creador_cambiado")
	for id in ["fantasma", "salvajes", "retos", "rapido"]:
		await tocar(id)
	comprobar(Creador.rapido() and not Creador.fantasma() and Creador.amuleto() and Creador.sin_retos(), "y vuelven a como estaban al tocarlos otra vez")
	# Con teclado: arriba/abajo y aceptar cambian un interruptor.
	arriba().sel = 0
	await pulsar("abajo")
	await pulsar("aceptar")
	await cuadros(3)
	comprobar(en_creador() and not Creador.rapido() and arriba().sel == 1, "con teclado o mando: abajo y A cambian el interruptor")
	await pulsar("aceptar")
	await cuadros(3)
	comprobar(Creador.rapido(), "(y A otra vez lo devuelve)")
	# Las que abren otra pantalla.
	await tocar("mapa")
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and not arriba().paginas.is_empty() and str(arriba().paginas[0]).begins_with("¿A qué mapa?"), "«Ir a un mapa» abre la lista de mapas")
	await pulsar("cancelar")
	await cuadros(3)
	comprobar(en_creador(), "y al volver se sigue en el modo creador")
	await tocar("laboratorio")
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and not arriba().paginas.is_empty() and str(arriba().paginas[0]).begins_with("Laboratorio de combates"), "«Laboratorio de combates» abre el laboratorio")
	await pulsar("cancelar")
	await cuadros(3)
	# Con una sala de amigos abierta, el editor en gris.
	await pulsar("cancelar")
	await cuadros(3)
	Red.activo = true
	await _abrir()
	comprobar(bool(fila("editor").get("gris", false)) and str(fila("editor")["ayuda"]) == "Ábrelo andando por un mapa", "con una sala abierta, «Editor de mapas» en gris con «Ábrelo andando por un mapa»")
	await foto("3_creador_editor_gris")
	await tocar("editor")
	comprobar(en_creador(), "tocarlo en gris no hace nada")
	Red.activo = false
	# Cerrar.
	if movil:
		P.panel.tocar(P.panel.zonas.size() - 1)
	else:
		arriba().sel = arriba().opciones.size() - 1
		await pulsar("aceptar")
	await cuadros(4)
	comprobar(not en_creador() and (arriba() is Dialogo or arriba() is MenuPausa) and arriba().opciones.has("Creador"), "«Cerrar» vuelve al menú")
	await pulsar("cancelar")
	await cuadros(4)
	comprobar(P.pila.is_empty() and not P.mundo.bloqueado, "y el menú se cierra y se puede andar")
	Nube.creador = false
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

func _abrir() -> void:
	if arriba() == null:
		P.abrir_menu()
		await cuadros(4)
	var t = arriba()
	t.sel = t.opciones.find("Creador")
	await pulsar("aceptar")
	await cuadros(4)
