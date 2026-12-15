extends Node
## Prueba del ARCA A PANTALLA COMPLETA (15-12, solo beta; D-POKEHISPANIA-ARCA-PANTALLA-COMPLETA): el prado con las
## alimañas que pasean, la ficha al tocar, llevar / cambiar / dejar, los prados, el teclado, el arca vacía, que se
## abre siempre desde el mapa, y la partida de creador (una de cada especie, ordenadas por familias).
## Uso: godot --headless --path . -- --prueba=res://pruebas/arca.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if t is Dialogo and not t.paginas.is_empty():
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


const Arca = preload("res://codigo/arca.gd")

func abre(semilla: int = 7) -> Control:
	var a: Control = Arca.abrir(P, semilla)
	a.manual = true
	await cuadros(2)
	return a

func toca(a: Control, p: Vector2) -> void:
	a.dedo_baja(p)
	a.dedo_sube(p)

func centro(r: Rect2) -> Vector2:
	return r.get_center()

func boton(a: Control, id: String) -> Dictionary:
	for b in a.botones():
		if str(b["id"]) == id:
			return b
	return {}

func ids(a: Control) -> Array:
	var l: Array = []
	for b in a.botones():
		l.append(str(b["id"]))
	return l

## Coloca en rejilla y quietas a las del prado que se ve, para tocarlas sin azar.
func quietas(a: Control) -> void:
	var v: Array = a.del_prado()
	for i in v.size():
		v[i]["x"] = 0.14 + (i % 4) * 0.24
		v[i]["y"] = 0.2 + floorf(i / 4.0) * 0.2
		v[i]["estado"] = "para"
		v[i]["t"] = 9999.0
		v[i].erase("gira")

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
	var cuaderno0: String = JSON.stringify(Partida.datos["cuaderno"])
	await en("vegas", 5, 5, "abajo")
	var pila0: int = P.pila.size()
	Partida.datos["equipo"] = [Alimana.crear("raposin", 9), Alimana.crear("gabatin", 8), Alimana.crear("crotorin", 7), Alimana.crear("cuchareta", 6)]
	var especies := ["rayon", "gazapin", "pinchurro", "garzona", "ululin", "barbillo", "perdigon", "galapozo", "uniblanca", "pedorrin", "anillona", "rabonegro", "zancanegra", "bueyerita", "rastrojin", "pescadin", "hozon", "orejarroja", "crotora", "vareton"]
	var caja: Array = []
	for i in especies.size():
		caja.append(Alimana.crear(especies[i], 6 + i))
	Partida.datos["caja"] = caja
	var equipo: Array = Partida.datos["equipo"]

	# ---------------- 1. La pantalla y el prado
	var a: Control = await abre()
	var v: Vector2 = a.get_viewport_rect().size
	ok(P.pila.back() == a and a.capa.layer == 20 and a.size == v and a.mouse_filter == Control.MOUSE_FILTER_STOP, "el arca va en su capa, por encima del mapa y de los mandos, y ocupa toda la pantalla (%s)" % str(v))
	ok(a.bichos.size() == 20 and a.prados() == 2 and a.del_prado().size() == 16 and not a.ordenadas, "20 alimañas en el arca: 16 en el prado 1 y un segundo prado")
	var pl: Dictionary = a.plan()
	var dentro := true
	for k in ["cerrar", "prado", "ant", "pag", "sig"]:
		var r: Rect2 = pl[k]
		if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > a.W + 0.5 or r.end.y > a.H + 0.5:
			dentro = false
	for r in pl["equipo"]:
		if r.position.x < 0.0 or r.end.x > a.W + 0.5 or r.end.y > a.H + 0.5 or (r as Rect2).intersects(pl["prado"]):
			dentro = false
	ok(dentro and (pl["equipo"] as Array).size() == 6, "todo cabe en la pantalla: seis huecos de equipo, el prado y «Cerrar»")
	var x0: Array = []
	for b in a.bichos:
		x0.append(Vector2(float(b["x"]), float(b["y"])))
	var estados := {}
	var giros := 0
	var fuera := 0
	var miras: Array = []
	for b in a.bichos:
		miras.append(bool(b["mira"]))
	for i in 1500:
		a.avanzar(1.0 / 30.0)
		for k in a.bichos.size():
			var b: Dictionary = a.bichos[k]
			estados[str(b["estado"])] = true
			if bool(b["mira"]) != miras[k]:
				giros += 1
				miras[k] = bool(b["mira"])
			if float(b["x"]) < 0.05 or float(b["x"]) > 0.95 or float(b["y"]) < 0.1 or float(b["y"]) > 0.92:
				fuera += 1
	var movidas := 0
	for k in a.bichos.size():
		if Vector2(float(a.bichos[k]["x"]), float(a.bichos[k]["y"])).distance_to(x0[k]) > 0.02:
			movidas += 1
	ok(estados.has("anda") and estados.has("para") and estados.has("duerme") and movidas >= 15 and giros > 20 and fuera == 0, "pasean solas: andan, se paran, se giran y alguna duerme, sin salirse del prado (%d movidas, %d giros)" % [movidas, giros])
	await foto("1_prado")

	# ---------------- 2. Tocar una del prado: su ficha, y llevarla al equipo
	quietas(a)
	var b3: Dictionary = a.del_prado()[3]
	toca(a, a.sitio(b3) - Vector2(0, 15))
	ok(not a.ficha.is_empty() and str(a.ficha["de"]) == "arca" and is_same(a.ficha["ind"], b3["ind"]) and str(b3["ind"]["especie"]) == "garzona", "tocar una alimaña del prado abre su ficha (%s)" % str(a.ficha.get("ind", {}).get("especie", "")))
	ok(ids(a) == ["llevar", "cambiar", "volver"], "con hueco en el equipo: «Llevar al equipo», «Cambiar por…» y «Volver» (%s)" % str(ids(a)))
	var rf: Rect2 = a.rect_ficha()
	var caben: bool = rf.position.y >= 0.0 and rf.end.y <= a.H + 0.5 and rf.position.x >= 0.0 and rf.end.x <= a.W + 0.5
	for b in a.botones():
		if not rf.encloses(b["r"]):
			caben = false
	ok(caben, "la ficha y sus botones caben en la pantalla")
	var debajo: Vector2 = a.sitio(a.del_prado()[5]) - Vector2(0, 15)
	toca(a, debajo)
	ok(rf.has_point(debajo) and not a.ficha.is_empty() and is_same(a.ficha["ind"], b3["ind"]), "con la ficha abierta, lo de debajo no se toca")
	toca(a, centro(boton(a, "llevar")["r"]))
	ok(equipo.size() == 5 and str(equipo[4]["especie"]) == "garzona" and Partida.datos["caja"].size() == 19 and a.ficha.is_empty() and a.aviso == "Garzona vuelve a tu equipo." and a.bichos.size() == 19, "«Llevar al equipo»: pasa al equipo y deja el prado (%s)" % a.aviso)
	quietas(a)
	toca(a, a.sitio(a.del_prado()[0]) - Vector2(0, 15))
	ok(str(a.ficha["ind"]["especie"]) == "rayon", "se abre la ficha de Rayón")
	ok(Arca.cadena("rayon") == ["rayon", "hozon", "navajero"] and Arca.cadena("navajero") == ["rayon", "hozon", "navajero"] and Arca.cadena("garzona") == ["garzona"], "«Cómo crece»: Rayón, Hozón, Navajero; y la garza no cambia")
	await cuadros(2)
	await foto("2_ficha")
	toca(a, Vector2(a.W / 2.0, 3.0))
	ok(a.ficha.is_empty(), "tocar fuera de la ficha la cierra")

	# ---------------- 3. Una del equipo: dejarla en el arca
	equipo[1]["vida"] = 1
	toca(a, centro(pl["equipo"][1]))
	ok(str(a.ficha.get("de", "")) == "equipo" and str(a.ficha["ind"]["especie"]) == "gabatin" and ids(a) == ["dejar", "volver"], "tocar una del equipo abre su ficha, con «Dejar en el arca» y «Volver»")
	await cuadros(2)
	await foto("3_ficha_equipo")
	toca(a, centro(boton(a, "dejar")["r"]))
	var ultima: Dictionary = Partida.datos["caja"].back()
	ok(equipo.size() == 4 and str(ultima["especie"]) == "gabatin" and int(ultima["vida"]) == Alimana.vida_max(ultima) and a.aviso == "Gabatín se queda en el arca." and a.prado == 1, "«Dejar en el arca»: se queda en el prado, curada (%s)" % a.aviso)
	toca(a, centro(pl["ant"]))
	ok(a.prado == 0, "la flecha cambia de prado")
	toca(a, centro(pl["sig"]))
	ok(a.prado == 1 and a.del_prado().size() == 4, "en el prado 2 están las cuatro que no cabían")
	var pr: Rect2 = pl["prado"]
	a.dedo_baja(pr.get_center() + Vector2(-60, 0))
	a.dedo_sube(pr.get_center() + Vector2(60, 0))
	ok(a.prado == 0 and a.ficha.is_empty(), "deslizar el prado con el dedo también pasa de prado, sin abrir nada")

	# ---------------- 4. Equipo lleno: cambiar por una del equipo
	equipo.append(Alimana.crear("ocelin", 5))
	equipo.append(Alimana.crear("chapotin", 5))
	ok(equipo.size() == 6, "equipo de seis")
	quietas(a)
	var b1: Dictionary = a.del_prado()[1]
	toca(a, a.sitio(b1) - Vector2(0, 15))
	ok(ids(a) == ["cambiar", "volver"], "con el equipo lleno no hay «Llevar al equipo»: solo «Cambiar por…» y «Volver»")
	toca(a, centro(boton(a, "cambiar")["r"]))
	ok(a.ficha.is_empty() and is_same(a.eligiendo, b1["ind"]), "«Cambiar por…» pide elegir a una del equipo")
	await cuadros(2)
	await foto("4_cambiar_por")
	toca(a, pr.get_center())
	ok(a.eligiendo.is_empty() and equipo.size() == 6 and str(equipo[1]["especie"]) == "crotorin", "tocar en otro sitio lo deja como estaba")
	toca(a, a.sitio(b1) - Vector2(0, 15))
	toca(a, centro(boton(a, "cambiar")["r"]))
	equipo[1]["vida"] = 1
	toca(a, centro(pl["equipo"][1]))
	var k_c := -1
	for i in Partida.datos["caja"].size():
		if str(Partida.datos["caja"][i]["especie"]) == "crotorin":
			k_c = i
	ok(str(equipo[1]["especie"]) == "gazapin" and k_c == 1 and int(Partida.datos["caja"][k_c]["vida"]) == Alimana.vida_max(Partida.datos["caja"][k_c]) and a.aviso == "Crotorín se queda en el arca y Gazapín vuelve contigo." and a.eligiendo.is_empty(), "al tocar a Crotorín se cambian: ella al arca (curada) y Gazapín al equipo (%s)" % a.aviso)

	# ---------------- 5. Nunca sin equipo
	while equipo.size() > 1:
		equipo.pop_back()
	toca(a, centro(pl["equipo"][0]))
	var bd: Dictionary = boton(a, "dejar")
	ok(not bd.is_empty() and not bool(bd["activo"]), "con una sola en el equipo, «Dejar en el arca» está apagado")
	var n_caja: int = Partida.datos["caja"].size()
	toca(a, centro(bd["r"]))
	ok(equipo.size() == 1 and Partida.datos["caja"].size() == n_caja and a.aviso == "No puedes quedarte sin equipo.", "y tocarlo no deja el equipo vacío")
	toca(a, centro(boton(a, "volver")["r"]))
	ok(a.ficha.is_empty(), "«Volver» cierra la ficha")

	# ---------------- 6. Con teclado o cruceta
	P.pulsar("aceptar")
	ok(str(a.ficha.get("de", "")) == "equipo" and str(a.botones()[a.boton]["id"]) == "volver", "con las teclas: aceptar abre la ficha de la primera del equipo, con «Volver» marcado")
	P.pulsar("aceptar")
	ok(a.ficha.is_empty() and equipo.size() == 1, "un aceptar de más solo vuelve: no mueve a nadie")
	P.pulsar("derecha")
	P.pulsar("aceptar")
	ok(str(a.ficha.get("de", "")) == "arca" and is_same(a.ficha["ind"], a.del_prado()[0]["ind"]), "la flecha pasa del equipo a la primera del prado")
	P.pulsar("izquierda")
	P.pulsar("izquierda")
	ok(str(a.botones()[a.boton]["id"]) == "llevar", "en la ficha, las flechas eligen botón")
	P.pulsar("aceptar")
	ok(equipo.size() == 2 and a.ficha.is_empty(), "y aceptar lo pulsa: se la lleva")
	P.pulsar("cancelar")
	await cuadros(3)
	ok(P.pila.size() == pila0 and not is_instance_valid(a), "cancelar cierra el arca y se vuelve al mapa")
	a = await abre()
	var cerrados := []
	a.cerrado.connect(func(r): cerrados.append(r))
	toca(a, centro(a.plan()["cerrar"]))
	await cuadros(3)
	ok(cerrados.size() == 1 and P.pila.size() == pila0, "«Cerrar» también")

	# ---------------- 7. Vacía, y desde el mapa: se abre siempre
	Partida.datos["caja"] = []
	a = await abre()
	ok(a.bichos.is_empty() and a.prados() == 1 and a.lista().size() == equipo.size(), "con el arca vacía también se abre (y se ve el equipo)")
	toca(a, a.plan()["prado"].get_center())
	ok(a.ficha.is_empty(), "tocar el prado vacío no hace nada")
	await foto("5_vacia")
	a.salir()
	await cuadros(3)
	var dra = null
	for o in Datos.mapa("vegas")["objetos"]:
		if str(o.get("guion", "")) == "arca":
			dra = o
	ok(dra != null, "la Dra. Blanco está en las vegas con su arca")
	var puesta := false
	for d in [["arriba", 0, 1], ["abajo", 0, -1], ["izquierda", 1, 0], ["derecha", -1, 0]]:
		if not puesta and M.transitable(int(dra["x"]) + int(d[1]), int(dra["y"]) + int(d[2])):
			await en("vegas", int(dra["x"]) + int(d[1]), int(dra["y"]) + int(d[2]), str(d[0]))
			puesta = true
	await cuadros(2)
	P.pulsar("aceptar")
	var abierta = null
	for i in 80:
		await cuadros(2)
		var arr = arriba()
		if arr != null and arr.has_method("plan"):
			abierta = arr
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	ok(abierta != null and abierta.bichos.is_empty(), "al hablar con ella el arca se abre aunque esté vacía")
	if abierta != null:
		abierta.entrada("cancelar")
	await cuadros(4)
	await cerrar_todo()
	ok(P.pila.size() == pila0 and M.activo(), "y al cerrarla se sigue andando")

	# ---------------- 8. La partida de creador: una de cada, ordenadas
	Nube.creador = true
	Partida.datos["caja"] = [Alimana.crear("rayon", 12)]
	var cuaderno1: String = JSON.stringify(Partida.datos["cuaderno"])
	a = await abre()
	var total: int = Datos.orden_alimanas.size()
	var por_especie := {}
	var copias := 0
	for ind in Partida.datos["caja"]:
		por_especie[str(ind["especie"])] = int(por_especie.get(str(ind["especie"]), 0)) + 1
		if bool(ind.get("copia_creador", false)):
			copias += 1
	ok(a.creador and Partida.datos["caja"].size() == total and por_especie.size() == total and copias == total - 1 and int(Partida.datos["caja"][0]["nivel"]) == 12, "en la partida de creador el arca trae una de cada especie (%d), sin duplicar la que ya había" % total)
	ok(JSON.stringify(Partida.datos["cuaderno"]) == cuaderno1, "esas copias no se apuntan en el Cuaderno")
	var fams: Array = Arca.familias()
	var n_esp := 0
	for f in fams:
		n_esp += (f as Array).size()
	ok(fams.size() == 38 and n_esp == total and fams[0] == ["raposin", "rabascua", "rabolumbre"] and fams[1][0] == "chapotin" and fams[2][0] == "ocelin" and (fams[3] as Array).size() == 3 and (fams.back() as Array).size() == 1, "38 familias (28 y las diez sueltas del 15-12): primero las tres iniciales, luego las que evolucionan y al final las sueltas")
	var cs: Array = a.celdas_todas()  # desde las 64 alimañas (15-12) la vista ordenada va por hojas
	var pr2: Rect2 = a.plan()["prado"]
	var bien: bool = cs.size() == total and a.hojas() >= 1 and a.hojas() <= 3 and a.celdas().size() < total + 1
	for i in cs.size():
		if not pr2.encloses(cs[i]["r"]):
			bien = false
		for j in range(i + 1, cs.size()):
			if int(cs[i]["hoja"]) == int(cs[j]["hoja"]) and (cs[i]["r"] as Rect2).intersects(cs[j]["r"]):
				bien = false
	var h0: int = a.hoja
	a.cambia_hoja(1)
	bien = bien and (a.hojas() == 1 or (a.hoja != h0 and str(a.celdas()[0]["esp"]) != "raposin"))
	a.hoja = 0
	ok(a.ordenadas and bien and str(cs[0]["esp"]) == "raposin" and str(cs[1]["esp"]) == "rabascua" and bool(cs[1]["flecha"]) and not bool(cs[0]["flecha"]) and float(cs[0]["r"].size.x) >= 30.0, "se abre en «Ordenadas»: las %d caben en el prado (por hojas) sin pisarse, cada familia en fila con su flecha (casilla de %d)" % [total, int(cs[0]["r"].size.x)])
	await foto("6_creador_ordenadas")
	var c_hozon: Rect2
	for c in cs:
		if str(c["esp"]) == "hozon":
			c_hozon = c["r"]
	toca(a, c_hozon.get_center())
	ok(str(a.ficha.get("ind", {}).get("especie", "")) == "hozon" and bool(a.ficha["ind"].get("copia_creador", false)) and int(a.ficha["ind"]["nivel"]) == int(Datos.alimanas["rayon"]["nivel_evolucion"]), "tocar una casilla abre la ficha de esa alimaña (Hozón, al nivel al que crece)")
	await cuadros(2)
	await foto("7_creador_ficha")
	toca(a, centro(boton(a, "llevar")["r"]))
	ok(equipo.size() == 3 and str(equipo[2]["especie"]) == "hozon" and a.de_especie("hozon").is_empty(), "el creador se la puede llevar al equipo")
	toca(a, centro(a.plan()["sue"]))
	ok(not a.ordenadas and a.prados() == ceili((total - 1) / 16.0), "«Sueltas»: pasean por el prado, en %d prados" % a.prados())
	await cuadros(2)
	await foto("8_creador_sueltas")
	toca(a, centro(a.plan()["ord"]))
	ok(a.ordenadas, "«Ordenadas» vuelve a ponerlas en fila")
	a.salir()
	await cuadros(3)
	a = await abre()
	ok(Partida.datos["caja"].size() == total - 1, "al volver a abrir no se repite la que va en el equipo")
	a.salir()
	await cuadros(3)
	var quitada: Dictionary = Partida.datos["caja"].pop_back()
	a = await abre()
	ok(Partida.datos["caja"].size() == total - 1 and not a.de_especie(str(quitada["especie"])).is_empty(), "una especie que falte (una nueva) entra sola al abrir el arca")
	# las dos formas de pantalla: móvil de pie y ordenador apaisado
	var formas_bien := true
	for forma in [[360.0, 780.0, false], [693.0, 520.0, true], [520.0, 520.0, false]]:
		a.W = forma[0]
		a.H = forma[1]
		a.apaisado = forma[2]
		var p2: Dictionary = a.plan()
		var c2: Array = a.celdas_todas()
		for c in c2:
			if not (p2["prado"] as Rect2).encloses(c["r"]) or float(c["r"].size.x) < 26.0:
				formas_bien = false
		for r in p2["equipo"] + [p2["prado"], p2["cerrar"], p2["ord"], p2["sue"], a.rect_ficha()]:
			if r.position.x < 0.0 or r.position.y < 0.0 or r.end.x > a.W + 0.5 or r.end.y > a.H + 0.5:
				formas_bien = false
				print("       se sale: ", forma, " ", r)
		if (p2["ord"] as Rect2).intersects(p2["sig"]):
			formas_bien = false
	a._medir()
	ok(formas_bien, "cabe en un móvil de pie (360 × 780), en apaisado (693 × 520) y en cuadrado")
	a.salir()
	await cuadros(3)
	Nube.creador = false
	a = await abre()
	ok(not a.creador and not a.ordenadas, "sin el perfil de creador no hay «Ordenadas» ni copias nuevas")
	toca(a, centro(a.plan()["ord"]))
	ok(not a.ordenadas, "y tocar donde iría el botón no hace nada")
	a.salir()
	await cuadros(3)
	ok(P.pila.size() == pila0 and JSON.stringify(Partida.datos["cuaderno"]) == cuaderno0, "todo cerrado y el Cuaderno como estaba")
	Partida.datos["equipo"] = equipo0
	Partida.datos["caja"] = caja0
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
