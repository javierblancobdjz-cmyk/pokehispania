extends Node
## Prueba de la DENSIDAD de los mapas (15-12, solo beta; D-POKEHISPANIA-DENSIDAD-Y-BICI): los cuatro primeros mapas de
## campo (llanos, dehesa, vegas y sierra) casi no tienen huecos de hierba vacía, todo lo que se pone es de jugar (hierba
## alta, piedras, vallas, muritos, arbustos), no encierra nada, y en los llanos hay un vaquero que te ve.
## Uso: godot --headless --path . -- --prueba=res://pruebas/densidad.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


## Casillas de hierba corta cuyo cuadro de 3x3 es todo hierba corta, sin nada encima.
func huecos(id: String) -> int:
	var m: Dictionary = Datos.mapa(id)
	var filas: Array = m["filas"]
	var cosas := {}
	for o in m["objetos"]:
		cosas[Vector2i(int(o["x"]), int(o["y"]))] = true
	var n := 0
	for y in range(1, filas.size() - 1):
		for x in range(1, str(filas[y]).length() - 1):
			var solo := true
			for dy in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if str(filas[y + dy])[x + dx] != "." or cosas.has(Vector2i(x + dx, y + dy)):
						solo = false
			if solo:
				n += 1
	return n

## A dónde se llega andando desde las salidas del mapa cargado (los muritos y bancales cuentan como pared).
func alcance() -> Dictionary:
	var visto := {}
	var cola: Array = []
	for s in M.mapa["salidas"]:
		var p := Vector2i(int(s["x"]), int(s["y"]))
		if M.transitable(p.x, p.y) and not visto.has(p):
			visto[p] = true
			cola.append(p)
	while not cola.is_empty():
		var p: Vector2i = cola.pop_back()
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if not visto.has(q) and M.transitable(q.x, q.y):
				visto[q] = true
				cola.append(q)
	return visto

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0

	# ---------------- 1. Casi sin huecos de hierba vacía
	var topes := {"llanos": 30, "dehesa_norte": 16, "vegas": 3, "sierra_san_pedro": 12}
	for id in topes:
		var h := huecos(id)
		ok(h <= int(topes[id]), "%s: %d casillas de hierba con todo hierba alrededor (tope %d)" % [id, h, int(topes[id])])
	ok(huecos("llanos") * 3 < 89, "los llanos tenían 89 y ahora menos de la tercera parte")

	# ---------------- 2. Nada queda encerrado: a cada persona, cartel u objeto se le llega; y todas las salidas se unen
	var fotos := {"llanos": [Vector2i(8, 13), Vector2i(21, 16)], "dehesa_norte": [Vector2i(12, 20)], "vegas": [Vector2i(12, 7)], "sierra_san_pedro": [Vector2i(27, 16)]}
	for id in topes:
		await en(id, int(Datos.mapa(id)["salidas"][0]["x"]), int(Datos.mapa(id)["salidas"][0]["y"]), "abajo")
		var llega := alcance()
		var sin: Array = []
		for o in M.mapa["objetos"]:
			if not str(o.get("tipo", "")) in ["npc", "cartel", "objeto", "recoger"]:
				continue
			var p := Vector2i(int(o["x"]), int(o["y"]))
			var alguno := false
			for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if llega.has(p + v):
					alguno = true
			if not alguno and not llega.has(p):
				sin.append(str(o.get("id", p)))
		var hierba_sin: Array = []
		for y in M.alto:
			for x in M.ancho:
				if bool(M.casilla(x, y).get("encuentro", false)) and M.transitable(x, y) and not llega.has(Vector2i(x, y)):
					hierba_sin.append(Vector2i(x, y))
		# En la sierra hay 11 cosas detrás de pasos que abre la historia (el furtivo del paso, la jara alta): ya era así con 10;
		# la 11.ª es la percha de «La anilla viajera» (23,6; 15-12), un recado de después de Herminia.
		# La 12.ª (15-12) es la Profesora Encina junto al claro de la orquídea (misión suelta «La orquídea»), detrás del furtivo.
		ok(sin.size() <= (12 if id == "sierra_san_pedro" else 0), "%s: se llega a todo lo que se llegaba (sin paso: %s)" % [id, str(sin)])
		ok(hierba_sin.size() <= (47 if id == "sierra_san_pedro" else (40 if id == "dehesa_norte" else 0)), "%s: la hierba alta no queda encerrada (%d casillas solo saltando)" % [id, hierba_sin.size()])
		for q in fotos[id]:
			if M.transitable(q.x, q.y):
				await en(id, q.x, q.y, "abajo")
				await cuadros(3)
				await foto("%s_%d_%d" % [id, q.x, q.y])

	# ---------------- 3. Lo nuevo es de jugar: hierba alta con su zona, piedras, vallas, muritos y un bancal
	var ll: Dictionary = Datos.mapa("llanos")
	var letras := {}
	for f in ll["filas"]:
		for c in str(f):
			letras[c] = int(letras.get(c, 0)) + 1
	ok(int(letras.get("Z", 0)) >= 8 and int(letras.get("9", 0)) >= 5 and int(letras.get("Ċ", 0)) >= 5 and int(letras.get("U", 0)) >= 8 and int(letras.get("j", 0)) > 80, "los llanos tienen bolos de granito, cerca de piedra, valla, un bancal que solo se baja y más hierba alta")
	var adornos := 0
	for a in Datos.casillas["."]["adornos"]:
		adornos += int(a["de_cada_100"])
	ok(adornos <= 12, "menos florituras: en la hierba corta sale un adorno suelto en %d de cada 100 casillas (antes 26)" % adornos)

	# ---------------- 4. El vaquero de los llanos te ve en su hierba alta, y se le esquiva
	await en("llanos", 19, 16, "abajo")
	var o = M.objeto_en(22, 15)
	ok(o != null and str(o.get("id", "")) == "vaquero_llanos" and int(o.get("vista", 0)) == 3 and str(o.get("mira", "")) == "arriba" and str(o.get("guion", "")) == "combate", "el vaquero de los llanos está en su sitio y mira hacia la hierba alta de encima")
	var en_hierba := 0
	for k in [1, 2, 3]:
		if M.transitable(22, 15 - k):
			en_hierba += 1
	ok(en_hierba == 3 and bool(M.casilla(22, 13).get("encuentro", false)) and bool(M.casilla(22, 12).get("encuentro", false)), "delante tiene tres casillas que se pisan, dos de hierba alta")
	await en("llanos", 22, 12, "abajo")
	var visto = M.quien_me_ve()
	ok(visto != null and str(visto.get("id", "")) == "vaquero_llanos", "si cruzas por delante, te ve")
	await en("llanos", 24, 13, "abajo")
	ok(M.quien_me_ve() == null and M.transitable(24, 14) and M.transitable(24, 15), "y se le rodea por fuera de su vista")
	await en("llanos", 19, 17, "derecha")
	var libres := 0
	for k in 9:
		if M.transitable(19 + k, 17) and M.transitable(19 + k, 19) and M.transitable(27, 11 + k) and not bool(M.casilla(19 + k, 17).get("encuentro", false)):
			libres += 1
	ok(libres == 9, "queda un campo abierto para andar seguido (abajo a la derecha de los Llanos)")
	Datos._noche_forzada = -1
	M.sin_encuentros = 0
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
