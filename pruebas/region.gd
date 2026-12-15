extends Node
## Prueba del mapa esquemático de la región (codigo/pantalla_region.gd, datos/region.json).
## Uso: godot --headless --path . -- --prueba=res://pruebas/region.gd --guardado=<copia de la partida que deja humo.gd>
## Comprueba: sitios en la rejilla y sin pisarse, rutas solo en horizontal y vertical, todos los sitios alcanzables
## con la cruceta (y con las dos flechas del panel del móvil), los sitios sin mapa o sin descubrir no admiten viaje,
## la marca «!» sale en el sitio del siguiente paso, los textos de la banda caben (ordenador y móvil en vertical),
## tocar un sitio, un sitio nuevo sin celda se coloca solo, y el creador viaja a todos los que tienen mapa.

const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Creador = preload("res://codigo/creador.gd")

const ORDENADOR := Rect2(0, 0, 960, 720)
const MOVIL := Rect2(0, -451, 960, 1623)   ## lo que se ve con 540 × 1170 y --tactil=1

var P
var M
var fallos := 0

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

func abrir() -> PantallaRegion:
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(3)
	return reg

## Sitios a los que se llega desde «desde» pulsando solo esas direcciones (pulsando de verdad: entrada()).
func alcanzables(reg: PantallaRegion, desde: String, dirs: Array) -> Dictionary:
	var vistos := {desde: true}
	var cola: Array = [desde]
	while not cola.is_empty():
		var id: String = cola.pop_front()
		for d in dirs:
			reg.sel = reg.orden.find(id)
			reg.entrada(d)
			var o: String = reg.orden[reg.sel]
			if not vistos.has(o):
				vistos[o] = true
				cola.append(o)
	return vistos

func faltan(reg: PantallaRegion, vistos: Dictionary) -> Array:
	var f: Array = []
	for id in reg.orden:
		if not vistos.has(id):
			f.append(id)
	return f

func rutas_rectas(reg: PantallaRegion) -> Array:
	var malas: Array = []
	for r in reg.rutas:
		var pts: Array = r["puntos"]
		for i in range(1, pts.size()):
			if (pts[i].x != pts[i - 1].x and pts[i].y != pts[i - 1].y) or pts[i] == pts[i - 1]:
				malas.append("%s-%s" % [r["a"], r["b"]])
	return malas

## Rutas que pasan por encima del bloque de un sitio que no es ninguno de sus dos extremos.
func rutas_que_pisan(reg: PantallaRegion) -> Array:
	var malas: Array = []
	for r in reg.rutas:
		for c in reg._celdas_de(r["puntos"]):
			for o in reg.celdas:
				if o != r["a"] and o != r["b"] and absi(reg.celdas[o].x - c.x) <= 1 and absi(reg.celdas[o].y - c.y) <= 1:
					malas.append("%s-%s pisa %s" % [r["a"], r["b"], o])
	return malas

func sitio_del_paso() -> String:
	var paso: Dictionary = Misiones.paso_siguiente()
	if paso.is_empty():
		return ""
	for id in Datos.region["sitios"]:
		if (Datos.region["sitios"][id].get("mapas", []) as Array).has(str(paso["mapa"])):
			return id
	return ""

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	var sitios: Dictionary = Datos.region["sitios"]
	ok(str(Partida.datos["mapa"]) == "vegas" and not Nube.creador, "partida de partida: la que deja humo.gd, en las Vegas y sin perfil de creador")

	# ---- rejilla y sitios
	var reg := await abrir()
	ok(reg.orden.size() == sitios.size(), "salen todos los sitios de region.json (%d de %d)" % [reg.orden.size(), sitios.size()])
	var mal_puestos: Array = []
	for a in reg.orden:
		var c: Vector2i = reg.celdas[a]
		if c.x < 1 or c.y < 1 or c.x > reg.columnas - 2 or c.y > reg.filas - 2:
			mal_puestos.append(a + " fuera")
		for b in reg.orden:
			if a < b and absi(reg.celdas[b].x - c.x) < 3 and absi(reg.celdas[b].y - c.y) < 3:
				mal_puestos.append(a + " pegado a " + b)
	ok(mal_puestos.is_empty(), "cada sitio en su celda de la rejilla %d × %d, dentro del mapa y a 3 celdas o más de los demás %s" % [reg.columnas, reg.filas, str(mal_puestos)])
	var con_celda := 0
	for id in sitios:
		if sitios[id].has("celda") and reg.celdas[id] == Vector2i(int(sitios[id]["celda"][0]), int(sitios[id]["celda"][1])):
			con_celda += 1
	ok(con_celda == sitios.size(), "todos los sitios traen su celda en region.json y se respeta (%d de %d)" % [con_celda, sitios.size()])
	var cel: Dictionary = reg.celdas
	ok(cel["vegas"].x > cel["badajoz"].x and cel["merida"].x > cel["vegas"].x and cel["siberia"].x > cel["merida"].x and cel["badajoz"].y == cel["merida"].y, "posición: Badajoz al oeste, Vegas al este de Badajoz, Mérida en el centro y la Siberia al este, en la misma línea")
	ok(cel["llanos"].x == cel["merida"].x and cel["llanos"].y < cel["merida"].y and cel["caceres"].y < cel["llanos"].y and cel["zafra"].y > cel["merida"].y and cel["plasencia"].y < cel["caceres"].y and cel["jerte"].y <= cel["plasencia"].y, "posición: Llanos al norte de Mérida, Cáceres más al norte, Zafra al sur, Plasencia y el Jerte arriba")
	ok(cel["dehesa_norte"].y < cel["badajoz"].y and cel["alburquerque"].y < cel["dehesa_norte"].y and cel["alcantara"].y < cel["sierra_san_pedro"].y and cel["sierra_san_pedro"].y <= cel["alburquerque"].y and cel["monfrague"].x > cel["alcantara"].x and cel["monfrague"].y == cel["alcantara"].y, "posición: de Badajoz al norte, dehesa, Alburquerque, Sierra de San Pedro y Alcántara; Monfragüe río arriba, en su misma línea")
	var tajo := Rect2i()
	var guadiana := Rect2i()
	var hay := {}
	for b in Datos.region.get("fondo", []):
		hay[str(b["tipo"])] = true
		if str(b["nombre"]) == "Tajo":
			tajo = Rect2i(b["celdas"][0], b["celdas"][1], b["celdas"][2], b["celdas"][3])
		if str(b["nombre"]) == "Guadiana" and int(b["celdas"][2]) > int(b["celdas"][3]):
			guadiana = Rect2i(b["celdas"][0], b["celdas"][1], b["celdas"][2], b["celdas"][3])
	ok(tajo.size.x > tajo.size.y and guadiana.size.x > guadiana.size.y and tajo.end.y <= guadiana.position.y, "fondo: el Tajo y el Guadiana son bandas horizontales, el Tajo arriba y el Guadiana abajo")
	ok(hay.has("embalse") and hay.has("sierra") and hay.has("fuera"), "fondo: hay embalse, sierras y la franja de Portugal")
	ok(tajo.end.y == cel["alcantara"].y and guadiana.position.y == cel["merida"].y + 1 and guadiana.position.y == cel["badajoz"].y + 1, "Alcántara toca el Tajo; Badajoz y Mérida tocan el Guadiana")
	ok(reg.fondo != null and reg.fondo.get_width() == reg.columnas * 8 and reg.fondo.get_height() == reg.filas * 8, "el dibujo del mapa mide 8 puntos por celda (%d × %d)" % [reg.fondo.get_width(), reg.fondo.get_height()])

	# ---- rutas
	ok(reg.rutas.size() >= Datos.region["caminos"].size(), "hay una tubería por cada camino (y por cada salida): %d" % reg.rutas.size())
	var malas := rutas_rectas(reg)
	ok(malas.is_empty(), "las rutas solo tienen tramos horizontales y verticales %s" % str(malas))
	var pisan := rutas_que_pisan(reg)
	ok(pisan.is_empty(), "ninguna ruta pasa por encima de un sitio que no es suyo %s" % str(pisan))
	var img: Image = reg.fondo.get_image()
	var en_tubo: Color = img.get_pixel(int((cel["badajoz"].x + cel["vegas"].x) / 2.0 * 8) + 4, cel["badajoz"].y * 8 + 4)
	var borde_tubo: Color = img.get_pixel(int((cel["badajoz"].x + cel["vegas"].x) / 2.0 * 8) + 4, cel["badajoz"].y * 8)
	ok(en_tubo.is_equal_approx(Color("f7efd9")) and borde_tubo.is_equal_approx(Color("14201b")), "la tubería Badajoz–Vegas es crema con el borde oscuro de un punto")

	# ---- cruceta
	var aqui := reg.sitio_actual()
	var vistos := alcanzables(reg, aqui, ["arriba", "abajo", "izquierda", "derecha"])
	ok(faltan(reg, vistos).is_empty(), "con la cruceta se llega a todos los sitios desde %s (%d de %d) %s" % [aqui, vistos.size(), reg.orden.size(), str(faltan(reg, vistos))])
	var todos_desde_todos := true
	for id in reg.orden:
		if alcanzables(reg, id, ["arriba", "abajo", "izquierda", "derecha"]).size() != reg.orden.size():
			todos_desde_todos = false
	ok(todos_desde_todos, "y desde cualquier sitio se llega a todos los demás")
	var por_ruta := true
	for r in reg.rutas:
		if r["b"] == "":
			continue
		var d1: String = reg._lado(r["puntos"][1] - r["puntos"][0])
		var d2: String = reg._lado(r["puntos"][r["puntos"].size() - 2] - r["puntos"][r["puntos"].size() - 1])
		if reg.destino(r["a"], d1) != r["b"] or reg.destino(r["b"], d2) != r["a"]:
			por_ruta = false
	ok(por_ruta, "el cursor salta por las rutas: desde cada extremo de una ruta, la dirección por la que sale lleva al otro")
	reg.sel = reg.orden.find("badajoz")
	reg.entrada("derecha")
	var paso1: String = reg.orden[reg.sel]
	reg.entrada("derecha")
	var paso2: String = reg.orden[reg.sel]
	reg.entrada("arriba")
	ok(paso1 == "vegas" and paso2 == "merida" and reg.orden[reg.sel] == "llanos", "de Badajoz, derecha, derecha y arriba: Vegas, Mérida y los Llanos (%s, %s, %s)" % [paso1, paso2, reg.orden[reg.sel]])
	var manejo_antes: String = Partida.manejo
	Partida.manejo = "panel"
	var con_panel := alcanzables(reg, aqui, ["arriba", "abajo"])
	var solo_abajo := alcanzables(reg, aqui, ["abajo"])
	Partida.manejo = manejo_antes
	ok(con_panel.size() == reg.orden.size() and solo_abajo.size() == reg.orden.size(), "con las dos flechas del panel del móvil también se llega a todos (%d y %d de %d)" % [con_panel.size(), solo_abajo.size(), reg.orden.size()])

	# ---- viaje: mismas reglas
	var emitido := [""]
	var veces := [0]
	reg.cerrado.connect(func(v): emitido[0] = str(v); veces[0] += 1)
	var sin_mapa: Array = []
	var admiten: Array = []
	for id in reg.orden:
		if str(sitios[id].get("mapa", "")) == "":
			sin_mapa.append(id)
			reg.sel = reg.orden.find(id)
			reg.aviso = ""
			reg.entrada("aceptar")
			if reg.se_puede_viajar(id) or veces[0] > 0 or reg.aviso == "":
				admiten.append(id)
			reg.tocar(id)  # tocarlo estando ya señalado es «aceptar»
			if veces[0] > 0:
				admiten.append(id + " (tocando)")
	ok(not sin_mapa.is_empty() and admiten.is_empty(), "los sitios sin mapa no admiten viaje y lo dicen (%s): «%s»" % [", ".join(sin_mapa), reg.aviso])
	ok(sin_mapa == ["zafra"], "solo Zafra sigue como próximamente; Monfragüe, Plasencia y el Jerte ya tienen mapa %s" % str(sin_mapa))
	reg.sel = reg.orden.find("merida")
	reg.aviso = ""
	reg.entrada("aceptar")
	ok(veces[0] == 0 and reg.aviso != "" and not reg.se_puede_viajar("merida") and not reg.se_puede_viajar("alcantara"), "un sitio con mapa pero sin descubrir tampoco: «%s»" % reg.aviso)
	var grises := true
	for id in reg.orden:
		var esperado := "iconos/bloque_proximo" if str(sitios[id].get("mapa", "")) == "" else ("iconos/bloque_incognita" if not reg.visitado(id) else "iconos/bloque_" + str(sitios[id]["tipo"]))
		if reg.bloque(id) == null or reg.bloque(id) != Arte.textura(esperado):
			grises = false
	ok(grises and reg.bloque("badajoz") == Arte.textura("iconos/bloque_ciudad") and reg.bloque("vegas") == Arte.textura("iconos/bloque_campo"), "bloques: los sitios sin descubrir o sin mapa, en gris; los conocidos, con el color de su tipo")
	ok(Arte.textura("iconos/bloque_ciudad") != null and Arte.textura("iconos/bloque_campo") != null and Arte.textura("iconos/bloque_jaral") != null and Arte.textura("iconos/bloque_sierra") != null and Arte.textura("iconos/bloque_incognita") != null and Arte.textura("iconos/bloque_proximo") != null, "los seis bloques tienen su dibujo de texto")

	# ---- tocar
	var p: Dictionary = reg.plan()
	var bien_tocado := true
	for id in reg.orden:
		if reg.sitio_en(reg.centro(p, id)) != id or not (p["mapa"] as Rect2).grow(1).encloses(Rect2(reg.centro(p, id) - Vector2(8, 8) * float(p["celda"]) / 8.0, Vector2(16, 16) * float(p["celda"]) / 8.0)):
			bien_tocado = false
	ok(bien_tocado and reg.sitio_en((p["mapa"] as Rect2).position + Vector2(2, 2)) == "", "cada bloque cae dentro del mapa y tocar en su centro da ese sitio; tocar donde no hay nada, ninguno")
	reg.tocar("badajoz")
	ok(veces[0] == 0 and reg.orden[reg.sel] == "badajoz", "tocar un sitio lo señala, sin viajar todavía")
	reg.tocar("badajoz")
	ok(veces[0] == 1 and emitido[0] == "badajoz", "tocarlo otra vez viaja (a Badajoz, ya visitado): «%s»" % emitido[0])
	P.cerrar(reg)

	# ---- la marca de misión
	var esperado_m := sitio_del_paso()
	reg = await abrir()
	ok(esperado_m != "" and reg.sitio_de_mision() == esperado_m and reg.marca_pintada == esperado_m, "en las Vegas, la marca «!» se pinta en el sitio del siguiente paso (%s; pintada en: %s)" % [esperado_m, reg.marca_pintada])
	P.cerrar(reg)
	M.cargar_mapa("merida", 12, 10, "derecha")
	for i in 40:
		await cuadros(2)
		if P.pila.is_empty():
			break
		P.pulsar("aceptar")
	var esperado_m2 := sitio_del_paso()
	reg = await abrir()
	ok(esperado_m2 != "" and reg.sitio_de_mision() == esperado_m2 and reg.marca_pintada == esperado_m2, "al llegar a Mérida empieza otra misión y la marca «!» va al sitio de su siguiente paso (%s; pintada en: %s; misión: «%s»)" % [esperado_m2, reg.marca_pintada, str(Misiones.paso_siguiente().get("mision", {}).get("titulo", ""))])
	ok(reg.sitio_actual() == "merida" and reg.orden[reg.sel] == "merida", "el cursor empieza en el sitio donde estás (%s)" % reg.sitio_actual())

	# ---- los textos de la banda caben
	var factor_antes: float = reg.UI.factor   # sin ventana no hay escala de pantalla de verdad: se pone la de cada caso
	for caso in [["ordenador", ORDENADOR, 18, 1.0], ["móvil en vertical", MOVIL, 24, 0.5625]]:
		reg.zona_forzada = caso[1]
		reg.UI.factor = caso[3]
		var pl: Dictionary = reg.plan()
		var no_caben: Array = []
		var menor := 99
		for id in reg.orden:
			for av in ["", "Todavía no has llegado andando. Solo se viaja a sitios que ya conoces.", "Ese sitio todavía no está dibujado.", "Ya estás aquí."]:
				reg.aviso = av
				var t: Dictionary = reg.ajuste_banda(pl, id)
				menor = mini(menor, int(t["tam_linea"]))
				if not bool(t["cabe"]) or int(t["tam_linea"]) < int(caso[2]) or int(t["tam_titulo"]) < int(caso[2]):
					no_caben.append(id)
		reg.aviso = ""
		var z: Rect2 = caso[1]
		var dentro: bool = z.encloses(pl["banda"]) and z.encloses((pl["mapa"] as Rect2).grow(6)) and z.encloses(pl["leyenda"]) and not (pl["banda"] as Rect2).intersects((pl["mapa"] as Rect2).grow(6)) and not (pl["leyenda"] as Rect2).intersects((pl["mapa"] as Rect2).grow(6))
		ok(no_caben.is_empty(), "%s: el nombre y la línea de cada sitio caben en la banda sin cortarse (letra más pequeña de la línea: %d) %s" % [caso[0], menor, str(no_caben)])
		ok(dentro, "%s: banda, mapa y leyenda caben en la pantalla y no se pisan (celda de %.1f; cada punto del dibujo, %.2f píxeles de pantalla)" % [caso[0], float(pl["celda"]), float(pl["celda"]) / 8.0 * float(caso[3])])
	reg.zona_forzada = Rect2()
	reg.UI.factor = factor_antes
	P.cerrar(reg)

	# ---- un sitio nuevo que llegue sin celda (lo puede añadir otro encargo) se pinta y se alcanza
	var caminos: Array = Datos.region["caminos"]
	sitios["_prueba_a"] = {"nombre": "Sitio de prueba", "x": 0.66, "y": 0.75, "tipo": "cueva", "nota": "Solo para la prueba."}
	sitios["_prueba_b"] = {"nombre": "Otro de prueba", "x": 0.66, "y": 0.76, "tipo": "campo", "nota": "Solo para la prueba."}
	caminos.append(["zafra", "_prueba_a"])
	caminos.append(["siberia", "_prueba_b"])
	reg = await abrir()
	var c_a: Vector2i = reg.celdas.get("_prueba_a", Vector2i(-1, -1))
	var c_b: Vector2i = reg.celdas.get("_prueba_b", Vector2i(-1, -1))
	var separados := true
	for a in reg.orden:
		for b in reg.orden:
			if a < b and absi(reg.celdas[b].x - reg.celdas[a].x) < 3 and absi(reg.celdas[b].y - reg.celdas[a].y) < 3:
				separados = false
	ok(reg.orden.has("_prueba_a") and reg.orden.has("_prueba_b") and separados and c_a.x >= 1 and c_b.x >= 1, "dos sitios nuevos sin celda (y casi en el mismo punto) se colocan solos sin pisar a nadie (%s y %s)" % [str(c_a), str(c_b)])
	ok(rutas_rectas(reg).is_empty() and rutas_que_pisan(reg).is_empty(), "sus caminos se trazan solos, en horizontal y vertical, sin pasar por encima de otro sitio %s" % str(rutas_que_pisan(reg)))
	var vistos_n := alcanzables(reg, "badajoz", ["arriba", "abajo", "izquierda", "derecha"])
	ok(vistos_n.size() == reg.orden.size(), "y se llega a ellos con la cruceta (%d de %d) %s" % [vistos_n.size(), reg.orden.size(), str(faltan(reg, vistos_n))])
	ok(reg.bloque("_prueba_a") != null and bool(reg.ajuste_banda(reg.plan(), "_prueba_a")["cabe"]), "un tipo de sitio sin dibujo propio sale con un bloque y con su texto en la banda")
	P.cerrar(reg)
	await cuadros(3)  # que la pantalla termine de cerrarse antes de quitar los sitios de prueba
	sitios.erase("_prueba_a")
	sitios.erase("_prueba_b")
	caminos.pop_back()
	caminos.pop_back()

	# ---- perfil de creador: viaja a todos los sitios que tengan mapa
	Nube.creador = true
	Creador.preparar()
	M.cargar_mapa("caceres", 12, 27, "arriba")
	await cuadros(3)
	reg = await abrir()
	var no_deja: Array = []
	var deja_de_mas: Array = []
	for id in reg.orden:
		var con_mapa: bool = str(sitios[id].get("mapa", "")) != ""
		if con_mapa and id != reg.sitio_actual() and not reg.se_puede_viajar(id):
			no_deja.append(id)
		if not con_mapa and reg.se_puede_viajar(id):
			deja_de_mas.append(id)
	ok(no_deja.is_empty() and deja_de_mas.is_empty() and reg.sitio_actual() == "caceres", "creador: puede viajar a todos los sitios con mapa y a ninguno sin mapa %s %s" % [str(no_deja), str(deja_de_mas)])
	Nube.creador = false
	P.cerrar(reg)
	P.ver_region()  # como desde el menú, con el creador ya apagado (la partida conserva los sitios visitados)
	await cuadros(3)
	var r2 = P.pila.back()
	r2.sel = r2.orden.find("caceres")
	r2.entrada("izquierda")   # de Cáceres hacia el oeste no sale ruta: salta al sitio más cercano por ese lado
	var al_oeste: String = r2.orden[r2.sel]
	r2.sel = r2.orden.find("alcantara")
	r2.entrada("aceptar")
	await cuadros(4)
	# desde el 15-12 (PLANO-CIUDADES) elegir el sitio abre su plano, y se viaja con «Viajar aquí»
	var su_plano = P.pila.back() if not P.pila.is_empty() else null
	if su_plano != null and su_plano.has_method("rect_mapa"):
		var era_creador: bool = Nube.creador
		Nube.creador = true  # viajar por el mapa es solo del creador (DENSIDAD-Y-BICI, 15-12)
		su_plano.pulsa("viajar")
		Nube.creador = era_creador
	await cuadros(4)
	var e: Dictionary = sitios["alcantara"]["entrada"]
	ok(M.mapa_id == "alcantara" and M.jx == int(e["x"]) and M.jy == int(e["y"]) and P.pila.is_empty(), "viajar desde el mapa deja al jugador en la entrada del sitio (%s %d,%d); de Cáceres a la izquierda, sin ruta, el cursor fue a %s" % [M.mapa_id, M.jx, M.jy, al_oeste])
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
