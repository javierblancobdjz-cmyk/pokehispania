extends Node
## Prueba de las PLANTAS de la región (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, piezas 6 y 7): siete plantas;
## desde la Mochila se dan de comer o se le dan a una alimaña para que las lleve; la que la lleva se la come sola en el
## combate cuando le hace falta; premios en plantas en las misiones y plantas escondidas en los mapas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/plantas.gd --guardado=<copia de la partida de humo>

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


const Plantas = preload("res://codigo/plantas.gd")
const SIETE := ["tomillo", "romero", "poleo", "cantueso", "bellota", "madrono", "miel"]

## Un combate de mentira, con lo justo que mira Plantas.en_combate.
class Falso extends Node:
	var principal
	var estados := {"mia": {"ataque": 0, "defensa": 0, "precision": 0, "aturdida": false}}
	var ind: Dictionary
	func mia() -> Dictionary:
		return ind
	func queue_redraw() -> void:
		pass

func mision(id: String) -> Dictionary:
	for m in Misiones.todas():
		if str(m["id"]) == id:
			return m
	return {}

func premia(id: String, objeto: String, n: int) -> bool:
	for r in mision(id).get("recompensa", []):
		if str(r["objeto"]) == objeto and int(r["cuantos"]) == n:
			return true
	return false

func cosa_en(mapa: String, x: int, y: int) -> Dictionary:
	for o in Datos.mapa(mapa)["objetos"]:
		if int(o["x"]) == x and int(o["y"]) == y:
			return o
	return {}

## Abre la mochila y elige, por orden, las opciones que se le dicen (por su texto, o por cómo empieza).
func mochila(pasos: Array) -> Array:
	var vistas: Array = []
	var fin := [false]
	var f := func():
		await P.ver_mochila()
		fin[0] = true
	f.call()
	for i in 900:
		await cuadros(2)
		_apuntar()
		if fin[0]:
			break
		if con_opciones():
			var ops: Array = arriba().opciones
			vistas.append(ops.duplicate())
			var k: int = ops.size() - 1
			if not pasos.is_empty():
				var quiero := str(pasos.pop_front())
				for j in ops.size():
					if str(ops[j]).begins_with(quiero):
						k = j
			await elige(k)
		elif not P.pila.is_empty():
			P.pulsar("aceptar")
	await cuadros(2)
	return vistas

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	for id in SIETE:
		Partida.datos["objetos"].erase(id)
	for ind in Partida.datos["equipo"]:
		ind.erase("lleva")
		ind["vida"] = Alimana.vida_max(ind)
	Partida.datos["objetos"]["caldo"] = 0
	Partida.datos["objetos"]["cuerda_huida"] = 0

	# ---------------- 1. Las siete plantas
	var mal: Array = []
	for id in SIETE:
		var o: Dictionary = Datos.objetos.get(id, {})
		if str(o.get("clase", "")) != "planta" or str(o.get("descripcion", "")).length() < 20 or str(o.get("cuando", "")) == "":
			mal.append(id)
	ok(mal.is_empty() and Plantas.lista() == SIETE, "hay siete plantas, cada una con lo que hace y cuándo se la come sola %s" % str(mal))
	Partida.dar_especiales()
	ok(Plantas.tengo().is_empty(), "la profesora no las reparte con los objetos especiales: se encuentran o se ganan")

	# ---------------- 2. Sin plantas, la mochila no pregunta nada
	var v: Array = await mochila([])
	ok(v.is_empty(), "sin plantas la mochila es la de siempre")

	# ---------------- 3. Dársela a comer desde la mochila
	var uno: Dictionary = Partida.datos["equipo"][0]
	var tope: int = Alimana.vida_max(uno)
	uno["vida"] = 1
	Partida.datos["objetos"]["bellota"] = 2
	var marca := vistos.size()
	v = await mochila(["Bellota", "Dársela a comer ahora", Alimana.nombre(uno)])
	ok(v.size() >= 3 and str(v[0][0]) == "Bellota (2)" and str(v[0].back()) == "Ahora no" and (v[1] as Array).has("Que la lleve una alimaña"), "la mochila lista las plantas y deja darla de comer o que la lleve una alimaña %s" % str(v.slice(0, 2)))
	ok(int(uno["vida"]) == 1 + int(ceil(tope * 0.5)) and Partida.cuantos("bellota") == 1 and dicho("se come la bellota. Se recupera.", marca), "una bellota devuelve media vida y se gasta (%d de %d)" % [int(uno["vida"]), tope])
	ok(dicho("Bellota (2).", marca), "y en la lista de la mochila sale con las que hay")

	# ---------------- 4. Que la lleve
	marca = vistos.size()
	v = await mochila(["Bellota", "Que la lleve", Alimana.nombre(uno)])
	ok(str(uno.get("lleva", "")) == "bellota" and Partida.cuantos("bellota") == 0 and dicho("lleva ahora la bellota.", marca), "se le da para que la lleve: sale de la mochila y la lleva ella")
	Partida.datos["objetos"]["tomillo"] = 1
	v = await mochila(["Tomillo", "Que la lleve", Alimana.nombre(uno)])
	ok(str(uno.get("lleva", "")) == "tomillo" and Partida.cuantos("bellota") == 1 and Partida.cuantos("tomillo") == 0, "cada alimaña lleva una: al darle otra, la primera vuelve a la mochila")
	v = await mochila(["Recoger las que llevan"])
	ok(not uno.has("lleva") and Partida.cuantos("tomillo") == 1, "«Recoger las que llevan» las devuelve a la mochila")

	# ---------------- 5. Cuándo le hace falta y qué le hace
	var e := {"ataque": 0, "defensa": 0, "precision": 0, "aturdida": false}
	var a: Dictionary = Alimana.crear("hozon", 12)
	var max_a: int = Alimana.vida_max(a)
	a["lleva"] = "bellota"
	ok(not Plantas.le_hace_falta(a, e), "con la vida entera no se come la bellota")
	a["vida"] = int(max_a / 3)
	ok(Plantas.le_hace_falta(a, e), "por debajo de un tercio de vida, sí")
	var antes: int = int(a["vida"])
	var fr: Array = Plantas.comer(a, e, Partida.rng)
	ok(int(a["vida"]) == antes + int(ceil(max_a * 0.5)) and not a.has("lleva") and str(fr[0]).contains("se come la bellota que llevaba"), "se la come, recupera media vida y ya no lleva nada")
	a["lleva"] = "romero"
	a["vida"] = max_a
	ok(not Plantas.le_hace_falta(a, e), "el romero no se come sin haber recibido un golpe")
	a["vida"] = max_a - 3
	Plantas.comer(a, e, Partida.rng)
	ok(int(e["defensa"]) == 1 and int(a["vida"]) == max_a - 3, "al primer golpe se come el romero y le sube la defensa, sin curar")
	a["lleva"] = "poleo"
	ok(not Plantas.le_hace_falta(a, e), "el poleo no se come si no le han bajado nada")
	e["ataque"] = -2
	e["precision"] = -1
	ok(Plantas.le_hace_falta(a, e), "y sí cuando le bajan el ataque o la puntería")
	Plantas.comer(a, e, Partida.rng)
	ok(int(e["ataque"]) == 0 and int(e["precision"]) == 0 and int(e["defensa"]) == 1, "el poleo quita lo que le habían bajado y no toca lo que tenía subido")
	a["lleva"] = "cantueso"
	e["aturdida"] = true
	ok(Plantas.le_hace_falta(a, e), "el cantueso se come al quedar aturdida")
	Plantas.comer(a, e, Partida.rng)
	ok(not bool(e["aturdida"]), "y la despeja")
	var achispadas := 0
	for i in 200:
		var b: Dictionary = Alimana.crear("hozon", 12)
		b["vida"] = 1
		b["lleva"] = "madrono"
		var eb := {"ataque": 0, "defensa": 0, "precision": 0, "aturdida": false}
		Plantas.comer(b, eb, Partida.rng)
		if bool(eb["aturdida"]):
			achispadas += 1
		if i == 0:
			ok(int(b["vida"]) == 1 + int(ceil(Alimana.vida_max(b) * 0.8)), "el madroño devuelve casi toda la vida")
	ok(achispadas > 25 and achispadas < 100, "y a veces deja achispada (aturdida) un turno: %d de 200" % achispadas)
	var c: Dictionary = Alimana.crear("hozon", 12)
	c["vida"] = 1
	c["lleva"] = "miel"
	Plantas.comer(c, e, Partida.rng)
	ok(int(c["vida"]) == Alimana.vida_max(c), "la miel de la Maruja devuelve toda la vida")

	# ---------------- 6. En el combate: se la come sola después del ataque del rival
	var falso := Falso.new()
	falso.principal = P
	falso.ind = Alimana.crear("hozon", 12)
	falso.ind["lleva"] = "bellota"
	falso.ind["vida"] = 2
	add_child(falso)
	marca = vistos.size()
	Plantas.en_combate(falso)
	await cuadros(2)
	await pasar_textos()
	ok(int(falso.ind["vida"]) > 2 and not falso.ind.has("lleva") and dicho("se come la bellota que llevaba.", marca) and dicho("Recupera vida.", marca), "en el combate lo dice y recupera vida")
	marca = vistos.size()
	Plantas.en_combate(falso)
	await cuadros(3)
	ok(vistos.size() == marca, "sin planta que llevar no pasa nada")
	falso.queue_free()
	var texto_combate := FileAccess.get_file_as_string("res://codigo/combate.gd")
	ok(texto_combate.contains("plantas.gd\").en_combate(self)"), "el combate de verdad lo mira tras cada ataque del rival")

	# ---------------- 7. Premios en plantas y plantas escondidas
	ok(premia("la_montanera", "bellota", 3) and premia("el_puente_que_se_mudo", "poleo", 2) and premia("herminia_la_buitrera", "madrono", 1), "Fulgencio da 3 bellotas, el pescador 2 de poleo y Herminia un madroño")
	var tramo12: Dictionary = mision("la_guia_herminia")["tramos"][0]
	ok(int(tramo12["desde"]) == 12 and str(tramo12["premio"][0]["objeto"]) == "miel", "con las doce perrunillas Herminia da miel de la Maruja")
	ok(Misiones._texto_recompensa({"recompensa": [{"objeto": "bellota", "cuantos": 3}, {"objeto": "poleo", "cuantos": 1}]}) == "3 bellotas y 1 ramo de poleo", "los premios se dicen bien en singular y en plural")
	var escondidas := {"garrovillas 13,24": "bellota", "garrovillas 31,7": "romero"}
	var bien := true
	for k in escondidas:
		var p: PackedStringArray = str(k).split(" ")
		var xy: PackedStringArray = p[1].split(",")
		if str(cosa_en(p[0], int(xy[0]), int(xy[1])).get("objeto", "")) != str(escondidas[k]):
			bien = false
	var n_plantas := 0
	for mapa in ["riberos_tajo", "garrovillas", "jaraltajo_3", "salto_gitano"]:
		for o in Datos.mapa(mapa)["objetos"]:
			if str(o.get("tipo", "")) == "objeto" and Plantas.es_planta(str(o.get("objeto", ""))):
				n_plantas += 1
	ok(bien and n_plantas == 7, "en los mapas de Tajo arriba hay siete plantas escondidas donde antes había ungüentos y caldos (%d)" % n_plantas)
	var eus := {}
	for o in Datos.mapa("salto_gitano")["objetos"]:
		if str(o.get("id", "")) == "eusebio_reto":
			eus = o
	ok(str(eus.get("premio", "")) == "red_fina:1", "Eusebio, al perder su pelea amistosa, da además una red fina")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
