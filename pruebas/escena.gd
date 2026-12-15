extends Node
## Personajes que entran y salen de escena cuando hablan (codigo/escena.gd, D-POKEHISPANIA-PERSONAJES-EN-ESCENA).
## Parte de una partida con equipo (la que deja humo.gd). No toca la red. LO QUE LA PRUEBA FUERZA A MANO: lleva al
## jugador a cada mapa con cargar_mapa y pone las banderas de cada caso; los textos son los de los mapas y las misiones.
## Uso: godot --headless --path . -- --prueba=res://pruebas/escena.gd --guardado=<copia de la partida de humo> --semilla=7
## Con ventana y --cap=<carpeta> [--pref=<prefijo>] (móvil: --resolution 540x1170 --tactil=1) deja capturas.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Escena = preload("res://codigo/escena.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")
const Creador = preload("res://codigo/creador.gd")

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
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
	await cuadros(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return {}

func de_nombre(nombre: String) -> Array:
	var r: Array = []
	for o in M.mapa.get("objetos", []):
		if str(o.get("nombre", "")) == nombre and M.objeto_visible(o):
			r.append(o)
	return r

func junto(o: Dictionary) -> bool:
	return absi(int(o["x"]) - M.jx) + absi(int(o["y"]) - M.jy) == 1

func sobras() -> int:
	var n := 0
	for o in M.mapa.get("objetos", []):
		if bool(o.get("_temporal", false)) or o.has("_ex"):
			n += 1
	return n

## Lee un texto de principio a fin apuntando, por cada página que se llega a ver, qué pasaba en ese momento:
## [{i, texto, quien, junto: [nombres de personas pegadas al jugador], escondida: la caja estuvo escondida antes}].
## fotos: {página: nombre de captura}.
func leer(texto: Variant, con: Dictionary = {}, fotos: Dictionary = {}) -> Array:
	var antes := CambiarFrase.hablar_con(M, con) if not con.is_empty() else {}
	var visto: Array = []
	var fin := [false]
	var tarea := func():
		await P.decir(texto)
		fin[0] = true
	tarea.call()
	var escondida := false
	var ultima := -1
	for vuelta in 4000:
		await get_tree().process_frame
		if fin[0]:
			break
		var d = arriba()
		if not ((d is Dialogo or d is MenuPausa)):
			continue
		if d.en_escena:
			escondida = true
			if d.visible:
				ok(false, "mientras alguien anda, la caja de texto está escondida")
			continue
		if d.i != ultima:
			ultima = d.i
			var pegados: Array = []
			for o in M.mapa.get("objetos", []):
				if M.objeto_visible(o) and str(o.get("nombre", "")) != "" and junto(o):
					pegados.append(str(o["nombre"]))
			visto.append({"i": d.i, "texto": str(d.paginas[d.i]), "quien": Dialogo.quien(str(d.paginas[d.i])), "junto": pegados, "escondida": escondida, "voz": d.escena != null and d.escena.es_voz(d.i), "con_escena": d.escena != null})
			escondida = false
			if fotos.has(d.i):
				await foto(str(fotos[d.i]))
		P.pulsar("aceptar")
	if not con.is_empty():
		CambiarFrase.callar(antes)
	ok(fin[0], "el texto se lee hasta el final y se cierra")
	await cuadros(3)
	return visto

func _correr() -> void:
	await cuadros(6)
	P.pulsar("aceptar")  # Continuar
	for i in 60:
		await cuadros(2)
		if arriba() == null:
			break
		P.pulsar("aceptar")
	M = P.mundo
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	Nube.creador = false

	# ---- 0. Las piezas: órdenes y nombres
	var sep := Escena.separar(["{entra=Dra. Blanco desde 3,12} Al rato sube.", "Dra. Blanco: Hola.", "{sale} Se va.", "{voz} Encina: ¿Me oyes?", "{sale=tomasa}{entra=Tío Lucio desde borde} Ya."])
	ok(sep["paginas"] == ["Al rato sube.", "Dra. Blanco: Hola.", "Se va.", "Encina: ¿Me oyes?", "Ya."], "las órdenes no se ven: %s" % str(sep["paginas"]))
	var o0: Array = sep["ordenes"].get(0, [])
	var o4: Array = sep["ordenes"].get(4, [])
	ok(o0.size() == 1 and o0[0] == {"que": "entra", "quien": "Dra. Blanco", "desde": "3,12"} and sep["ordenes"][2][0]["que"] == "sale" and sep["ordenes"][3][0]["que"] == "voz" and o4.size() == 2 and o4[0] == {"que": "sale", "quien": "tomasa", "desde": ""} and o4[1] == {"que": "entra", "quien": "Tío Lucio", "desde": "borde"}, "se entienden {entra=… desde …}, {sale}, {sale=…} y {voz}")
	ok(Escena.separar(["{inicial=raposin} Hola", "{cosa rara} x"])["paginas"] == ["{inicial=raposin} Hola", "{cosa rara} x"], "lo que no es una orden de escena no se toca")
	ok(Escena.casa("Dra. Blanco", "la Dra. Blanco") and Escena.casa("Guarda", "el guarda del paso") and Escena.casa("Tío Lucio", "el tío Lucio, el barquero") and Escena.casa("Petra", "la abuela Petra") and not Escena.casa("Camino del este", "la Dra. Blanco") and not Escena.casa("Guarda del coto", "el guarda del paso") and not Escena.casa("Camino del este", "el vecino del camino del este") and Escena.casa("Aldonza", "la cetrera Aldonza, en su halconera") and Escena.casa("Campeón", "las alimañas del campeón del barrio", true), "los nombres casan: «Dra. Blanco» con «la Dra. Blanco», «Guarda» con «el guarda del paso»…")

	# ---- 1. El caso de Javier: el Viejo del Risco. La Dra. Blanco sube por el sendero, habla a su lado y se va.
	for b in ["foto_vista", "descorche", "vencido_barquero_lucio"]:
		Partida.poner_bandera(b)
	M.cargar_mapa("sierra_san_pedro", 2, 11, "arriba")
	await cuadros(3)
	var dra := cosa("dra_blanco_lince")  # ganado el barquero, la del arroyo es la que presta la segunda cámara (15-12)
	var viejo: Dictionary = {}
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "viejo_risco":
			viejo = o
	ok(not dra.is_empty() and [int(dra["x"]), int(dra["y"])] == [33, 22] and not viejo.is_empty(), "sierra: la Dra. Blanco está en el arroyo (33,22), lejos del risco")
	var n_antes: int = M.mapa["objetos"].size()
	var v: Array = await leer(viejo["texto_cierre"], viejo, {1: "1_lince_dra_al_lado"})
	ok(v.size() == 3 and v[0]["quien"] == "" and v[0]["escondida"] and v[0]["junto"].has("la Dra. Blanco"), "«Al rato sube la Dra. Blanco…»: entra andando antes de esa página y ya está junto al jugador")
	ok(v.size() == 3 and v[1]["quien"] == "Dra. Blanco" and v[1]["junto"].has("la Dra. Blanco") and v[2]["junto"].has("la Dra. Blanco"), "cuando habla la Dra. Blanco, está a su lado")
	ok(not str(v[0]["texto"]).contains("{"), "la orden {entra=…} no se ve en el texto")
	ok([int(dra["x"]), int(dra["y"])] == [33, 22] and sobras() == 0 and M.mapa["objetos"].size() == n_antes and not dra.has("_x0"), "al acabar se va y vuelve a estar en el arroyo; no queda nada de la escena")
	ok(P.pila.is_empty(), "y se puede seguir jugando")

	# ---- 2. Quien no está en el mapa: el cazador, al encontrar a su perro (misión 4)
	M.cargar_mapa("jaral_perro", 8, 4, "arriba")
	await cuadros(3)
	var perro := cosa("perro_canelo")
	n_antes = M.mapa["objetos"].size()
	var m4: Dictionary = {}
	for m in Datos.misiones:
		if str(m["id"]) == "perro_del_cazador":
			m4 = m
	v = await leer(Misiones.paginas(str(m4["texto_fin"])), perro, {0: "2_cazador_entra"})
	ok(v.size() == 3 and v[0]["quien"] == "Eusebio" and v[0]["escondida"] and v[0]["junto"].has("Eusebio, el cazador"), "jaral: «Eusebio: ¡Canelo!…» y el cazador, que no estaba en este mapa, ha entrado y está a su lado")
	ok(M.mapa["objetos"].size() == n_antes and sobras() == 0 and de_nombre("Eusebio, el cazador").is_empty(), "al acabar se va por donde vino y no queda en el mapa")

	# ---- 3. Con quien se habla, y quien está al lado, no se mueven
	M.cargar_mapa("laboratorio", 4, 4, "arriba")
	await cuadros(3)
	var prof := cosa("profesora")
	v = await leer(["Profesora Encina: Con una alimaña no vas a ningún lado si no apuntas lo que ves."], cosa("ayudante"))
	ok(v.size() == 1 and not v[0]["escondida"] and [int(prof["x"]), int(prof["y"])] == [4, 2], "laboratorio: Encina está a dos casillas; habla desde su sitio, sin moverse")
	M.cargar_mapa("vegas", 12, 9, "arriba")
	await cuadros(3)
	var dra_v := cosa("dra_blanco")
	v = await leer(dra_v["texto"], dra_v)
	ok(not v.is_empty() and not v[0]["escondida"] and [int(dra_v["x"]), int(dra_v["y"])] == [12, 6], "vegas: hablando con la Dra. Blanco (es con quien se habla), nadie se mueve")
	v = await leer(["Camino del este: Mérida, a una legua."])
	ok(v.size() == 1 and not v[0]["escondida"] and sobras() == 0, "un cartel («Camino del este: …») no trae a nadie")

	M.cargar_mapa("siberia", 10, 22, "arriba")
	await cuadros(3)
	var cadena := cosa("cadena_jaral")
	if not cadena.is_empty():
		v = await leer(cadena["texto"], cadena)
		ok(v.size() == 2 and not v[1]["escondida"] and sobras() == 0, "siberia: «Guarda del coto: …» en la cadena, con el guarda del jaral al lado: es él quien habla, no viene el otro guarda")
	else:
		ok(Partida.bandera("jaral_abierto"), "(siberia: la cadena del jaral ya no está en esta partida)")

	# ---- 4. Quien está en el mapa pero lejos viene andando desde su sitio y luego vuelve
	M.cargar_mapa("vegas", 22, 5, "abajo")
	await cuadros(3)
	var hort := cosa("hortelano")
	v = await leer(["Hortelano: ¡Eh, tú! No me pises los tomates.", "Y dile a la doctora que anoche hozaron otra vez."], {}, {0: "3_hortelano_viene"})
	ok(v.size() == 2 and v[0]["escondida"] and v[0]["junto"].has("el hortelano") and v[1]["junto"].has("el hortelano"), "vegas: el hortelano, que estaba lejos, viene hasta el jugador para hablar")
	ok([int(hort["x"]), int(hort["y"])] == [7, 10] and sobras() == 0 and not hort.has("_x0"), "y al acabar vuelve a su huerta (7,10)")

	# ---- 5. {entra=…} de quien acaba de salir por una bandera: llega andando a su sitio y se queda (misión 27)
	Partida.poner_bandera("vencido_cabecilla_furtivos")
	M.cargar_mapa("sierra_san_pedro", 30, 7, "arriba")
	await cuadros(3)
	var tomasa := cosa("tomasa")
	var m27: Dictionary = {}
	for m in Datos.misiones:
		if str(m["id"]) == "la_foto":
			m27 = m
	n_antes = M.mapa["objetos"].size()
	v = await leer(Misiones.paginas(str(m27["texto_fin"])), {}, {0: "4_tomasa_llega"})
	ok(v.size() == 2 and v[0]["quien"] == "Tomasa" and v[0]["escondida"] and v[0]["junto"].has("Tomasa, la guarda"), "sierra: Tomasa llega andando antes de «Tomasa: Quieto ahí…»")
	ok([int(tomasa["x"]), int(tomasa["y"])] == [31, 7] and sobras() == 0 and not tomasa.has("_x0") and M.mapa["objetos"].size() == n_antes, "y se queda en su sitio (31,7)")
	Partida.datos["banderas"].erase("vencido_barquero_lucio")  # la misión 27 es anterior al barquero: en el arroyo está la Dra. de entonces
	M.cargar_mapa("sierra_san_pedro", 32, 22, "arriba")
	await cuadros(3)
	dra = cosa("dra_blanco_arroyo")
	var ini27: Array = Misiones.paginas(str(m27["texto_inicio"]))
	v = await leer(ini27, cosa("camara_trampa"))
	ok(v.size() == ini27.size() and not v[0]["escondida"] and v[1]["quien"] == "Dra. Blanco" and v[1]["escondida"] and [int(dra["x"]), int(dra["y"])] == [33, 22] and sobras() == 0, "la foto: la Dra. Blanco llega andando al arroyo antes de hablar y se queda allí")

	# ---- 6. {voz}: una llamada no trae a nadie; {sale}: se va a media conversación
	M.cargar_mapa("jaral_perro", 8, 4, "arriba")
	await cuadros(3)
	n_antes = M.mapa["objetos"].size()
	v = await leer(["{voz} Dra. Blanco: ¿Me oyes? Te llamo desde el castillo.", "Cuelga."], {}, {0: "5_llamada"})
	ok(v.size() == 2 and v[0]["voz"] and not v[0]["escondida"] and not v[0]["junto"].has("la Dra. Blanco") and M.mapa["objetos"].size() == n_antes, "con {voz}, la Dra. Blanco habla por teléfono y no entra")
	v = await leer(["{entra=Dra. Blanco desde borde} Llega la doctora.", "Dra. Blanco: Sigue tú.", "{sale} La doctora se va por el jaral.", "Te quedas solo."])
	ok(v.size() == 4 and v[1]["junto"].has("la Dra. Blanco") and not v[2]["junto"].has("la Dra. Blanco") and v[2]["escondida"] and not v[3]["junto"].has("la Dra. Blanco") and sobras() == 0 and M.mapa["objetos"].size() == n_antes, "con {sale}, se va antes de esa página")

	# ---- 7. Sin escena: el creador leyendo personajes, y con otra pantalla abierta
	M.sin_escena = true
	v = await leer(["Eusebio: ¡Canelo!"])
	ok(v.size() == 1 and not v[0]["con_escena"] and not v[0]["escondida"] and M.mapa["objetos"].size() == n_antes, "con Mundo.sin_escena (el creador leyendo), nadie entra")
	M.sin_escena = false
	ok(P.hay_escena(), "andando por el mapa, hay escena")
	P.abrir_menu()
	await cuadros(4)
	ok(not P.hay_escena(), "con el menú abierto, no")
	P.pulsar("cancelar")
	await cuadros(4)
	ok(P.pila.is_empty() and not M.bloqueado, "al final, nada abierto y se puede andar")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
