extends Node
## Prueba del MENÚ DE ATAQUES (15-12, solo beta; D-POKEHISPANIA-MENU-ATAQUES): la ficha que se abre desde el Equipo
## (sus ataques, el próximo, lo que se puede hacer con ella), el detalle de cada ataque, la ayuda de ataque con
## teclado en el combate y el detalle desde la ficha del arca. No cambia ataques, números ni efectos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/menu_ataques.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const UI = preload("res://codigo/ui.gd")
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0
var vistos: Array = []
var _apuntadas := {}

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func foto(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(nombre + ".png"))

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if (t is Dialogo or t is MenuPausa) and not t.paginas.is_empty():
		var clave := "%d:%d" % [t.get_instance_id(), t.i]
		if not _apuntadas.has(clave):
			_apuntadas[clave] = true
			vistos.append(str(t.paginas[t.i]))

func dicho(trozo: String, desde: int = 0) -> bool:
	for k in range(desde, vistos.size()):
		if str(vistos[k]).contains(trozo):
			return true
	return false

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Pasa textos hasta que no quede nada, haya que elegir o se abra un combate. foto_en: trozo de texto ante el que sacar foto.
func pasar_textos(foto_en: String = "", nombre_foto: String = "") -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
		if foto_en != "" and not vistos.is_empty() and str(vistos.back()).contains(foto_en):
			await foto(nombre_foto)
			foto_en = ""
		if con_opciones() or el_combate() != null:
			return
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			return
		if not P.pila.is_empty():
			P.pulsar("aceptar")

func elige(k: int) -> void:
	var t = arriba()
	t.sel = k
	t.cerrado.emit(k)
	await cuadros(3)

## Habla hacia d desde donde está.
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Lleva el combate abierto hasta el final. acciones: opciones del menú del combate que se prueban antes de luchar
## (1 = red, 4 = huir); después siempre Luchar con el primer ataque. Devuelve el resultado.
func combatir(acciones: Array = [], fotos: Dictionary = {}) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var pendientes := acciones.duplicate()
	for i in 8000:
		if res[0] != "":
			break
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if c.intro != "":
			c.saltar_entrada()
			await cuadros(1)
			continue
		if con_opciones():
			var t = arriba()
			if str(t.opciones[0]) == "Luchar" and not pendientes.is_empty():
				await elige(int(pendientes.pop_front()))
			else:
				await elige(0)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		for trozo in fotos.keys():
			if not vistos.is_empty() and str(vistos.back()).contains(trozo):
				await foto(fotos[trozo])
				fotos.erase(trozo)
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

func andar(d: String, n: int = 1) -> void:
	for i in n:
		var mapa_antes: String = M.mapa_id
		M.mover(d)
		for k in 60:
			await cuadros(1)
			if not M.moviendo:
				break
		await pasar_textos()
		if M.mapa_id != mapa_antes:
			await cuadros(3)
			return

func cerrar_todo() -> void:
	for i in 40:
		if P.pila.is_empty() and not M.bloqueado:
			break
		P.pulsar("aceptar")
		await cuadros(3)

func en(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	await cerrar_todo()

func habla(d: String) -> int:
	var marca := vistos.size()
	await hablar(d)
	await cerrar_todo()
	return marca

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]


const Ficha = preload("res://codigo/ficha_alimana.gd")
const Arca = preload("res://codigo/arca.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")

func toca(f: Control, p: Vector2) -> void:
	f.dedo_baja(p)
	f.dedo_sube(p)

func el_boton(f: Control, id: String) -> Dictionary:
	for b in f.botones():
		if str(b["id"]) == id:
			return b
	return {}

func espera_equipo() -> bool:
	for i in 200:
		await cuadros(2)
		if arriba() is PantallaEquipo:
			return true
	return false

func espera_ficha() -> Control:
	for i in 200:
		await cuadros(2)
		var t = arriba()
		if t != null and t.has_method("sabe"):
			return t
	return null

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	Nube.creador = false
	var equipo0: Array = Partida.datos["equipo"].duplicate(true)
	var caja0: Array = Partida.datos["caja"].duplicate(true)
	await en("vegas", 5, 5, "abajo")
	var pila0: int = P.pila.size()
	var ocelin: Dictionary = Alimana.crear("ocelin", 11)
	var rayon: Dictionary = Alimana.crear("rayon", 12)
	Partida.datos["equipo"] = [ocelin, rayon]
	var equipo: Array = Partida.datos["equipo"]

	# ---------------- 0. Los datos: todos los ataques tienen su texto
	var sin_texto: Array = []
	var sin_marca: Array = []
	for id in Datos.ataques:
		if str(Datos.ataques[id].get("descripcion", "")).length() < 10:
			sin_texto.append(id)
		var e: String = Alimana.efecto_de(str(id))
		if e != "" and (Ficha.marca(str(id)) == "" or Alimana.texto_efecto(str(id)) == ""):
			sin_marca.append(id)
	ok(Datos.ataques.size() == 77 and sin_texto.is_empty() and sin_marca.is_empty(), "los 77 ataques tienen su descripción, y cada efecto su marca y su frase (%s %s)" % [str(sin_texto), str(sin_marca)])

	# ---------------- 1. Equipo -> tocar una alimaña -> su ficha
	var fin := [false]
	var abre := func():
		await P.gestionar_equipo()
		fin[0] = true
	abre.call()
	ok(await espera_equipo(), "se abre el Equipo")
	arriba().cerrado.emit(0)
	var f: Control = await espera_ficha()
	ok(f != null and is_same(f.ind, ocelin) and f.capa.layer == 21 and f.size == f.get_viewport_rect().size and f.ataque == "", "elegir una alimaña del Equipo abre su ficha, a pantalla completa")
	var sabe: Array = f.sabe()
	ok(sabe == ocelin["ataques"] and sabe.size() == 4, "con sus cuatro ataques (%s)" % str(sabe))
	var bs: Array = f.botones()
	var caben := true
	var n_atq := 0
	for i in bs.size():
		var r: Rect2 = bs[i]["r"]
		if r.position.x < 0.0 or r.end.x > f.W + 0.5 or r.end.y > f.H + 0.5:
			caben = false
		for j in range(i + 1, bs.size()):
			if r.intersects(bs[j]["r"]):
				caben = false
		if str(bs[i]["clase"]) == "ataque":
			n_atq += 1
	ok(caben and n_atq == 4 and str(bs.back()["id"]) == "volver", "cuatro tarjetas de ataque y «Volver», sin pisarse y dentro de la pantalla")
	var ids_b: Array = []
	for b in bs:
		if str(b["clase"]) == "accion":
			ids_b.append(str(b["id"]))
	ok(ids_b == ["unguento"], "la primera del equipo solo lleva el botón del ungüento (%s)" % str(ids_b))
	var con_marca := ""
	var sin_danio := ""
	for id in sabe:
		if Ficha.marca(str(id)) != "" and con_marca == "":
			con_marca = str(id)
		if int(Datos.ataques[id]["potencia"]) <= 0:
			sin_danio = str(id)
	ok(Ficha.linea_ataque("jara_pringosa") == "Planta · fuerza 50" and Ficha.marca("jara_pringosa") == "▼ puntería" and Ficha.linea_ataque("bufido") == "Neutro · sin daño" and Ficha.marca("bufido") == "▼ ataque" and Ficha.marca("zarpazo") == "", "cada tarjeta dice «Tipo · fuerza N» o «sin daño», y la marca de su efecto")
	var pr: Dictionary = Ficha.proximo(ocelin)
	var esperado := {}
	for a in Datos.alimanas["ocelin"]["aprende"]:
		if int(a["nivel"]) > 11 and not sabe.has(a["id"]) and (esperado.is_empty() or int(a["nivel"]) < int(esperado["nivel"])):
			esperado = {"id": str(a["id"]), "nivel": int(a["nivel"])}
	ok(not pr.is_empty() and pr == esperado and int(pr["nivel"]) > 11, "«Próximo ataque»: %s, al nivel %d" % [str(Datos.ataques[pr["id"]]["nombre"]), int(pr["nivel"])])
	var vieja: Dictionary = Alimana.crear("ocelin", 99)
	ok(Ficha.proximo(vieja).is_empty(), "si ya no aprende más, no hay recuadro de próximo ataque")
	await cuadros(2)
	await foto("1_ficha")

	# ---------------- 2. Tocar un ataque -> su detalle
	var b_j: Dictionary = el_boton(f, "ataque:jara_pringosa") if sabe.has("jara_pringosa") else el_boton(f, "ataque:" + con_marca)
	var id_j: String = str(b_j["ataque"])
	toca(f, (b_j["r"] as Rect2).get_center())
	ok(f.ataque == id_j and f.botones().size() == 1 and P.pila.back() == f, "tocar un ataque abre su detalle (%s), con solo «Volver»" % id_j)
	ok(Ficha.desde_nivel(ocelin, id_j) > 0 and Ficha.desde_nivel(ocelin, id_j) <= 11 and Ficha.desde_nivel(ocelin, "navajazo") == 0, "«La sabe: Ocelín (desde el nivel %d)»" % Ficha.desde_nivel(ocelin, id_j))
	ok(Ficha.nota("jara_pringosa") == "Lo que se baja dura hasta el final del combate, con tope: dos veces como mucho." and Ficha.nota("zarpazo") == "" and Ficha.nota("carrera") == "" and Alimana.texto_efecto("jara_pringosa") == "el rival falla más", "la nota de cuánto dura sale solo cuando el ataque sube o baja algo")
	var sube := ""
	for id in Datos.ataques:
		if Alimana.efecto_de(str(id)).begins_with("sube_"):
			sube = str(id)
	ok(sube != "" and Ficha.nota(sube).begins_with("Lo que se sube dura hasta el final del combate"), "y si sube, lo dice (%s)" % sube)
	await cuadros(2)
	await foto("2_detalle")
	toca(f, (el_boton(f, "volver")["r"] as Rect2).get_center())
	ok(f.ataque == "" and P.pila.back() == f, "«Volver» en el detalle vuelve a la ficha")
	if sin_danio != "":
		toca(f, (el_boton(f, "ataque:" + sin_danio)["r"] as Rect2).get_center())
		await cuadros(2)
		await foto("3_detalle_sin_danio")
		toca(f, (el_boton(f, "volver")["r"] as Rect2).get_center())
	# con teclas
	toca(f, (el_boton(f, "volver")["r"] as Rect2).get_center())
	ok(await espera_equipo() and not fin[0], "«Volver» en la ficha vuelve al Equipo")
	arriba().cerrado.emit(0)
	f = await espera_ficha()
	P.pulsar("aceptar")
	ok(await espera_equipo() and not fin[0], "con teclas, la ficha empieza en «Volver»: un aceptar vuelve al Equipo")
	arriba().cerrado.emit(0)
	f = await espera_ficha()
	P.pulsar("abajo")
	P.pulsar("aceptar")
	ok(f.ataque == str(sabe[0]), "bajar una vez desde «Volver» marca el primer ataque, y aceptar abre su detalle")
	P.pulsar("cancelar")
	ok(f.ataque == "" and str(f.botones()[f.cursor].get("ataque", "")) == str(sabe[0]), "cancelar vuelve a la ficha, con ese ataque marcado")
	P.pulsar("cancelar")
	ok(await espera_equipo(), "y otro cancelar, al Equipo")

	# ---------------- 3. Lo que antes era un menú: ponerla la primera y el ungüento
	arriba().cerrado.emit(1)
	f = await espera_ficha()
	ids_b = []
	for b in f.botones():
		if str(b["clase"]) == "accion":
			ids_b.append(str(b["id"]))
	ok(is_same(f.ind, rayon) and ids_b == ["primera", "unguento"], "la segunda lleva además «Poner la primera» (%s)" % str(ids_b))
	toca(f, (el_boton(f, "primera")["r"] as Rect2).get_center())
	ok(await espera_equipo() and is_same(equipo[0], rayon) and is_same(equipo[1], ocelin), "«Poner la primera» la pone la primera y vuelve al Equipo")
	Partida.datos["objetos"]["unguento"] = 2
	rayon["vida"] = 3
	arriba().cerrado.emit(0)
	f = await espera_ficha()
	ok(str(el_boton(f, "unguento")["txt"]) == "Ungüento (2)", "el botón del ungüento dice cuántos quedan")
	var marca_u := vistos.size()
	toca(f, (el_boton(f, "unguento")["r"] as Rect2).get_center())
	for i in 60:
		await cuadros(2)
		_apuntar()
		if arriba() is PantallaEquipo:
			break
		if (arriba() is Dialogo or arriba() is MenuPausa):
			P.pulsar("aceptar")
	ok(dicho("Le das ungüento a Rayón. Se recupera.", marca_u) and int(rayon["vida"]) > 3 and Partida.cuantos("unguento") == 1, "el ungüento cura como antes y gasta uno")
	ok(arriba() is PantallaEquipo, "y se vuelve al Equipo")
	arriba().cerrado.emit(-1)
	for i in 30:
		await cuadros(2)
		if fin[0]:
			break
	ok(fin[0] and P.pila.size() == pila0, "al salir del Equipo queda todo cerrado")

	# ---------------- 4. En combate con teclado: la tecla del menú cuenta el ataque marcado
	var elegido := [-2]
	var atqs: Array = ocelin["ataques"]
	var nombres: Array = []
	for id in atqs:
		nombres.append(str(Datos.ataques[id]["nombre"]))
	var pregunta := func():
		elegido[0] = await P.elegir("¿Qué ataque?", nombres, true, 0, {"estilo": "ataques", "ids": atqs})
	pregunta.call()
	await cuadros(3)
	var d = arriba()
	ok((d is Dialogo or d is MenuPausa) and d.opciones.size() == 4, "al elegir ataque en combate salen los cuatro")
	P.pulsar("menu")
	var frase0: String = str(d.extra.get("_ayuda_txt", ""))
	var a0: Dictionary = Datos.ataques[atqs[0]]
	ok(frase0.begins_with("%s · %s · " % [str(a0["nombre"]), Datos.nombre_tipo(str(a0["tipo"]))]) and frase0.contains(str(a0["descripcion"])) and elegido[0] == -2 and arriba() == d, "la tecla del menú escribe «Nombre · Tipo · fuerza N» y la descripción, sin elegir el ataque ni gastar el turno")
	ok(Alimana.frase_ataque("jara_pringosa") == "Jara pringosa · Planta · fuerza 50. %s El rival falla más." % str(Datos.ataques["jara_pringosa"]["descripcion"]), "con el efecto al final: %s" % Alimana.frase_ataque("jara_pringosa"))
	await cuadros(2)
	await foto("4_combate_tecla")
	P.pulsar("abajo")
	ok(str(d.extra.get("_ayuda_txt", "")).begins_with(str(Datos.ataques[atqs[d.sel]]["nombre"]) + " · ") and d.sel != 0, "al mover la marca, cuenta el otro ataque")
	P.pulsar("menu")
	ok(not d.extra.has("_ayuda_txt") and elegido[0] == -2, "otra vez la tecla, y se quita")
	d.cerrado.emit(-1)
	await cuadros(4)
	ok(elegido[0] == -1 and P.pila.size() == pila0, "se cierra sin haber elegido nada")

	# ---------------- 5. Desde la ficha del arca: tocar un ataque abre su detalle
	Partida.datos["caja"] = [Alimana.crear("gazapin", 9)]
	var arca: Control = Arca.abrir(P, 3)
	arca.manual = true
	await cuadros(2)
	arca.abrir_ficha("arca", Partida.datos["caja"][0])
	var c0: Rect2 = arca.celdas_ataque()[0]
	arca.dedo_baja(c0.get_center())
	arca.dedo_sube(c0.get_center())
	await cuadros(2)
	var det = arriba()
	ok(det != null and det.has_method("sabe") and det.solo_ataque and det.ataque == str(Partida.datos["caja"][0]["ataques"][0]) and det.capa.layer > arca.capa.layer, "en la ficha del arca, tocar un ataque abre su detalle, encima")
	await cuadros(2)
	await foto("5_detalle_desde_arca")
	toca(det, (el_boton(det, "volver")["r"] as Rect2).get_center())
	await cuadros(3)
	ok(arriba() == arca and not arca.ficha.is_empty(), "y «Volver» deja otra vez la ficha del arca")
	arca.salir()
	await cuadros(3)
	ok(P.pila.size() == pila0, "todo cerrado")
	Partida.datos["equipo"] = equipo0
	Partida.datos["caja"] = caja0
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
