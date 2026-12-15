extends Node
## Prueba del laboratorio de combates del creador (Menú > Creador > Laboratorio de combates).
## Parte de una partida con equipo (la que deja humo.gd). No toca el servidor: la marca de creador se enciende aquí.
## Uso: godot --headless --path . -- --prueba=res://pruebas/laboratorio.gd --guardado=<copia de la partida de humo> --semilla=7
## Con ventana (--resolution 540x1170, --tactil=1) y --cap=<carpeta> deja capturas del móvil en vertical.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Creador = preload("res://codigo/creador.gd")
const Lab = preload("res://codigo/laboratorio.gd")
const UI = preload("res://codigo/ui.gd")

var P
var M
var fallos := 0
var vistos: Array = []       ## textos que han pasado por la caja durante el último combate
var datos_combate := {}      ## lo que tenía el combate al empezar
var foto_numeros := false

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
	await cuadros(4)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

func en_lista() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

## Acepta textos hasta que no quede caja abierta o haya una lista de opciones.
func pasar_textos() -> void:
	for i in 400:
		var t = arriba()
		if t == null or not ((t is Dialogo or t is MenuPausa)) or en_lista():
			return
		if not t.auto:
			vistos.append(str(t.paginas[t.i]))
		await pulsar("aceptar")

func opciones() -> Array:
	return arriba().opciones if en_lista() else []

func pregunta() -> String:
	var t = arriba()
	return str(t.paginas[t.i]) if (t is Dialogo or t is MenuPausa) and not t.paginas.is_empty() else ""

## Elige la opción que empieza por ese texto; en las listas por páginas, pasa de página hasta dar con ella.
func elige(empieza: String) -> bool:
	for vuelta in 12:
		await pasar_textos()
		if not en_lista():
			return false
		var t = arriba()
		var mas := -1
		for k in t.opciones.size():
			if str(t.opciones[k]).begins_with(empieza):
				t.sel = k
				await pulsar("aceptar")
				await cuadros(2)
				return true
			if str(t.opciones[k]).begins_with("Más ("):
				mas = k
		if mas < 0:
			return false
		t.sel = mas
		await pulsar("aceptar")
	return false

func combate_abierto() -> Variant:
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Juega el combate que haya abierto: siempre el primer ataque (con red_primero, antes lanza una red).
## Se para en el resumen del laboratorio (o cuando ya no queda nada abierto).
func jugar_combate(red_primero: bool = false) -> void:
	vistos.clear()
	datos_combate = {}
	for i in 30:
		if combate_abierto() != null:
			break
		await cuadros(1)
	var c = combate_abierto()
	if c == null:
		return
	datos_combate = {"especie": str(c.rival["especie"]), "nivel": int(c.rival["nivel"]), "mote": str(c.rival.get("mote", "")), "salvaje": c.salvaje, "reserva": c.reserva.size(),
		"mias": Partida.datos["equipo"].duplicate(true), "lineas_max": 0}
	var red := red_primero
	for i in 4000:
		if combate_abierto() == null:
			break
		var t = arriba()
		if (t is Dialogo or t is MenuPausa) and not t.auto and not t.paginas.is_empty():
			var texto := str(t.paginas[t.i])
			if foto_numeros and texto.contains("Daño") and texto.contains("Precisión"):
				foto_numeros = false
				await foto("4_combate_con_numeros")
		if en_lista():
			var primera := str(t.opciones[0])
			if primera == "Luchar" and red:
				red = false
				t.sel = 1
			elif str(t.extra.get("estilo", "")) == "ataques":
				# Con la tabla nueva el primer ataque puede ser de solo efecto: se usa el de más fuerza.
				var ids: Array = t.extra.get("ids", [])
				t.sel = 0
				for k in ids.size():
					if int(Datos.ataques[ids[k]]["potencia"]) > int(Datos.ataques[ids[t.sel]]["potencia"]):
						t.sel = k
			else:
				t.sel = 0
			await pulsar("aceptar")
		elif (t is Dialogo or t is MenuPausa) and not t.auto:
			vistos.append(str(t.paginas[t.i]))
			await pulsar("aceptar")
		else:
			await pulsar("aceptar")
	await cuadros(3)

func lineas(texto: String) -> int:
	return int(round(UI.alto_parrafo(texto, 864, 30) / UI.alto_parrafo("a", 864, 30)))

func con_numeros() -> Array:
	var r: Array = []
	for t in vistos:
		if str(t).contains("Daño ") and str(t).contains("Precisión"):
			r.append(str(t))
	return r

func foto_partida() -> String:
	return JSON.stringify(Partida.datos)

func fichero() -> String:
	return FileAccess.get_file_as_string(Partida.ruta_guardado)

func _correr() -> void:
	await cuadros(6)
	await pulsar("aceptar")  # Continuar
	await pasar_textos()
	await cuadros(4)
	comprobar(P.pila.is_empty() and M.visible and not Partida.datos["equipo"].is_empty(), "partida cargada con equipo (%d alimañas)" % Partida.datos["equipo"].size())
	await _sin_marca()
	await _con_marca()
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

# ---------------------------------------------------------------- un jugador normal

func _sin_marca() -> void:
	Nube.creador = false
	P.abrir_menu()
	await cuadros(4)
	var ops: Array = opciones()
	comprobar(not ops.is_empty() and not ops.has("Creador"), "sin la marca, el menú no tiene «Creador»: %s" % str(ops))
	await pulsar("cancelar")
	await cuadros(3)
	var r: bool = await Creador.menu(P)
	comprobar(not r and P.pila.is_empty(), "sin la marca, el menú del creador no se abre aunque se le llame")
	await Lab.menu(P)
	comprobar(P.pila.is_empty(), "sin la marca, el menú del laboratorio no se abre aunque se le llame")
	comprobar(not Lab.poner("equipo", "hozon", 20) and not Lab.poner("rival", "hozon", 20) and Lab.equipo.is_empty() and Lab.rival.is_empty(), "sin la marca no se puede poner equipo de prueba ni rival")
	Lab.copiar_equipo_real()
	comprobar(Lab.equipo.is_empty(), "sin la marca no se copia el equipo")
	var ind: Dictionary = Partida.datos["equipo"][0]
	var vida: int = ind["vida"]
	ind["vida"] = 1
	Lab.curar()
	comprobar(ind["vida"] == 1, "sin la marca, curar no cura")
	ind["vida"] = vida
	var antes := foto_partida()
	var res: String = await Lab.combatir(P, Alimana.crear("hozon", 5), true)
	var res2: String = await Lab.aparecer(P, "hozon", 5)
	var res3: String = await Lab.combatir_rival(P)
	comprobar(res == "" and res2 == "" and res3 == "" and P.pila.is_empty() and combate_abierto() == null, "sin la marca no salta ningún combate del laboratorio")
	comprobar(Lab.combates_fijos(P).is_empty(), "sin la marca no hay lista de combates fijos")
	# Aunque los interruptores se quedaran encendidos en memoria, sin la marca no sale ningún número.
	Lab.en_combate = true
	Lab.numeros = true
	Lab.de_verdad = true
	var a: Dictionary = Partida.datos["equipo"][0]
	var b := Alimana.crear("hozon", 5)
	var texto := Lab.golpe(a, b, a["ataques"][0], {"fallo": false, "danio": 7, "eficacia": 2.0}, true)
	Lab.cae(b)
	comprobar(texto == "" and Lab.registro.is_empty() and Lab.exp_total == 0, "sin la marca, el combate no enseña ni apunta números")
	# Un combate normal de un jugador normal: ni una línea de números.
	P.combatir(Alimana.crear("patirroja", 2), true)
	await jugar_combate()
	await pasar_textos()
	comprobar(con_numeros().is_empty() and not vistos.is_empty() and Lab.registro.is_empty(), "un combate normal sin la marca no enseña números (%d textos vistos)" % vistos.size())
	Lab.en_combate = false
	Lab.de_verdad = false
	comprobar(foto_partida() != antes, "(ese combate normal sí ha contado, como siempre)")

# ---------------------------------------------------------------- el creador

func _con_marca() -> void:
	Nube.creador = true
	Creador.preparar()
	Partida.guardar()
	# La cuenta del daño que se enseña casa con la del combate.
	var mal := 0
	var a := Alimana.crear("lincandela", 40)
	for especie in Datos.orden_alimanas:
		var b := Alimana.crear(especie, 12)
		for id in a["ataques"]:
			var r: Array = Lab.rango(a, b, id)
			for i in 40:
				var g := Alimana.golpe(a, b, id, Partida.rng)
				if not g["fallo"] and (g["danio"] < r[0] or g["danio"] > r[1]):
					mal += 1
	comprobar(mal == 0, "el «de X a Y» que se enseña casa con el daño que calcula el combate (%d fuera)" % mal)
	# Lo mismo con subidas y bajadas de ataque y defensa, con todos los ataques de la tabla (también los de solo efecto).
	var mal2 := 0
	var vistos2 := 0
	for ea_n in [-2, -1, 0, 1, 2]:
		for ed_n in [-2, 0, 2]:
			var ea := {"ataque": ea_n, "defensa": 0, "precision": 0, "aturdida": false}
			var ed := {"ataque": 0, "defensa": ed_n, "precision": 0, "aturdida": false}
			for id in Datos.ataques:
				var b2 := Alimana.crear("hozon", 30)
				var r2: Array = Lab.rango(a, b2, id, ea, ed)
				var alto := 0
				var bajo := 99999
				for i in 60:
					var g2 := Alimana.golpe(a, b2, id, Partida.rng, ea, ed)
					if g2["fallo"]:
						continue
					vistos2 += 1
					alto = max(alto, int(g2["danio"]))
					bajo = min(bajo, int(g2["danio"]))
					if g2["danio"] < r2[0] or g2["danio"] > r2[1]:
						mal2 += 1
				if Alimana.solo_efecto(id) and (r2 != [0, 0] or alto != 0):
					mal2 += 1
	comprobar(mal2 == 0 and vistos2 > 1000, "también casa con ataque y defensa subidos o bajados, y un ataque de solo efecto da 0 (%d golpes, %d fuera)" % [vistos2, mal2])
	comprobar(Lab.veces(2.0) == "x2" and Lab.veces(0.5) == "x0,5" and Lab.veces(1.0) == "x1", "el multiplicador de tipo se escribe x2, x0,5, x1")

	P.abrir_menu()
	await cuadros(4)
	comprobar(opciones().has("Creador"), "con la marca, el menú tiene «Creador»")
	await elige("Creador")
	comprobar(opciones().has("Laboratorio de combates") and opciones().size() <= 13, "el menú del creador tiene «Laboratorio de combates» (%d opciones)" % opciones().size())
	await elige("Laboratorio de combates")
	comprobar(pregunta().begins_with("Laboratorio de combates") and opciones().size() == 10 and str(opciones()[8]) == "Minijuegos", "se abre el laboratorio (con «Minijuegos» desde el 15-12): %s" % str(opciones()))
	comprobar(lineas(pregunta()) <= 3, "el rótulo del laboratorio cabe en tres líneas (%d)" % lineas(pregunta()))
	await foto("1_menu_laboratorio")

	# 1) Equipo de prueba y rival, por el menú
	await elige("Equipo de prueba")
	comprobar(opciones().has("Añadir alimaña") and opciones().has("Copiar mi equipo"), "equipo de prueba vacío: se puede añadir o copiar el real")
	await elige("Añadir alimaña")
	comprobar(opciones().size() <= 9 and str(opciones()[0]).contains(" · "), "lista de alimañas por páginas: %s" % str(opciones()))
	await foto("2_elegir_alimana")
	var ultima: String = Datos.orden_alimanas[-1]
	var vista_ultima: bool = await elige(str(Datos.alimanas[ultima]["nombre"]) + " · ")
	comprobar(vista_ultima and pregunta().contains("nivel"), "se puede elegir la última alimaña de la tabla (%s) y pide nivel" % ultima)
	await pulsar("cancelar")  # deja el nivel: no se añade
	comprobar(Lab.equipo.is_empty(), "si se deja el nivel a medias no se añade nada")
	await elige("Añadir alimaña")
	await elige("Lincandela")
	var n0 := Lab.ultimo_nivel
	for i in 5:
		await elige("+10")
	await elige("+5")
	await elige("-1")
	comprobar(pregunta().contains("nivel %d" % (n0 + 54)) and lineas(pregunta()) <= 3, "el nivel se sube y se baja con botones: «%s»" % pregunta().replace("\n", " / "))
	await foto("3_elegir_nivel")
	await elige("Vale")
	comprobar(Lab.equipo.size() == 1 and Lab.equipo[0]["especie"] == "lincandela" and Lab.equipo[0]["nivel"] == n0 + 54, "equipo de prueba: Lincandela de nivel %d" % (n0 + 54))
	comprobar(str(opciones()[0]).begins_with("Lincandela Nv"), "y sale en la lista del equipo de prueba: %s" % str(opciones()))
	await elige("Atrás")
	await elige("Rival de prueba")
	await elige("Añadir alimaña")
	await elige("Hozón")
	for i in 6:
		await elige("-10")
	await elige("+5")
	await elige("Vale")
	await elige("Añadir alimaña")
	await elige("Patirroja")
	await elige("Vale")
	var nr: int = n0 + 54 - 60 + 5  # el nivel que se ofrece es el último que se eligió
	comprobar(Lab.rival.size() == 2 and Lab.rival[0]["especie"] == "hozon" and Lab.rival[0]["nivel"] == nr and Lab.rival[1]["especie"] == "patirroja" and Lab.rival[1]["nivel"] == nr, "rival de prueba: Hozón y Patirroja de nivel %d" % nr)
	await elige("Atrás")

	# 2) Combate de laboratorio contra el rival elegido
	var real_antes: Array = Partida.datos["equipo"].duplicate(true)
	var antes := foto_partida()
	var disco := fichero()
	foto_numeros = true
	await elige("Contra el rival")
	await jugar_combate()
	comprobar(datos_combate.get("especie", "") == "hozon" and datos_combate.get("nivel", 0) == nr and datos_combate.get("reserva", -1) == 1 and not datos_combate.get("salvaje", true), "combate contra el rival elegido: Hozón Nv %d y otra detrás, no salvaje" % nr)
	var mias: Array = datos_combate.get("mias", [])
	comprobar(mias.size() == 1 and mias[0]["especie"] == "lincandela" and JSON.stringify(mias) != JSON.stringify(real_antes), "se combate con el equipo de prueba, no con el real")
	var nums := con_numeros()
	var largo := 0
	for t in vistos:
		largo = max(largo, lineas(str(t)))
	comprobar(not nums.is_empty() and nums[0].contains("tipo x"), "con los números encendidos se ve el daño, el tipo y la precisión: «%s»" % (nums[0].replace("\n", " / ") if not nums.is_empty() else ""))
	comprobar(largo <= 3, "ningún texto del combate pasa de tres líneas (el más largo, %d)" % largo)
	await pasar_textos()
	comprobar(str(vistos[-1]).begins_with("Resultado: victoria") and str(vistos[-1]).contains("la partida sigue como estaba"), "al acabar dice el resultado: «%s»" % str(vistos[-1]).replace("\n", " / "))
	comprobar(pregunta().contains("Experiencia que se ganaría: %d" % Lab.exp_total) and Lab.exp_total > 0 and lineas(pregunta()) <= 3, "y el resumen con la experiencia que se ganaría: «%s»" % pregunta().replace("\n", " / "))
	await elige("Golpe a golpe")
	vistos.clear()
	await pasar_textos()
	comprobar(not vistos.is_empty() and (str(vistos[0]).begins_with("Tú: ") or str(vistos[0]).begins_with("Rival: ")) and Lab.lineas_registro().size() >= 4, "«Golpe a golpe» repasa el combate (%d líneas): «%s»" % [Lab.lineas_registro().size(), str(vistos[0]).replace("\n", " / ") if not vistos.is_empty() else ""])
	comprobar(foto_partida() == antes, "tras el combate de laboratorio Partida.datos es idéntico (JSON igual)")
	comprobar(fichero() == disco, "y el guardado en disco no se ha tocado")
	comprobar(pregunta().begins_with("Laboratorio de combates") and not Lab.en_combate, "se vuelve al menú del laboratorio")

	# 2 bis) Combate fijo de un mapa, con su equipo real
	var fijos: Array = Lab.combates_fijos(P)
	var en_mapas := 0
	for m in Creador.mapas():
		for o in Datos.mapa(str(m["id"])).get("objetos", []):
			if str(o.get("guion", "")) == "combate":
				en_mapas += 1
	comprobar(fijos.size() == en_mapas and en_mapas > 0, "la lista trae todos los combates fijos de los mapas (%d de %d)" % [fijos.size(), en_mapas])
	var elegido := {}
	for f in fijos:
		if f["equipo"].size() >= 2 and elegido.is_empty():
			elegido = f
	comprobar(not elegido.is_empty(), "hay algún combate fijo con varias alimañas: %s" % str(elegido.get("nombre", "")))
	await elige("Combate fijo")
	comprobar(pregunta().contains("%d en" % fijos.size()) and opciones().size() <= 9, "primero se elige el mapa: «%s» %s" % [pregunta().replace("\n", " / "), str(opciones())])
	await foto("5_combates_fijos_mapas")
	await elige(str(elegido["nombre_mapa"]) + " (")
	comprobar(pregunta().contains(str(elegido["nombre_mapa"])) and opciones().size() <= 7 and str(opciones()[0]).contains(" · Nv "), "y luego la persona, con sus niveles, por páginas de cinco: %s" % str(opciones()))
	await foto("5b_combates_fijos_personas")
	await elige(str(elegido["nombre"]) + " · ")
	comprobar(pregunta().contains(str(elegido["nombre_mapa"])) and pregunta().contains("Nv") and lineas(pregunta()) <= 3, "antes de combatir enseña persona, mapa y equipo: «%s»" % pregunta().replace("\n", " / "))
	await foto("6_combate_fijo_ficha")
	Lab.numeros = false
	await elige("Combatir")
	await jugar_combate()
	var o: Dictionary = elegido["o"]
	comprobar(datos_combate.get("especie", "") == str(o["especie"]) and datos_combate.get("nivel", 0) == int(o["nivel"]) and datos_combate.get("reserva", -1) == elegido["equipo"].size() - 1 and datos_combate.get("mote", "") == str(o.get("mote", "")), "combate fijo «%s» con su equipo real: %s Nv %d y %d detrás" % [elegido["nombre"], o["especie"], int(o["nivel"]), elegido["equipo"].size() - 1])
	comprobar(con_numeros().is_empty(), "con «Números: no» no sale ningún número")
	await pasar_textos()
	comprobar(Lab.ultimo_resultado == "victoria" and foto_partida() == antes and fichero() == disco, "tras el combate fijo de laboratorio (%s) la partida es idéntica y el disco también" % Lab.ultimo_resultado)
	comprobar(not Partida.bandera("vencido_" + str(o["id"])) or antes.contains("vencido_" + str(o["id"])), "y no deja bandera nueva")
	Lab.numeros = true

	# 4) Aparecer una salvaje concreta, de laboratorio (con una red por medio)
	await elige("Salvaje aquí")
	await elige("Rabonegro")
	for i in 3:
		await elige("-10")
	for i in 3:
		await elige("+1")
	await elige("Vale")
	await jugar_combate(true)
	comprobar(datos_combate.get("especie", "") == "rabonegro" and datos_combate.get("salvaje", false) and datos_combate.get("nivel", 0) >= 1, "aparece la salvaje pedida: %s Nv %d" % [datos_combate.get("especie", ""), datos_combate.get("nivel", 0)])
	var nivel_pedido: int = datos_combate.get("nivel", 0)
	await pasar_textos()
	await elige("Seguir")
	comprobar(foto_partida() == antes and fichero() == disco, "la salvaje de laboratorio (%s, con red lanzada) tampoco cambia la partida" % Lab.ultimo_resultado)

	# Curar al instante
	Partida.datos["equipo"][0]["vida"] = 1
	await elige("Curar al equipo")
	await pasar_textos()
	var curado := true
	for ind in Partida.datos["equipo"]:
		curado = curado and ind["vida"] == Alimana.vida_max(ind)
	comprobar(curado, "«Curar al equipo» deja al equipo de verdad con toda la vida")

	# Combate de verdad: hay que confirmarlo, y entonces sí cuenta
	await elige("De verdad")
	comprobar(pregunta().begins_with("De verdad") and lineas(pregunta()) <= 3, "«De verdad» pide confirmación: «%s»" % pregunta().replace("\n", " / "))
	await elige("No")
	comprobar(not Lab.de_verdad, "si se dice que no, sigue apagado")
	await elige("De verdad")
	await elige("Sí, de verdad")
	comprobar(Lab.de_verdad and pregunta().contains("DE VERDAD"), "encendido, el laboratorio lo avisa arriba")
	antes = foto_partida()
	disco = fichero()
	real_antes = Partida.datos["equipo"].duplicate(true)
	var sitio := "%s %d,%d" % [M.mapa_id, M.jx, M.jy]
	await elige("Salvaje aquí")
	await elige("Hozón")
	await elige("Vale")
	await jugar_combate()
	comprobar(datos_combate.get("especie", "") == "hozon" and datos_combate.get("nivel", 0) == nivel_pedido and JSON.stringify(datos_combate.get("mias", [])) == JSON.stringify(real_antes), "de verdad: salvaje Hozón al último nivel elegido (%d), con el equipo real" % nivel_pedido)
	await pasar_textos()
	await elige("Seguir")
	comprobar(Lab.ultimo_resultado == "victoria" and foto_partida() != antes and fichero() != disco, "el combate de verdad sí cambia la partida y se guarda (resultado: %s)" % Lab.ultimo_resultado)
	comprobar("%s %d,%d" % [M.mapa_id, M.jx, M.jy] == sitio, "y se sigue en el mismo sitio (%s)" % sitio)
	await elige("Atrás")
	comprobar(not Lab.de_verdad, "al salir del laboratorio, «De verdad» se apaga solo")
	comprobar((arriba() is Dialogo or arriba() is MenuPausa) and arriba().extra.has("creador") and opciones().has("Laboratorio de combates"), "«Atrás» vuelve al menú del creador")
	await pulsar("cancelar")
	await pulsar("cancelar")
	await cuadros(4)
	comprobar(P.pila.is_empty() and not M.bloqueado, "se cierra el menú y se vuelve al mundo")

	# Sin menús: las mismas funciones, llamadas a mano
	Lab.curar()  # la primera del equipo real pudo caer en el combate de verdad
	antes = foto_partida()
	Lab.vaciar("equipo")
	Lab.copiar_equipo_real()
	comprobar(Lab.equipo.size() == Partida.datos["equipo"].size(), "«Copiar mi equipo» copia el equipo real al de prueba (%d)" % Lab.equipo.size())
	Lab.equipo[0]["vida"] = 0
	comprobar(Partida.datos["equipo"][0]["vida"] > 0 and foto_partida() == antes, "y es una copia: tocarla no toca el real")
	Lab.vaciar("equipo")
	Lab.vaciar("rival")
	comprobar(Lab.equipo.is_empty() and Lab.rival.is_empty(), "«Vaciar» vacía equipo de prueba y rival")
	# Perder un combate de laboratorio tampoco cambia nada (ni manda a casa).
	Lab.poner("equipo", "gazapin", 1)
	Lab.poner("rival", "lincandela", 60)
	sitio = "%s %d,%d" % [M.mapa_id, M.jx, M.jy]
	Lab.combatir_rival(P)
	await jugar_combate()
	await pasar_textos()
	await elige("Seguir")
	await cuadros(3)
	comprobar(Lab.ultimo_resultado == "derrota" and foto_partida() == antes and "%s %d,%d" % [M.mapa_id, M.jx, M.jy] == sitio and P.pila.is_empty(), "perder en el laboratorio (%s) no cambia la partida ni mueve de sitio" % Lab.ultimo_resultado)
	# Con una sala de amigos abierta, el laboratorio se apaga.
	Red.activo = true
	await Lab.menu(P)
	var res: String = await Lab.aparecer(P, "hozon", 5)
	comprobar(P.pila.is_empty() and res == "" and not Lab.poner("equipo", "hozon", 5), "con una sala de amigos abierta el laboratorio no hace nada")
	Red.activo = false
	Lab.vaciar("equipo")
	Lab.vaciar("rival")
	Nube.creador = false
