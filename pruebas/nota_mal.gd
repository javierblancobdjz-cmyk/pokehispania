extends Node
## Prueba de «Esto está mal» (codigo/nota_mal.gd) y de la pestaña «Tus notas» del Panel de la beta.
## NO toca la red ni el servidor de verdad: usa el servidor simulado de pruebas/panel_beta.gd (clase Servidor), que hace
## lo mismo que supabase/20261213231933_pkh_notas_creador.sql. La cuenta «de creador» solo existe en ese servidor de mentira.
## Necesita VENTANA (para poder sacar la foto). Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --audio-driver Dummy --path . --resolution 540x1170 -- --prueba=res://pruebas/nota_mal.gd --tactil=1 --guardado=<copia>
##      (o --resolution 960x720 sin --tactil, para el ordenador). Con --cap=<carpeta> [--pref=<prefijo>] deja capturas.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const PB = preload("res://pruebas/panel_beta.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const NotaMal = preload("res://codigo/nota_mal.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const UI = preload("res://codigo/ui.gd")

const NOMBRE := "probeta"   ## cuenta de mentira: solo existe en el servidor simulado
const PIN := "4821"

var P
var M
var S
var fallos := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func en_lista() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func pasar_textos() -> void:
	for i in 100:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
			return
		await pulsar("aceptar")

func elige(empieza: String) -> bool:
	await pasar_textos()
	if not en_lista():
		return false
	var t = arriba()
	for k in t.opciones.size():
		if str(t.opciones[k]).begins_with(empieza):
			t.sel = k
			await pulsar("aceptar")
			await cuadros(3)
			return true
	return false

func cuadro() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == NotaMal else null

func panel() -> Variant:
	var t = arriba()
	return t if t != null and t.get_script() == PanelBeta else null

func boton() -> Control:
	return P.marco.get_node_or_null("BotonEstoEstaMal")

## De coordenadas de un nodo de lienzo a píxeles de la ventana.
func a_ventana(n: CanvasItem, p: Vector2) -> Vector2:
	return n.get_viewport().get_final_transform() * (n.get_global_transform_with_canvas() * p)

func clic(donde: Vector2) -> void:
	for apretar in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = apretar
		ev.position = donde
		ev.global_position = donde
		Input.parse_input_event(ev)
		await cuadros(2)

func tecla(k: Key) -> void:
	for apretar in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = k
		ev.physical_keycode = k
		ev.pressed = apretar
		Input.parse_input_event(ev)
		await cuadros(2)

func esperar_cuadro() -> Variant:
	for i in 90:
		if cuadro() != null:
			return cuadro()
		await cuadros(1)
	return null

func esperar_libre(c) -> void:
	for i in 120:
		if not c.ocupado:
			return
		await cuadros(1)

func llamadas_de(f: String) -> int:
	return S.llamadas.count(f)

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	await cuadros(4)
	comprobar(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")
	comprobar(not Nube.activa(), "la prueba no tiene red: Nube.activa() es falso")
	comprobar(DisplayServer.get_name() != "headless", "la prueba va con ventana (para poder sacar la foto)")
	var nube_antes = Partida.datos.get("nube")
	S = PB.Servidor.new()
	S.cuenta(NOMBRE, PIN, true)
	S.cuenta("normal", "1111", false)
	PanelBeta.servidor = S.llamar
	PanelBeta.desfase_min = 60
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	await _sin_marca()
	await _con_marca()
	await _errores()
	await _pestana()
	PanelBeta.servidor = Callable()
	PanelBeta.desfase_min = PanelBeta.NADA
	Nube.creador = false
	Red.activo = false
	if nube_antes == null:
		Partida.datos.erase("nube")
	else:
		Partida.datos["nube"] = nube_antes
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- sin la marca: ni botón, ni tecla, ni llamadas

func _sin_marca() -> void:
	Nube.creador = false
	await cuadros(3)
	var b := boton()
	comprobar(b != null, "el botón está instalado sobre el mapa (escondido)")
	comprobar(b != null and not b.visible, "sin la marca, el botón no se ve")
	await foto("0_sin_marca")
	await tecla(NotaMal.TECLA)
	await cuadros(4)
	comprobar(cuadro() == null and P.pila.is_empty() and not M.bloqueado, "sin la marca, F8 no abre nada ni para el juego")
	# Un toque donde iría el botón tampoco hace nada.
	await clic(a_ventana(P.marco, Vector2(P.marco.size.x - 120, 40)))
	await cuadros(4)
	comprobar(cuadro() == null and P.pila.is_empty(), "sin la marca, tocar arriba a la derecha no abre nada")
	await NotaMal.empezar(P)
	comprobar(cuadro() == null and P.pila.is_empty() and not M.bloqueado, "sin la marca, NotaMal.empezar() no hace nada aunque se le llame")
	var r1: Dictionary = await PanelBeta.enviar_nota("mal", {"texto": "No debería salir del aparato.", "mapa": "badajoz"})
	var r2: Dictionary = await PanelBeta.notas()
	var r3: Dictionary = await PanelBeta.nota_foto(1)
	comprobar(r1["estado"] == "apagado" and r2["estado"] == "apagado" and r3["estado"] == "apagado", "sin la marca, enviar_nota, notas y nota_foto contestan «apagado»")
	comprobar(S.llamadas.size() == 0 and S.notas.is_empty(), "sin la marca no se ha hecho NINGUNA llamada al servidor (%d)" % S.llamadas.size())

# ---------------------------------------------------------------- con la marca: botón, foto y nota

func _con_marca() -> void:
	Nube.creador = true
	await cuadros(3)
	var b := boton()
	comprobar(b.visible, "con la marca, el botón «Esto está mal» se ve sobre el mapa")
	var rb := Rect2(b.position, b.size)
	comprobar(rb.end.x <= P.marco.size.x - 8.0 and rb.position.y <= 130.0 and rb.position.x > P.marco.size.x / 2.0, "arriba a la derecha del mapa: %s" % str(rb))
	var rot := str(M.mapa.get("rotulo", ""))
	var r_rot := Rect2(16, 16, UI.ancho_texto(rot, 34) + 104, 76) if rot != "" else Rect2()
	comprobar(not rb.intersects(r_rot), "no tapa el rótulo del sitio (%s: %s)" % [rot, str(r_rot)])
	comprobar(rb.size.y >= (60.0 if P.panel != null and P.panel.visible else 36.0) - 0.5, "y se puede tocar con el dedo (%d de alto)" % int(rb.size.y))
	await foto("1_boton_mapa")
	# Se esconde con un menú abierto, en una sala de amigos y con cualquier pantalla encima (combate, textos...).
	P.abrir_menu()
	await cuadros(4)
	comprobar(not b.visible, "con el menú abierto, el botón no se ve")
	await pulsar("cancelar")
	await cuadros(4)
	comprobar(P.pila.is_empty() and b.visible, "al cerrar el menú vuelve")
	Red.activo = true
	await cuadros(2)
	var en_sala: bool = b.visible
	await tecla(NotaMal.TECLA)
	comprobar(not en_sala and cuadro() == null and P.pila.is_empty(), "con una sala de amigos abierta: ni botón ni tecla")
	Red.activo = false
	var d := Dialogo.new()
	d.paginas = ["Una pantalla encima (como un combate)."]
	P.abrir(d)
	await cuadros(2)
	var tapado: bool = b.visible
	await tecla(NotaMal.TECLA)
	comprobar(not tapado and P.pila.size() == 1 and P.pila[0] == d, "con otra pantalla encima (combate, textos): ni botón ni tecla")
	P.cerrar(d)
	await cuadros(3)
	comprobar(S.llamadas.size() == 0, "nada de eso ha llamado al servidor")

	# Tocar el botón de verdad.
	var jx: int = M.jx
	var jy: int = M.jy
	await clic(a_ventana(b, b.size / 2.0))
	var c = await esperar_cuadro()
	comprobar(c != null, "tocar el botón abre el cuadro «Esto está mal»")
	if c == null:
		return
	await cuadros(3)
	comprobar(M.bloqueado and not b.visible, "con el cuadro abierto el juego está parado y el botón no se ve")
	comprobar(c.foto.has("b64"), "se ha sacado la foto de la pantalla")
	var largo := str(c.foto.get("b64", "")).length()
	comprobar(largo > 1000 and largo < PanelBeta.FOTO_MAX, "la foto pesa %d letras en base64 (menos de 400.000)" % largo)
	print("NOTA   foto: %d x %d píxeles, JPEG calidad %s, %d bytes, %d letras en base64" % [c.foto.get("ancho", 0), c.foto.get("alto", 0), str(c.foto.get("calidad", "")), c.foto.get("bytes", 0), largo])
	var img: Image = PanelBeta.imagen_de_foto(str(c.foto.get("b64", "")))
	comprobar(img != null and img.get_width() == NotaMal.FOTO_ANCHO, "la foto es un JPEG que se lee, de %d de ancho" % (img.get_width() if img != null else -1))
	comprobar(img != null and absf(float(img.get_height()) / img.get_width() - (P.marco.size.y - P.solape) / P.marco.size.x) < 0.02, "y tiene la forma del mapa que se ve (sin el panel de botones)")
	# Quieto: aunque se apriete una flecha, nadie anda.
	Input.action_press("derecha")
	await cuadros(30)
	Input.action_release("derecha")
	comprobar(M.jx == jx and M.jy == jy and not M.moviendo, "con el cuadro abierto, apretar una flecha no mueve al jugador")
	c.sel_modal = 0
	var t_auto: String = c.linea
	comprobar(t_auto.begins_with(str(M.mapa.get("nombre", ""))) and t_auto.contains("casilla %d,%d" % [M.jx, M.jy]) and t_auto.contains(PanelBeta.sello_propio()), "la línea automática: «%s»" % t_auto)
	comprobar(c.zonas().size() >= 3 and c.zona_en((c._cuadro(c.plan())["foto"] as Rect2).get_center()) == "foto", "la foto se puede tocar")
	await foto("2_cuadro_con_foto")
	# Tocar la foto: círculo rojo y punto en píxeles de la foto.
	var rf: Rect2 = c._cuadro(c.plan())["foto"]
	var donde := rf.position + rf.size * Vector2(0.3, 0.6)
	await clic(a_ventana(c, donde))
	var esperado := Vector2(0.3 * c.foto["ancho"], 0.6 * c.foto["alto"])
	comprobar(c.punto != null and absf(float(c.punto["x"]) - esperado.x) <= 3.0 and absf(float(c.punto["y"]) - esperado.y) <= 3.0, "tocar la foto guarda el punto en píxeles de la foto: %s (esperado ~%s)" % [str(c.punto), str(esperado.round())])
	await foto("3_cuadro_circulo")
	# Vacía y de 2 letras: no se manda.
	var antes: int = S.llamadas.size()
	c.pulsar_zona("mandar")
	await esperar_libre(c)
	comprobar(S.llamadas.size() == antes and c.fase == "nota" and c.nota_error == PanelBeta.mensaje("falta_texto"), "nota vacía: no se manda y el cuadro lo dice")
	c.poner_texto("  ab ")
	c.pulsar_zona("mandar")
	await esperar_libre(c)
	comprobar(S.llamadas.size() == antes and c.fase == "nota" and c.nota_error != "", "nota de 2 letras: tampoco se manda")
	var escrito := "La casa de abajo no tiene puerta y la señora se queda atascada en el seto."
	c.poner_texto(escrito)
	await foto("4_nota_escrita")
	c.pulsar_zona("mandar")
	await esperar_libre(c)
	await cuadros(2)
	comprobar(S.llamadas.size() == antes + 1 and S.llamadas[-1] == "pkh_nota_enviar", "«Mandar al Mac» hace una llamada a pkh_nota_enviar")
	var n: Dictionary = S.notas[-1] if not S.notas.is_empty() else {}
	comprobar(n.get("tipo") == "mal" and n.get("texto") == escrito and n.get("decidido_por") == NOMBRE and n.get("estado") == "enviada", "el servidor la tiene: tipo «mal», el texto, la cuenta y «enviada»")
	comprobar(n.get("mapa") == M.mapa_id and n.get("x") == M.jx and n.get("y") == M.jy and n.get("sello_beta") == PanelBeta.sello_propio(), "con el mapa (%s), la casilla (%s,%s) y el sello de la beta (%s)" % [n.get("mapa"), n.get("x"), n.get("y"), n.get("sello_beta")])
	comprobar(n.get("foto") == c.foto["b64"], "con la foto entera")
	var ctx: Dictionary = n.get("contexto", {})
	comprobar(typeof(ctx.get("punto")) == TYPE_DICTIONARY and int(ctx["punto"]["x"]) == int(c.punto["x"]) and int(ctx["punto"]["y"]) == int(c.punto["y"]), "el contexto lleva el punto tocado: %s" % str(ctx.get("punto")))
	var claves_ctx := ["punto", "mision", "misiones_en_marcha", "mapa_nombre", "dir", "delante", "cerca", "hora", "sello_beta", "beta", "manejo", "foto", "equipo"]
	var faltan: Array = claves_ctx.filter(func(k): return not ctx.has(k))
	comprobar(faltan.is_empty(), "y lo demás del contexto (misión, quién hay cerca, hora...); faltan: %s" % str(faltan))
	var sin_foto := ctx.duplicate(true)
	print("NOTA   contexto mandado: %s" % JSON.stringify(sin_foto))
	comprobar(c.fase == "enviada" and c.id_enviada == int(n.get("id", -2)), "el cuadro dice «Enviada al Mac» con su número (%d)" % c.id_enviada)
	await foto("5_enviada")
	c.pulsar_zona("vale")
	await cuadros(4)
	comprobar(P.pila.is_empty() and not M.bloqueado and boton().visible, "«Vale» cierra el cuadro: el juego sigue y el botón vuelve")
	# La tecla F8, con la marca: abre el cuadro; «Cancelar» (Esc) lo cierra sin mandar nada.
	antes = S.llamadas.size()
	await tecla(NotaMal.TECLA)
	var c2 = await esperar_cuadro()
	comprobar(c2 != null, "con la marca, F8 abre el cuadro")
	if c2 != null:
		await cuadros(3)
		if c2._editor != null:
			c2._editor.text = "Escrito en el campo de texto del ordenador."
			c2._editor.text_changed.emit()
			comprobar(c2._texto_escrito() == "Escrito en el campo de texto del ordenador.", "fuera del móvil con navegador, se escribe en un campo de texto")
			c2._editor.text = "x".repeat(1200) + "\nmás"
			c2._editor.text_changed.emit()
			comprobar(c2._editor.text.length() == 1000 and not c2._editor.text.contains("\n"), "el campo no deja pasar de 1000 letras ni meter saltos de línea")
		await pulsar("cancelar")
		await cuadros(3)
		comprobar(P.pila.is_empty() and not M.bloqueado and S.llamadas.size() == antes, "«Cancelar» cierra sin mandar nada")

# ---------------------------------------------------------------- cada estado de error

func _abrir_y_mandar(texto: String) -> Variant:
	NotaMal.empezar(P)  # sin esperar: se queda esperando a que se cierre el cuadro
	var c = await esperar_cuadro()
	if c == null:
		return null
	await cuadros(2)
	c.poner_texto(texto)
	c.pulsar_zona("mandar")
	await esperar_libre(c)
	await cuadros(2)
	return c

func _cerrar(c) -> void:
	if c != null and cuadro() == c:
		c.pulsar_zona("cancelar")
	await cuadros(4)

## 200 notas de hoy en el servidor: la siguiente choca con el tope («demasiadas»).
func _rellenar_200() -> void:
	for i in 200:
		S.notas.append({"id": 9000 + i, "tipo": "mal", "mapa": "", "x": null, "y": null, "contexto": {}, "texto": "relleno", "cambios": [], "foto": null,
			"sello_beta": "", "decidido_por": NOMBRE, "decidido_en": "2026-12-14T00:00:00+00:00", "estado": "enviada", "respuesta": "", "atendida_en": null, "atendida_por": null})

func _errores() -> void:
	var nb := {"nombre": NOMBRE, "pin": PIN}
	var casos := [
		["pin", {"nombre": NOMBRE, "pin": "0000"}, func(): pass, func(): pass],
		["nuevo", {"nombre": "nadie", "pin": PIN}, func(): pass, func(): pass],
		["datos", {"nombre": NOMBRE, "pin": "12"}, func(): pass, func(): pass],
		["no_creador", {"nombre": "normal", "pin": "1111"}, func(): pass, func(): pass],
		["bloqueada", nb, func(): S.cuentas[NOMBRE]["bloqueada"] = true, func(): S.cuentas[NOMBRE]["bloqueada"] = false],
		["sin_conexion", nb, func(): S.cortado = true, func(): S.cortado = false],
		["demasiadas", nb, _rellenar_200, func(): S.notas = S.notas.filter(func(x): return int(x["id"]) < 9000)],
	]
	for caso in casos:
		Partida.datos["nube"] = caso[1]
		(caso[2] as Callable).call()
		var notas_antes: int = S.notas.size()
		var c = await _abrir_y_mandar("Algo que no se manda por «%s»." % caso[0])
		var ok: bool = c != null and c.fase == "nota" and c.nota_error == PanelBeta.mensaje(caso[0]) and cuadro() == c and S.notas.size() == notas_antes
		comprobar(ok, "con «%s»: el cuadro sigue abierto con lo escrito y dice «%s»" % [caso[0], PanelBeta.mensaje(caso[0])])
		if caso[0] == "sin_conexion":
			await foto("5b_error_sin_conexion")
		await _cerrar(c)
		(caso[3] as Callable).call()
	Partida.datos["nube"] = nb
	comprobar(P.pila.is_empty() and not M.bloqueado, "tras los errores el juego sigue en pie")
	# Los que el juego ya no manda (el servidor los rechazaría igual): tipo, falta_texto, cambios, foto_grande.
	var antes: int = S.llamadas.size()
	var e_tipo: Dictionary = await PanelBeta.enviar_nota("otra", {"texto": "Tipo que no existe."})
	var e_texto: Dictionary = await PanelBeta.enviar_nota("frase", {"texto": " ab "})
	var e_cambios: Dictionary = await PanelBeta.enviar_nota("mapa", {"texto": "", "cambios": []})
	var muchos: Array = []
	for i in 401:
		muchos.append({"x": i % 20, "y": i / 20, "letra": "b"})
	var e_cambios2: Dictionary = await PanelBeta.enviar_nota("mapa", {"texto": "", "cambios": muchos})
	var e_foto: Dictionary = await PanelBeta.enviar_nota("mal", {"texto": "Foto enorme.", "foto": "A".repeat(PanelBeta.FOTO_MAX + 1)})
	comprobar(e_tipo["estado"] == "tipo" and e_texto["estado"] == "falta_texto" and e_cambios["estado"] == "cambios" and e_cambios2["estado"] == "cambios" and e_foto["estado"] == "foto_grande" and S.llamadas.size() == antes,
		"el juego no manda un tipo raro, un texto de 2 letras, un mapa sin cambios (o con 401) ni una foto de más de 400.000: «tipo», «falta_texto», «cambios», «foto_grande» sin llamar")
	var crudo := func(tipo: String, d: Dictionary) -> String:
		var r: Dictionary = await PanelBeta.llamar("nota_enviar", {"p_tipo": tipo, "p_datos": d})
		return str(r["estado"])
	var s1: String = await crudo.call("otra", {"texto": "Tipo que no existe."})
	var s2: String = await crudo.call("mal", {"texto": " ab "})
	var s3: String = await crudo.call("mapa", {"cambios": []})
	var s4: String = await crudo.call("mal", {"texto": "Foto enorme.", "foto": "A".repeat(PanelBeta.FOTO_MAX + 1)})
	comprobar([s1, s2, s3, s4] == ["tipo", "falta_texto", "cambios", "foto_grande"], "y si llegaran, el servidor contesta lo mismo: %s" % str([s1, s2, s3, s4]))
	var bien := true
	for e in ["ok", "pin", "bloqueada", "nuevo", "datos", "no_creador", "tipo", "falta_texto", "cambios", "foto_grande", "demasiadas", "sin_conexion", "sin_cuenta", "apagado", "sin_foto", "foto_rota"]:
		if e != "ok":
			bien = bien and PanelBeta.MENSAJES.has(e) and PanelBeta.mensaje(e).length() > 25
	comprobar(bien, "cada estado de pkh_nota_enviar (y los del cliente) tiene su mensaje en español")
	# Preparado para las herramientas que vendrán: «frase» y «mapa» se mandan por el mismo camino.
	var f: Dictionary = await PanelBeta.enviar_nota("frase", {"texto": "«¡Qué calor! Mi nieto vio un rastro de jabalí junto al Guadiana.»", "mapa": "badajoz", "x": 7, "y": 14,
		"sello_beta": PanelBeta.sello_propio(), "contexto": {"quien": "Señora de la plaza", "mision": "cuaderno_dra_blanco", "frase": 2}})
	var cm: Array = []
	for i in 4:
		cm.append({"x": 10 + i, "y": 5, "antes": ".", "despues": "b"})
	var mp: Dictionary = await PanelBeta.enviar_nota("mapa", {"texto": "Arbustos y piedra para cortar la calle recta.", "mapa": "badajoz", "cambios": cm, "sello_beta": PanelBeta.sello_propio()})
	comprobar(f["estado"] == "ok" and mp["estado"] == "ok" and S.nota(f["id"])["tipo"] == "frase" and S.nota(mp["id"])["cambios"].size() == 4, "«frase» y «mapa» ya se pueden mandar con enviar_nota()")

# ---------------------------------------------------------------- la pestaña «Tus notas»

func _pestana() -> void:
	# Una nota más, «mal», sin foto; y el Mac atiende las otras: cuatro estados.
	var otra: Dictionary = await PanelBeta.enviar_nota("mal", {"texto": "El cartel de la espartería no se puede leer de noche.", "mapa": "badajoz", "x": 3, "y": 9, "sello_beta": PanelBeta.sello_propio()})
	var con_foto: Dictionary = {}
	for n in S.notas:
		if n["foto"] != null:
			con_foto = n
	var frase: Dictionary = {}
	var mapa: Dictionary = {}
	for n in S.notas:
		if n["tipo"] == "frase":
			frase = n
		if n["tipo"] == "mapa":
			mapa = n
	S.atender(int(con_foto["id"]), "en_curso", "")
	S.atender(int(frase["id"]), "en_beta", "Frase cambiada en la beta de las 02:40.")
	S.atender(int(mapa["id"]), "descartada", "La calle recta es a propósito: lleva al puente.")
	comprobar(otra["estado"] == "ok", "hay notas en los cuatro estados (enviada, en curso, en tu beta, descartada)")
	P.abrir_menu()
	await cuadros(4)
	await elige("Creador")
	await elige("Panel de la beta")
	await cuadros(4)
	var p = panel()
	comprobar(p != null and p.fase == "lista" and p.pestana == "cambios", "se abre el Panel de la beta en «Cambios»")
	if p == null:
		return
	var ids: Array = p.zonas().map(func(z): return str(z["id"]))
	comprobar(ids.has("pestana:cambios") and ids.has("pestana:notas"), "arriba, las pestañas «Cambios» y «Tus notas»")
	comprobar(llamadas_de("pkh_panel_notas") == 0, "abrir el panel no pide las notas todavía")
	var antes: int = S.llamadas.size()
	p.pulsar_zona("pestana:notas")
	for i in 60:
		if p.notas_estado == "ok" or p.fase == "error":
			break
		await cuadros(1)
	await cuadros(2)
	comprobar(p.pestana == "notas" and p.notas_estado == "ok" and S.llamadas.slice(antes) == ["pkh_panel_notas"], "«Tus notas» hace una sola llamada, a pkh_panel_notas: %s" % str(S.llamadas.slice(antes)))
	comprobar(p.notas_lista.size() == S.notas.size() and llamadas_de("pkh_panel_nota_foto") == 0, "trae las %d notas, sin pedir ninguna foto" % p.notas_lista.size())
	var tar: Array = p.plan()["tarjetas"]
	var textos := []
	for m in tar:
		for pz in m["piezas"]:
			textos.append(str(pz["texto"]))
	for ch in ["ENVIADA", "EL MAC ESTÁ EN ELLO", "EN TU BETA: MÍRALO", "DESCARTADA"]:
		comprobar(textos.has(ch), "chapa «%s»" % ch)
	comprobar(textos.has("Esto está mal · Badajoz") and textos.has("Frase · Señora de la plaza") and textos.has("Mapa · Badajoz, 4 cambios"), "cada tipo con su título: «Esto está mal · Badajoz», «Frase · Señora de la plaza», «Mapa · Badajoz, 4 cambios»")
	comprobar(textos.has("El Mac: La calle recta es a propósito: lleva al puente.") and textos.has("El Mac: Frase cambiada en la beta de las 02:40."), "y la respuesta del Mac")
	var i_foto := -1
	for i in p.notas_lista.size():
		if int(p.notas_lista[i]["id"]) == int(con_foto["id"]):
			i_foto = i
	await foto("6_tus_notas")
	await _a_la_vista(p, i_foto)
	await foto("6b_tus_notas_abajo")
	comprobar(i_foto >= 0 and p.zonas().map(func(z): return str(z["id"])).has("foto:%d" % i_foto), "la nota con foto lleva «Ver foto»; las otras no: %s" % str(p.zonas().map(func(z): return str(z["id"]))))
	comprobar(p._pie == null or not p._pie.visible, "en «Tus notas» no sale el botón grande de pasar a todos")
	# «Ver foto»: se pide esa y solo esa.
	antes = S.llamadas.size()
	p.pulsar_zona("foto:%d" % i_foto)
	for i in 60:
		if not p.ocupado:
			break
		await cuadros(1)
	await cuadros(2)
	var id_f: int = int(con_foto["id"])
	comprobar(S.llamadas.slice(antes) == ["pkh_panel_nota_foto"] and p.fotos.has(id_f) and p.fotos_abiertas.has(id_f), "«Ver foto» pide esa foto (una llamada) y la enseña en la tarjeta")
	var tiene_imagen := false
	for pz in p.plan()["tarjetas"][i_foto]["piezas"]:
		if str(pz["que"]) == "imagen":
			tiene_imagen = true
	var ancho_f: int = (p.fotos[id_f] as Texture2D).get_width() if p.fotos.has(id_f) else -1
	comprobar(tiene_imagen and ancho_f == NotaMal.FOTO_ANCHO, "la tarjeta enseña la foto (%d de ancho) con el punto marcado" % ancho_f)
	var r_f: Rect2 = p.plan()["tarjetas"][i_foto]["r"]
	p.desplazo = r_f.position.y
	p._acotar()
	p._repintar()
	await foto("7_foto_abierta")
	p.desplazo = 0.0
	p._repintar()
	await _a_la_vista(p, i_foto)
	p.pulsar_zona("foto:%d" % i_foto)
	await cuadros(2)
	await _a_la_vista(p, i_foto)
	p.pulsar_zona("foto:%d" % i_foto)
	await cuadros(2)
	comprobar(S.llamadas.slice(antes) == ["pkh_panel_nota_foto"] and p.fotos_abiertas.has(id_f), "ocultarla y volver a verla no la pide otra vez")
	var sf: Dictionary = await PanelBeta.nota_foto(int(frase["id"]))
	comprobar(sf["estado"] == "sin_foto", "una nota sin foto contesta «sin_foto»")
	# Teclado: arriba y abajo por las notas, izquierda vuelve a «Cambios».
	p.sel = 0
	p.desplazo = 0.0
	await pulsar("abajo")
	comprobar(p.sel == 1, "flecha abajo pasa a la nota siguiente")
	# Las 40 últimas.
	for i in 45:
		await PanelBeta.enviar_nota("mal", {"texto": "Nota de relleno %d." % i, "mapa": "badajoz"})
	await p.cargar_notas()
	await cuadros(2)
	comprobar(p.notas_lista.size() == 40 and str(p.notas_lista[0]["texto"]) == "Nota de relleno 44.", "con %d notas en el servidor, salen las 40 últimas, la más nueva arriba" % S.notas.size())
	# Errores: sin conexión al traer las notas, y «Reintentar».
	S.cortado = true
	await p.cargar_notas()
	await cuadros(2)
	comprobar(p.fase == "error" and p.error_estado == "sin_conexion" and p._titulo_error() == PanelBeta.TEXTOS["error_notas"], "sin conexión: «%s» — %s" % [p._titulo_error(), PanelBeta.mensaje("sin_conexion")])
	await foto("8_notas_sin_conexion")
	S.cortado = false
	p.pulsar_zona("reintentar")
	for i in 60:
		if not p.ocupado:
			break
		await cuadros(1)
	comprobar(p.fase == "lista" and p.notas_estado == "ok", "«Reintentar» las trae al volver la conexión")
	Partida.datos["nube"] = {"nombre": "normal", "pin": "1111"}
	await p.cargar_notas()
	comprobar(p.fase == "error" and p.error_estado == "no_creador", "con una cuenta que no es de creador el servidor contesta «no_creador» y se dice")
	p.pulsar_zona("volver")
	await cuadros(2)
	comprobar(p.fase == "lista" and p.pestana == "cambios" and panel() == p, "«Volver» de ese error lleva a «Cambios», sin cerrar el panel")
	Partida.datos["nube"] = {"nombre": NOMBRE, "pin": PIN}
	await pulsar("cancelar")
	await cuadros(3)
	for i in 6:
		if P.pila.is_empty():
			break
		await pulsar("cancelar")
		await cuadros(2)
	comprobar(P.pila.is_empty() and not M.bloqueado, "fin: todo cerrado, en el mundo")

## Corre la lista del panel hasta que los botones de esa tarjeta se ven.
func _a_la_vista(p, i: int) -> void:
	var pl: Dictionary = p.plan()
	var r: Rect2 = pl["tarjetas"][i]["r"]
	var alto: float = pl["vista"].size.y
	p.desplazo = clampf(r.end.y - alto + 4.0, 0.0, maxf(0.0, float(pl["alto_contenido"]) - alto))
	p._repintar()
	await cuadros(2)
