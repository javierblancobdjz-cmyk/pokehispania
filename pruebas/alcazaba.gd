extends Node
## Prueba de la Alcazaba por dentro (Badajoz grande, 15-12, solo beta): mapa propio con sus tres puertas, La Galera y el
## museo (se entra), la torre de Espantaperros (se sube: recado S14 «La campana nueva»), el reto del guarda del adarve
## (sin combate), los jardines con alimañas, el yacimiento (S13, mudado) y la ladera con la Puerta del Alpéndiz.
## Uso: godot --headless --path . -- --prueba=res://pruebas/alcazaba.gd --guardado=<copia de la partida de humo>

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

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	var B: Dictionary = Partida.datos["banderas"]
	for b in B.keys():
		if str(b).contains("espantaperros") or str(b).contains("adarve") or str(b).contains("galera") or str(b) in ["campana_tocada", "cuenta_ave_espantaperros", "cuenta_torre_adarve"] or str(b).begins_with("cogido_alcazaba_"):
			B.erase(b)
	Partida.datos["visitados"]["badajoz"] = true
	Partida.poner_bandera("inicial_elegido")

	# ---------------- 1. De la Plaza Alta a la Alcazaba, por la Puerta del Capitel
	await en("badajoz", 38, 30, "arriba")
	await andar("arriba", 3)
	ok(aqui("alcazaba", 19, 27), "por la escalera de la Plaza Alta se entra en la Alcazaba, que tiene su mapa (%s)" % donde())
	var A: Dictionary = Datos.mapa("alcazaba")
	ok(A["filas"].size() == 30 and str(A["filas"][0]).length() == 40 and not bool(A.get("interior", false)), "la Alcazaba mide 40 por 30 y es de aire libre")
	await foto("alcazaba_1_capitel")
	await andar("abajo", 1)
	ok(aqui("badajoz", 38, 28), "y por la misma puerta se vuelve a la Plaza Alta (%s)" % donde())
	var pisables := 0
	for y in range(19, 28):
		for x in range(20, 41):
			if M.transitable(x, y) and not (x == 38 and y == 27):
				pisables += 1
	ok(pisables == 0 and M.letra(32, 21) != "P", "en el plano de la ciudad la Alcazaba se ve por fuera: dentro de la muralla no se pisa ni queda puerta suelta (%d)" % pisables)

	# ---------------- 2. Las otras dos puertas
	await en("alcazaba", 1, 14, "izquierda")
	var marca := await habla("izquierda")
	ok(M.letra(0, 14) == "V" and not M.transitable(0, 14) and dicho("Puerta de Yelves. Su nombre viene de Elvas", marca) and dicho("cerrada con reja", marca), "la Puerta de Yelves está cerrada con reja y dice su texto")
	await en("alcazaba", 19, 3, "arriba")
	await andar("arriba", 2)
	ok(aqui("badajoz", 31, 17), "por la Puerta del Alpéndiz se sale a la ladera (%s)" % donde())
	await andar("arriba", 1)
	var ladera := true
	for x in range(15, 32):
		if not M.transitable(x, 16):
			ladera = false
	ok(aqui("badajoz", 31, 16) and ladera and M.transitable(14, 16), "la ladera baja andando hasta el paseo del río")
	await foto("alcazaba_2_ladera")
	await andar("abajo", 2)
	ok(aqui("alcazaba", 19, 2), "y desde la ladera se vuelve a entrar (%s)" % donde())
	await foto("alcazaba_3_alpendiz")

	# ---------------- 3. La Galera y el museo
	await en("alcazaba", 7, 8, "arriba")
	await foto("alcazaba_4_galera")
	await andar("arriba", 2)
	ok(aqui("galera", 5, 6), "en La Galera se entra (%s)" % donde())
	await en("galera", 8, 6, "arriba")
	marca = await habla("arriba")
	ok(dicho("cárcel de mujeres, ayuntamiento, almacén y escuela", marca), "dentro, la conserje cuenta lo que ha sido")
	var caldo: int = Partida.cuantos("caldo")
	await en("galera", 9, 6, "derecha")
	await foto("alcazaba_5_galera_dentro")
	marca = await habla("derecha")
	ok(Partida.cuantos("caldo") == caldo + 1, "en el arcón del almacén queda un caldo")
	await en("galera", 5, 6, "abajo")
	await andar("abajo", 1)
	ok(aqui("alcazaba", 7, 7), "y se sale delante de su puerta (%s)" % donde())
	await en("alcazaba", 33, 6, "arriba")
	await andar("arriba", 1)
	ok(aqui("museo", 4, 6), "el Museo Arqueológico se entra desde la Alcazaba (%s)" % donde())
	await andar("abajo", 1)
	ok(aqui("alcazaba", 33, 6), "y se sale a la Alcazaba (%s)" % donde())
	await en("alcazaba", 27, 22, "arriba")
	marca = await habla("arriba")
	await foto("alcazaba_6_ruinas")
	await en("alcazaba", 24, 16, "izquierda")
	marca = await habla("izquierda")
	ok(dicho("Ruinas de Santa María del Castillo, la primera catedral de Badajoz", marca), "las ruinas de Santa María del Castillo dicen su texto")

	# ---------------- 4. El guarda del adarve: reto sin combate
	var peleones := 0
	for idm in ["alcazaba", "galera", "espantaperros_bajo", "espantaperros_alto"]:
		for o in Datos.mapa(idm).get("objetos", []):
			if str(o.get("tipo", "")) == "combate" or str(o.get("guion", "")) == "combate":
				peleones += 1
	ok(peleones == 0, "en la Alcazaba no pelea nadie")
	ok(M.letra(36, 11) == "H" and M.transitable(36, 11) and M.transitable(37, 11), "al adarve se sube por una escalera")
	var perras: int = Partida.cuantos("perras")
	await en("alcazaba", 37, 10, "derecha")
	await foto("alcazaba_7_adarve")
	marca = await habla("derecha")
	ok(dicho("Te reto: toca las tres torres", marca) and dicho("Llevas 0 de 3.", marca), "el guarda reta a tocar las tres torres")
	var n := 0
	for y in [12, 18, 24]:
		await en("alcazaba", 38, y, "derecha")
		marca = await habla("derecha")
		n += 1
		ok(dicho("Tocas", marca) and M.cuenta("torre_adarve") == n, "torre %d tocada" % n)
	await en("alcazaba", 37, 10, "derecha")
	marca = await habla("derecha")
	ok(dicho("ya has hecho la ronda", marca) and Partida.cuantos("perras") == perras + 30 and Partida.bandera("hecha_guarda_adarve"), "al volver, el guarda da 30 perras")
	marca = await habla("derecha")
	ok(dicho("quién pisa el yacimiento", marca) and Partida.cuantos("perras") == perras + 30, "y después dice otra cosa, sin pagar dos veces")

	# ---------------- 5. Jardines y yacimiento
	var zona: Array = Datos.encuentros.get("alcazaba_jardines", [])
	var ids: Array = []
	for z in zona:
		ids.append(str(z["id"]))
	ids.sort()
	ok(M.letra(6, 18) == "y" and str(A.get("encuentros", {}).get("y", "")) == "alcazaba_jardines" and ids == ["crotora", "gazapin", "pinchurro"], "en los jardines hay hierba alta con gazapines, pinchurros y crotoras %s" % str(ids))
	await en("alcazaba", 10, 23, "arriba")
	var arq = M.objeto_en(10, 22)
	ok(arq != null and str(arq.get("id", "")) == "arqueologa_alcazaba" and M.letra(8, 24) == "G", "la arqueóloga está junto al yacimiento")
	await foto("alcazaba_8_yacimiento")

	# ---------------- 6. La torre de Espantaperros y el recado S14
	await en("alcazaba", 3, 28, "arriba")
	await foto("alcazaba_9_torre")
	await andar("arriba", 1)
	ok(aqui("espantaperros_bajo", 4, 5), "en la torre de Espantaperros se entra (%s)" % donde())
	await en("espantaperros_bajo", 4, 1, "derecha")
	await andar("derecha", 1)
	ok(aqui("espantaperros_alto", 6, 3), "y se sube a lo alto por la escalera (%s)" % donde())
	await en("espantaperros_alto", 4, 1, "arriba")
	marca = await habla("arriba")
	ok(dicho("Se ve hasta la raya", marca) and M.cuenta("ave_espantaperros") == 0, "antes del recado, el catalejo solo es un catalejo")
	await en("espantaperros_alto", 4, 4, "arriba")
	marca = await habla("arriba")
	ok(dicho("La cuerda está atada", marca) and int(Sonido.cuenta.get("campana", 0)) == 0, "y la campana no se toca sin permiso")
	await en("espantaperros_alto", 5, 3, "arriba")
	await foto("alcazaba_10_campanero")
	marca = await habla("arriba")
	ok(Misiones.estado("la_campana_nueva") == "activa" and dicho("Esta es nueva, de 2021", marca) and Partida.bandera("oteando_espantaperros"), "el campanero da «La campana nueva»")
	marca = await habla("arriba")
	ok(dicho("Tres catalejos, criatura", marca), "si vuelves sin mirar, lo recuerda")
	n = 0
	for c in [[4, 1, "arriba", "cernícalo"], [1, 3, "izquierda", "cigüeña"], [4, 5, "abajo", "cigüeña"]]:
		await en("espantaperros_alto", c[0], c[1], c[2])
		marca = await habla(c[2])
		n += 1
		ok(dicho(c[3], marca) and dicho("apuntas", marca) and M.cuenta("ave_espantaperros") == n, "catalejo %d: se apunta un ave (%s)" % [n, c[3]])
	perras = Partida.cuantos("perras")
	await en("espantaperros_alto", 5, 3, "arriba")
	marca = await habla("arriba")
	ok(Misiones.estado("la_campana_nueva") == "hecha" and dicho("dale a la cuerda", marca) and Partida.cuantos("perras") == perras + 30 and Partida.bandera("campana_tocada"), "con las tres aves apuntadas, recado cumplido: 30 perras y permiso para tocar")
	await en("espantaperros_alto", 4, 4, "arriba")
	marca = await habla("arriba")
	ok(dicho("¡TALÁN!", marca) and int(Sonido.cuenta.get("campana", 0)) == 1, "ahora la campana suena")
	await en("espantaperros_alto", 4, 1, "arriba")
	marca = await habla("arriba")
	ok(dicho("clavado en el aire", marca) and M.cuenta("ave_espantaperros") == 3, "los catalejos siguen ahí y no cuentan dos veces")
	await en("espantaperros_alto", 6, 3, "derecha")
	await andar("derecha", 1)
	ok(aqui("espantaperros_bajo", 4, 1), "se baja por la misma escalera (%s)" % donde())
	await en("espantaperros_bajo", 3, 5, "abajo")
	await andar("abajo", 1)
	ok(aqui("alcazaba", 2, 28), "y se sale al pie de la torre (%s)" % donde())
	ok(Misiones.apuntes().has("En lo alto de Espantaperros hay campana nueva desde 2021; la vieja está en el Museo Arqueológico. Desde la torre se ven cigüeñas y cernícalos."), "queda su apunte en el Cuaderno")

	# ---------------- 7. Los textos caben en tres líneas
	var largos: Array = []
	var n_textos := 0
	for idm in ["alcazaba", "galera", "espantaperros_bajo", "espantaperros_alto"]:
		var mm: Dictionary = Datos.mapa(idm)
		for o in mm.get("objetos", []) + mm.get("mirar", []):
			for k in o:
				if str(k).begins_with("texto"):
					for pag in (o[k] if o[k] is Array else [o[k]]):
						n_textos += 1
						if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
							largos.append("%s %s: %s" % [idm, k, str(pag).left(40)])
	for m in Misiones.secundarias():
		if str(m["id"]) == "la_campana_nueva":
			for k in ["texto_inicio", "texto_pendiente", "texto_fin"]:
				for pag in (m[k] if m[k] is Array else str(m[k]).split("|")):
					n_textos += 1
					if UI.alto_parrafo(str(pag).strip_edges(), 864, 30) > 134.0:
						largos.append("misión %s: %s" % [k, str(pag).left(40)])
	ok(largos.is_empty() and n_textos >= 50, "las %d pantallas de texto nuevas caben en tres líneas %s" % [n_textos, str(largos)])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
