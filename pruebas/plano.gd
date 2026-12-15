extends Node
## Prueba del PLANO DE CADA SITIO (15-12, solo beta; D-POKEHISPANIA-PLANO-CIUDADES): Menú > Mapa, elegir un sitio
## visitado abre su plano (generado desde su mapa), con rótulos, puntos numerados, «Estás aquí», salidas y misión;
## desde el plano se viaja. Los sitios sin visitar no se abren. El mapa del vuelo sigue como estaba.
## Uso: godot --headless --path . -- --prueba=res://pruebas/plano.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


const Plano = preload("res://codigo/plano.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")

func toca(f: Control, p: Vector2) -> void:
	f.dedo_baja(p)
	f.dedo_sube(p)

func el_boton(f: Control, id: String) -> Dictionary:
	for b in f.botones():
		if str(b["id"]) == id:
			return b
	return {}

func ids(f: Control) -> Array:
	var l: Array = []
	for b in f.botones():
		l.append(str(b["id"]))
	return l

func espera(metodo: String):
	for i in 200:
		await cuadros(2)
		var t = arriba()
		if t != null and (t.has_method(metodo) if metodo != "region" else t is PantallaRegion):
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
	var visitados0 = Partida.datos.get("visitados", {}).duplicate(true)
	var sitios: Dictionary = Datos.region["sitios"]
	var eb: Dictionary = sitios["badajoz"]["entrada"]
	Partida.datos["visitados"] = {"badajoz": true, "casa": true, "vegas": true, "caceres": true, "alcantara": true}
	M.cargar_mapa("badajoz", int(eb["x"]), int(eb["y"]), "abajo")
	await cuadros(3)
	var pila0: int = P.pila.size()

	# ---------------- 1. Lo que sale en el plano de Badajoz (sin pintar)
	var d: Dictionary = Plano.datos_plano("badajoz", "badajoz", M.jx, M.jy)
	var filas: Array = Datos.mapa("badajoz")["filas"]
	ok(str(d["nombre"]) == "Badajoz" and int(d["ancho"]) == str(filas[0]).length() and int(d["alto"]) == filas.size(), "el plano de Badajoz mide lo que su mapa (%d × %d)" % [int(d["ancho"]), int(d["alto"])])
	var pts: Array = d["puntos"]
	var nombres_bien := true
	var mapas_p := {}
	for q in pts:
		if str(q["nombre"]) == "" or mapas_p.has(q["mapa"]) or not (sitios["badajoz"]["mapas"] as Array).has(q["mapa"]) or float(q["x"]) < 0.0 or float(q["x"]) > float(d["ancho"]) or float(q["y"]) > float(d["alto"]):
			nombres_bien = false
		mapas_p[q["mapa"]] = true
	ok(pts.size() >= 8 and nombres_bien and str(pts[0]["mapa"]) == "casa_campeon" and str(pts[0]["nombre"]) == "Tu casa" and str(pts[1]["mapa"]) == "laboratorio", "un punto por interior, con su nombre y sin repetir; primero tu casa y el laboratorio (%d puntos: %s, %s, %s…)" % [pts.size(), str(pts[0]["nombre"]), str(pts[1]["nombre"]), str(pts[2]["nombre"])])
	var puerta_casa := false
	for s in Datos.mapa("badajoz")["salidas"]:
		if str(s["a"]) == "casa_campeon" and is_equal_approx(float(s["x"]) + 0.5, float(pts[0]["x"])) and is_equal_approx(float(s["y"]) + 0.5, float(pts[0]["y"])):
			puerta_casa = true
	ok(puerta_casa, "el punto de tu casa está en su puerta")
	var sal: Array = d["salidas"]
	var nom_sal: Array = []
	var flechas_bien := true
	for s in sal:
		nom_sal.append(str(s["nombre"]))
		if not (str(s["flecha"]) in ["↑", "↓", "←", "→"]) or str(s["sitio"]) == "badajoz":
			flechas_bien = false
	ok(sal.size() >= 2 and flechas_bien and nom_sal.has(str(sitios["vegas"]["nombre"])), "las salidas a otros sitios, cada una con su flecha y el nombre del vecino (%s)" % str(nom_sal))
	var etq := {}
	for e in d["etiquetas"]:
		etq[str(e["nombre"])] = Vector2(float(e["x"]), float(e["y"]))
	var en_agua := false
	if etq.has("Guadiana"):
		var g: Vector2 = etq["Guadiana"]
		en_agua = bool(Datos.casillas.get(str(filas[int(g.y)])[int(g.x)], {}).get("agua", false))
	ok(etq.has("Guadiana") and en_agua and etq.has("Pte. de Palmas"), "rótulos: «Guadiana» sobre el agua y «Pte. de Palmas» sobre el puente (%s)" % str(etq.keys()))
	ok(d["aqui"] == Vector2(M.jx + 0.5, M.jy + 0.5), "«Estás aquí» donde está el jugador")
	var d_casa: Dictionary = Plano.datos_plano("badajoz", "casa_campeon", 4, 4)
	ok(d_casa["aqui"] == Vector2(float(pts[0]["x"]), float(pts[0]["y"])), "y si está dentro de su casa, en la puerta de su casa")
	var d_fuera: Dictionary = Plano.datos_plano("badajoz", "vegas", 5, 5)
	ok(d_fuera["aqui"] == null, "desde otro sitio no hay «Estás aquí»")
	var paso: Dictionary = Misiones.paso_siguiente()
	var toca_aqui: bool = not paso.is_empty() and ((sitios["badajoz"]["mapas"] as Array).has(str(paso.get("mapa", ""))) or str(paso.get("mapa", "")) == "badajoz")
	ok((str(d["mision"]) != "") == toca_aqui and (not toca_aqui or str(d["mision"]).begins_with("Misión: «")), "la misión sale solo si su siguiente paso cae en este sitio (%s)" % ("sale" if toca_aqui else "no toca aquí"))
	var t: Texture2D = Plano.textura("badajoz")
	ok(t != null and t.get_width() == int(d["ancho"]) and t.get_height() == int(d["alto"]), "el dibujo del plano tiene un punto por casilla")

	# ---------------- 2. Para todos los sitios que tienen mapa
	var con_mapa := 0
	var malos: Array = []
	for id in sitios:
		var mapa := str(sitios[id].get("mapa", ""))
		if mapa == "" or not Datos.mapa(mapa).has("filas"):
			continue
		con_mapa += 1
		var dd: Dictionary = Plano.datos_plano(str(id), "vegas", 5, 5)
		if Plano.textura(mapa) == null or int(dd["ancho"]) <= 0 or str(dd["nombre"]) == "":
			malos.append(id)
		for q in dd["puntos"] + dd["salidas"] + dd["etiquetas"]:
			if float(q["x"]) < 0.0 or float(q["x"]) > float(dd["ancho"]) or float(q["y"]) < 0.0 or float(q["y"]) > float(dd["alto"]):
				malos.append(str(id) + ":" + str(q.get("nombre", "")))
	ok(con_mapa >= 8 and malos.is_empty(), "sale el plano de los %d sitios que tienen mapa, con todo dentro (%s)" % [con_mapa, str(malos)])

	# ---------------- 3. Menú > Mapa: elegir un sitio visitado abre su plano
	Nube.creador = false
	var sin_creador: Control = Plano.abrir(P, "alcantara")
	await cuadros(2)
	ok(ids(sin_creador) == ["region", "volver"], "en una partida normal el plano no tiene «Viajar aquí»: se va andando, en bici o volando")
	sin_creador.pulsa("viajar")
	await cuadros(2)
	ok(arriba() == sin_creador, "y pedirlo a la fuerza no hace nada")
	sin_creador.salir()
	await cuadros(3)
	Nube.creador = true  # lo que sigue (viajar desde el plano) es de la partida de creador
	var viajo := [null]
	var ver := func():
		viajo[0] = await P.ver_region()
	ver.call()
	var reg = await espera("region")
	ok(reg != null and reg.con_plano, "Menú > Mapa abre la región, con planos")
	reg.sel = reg.orden.find("badajoz")
	ok(str(reg.textos("badajoz")["linea"]).ends_with("Toca otra vez para ver su plano.") and str(reg.textos("badajoz")["linea"]).begins_with("Estás aquí. "), "la banda del sitio marcado lo cuenta: «%s»" % str(reg.textos("badajoz")["linea"]))
	await cuadros(2)
	await foto("1_region")
	reg.entrada("aceptar")
	var pl = await espera("rect_mapa")
	ok(pl != null and pl.sitio == "badajoz" and pl.capa.layer == 20 and pl.size == pl.get_viewport_rect().size, "elegirlo otra vez abre el plano de Badajoz, a pantalla completa")
	var rm: Rect2 = pl.rect_mapa()
	ok(rm.position.x >= 0.0 and rm.end.x <= pl.W + 0.5 and rm.end.y < pl.H - 100.0 and absf(rm.size.x / rm.size.y - float(d["ancho"]) / float(d["alto"])) < 0.01, "el plano cabe y guarda la proporción del mapa")
	ok(ids(pl) == ["region", "volver"] and pl.puntos_vistos().size() >= 4 and pl.puntos_vistos().size() <= 12, "estando en Badajoz no hay «Viajar aquí»; la lista enseña %d puntos numerados" % pl.puntos_vistos().size())
	await cuadros(2)
	await foto("2_plano_badajoz")
	toca(pl, (el_boton(pl, "region")["r"] as Rect2).get_center())
	reg = await espera("region")
	ok(reg != null and str(reg.orden[reg.sel]) == "badajoz" and viajo[0] == null, "la pestaña «Región» vuelve al mapa, con Badajoz marcado")
	# un sitio visitado al que se puede viajar
	reg.tocar("alcantara")
	ok(str(reg.orden[reg.sel]) == "alcantara" and arriba() == reg, "tocar otro sitio lo marca")
	reg.tocar("alcantara")
	pl = await espera("rect_mapa")
	ok(pl != null and pl.sitio == "alcantara" and ids(pl) == ["region", "viajar", "volver"], "tocarlo otra vez abre su plano, con «Viajar aquí» (partida de creador)")
	var etq_a: Array = []
	for e in pl.d["etiquetas"]:
		etq_a.append(str(e["nombre"]))
	ok(etq_a.has("Tajo") and etq_a.has("Puente romano") and pl.d["aqui"] == null, "Alcántara: rótulos del Tajo y del puente romano (%s)" % str(etq_a))
	await cuadros(2)
	await foto("3_plano_alcantara")
	P.pulsar("cancelar")
	reg = await espera("region")
	ok(reg != null and str(reg.orden[reg.sel]) == "alcantara", "cancelar vuelve a la región")
	# un sitio sin visitar no se abre
	var sin_ver := ""
	for id in reg.orden:
		if reg.tiene_mapa(id) and not reg.visitado(id):
			sin_ver = str(id)
			break
	ok(sin_ver != "", "hay sitios con mapa sin visitar (%s)" % sin_ver)
	reg.sel = reg.orden.find(sin_ver)
	reg.entrada("aceptar")
	await cuadros(3)
	ok(arriba() == reg and reg.aviso.begins_with("Todavía no has llegado andando") and str(reg.textos(sin_ver)["titulo"]).ends_with("¿?"), "un sitio sin visitar no se abre, ni dice su nombre")
	# viajar desde el plano
	reg.tocar("alcantara")
	reg.tocar("alcantara")
	pl = await espera("rect_mapa")
	toca(pl, (el_boton(pl, "viajar")["r"] as Rect2).get_center())
	for i in 60:
		await cuadros(2)
		if viajo[0] != null:
			break
	var ea: Dictionary = sitios["alcantara"]["entrada"]
	ok(viajo[0] == true and aqui("alcantara", int(ea["x"]), int(ea["y"])) and P.pila.size() == pila0, "«Viajar aquí» lleva a la entrada de Alcántara, como antes hacía el mapa")
	pl = Plano.abrir(P, "alcantara")
	await cuadros(3)
	ok(pl.d["aqui"] == Vector2(M.jx + 0.5, M.jy + 0.5) and ids(pl) == ["region", "volver"], "ya en Alcántara, su plano dice «Estás aquí»")
	await foto("4_plano_alcantara_aqui")
	P.pulsar("aceptar")
	await cuadros(3)
	ok(P.pila.size() == pila0, "con teclas empieza en «Volver al mapa»: aceptar cierra")

	# ---------------- 4. El mapa del vuelo sigue como estaba
	var rv := PantallaRegion.new()
	P.abrir(rv)
	await cuadros(2)
	var emitido := [""]
	rv.cerrado.connect(func(v): emitido[0] = str(v))
	rv.sel = rv.orden.find("badajoz")
	rv.entrada("aceptar")
	ok(not rv.con_plano and emitido[0] == "badajoz", "el mapa del vuelo no abre planos: elegir un sitio visitado sigue siendo viajar")
	P.cerrar(rv)
	await cuadros(3)
	Partida.datos["visitados"] = visitados0
	Nube.creador = false
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
