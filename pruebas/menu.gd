extends Node
## El menú nuevo (D-POKEHISPANIA-MENU-NUEVO): tres pantallas, todo lo de antes sigue estando, dedo, flechas, globitos,
## interruptores que se guardan, y que la partida se recupera con todos sus ajustes.
const Menu = preload("res://codigo/menu.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Version = preload("res://codigo/version.gd")
var P
var fallos := 0

func ok(c: bool, t: String) -> void:
	print("OK   " if c else "FALLO ", t)
	if not c: fallos += 1

func cuadros(n: int = 4) -> void:
	for i in n: await get_tree().process_frame

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func foto(nombre: String) -> void:
	if not Partida.args.has("cap"): return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func toca(clave: String) -> void:
	var m = arriba()
	var b: Dictionary = m.boton(clave) if m is Menu else {}
	ok(not b.is_empty(), "está el botón «%s»" % clave)
	if b.is_empty(): return
	var c: Vector2 = (b["r"] as Rect2).get_center()
	m.dedo_baja(c)
	m.dedo_sube(c)
	await cuadros()

func claves() -> Array:
	return arriba().botones().map(func(b): return str(b["clave"])) if arriba() is Menu else []

## Todo cabe en la pantalla, nada se pisa y ningún texto se sale de su botón.
func sano(que: String) -> void:
	var m = arriba()
	var mal := []
	var bs: Array = m.botones()
	for i in bs.size():
		var r: Rect2 = bs[i]["r"]
		if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > m.W + 0.5 or r.end.y > m.H + 0.5:
			mal.append("%s se sale" % bs[i]["clave"])
		for j in range(i + 1, bs.size()):
			if r.grow(-1.0).intersects((bs[j]["r"] as Rect2).grow(-1.0)):
				mal.append("%s pisa a %s" % [bs[i]["clave"], bs[j]["clave"]])
		if str(bs[i]["clase"]) == "fila":
			var libre: float = r.size.x - 50.0 - (64.0 if bs[i].get("inter", false) else 30.0)
			if m.ancho_de(str(bs[i]["sub"]), m.T_SUB, 700) > libre: mal.append("no cabe «%s»" % bs[i]["sub"])
		if str(bs[i]["clase"]) == "grande" and m.ancho_de(str(bs[i]["sub"]), m.T_SUB, 700) > r.size.x - 8.0: mal.append("no cabe «%s»" % bs[i]["sub"])
	ok(mal.is_empty(), "%s: todo cabe y nada se pisa %s" % [que, str(mal) if not mal.is_empty() else ""])

func _ready() -> void:
	P = get_tree().current_scene
	_correr()

func _correr() -> void:
	await cuadros(8)
	var tmp := ProjectSettings.globalize_path("user://prueba_menu_nov.json")
	Version.ruta_vistas = ""
	if not P.pila.is_empty(): P.pulsar("aceptar")
	for i in 60:
		await cuadros(2)
		if P.mundo.visible and P.pila.is_empty(): break
		if not P.pila.is_empty(): P.pulsar("aceptar")
	ok(P.mundo.visible and P.pila.is_empty(), "en el mundo")
	Partida.datos["misiones_vistas"] = Partida.datos["misiones"].keys()
	Partida.poner_bandera("palabra_" + str(load("res://codigo/palabras.gd").lista()[0]["id"]))
	# 1. Todo lo de antes sigue estando
	P.abrir_menu()
	await cuadros()
	ok(arriba() is Menu and P.mundo.bloqueado, "se abre el menú nuevo")
	sano("menú")
	ok(claves().slice(0, 4) == ["Equipo", "Mochila", "Mapa", "Cuaderno"], "cuatro grandes: %s" % str(claves()))
	for c in ["Misiones", "Palabras de aquí", "Guardar", "Ajustes", "Mi cuenta", "Volver al juego"]:
		ok(claves().has(c), "lleva «%s»" % c)
	ok(not claves().has("Creador"), "sin marca de creador no sale «Creador»")
	ok(str(arriba().boton("Mapa").get("globo", "")) == "", "sin misiones nuevas, sin globito")
	await foto("menu")
	var todo: Array = arriba().opciones.duplicate()
	var vistos := claves()
	await toca("Ajustes")
	ok(arriba() is Menu and arriba().pagina == "ajustes", "«Ajustes» abre su pantalla")
	sano("ajustes")
	vistos += claves()
	await foto("ajustes")
	await toca("atras")
	ok(arriba().pagina == "menu", "la flecha vuelve al menú")
	await toca("Mi cuenta")
	ok(arriba().pagina == "cuenta", "«Mi cuenta» abre su pantalla")
	sano("mi cuenta")
	vistos += claves()
	await foto("cuenta")
	var traduce := {"Cuaderno": "Cuaderno de campo", "Música y sonido": "Sonido"}
	var faltan := todo.filter(func(o): return str(o) != "Cerrar" and not vistos.any(func(v): return str(o).begins_with(str(traduce.get(v, v)))))
	ok(faltan.is_empty(), "ninguna función se ha perdido %s" % str(faltan))
	await toca("Volver al juego")
	ok(P.pila.is_empty() and not P.mundo.bloqueado, "«Volver al juego» desde una pantalla de dentro cierra todo")
	# 2. Interruptores
	P.abrir_menu()
	await cuadros()
	await toca("Ajustes")
	var antes: bool = Companera.puesta()
	await toca("Alimaña detrás")
	ok(Companera.puesta() != antes and arriba() is Menu and arriba().pagina == "ajustes", "el interruptor cambia y se sigue en Ajustes")
	var guia: bool = Partida.guia_activa()
	await toca("Aviso de misión")
	ok(Partida.guia_activa() != guia, "«Aviso de misión» cambia")
	var son: bool = Sonido.activo
	await toca("Música y sonido")
	ok(Sonido.activo != son, "«Música y sonido» cambia")
	await toca("Música y sonido")
	# 3. Teclado
	P.pulsar("cancelar")
	await cuadros()
	ok(arriba() is Menu and arriba().pagina == "menu" and arriba().foco == "Ajustes", "Esc vuelve al menú, con «Ajustes» marcado")
	P.pulsar("derecha")
	await cuadros()
	ok(arriba().foco == "Mi cuenta", "derecha: Mi cuenta")
	P.pulsar("abajo")
	await cuadros()
	ok(arriba().foco == "Volver al juego", "abajo: Volver al juego")
	var pasa := {}
	for a in ["arriba", "arriba", "izquierda", "arriba", "izquierda", "arriba", "arriba", "derecha", "abajo", "izquierda", "abajo", "abajo", "derecha", "derecha", "izquierda", "abajo"]:
		pasa[arriba().foco] = true
		P.pulsar(a)
		await cuadros(1)
	pasa[arriba().foco] = true
	ok(["Equipo", "Mochila", "Mapa", "Cuaderno"].all(func(x): return pasa.has(x)), "con flechas se llega a los cuatro grandes: %s" % str(pasa.keys()))
	await foto("teclado")
	arriba().foco = "Cuaderno"
	arriba().sel = int(arriba().boton("Cuaderno")["op"])
	P.pulsar("aceptar")
	await cuadros()
	ok(not (arriba() is Menu), "Intro abre lo marcado")
	for i in 12:
		if arriba() is Menu: break
		P.pulsar("cancelar")
		await cuadros()
	ok(arriba() is Menu and arriba().foco == "Cuaderno", "al volver sigue marcado")
	P.pulsar("cancelar")
	await cuadros()
	ok(P.pila.is_empty() and not P.mundo.bloqueado, "Esc en el menú vuelve al juego")
	# 4. Globitos: misión nueva, novedades y sin cuenta
	var alguna := ""
	for m in Misiones.todas():
		if Misiones.estado(str(m["id"])) == "":
			alguna = str(m["id"])
			break
	if alguna == "":
		alguna = str(Misiones.todas()[-1]["id"])
	Partida.datos["misiones"][alguna] = "activa"
	Partida.datos["misiones_vistas"].erase(alguna)
	Version.numero_de_prueba = "0.5"
	Version.ruta_vistas = tmp
	P.abrir_menu()
	await cuadros()
	ok(str(arriba().boton("Mapa")["globo"]) == "1" and str(arriba().boton("Misiones")["globo"]) == "1", "una misión nueva pone un 1 en Mapa y Misiones: %s" % str(Misiones.sin_ver()))
	P.pulsar("cancelar")
	await cuadros()
	Nube.creador = true
	P.abrir_menu()
	await cuadros()
	Partida.datos["misiones"][alguna] = "activa"  # entrar como creador las da todas por hechas
	Partida.datos["misiones_vistas"].erase(alguna)
	ok(str(arriba().boton("Mi cuenta")["globo"]) == "!", "novedades sin leer: «!» en Mi cuenta")
	ok(claves().has("Creador"), "con la marca sale «Creador»")
	sano("menú con creador")
	await foto("globitos")
	var datos: Dictionary = arriba().info.duplicate()
	arriba().info["sin_cuenta"] = true
	arriba().info["nombre"] = "Viajero"
	arriba().info["copia"] = "¡Sin nombre ni PIN! Solo en este aparato"
	arriba().ir_a("cuenta")
	ok(bool(arriba().boton("Novedades").get("nuevo", false)), "«Novedades» lleva la etiqueta «nuevo»")
	await foto("sin_cuenta")
	arriba().info = datos
	await toca("Novedades")
	ok(arriba() is Dialogo, "abre la hoja de Novedades")
	P.pulsar("aceptar")
	await cuadros()
	ok(arriba() is Menu and arriba().pagina == "cuenta" and not bool(arriba().boton("Novedades").get("nuevo", true)), "leídas, ya no son nuevas")
	P.pulsar("cancelar")
	await cuadros()
	await toca("Misiones")
	for i in 60:
		if arriba() is Menu: break
		P.pulsar("cancelar" if i % 2 else "aceptar")
		await cuadros(2)
	ok(str(arriba().boton("Mapa")["globo"]) == "", "miradas las misiones, se va el globito")
	P.pulsar("cancelar")
	await cuadros()
	Nube.creador = false
	if FileAccess.file_exists(tmp): DirAccess.remove_absolute(tmp)
	# 5. Lo guardado vuelve entero
	Partida.datos["lince_combates"] = 17
	Partida.datos["minijuegos"] = {"termicas": {"record": 9, "veces": 2}}
	Partida.datos["misiones_vistas"] = [alguna]
	var todo_antes: Dictionary = JSON.parse_string(JSON.stringify(Partida.datos))
	ok(Partida.aplicar(todo_antes.duplicate(true)), "la partida se vuelve a cargar")
	var vuelta: Dictionary = JSON.parse_string(JSON.stringify(Partida.datos))
	var perdido := todo_antes.keys().filter(func(k): return JSON.stringify(todo_antes[k]) != JSON.stringify(vuelta.get(k)))
	ok(perdido.is_empty(), "no se pierde nada al cargar %s" % str(perdido))
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
