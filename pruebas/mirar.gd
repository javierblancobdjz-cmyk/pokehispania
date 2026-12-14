extends Node
## Prueba de «mirar las cosas» (D-POKEHISPANIA-MIRAR-COSAS, 14-12).
## Uso: godot --headless --path . -- --prueba=res://pruebas/mirar.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> [--pref=<prefijo>] deja capturas.
## Se coloca al jugador delante de cada cosa (cargar_mapa) y se pulsa «Hablar · Ver» de verdad (P.pulsar("aceptar")).

const Dialogo = preload("res://codigo/dialogo.gd")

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

func captura(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(6)
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

## Pulsa «Hablar · Ver» y devuelve las pantallas que salen (las va pasando). [] si no sale nada.
func mirar(foto: String = "") -> Array:
	var r: Array = []
	P.pulsar("aceptar")
	for i in 200:
		await cuadros(2)
		if P.pila.is_empty():
			if not M.bloqueado:
				break
			continue
		var t = P.pila.back()
		if t is Dialogo and not t.paginas.is_empty():
			if r.is_empty() and foto != "":
				await captura(foto)
			if r.size() <= t.i:
				r.append(str(t.paginas[t.i]))
		P.pulsar("aceptar")
	return r

func delante(mapa: String, x: int, y: int, d: String, foto: String = "") -> Array:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(3)
	return await mirar(foto)

func mapa_de(id: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://datos/mapas/%s.json" % id))

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0

	# ---- 1. Los monumentos: el texto de su mapa
	var v: Array = await delante("merida", 20, 8, "arriba", "1_teatro")
	ok(v.size() == 2 and str(v[0]).begins_with("El teatro romano de Mérida.") and str(v[0]).contains("Agripa") and M.letra(20, 7) == "g", "Mérida: delante de las gradas, Hablar · Ver dice «El teatro romano de Mérida…» en 2 pantallas (%s)" % str(v).left(80))
	v = await delante("merida", 2, 10, "derecha")
	ok(v.size() == 1 and str(v[0]).contains("792 metros"), "Mérida: mirando al puente romano, sus 792 metros y sesenta arcos")
	v = await delante("merida", 3, 4, "derecha")
	ok(v.size() == 1 and str(v[0]).begins_with("El Guadiana."), "Mérida: mirando al río, «El Guadiana…» (la zona solo vale para el agua)")
	v = await delante("merida", 2, 4, "abajo")
	ok(v.is_empty() and P.pila.is_empty(), "Mérida: mirando a la hierba de esa misma zona no sale nada")
	v = await delante("badajoz", 38, 28, "derecha", "2_espantaperros")
	ok(v.size() == 2 and str(v[0]).begins_with("Torre de Espantaperros, de 1169.") and M.objeto_en(39, 28) != null, "Badajoz: la torre ochavada es la de Espantaperros (su línea va antes que la de la Alcazaba)")
	v = await delante("badajoz", 17, 17, "arriba")
	ok(v.size() == 2 and str(v[0]).begins_with("Alcazaba de Badajoz."), "Badajoz: el resto de la muralla, «Alcazaba de Badajoz…»")
	v = await delante("caceres", 10, 28, "abajo", "3_bujaco")
	ok(v.size() == 1 and str(v[0]).contains("Bujaco"), "Cáceres: la torre de Bujaco")
	v = await delante("caceres", 11, 13, "arriba")
	ok(v.size() == 1 and str(v[0]).begins_with("La fuente de la plaza"), "Cáceres: la fuente de la plaza tiene su texto propio, no el de cualquier fuente")
	v = await delante("alcantara", 14, 5, "arriba", "4_puente_alcantara")
	ok(v.size() == 2 and str(v[0]).contains("Cayo Julio Lácer"), "Alcántara: el puente, con su arquitecto")
	v = await delante("alburquerque", 3, 6, "arriba")
	ok(v.size() == 2 and str(v[0]).begins_with("El castillo de Luna") and str(v[1]).contains("24 metros"), "Alburquerque: el castillo de Luna")
	v = await delante("siberia", 23, 8, "arriba")
	ok(v.size() == 1 and str(v[0]).begins_with("La presa del embalse"), "Siberia: la presa del embalse")

	# ---- 2. Lo genérico: por letra, y a cada casilla le toca siempre la misma frase
	var enc: Array = Datos.casillas["E"]["mirar"]
	v = await delante("vegas", 10, 11, "abajo", "5_encina")
	var otra: Array = await delante("vegas", 10, 11, "abajo")
	ok(M.letra(10, 12) == "E" and v.size() == 1 and enc.has(str(v[0])) and v == otra, "una encina cualquiera dice una de sus %d frases, y la misma encina siempre la misma («%s»)" % [enc.size(), str(v[0]).left(50) if not v.is_empty() else ""])
	var distintas := {}
	var m_sierra: Dictionary = mapa_de("sierra_san_pedro")
	M.cargar_mapa("sierra_san_pedro", 1, 28, "arriba")
	for y in (m_sierra["filas"] as Array).size():
		for x in str(m_sierra["filas"][y]).length():
			if str(m_sierra["filas"][y])[x] == "Y":
				distintas[str(M.texto_mirar(x, y))] = true
	ok(distintas.size() == (Datos.casillas["Y"]["mirar"] as Array).size(), "los alcornoques de la sierra se reparten sus %d frases (salen %d)" % [(Datos.casillas["Y"]["mirar"] as Array).size(), distintas.size()])
	v = await delante("vegas", 8, 7, "abajo")
	ok(v.is_empty(), "un camino o la hierba no dicen nada")
	v = await delante("vegas", 3, 7, "abajo")
	ok(v.size() == 1 and str(v[0]).begins_with("Huertas de la vega"), "las huertas de las Vegas tienen su texto de zona")

	# ---- 3. Lo que ya había manda: un cartel o una persona siguen diciendo lo suyo
	v = await delante("merida", 15, 3, "arriba")
	ok(v.size() >= 1 and str(v[0]).contains("Vía de la Plata"), "un cartel sigue diciendo lo suyo (%s)" % str(v).left(60))
	v = await delante("casa_petra", 1, 2, "arriba")
	ok(v.size() >= 1 and str(v[0]).contains("foto de boda"), "dentro de casa, lo puesto a mano en el mapa (la foto de Petra) manda sobre el texto de la estantería")
	v = await delante("casa_corchero", 3, 1, "arriba", "6_ventana_dentro")
	ok(v.size() == 1 and v[0] == str(Datos.casillas["W"]["mirar_dentro"][0]), "dentro de una casa, la ventana dice lo de dentro: «%s»" % (str(v[0]) if not v.is_empty() else ""))
	ok(not M.bloqueado and P.pila.is_empty(), "al acabar se puede andar")

	# ---- 4. Todos los textos: cortos, de 1 a 3 pantallas; y cada zona se puede mirar desde alguna casilla pisable
	var largos: Array = []
	var n_gen := 0
	for l in Datos.casillas:
		var c = Datos.casillas[l]
		if not (c is Dictionary):
			continue
		for campo in ["mirar", "mirar_dentro"]:
			if not c.has(campo):
				continue
			for f in (c[campo] if c[campo] is Array else [c[campo]]):
				n_gen += 1
				var pant: PackedStringArray = str(f).split("|")
				if pant.size() > 3:
					largos.append(l)
				for t in pant:
					if t.strip_edges().length() > 200 or t.strip_edges().length() < 8:
						largos.append(l)
	var n_zonas := 0
	var sin_mirador: Array = []
	var dir := DirAccess.open("res://datos/mapas")
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var id: String = f.get_basename()
		var m: Dictionary = mapa_de(id)
		if not m.has("mirar"):
			continue
		M.cargar_mapa(id, 0, 0, "abajo")
		for z in m["mirar"]:
			n_zonas += 1
			for t in z["texto"]:
				if str(t).length() > 200:
					largos.append(id)
			var hay := false
			for y in range(int(z["y1"]), int(z["y2"]) + 1):
				for x in range(int(z["x1"]), int(z["x2"]) + 1):
					if M.texto_mirar(x, y) != z["texto"]:
						continue
					for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						if M.transitable(x + d.x, y + d.y) and M.letra(x + d.x, y + d.y) != "":
							hay = true
			if not hay:
				sin_mirador.append("%s %d,%d" % [id, int(z["x1"]), int(z["y1"])])
	ok(largos.is_empty() and n_gen >= 50 and n_zonas >= 20, "hay %d frases por tipo de casilla y %d zonas de mapa; todas de 1 a 3 pantallas de 200 letras como mucho (%s)" % [n_gen, n_zonas, str(largos)])
	ok(sin_mirador.is_empty(), "cada zona se puede mirar desde alguna casilla pisable (sin sitio: %s)" % str(sin_mirador))

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
