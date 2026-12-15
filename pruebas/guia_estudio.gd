extends Node
## Prueba de la GUÍA de la Dra. Blanco (15-12, solo beta; D-POKEHISPANIA-GUIA-HERBARIO, parte 1): estado «estudiada», tareas
## de estudio, premios del 25/50/75/100 %, título y prismáticos.
## Uso: godot --headless --path . -- --prueba=res://pruebas/guia_estudio.gd --guardado=<copia de la partida de humo>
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


const Estudio = preload("res://codigo/estudio.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")

class Falso:
	var rival: Dictionary = {}
	var salvaje := true
	var m: Dictionary = {}
	func mia() -> Dictionary:
		return m

func _lleva(especie: String, nivel: int = 12) -> Dictionary:
	var ind: Dictionary = Alimana.crear(especie, nivel)
	Partida.datos["equipo"] = [ind]
	Partida.marcar_capturada(especie)
	return ind

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	Datos._noche_forzada = 0
	Partida.poner_bandera("cuaderno")
	var A: Dictionary = Datos.alimanas
	var cfg: Dictionary = Estudio.cfg()

	# ---------------- 1. Los datos: cada familia con su tarea, y que se pueda hacer
	var mal: Array = []
	var sin_tarea: Array = []
	var tipos := {}
	for id in Datos.orden_alimanas:
		if Estudio.raiz(id) != id:
			continue
		var t: Dictionary = Estudio.tarea(id)
		if t.is_empty():
			sin_tarea.append(id)
			continue
		tipos[str(t["tipo"])] = int(tipos.get(str(t["tipo"]), 0)) + 1
		if not str(t["tipo"]) in ["dia_noche", "combates", "ensenar", "dra", "vencer"]:
			mal.append(id + " tipo")
		if str(t["tipo"]) == "ensenar" and not cfg["expertos"].has(str(t.get("quien", ""))):
			mal.append(id + " sin experto")
		if str(t["tipo"]) == "dia_noche":
			var dia := false
			var noche := false
			for z in Datos.encuentros:
				if typeof(Datos.encuentros[z]) != TYPE_ARRAY:
					continue
				for en in Datos.encuentros[z]:
					if Estudio.familia(id).has(str(en["id"])):
						dia = true
						if bool(en.get("solo_noche", false)):
							noche = true
			if not dia:
				mal.append(id + " no sale")
	for k in cfg["tareas"]:
		if not A.has(k) or Estudio.raiz(k) != k:
			mal.append(str(k) + " no es primera forma")
	ok(mal.is_empty() and sin_tarea == ["alacranzo"] and tipos.size() == 5, "cada familia tiene su tarea de estudio (de los cinco tipos); solo el Alacranzo, que aún no sale, queda fuera %s %s %s" % [str(mal), str(sin_tarea), str(tipos)])
	var faltan: Array = []
	for quien in cfg["expertos"]:
		var hay := false
		var d := DirAccess.open("res://datos/mapas")
		for f in d.get_files():
			if f.ends_with(".json"):
				for o in Datos.mapa(f.get_basename()).get("objetos", []):
					if str(o.get("id", "")) == str(quien):
						hay = true
		if not hay or not cfg["frases_experto"].has(quien):
			faltan.append(quien)
	ok(faltan.is_empty(), "los tres que saben (Ulpiano, el barquero y la tía Remedios) están en sus mapas y tienen su frase %s" % str(faltan))

	# ---------------- 2. Una partida de antes: lo visto y capturado se respeta y «estudiada» empieza vacía
	var antes: Dictionary = (Partida.datos["cuaderno"] as Dictionary).duplicate()
	Partida.datos.erase("estudio")
	var c0: Dictionary = Estudio.cuenta()
	ok(int(c0["estudiadas"]) == 0 and int(c0["total"]) == 64 and int(c0["de"]) == 63 and Partida.datos["cuaderno"] == antes and Estudio.porcentaje() == 0.0, "partida de antes: nada estudiado, lo visto y capturado igual (%d vistas, %d capturadas); la guía cuenta 63 formas de 64" % [int(c0["vistas"]), int(c0["capturadas"])])

	# ---------------- 3. Ganar tres combates con ella
	var ga: Dictionary = _lleva("gazapin")
	var fc := Falso.new()
	fc.m = ga
	fc.rival = Alimana.crear("perdigon", 3)
	Estudio.tras_combate(fc, "victoria")
	Estudio.tras_combate(fc, "derrota")
	Estudio.tras_combate(fc, "victoria")
	var a_medias: bool = not Estudio.estudiada("gazapin") and str(Estudio.pasos("gazapin")[1][0]).contains("2 de 3")
	Estudio.tras_combate(fc, "victoria")
	var marca := vistos.size()
	Estudio.avisar(P)
	await pasar_textos()
	await cerrar_todo()
	ok(a_medias and Estudio.estudiada("gazapin") and Estudio.estado("gazapin") == "estudiada" and dicho("¡Gazapín, estudiada!", marca), "con tres victorias (las derrotas no cuentan) el Gazapín queda estudiado y se dice")

	# ---------------- 4. Verla de día y de noche; las evoluciones cuentan como la misma
	Partida.datos["cuaderno"].erase("rayon")
	Partida.datos["cuaderno"].erase("hozon")
	Partida.datos["cuaderno"].erase("navajero")
	Partida.marcar_vista("rayon")
	var solo_dia: bool = not Estudio.estudiada("rayon") and bool(Estudio.pasos("rayon")[1][1]) and not bool(Estudio.pasos("rayon")[2][1])
	Datos._noche_forzada = 1
	Partida.marcar_vista("hozon")
	var sin_capturar: bool = not Estudio.estudiada("rayon")
	Datos._noche_forzada = 0
	Partida.marcar_capturada("hozon")
	var c4: Dictionary = Estudio.cuenta()
	ok(solo_dia and sin_capturar and Estudio.estudiada("rayon") and Estudio.estado("hozon") == "estudiada" and Estudio.estado("rayon") == "estudiada" and Estudio.estado("navajero") == "" and int(c4["estudiadas"]) == 1 + 3, "el jabalí visto de día y de noche no queda estudiado hasta capturar una forma; toda la familia cuenta junta (%d estudiadas)" % int(c4["estudiadas"]))
	Partida.datos["estudio_avisos"] = []

	# ---------------- 5. Enseñársela a quien sabe
	_lleva("uniblanca")
	B_fuera()
	await en("llanos", 13, 4, "arriba")
	marca = await habla("arriba")
	ok(Estudio.estudiada("uniblanca") and dicho("Ulpiano: ¡Anda, un Uñiblanca!", marca) and dicho("¡Uñiblanca, estudiada!", marca) and dicho("Ulpiano:", marca + 1), "Ulpiano mira el cernícalo que llevas, queda estudiado y luego dice lo suyo")
	marca = await habla("arriba")
	ok(not dicho("¡Anda, un", marca), "la segunda vez Ulpiano ya no la mira")

	# ---------------- 6. La Dra. Blanco del laboratorio: tarea «llevársela» y premios
	_lleva("raposin")
	await en("laboratorio", 9, 3, "arriba")
	var dra = null
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "dra_blanco_guia":
			dra = o
	marca = await habla("arriba")
	ok(dra != null and M.objeto_visible(dra) and Estudio.estudiada("raposin") and dicho("Dra. Blanco: A ver ese Raposín", marca) and not Partida.bandera("prismaticos_buenos"), "la Dra. Blanco está en el laboratorio, mira el Raposín y lo da por estudiado; con poco estudiado no hay premio")
	await foto("1_dra_laboratorio")
	var redes: int = Partida.cuantos("red_fina")
	var raices: Array = []
	for id in Datos.orden_alimanas:
		if Estudio.raiz(id) == id and not Estudio.tarea(id).is_empty() and not Estudio.estudiada(id):
			raices.append(id)
	var paso := 0
	var bien_25 := false
	for r in raices:
		Estudio._de(r)["hecha"] = true
		paso += 1
		if not bien_25 and Estudio.porcentaje() >= 25.0:
			marca = await habla("arriba")
			bien_25 = Partida.bandera("prismaticos_buenos") and not Partida.bandera("camara") and dicho("prismáticos buenos", marca)
	marca = await habla("arriba")
	ok(bien_25 and Estudio.porcentaje() == 100.0 and Partida.bandera("camara") and Partida.bandera("premio_guia_75") and Partida.bandera("gran_naturalista") and Partida.cuantos("red_fina") == redes + 5 and dicho("Gran Naturalista", marca), "premios: al 25 %% los prismáticos; con todo estudiado, la cámara, cinco redes finas con la pista y el título de Gran Naturalista")
	Red.nombre_rival = "Pilar"
	Red.buzon["titulo"] = [{"t": "Gran Naturalista"}]
	ok(Estudio.titulo() == "Gran Naturalista" and Red.rival_con_titulo() == "Pilar · Gran Naturalista", "el título sale junto al nombre en las salas de combate")
	Red.buzon.erase("titulo")

	# ---------------- 7. Las que no se capturan cuentan al vencerlas
	Estudio._todo().erase("hombrera")
	var fv := Falso.new()
	fv.m = Partida.datos["equipo"][0]
	fv.rival = Alimana.crear("hombrera", 20)
	fv.salvaje = false
	Estudio.tras_combate(fv, "victoria")
	ok(Estudio.estudiada("hombrera"), "el águila imperial, que no se captura, queda estudiada al vencerla")
	Partida.datos["estudio_avisos"] = []

	# ---------------- 8. El Cuaderno: círculos, barra y la página de estudio
	Estudio._todo().erase("perdigon")
	Partida.datos["cuaderno"]["perdigon"] = "capturada"
	var cua := PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	var i_gaz: int = Datos.orden_alimanas.find("gazapin")
	while cua.sel < cua._extra() + i_gaz:
		cua.entrada("abajo")
	await cuadros(2)
	await foto("2_cuaderno_ficha")
	cua.entrada("aceptar")
	await cuadros(2)
	var en_estudio: bool = cua.pag_ficha == 1
	await foto("3_cuaderno_estudiada")
	var fi: Array = Estudio.ficha("gazapin")
	cua.entrada("abajo")
	var vuelve: bool = cua.pag_ficha == 0
	var i_per: int = Datos.orden_alimanas.find("perdigon")
	while cua.sel < cua._extra() + i_per:
		cua.entrada("abajo")
	cua.entrada("aceptar")
	await cuadros(2)
	await foto("4_cuaderno_tarea_pendiente")
	ok(en_estudio and vuelve and fi.size() >= 2 and str(fi[0][0]) == "Dónde vive" and str(fi.back()[0]) == "Cómo crece" and str(Estudio.ficha("hozon").back()[1]).contains("Rayón (hasta el nivel 14) → Hozón"), "en el Cuaderno, Aceptar pasa de la ficha a su estudio; la ficha ampliada trae dónde vive y cómo crece, y deja en blanco lo que no se sabe")
	P.cerrar(cua)
	await cuadros(2)

	# ---------------- 9. Los prismáticos: se ve hasta dónde mira quien reta al verte
	await en("dehesa_norte", 10, 10, "abajo")
	var con_vista := 0
	for o in M.mapa["objetos"]:
		if int(o.get("vista", 0)) > 0:
			con_vista += 1
			Partida.datos["banderas"].erase("vencido_" + str(o.get("id", "")))
			M.cargar_mapa("dehesa_norte", int(o["x"]) + 2, int(o["y"]) + 1, "abajo")
	await cuadros(4)
	await foto("5_prismaticos")
	ok(con_vista >= 1 and Partida.bandera("prismaticos_buenos"), "con los prismáticos buenos el mapa pinta las casillas que vigila el entrenador (%d con vista)" % con_vista)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)

## Quita lo que haría que Ulpiano hablase de otra cosa (misiones a medias).
func B_fuera() -> void:
	for m in Datos.misiones:
		Partida.datos["misiones"][str(m.get("id", ""))] = "cumplida"
