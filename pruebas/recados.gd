extends Node
## Prueba de la BARCA del tío Lucio y de los RECADOS de Tajo arriba (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS,
## pieza 8): tres embarcaderos, cinco misiones secundarias nuevas y las cosas que se miran o recogen por los mapas.
## Uso: godot --headless --path . -- --prueba=res://pruebas/recados.gd --guardado=<copia de la partida de humo>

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


const Barca = preload("res://codigo/barca.gd")
const NUEVAS := ["el_censo_de_nidos", "los_enjambres_de_la_maruja", "los_tres_puentes_romanos", "la_anilla_viajera", "los_tres_hermanos_del_agua"]
# [mapa, x, y, clase, se queda a la vista]
const COSAS := [
	["riberos_tajo", 10, 14, "nido_censo", true], ["garrovillas", 9, 7, "nido_censo", true], ["villarreal", 25, 4, "nido_censo", true],
	["salto_gitano", 10, 2, "nido_censo", true], ["salto_gitano", 19, 4, "nido_censo", true], ["salto_gitano", 15, 15, "nido_censo", true],
	["riberos_tajo", 30, 18, "enjambre", false], ["garrovillas", 2, 13, "enjambre", false], ["villarreal", 3, 11, "enjambre", false], ["salto_gitano", 12, 16, "enjambre", false],
	["merida", 16, 18, "sello_puente", true], ["garrovillas", 23, 6, "sello_puente", true], ["alcantara", 10, 7, "sello_puente", true],
	["llanos", 18, 11, "avistamiento", true], ["sierra_san_pedro", 23, 6, "avistamiento", true], ["villarreal", 15, 3, "avistamiento", true]]

func mision(id: String) -> Dictionary:
	for m in Misiones.todas():
		if str(m["id"]) == id:
			return m
	return {}

## Hace algo que habla y pregunta; elige por orden las opciones que empiecen por lo que se le dice (si no, la última).
func hacer(f: Callable, pasos: Array = []) -> Array:
	var fin := [false]
	var vistas: Array = []
	var g := func():
		await f.call()
		fin[0] = true
	g.call()
	for i in 700:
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

func persona(id: String):
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return null

func habla_mision(mapa: String, id: String) -> bool:
	M.cargar_mapa(mapa, 1, 1, "abajo")
	await cuadros(3)
	var o = persona(id)
	if o == null:
		return false
	await hacer(func(): await Misiones.al_hablar(P, o))
	return true

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	# Todo lo de antes, hecho; lo nuevo, sin empezar.
	for m in Misiones.todas():
		if NUEVAS.has(str(m["id"])):
			Partida.datos["misiones"].erase(str(m["id"]))
		else:
			Partida.datos["misiones"][str(m["id"])] = "hecha"
	var quitar: Array = []
	for b in Partida.datos["banderas"]:
		var s := str(b)
		if s.begins_with("cuenta_nido") or s.begins_with("cuenta_enjambre") or s.begins_with("cuenta_sello") or s.begins_with("cuenta_avist") or s == "hecha_correo_herminia" or s == "hermanos_juntos":
			quitar.append(b)
		for c in COSAS:
			if s == "cogido_%s_%d_%d" % [c[0], c[1], c[2]]:
				quitar.append(b)
	for b in quitar:
		Partida.datos["banderas"].erase(b)
	for b in ["vencido_barquero_lucio", "hecha_barquero_lucio", "vencido_herminia_buitrera", "canelo_encontrado", "hecha_ulpiano", "anilla_leida", "vencido_ulpiano_reto", "riada_palmas"]:
		Partida.poner_bandera(b)
	Partida.datos["objetos"]["miel"] = 0

	# ---------------- 1. Las fichas
	var mal: Array = []
	for id in NUEVAS:
		var m: Dictionary = mision(id)
		if m.is_empty() or not bool(m.get("secundaria", false)):
			mal.append(id)
	ok(mal.is_empty(), "hay cinco recados nuevos y los cinco son misiones secundarias %s" % str(mal))
	var cuentas := {}
	for c in COSAS:
		cuentas[c[3]] = int(cuentas.get(c[3], 0)) + 1
	ok(int(cuentas["nido_censo"]) == int(mision("el_censo_de_nidos")["cuantas"]) and int(cuentas["enjambre"]) == int(mision("los_enjambres_de_la_maruja")["cuantas"]) and int(cuentas["sello_puente"]) == int(mision("los_tres_puentes_romanos")["cuantas"]) and int(cuentas["avistamiento"]) == int(mision("la_anilla_viajera")["cuantas"]), "en los mapas hay justo las cosas que pide cada recado %s" % str(cuentas))

	# ---------------- 2. La barca: cerrada hasta cumplir el correo de Herminia
	var emb: Dictionary = Barca.datos().get("embarcaderos", {})
	ok(emb.size() == 3 and not Barca.abierta(), "la barca tiene tres embarcaderos y no se abre hasta cumplir «El correo de Herminia»")
	M.cargar_mapa("garrovillas", 19, 7, "arriba")
	await cuadros(3)
	ok(M.objeto_en(19, 6) == null, "antes, en Garrovillas no hay barca amarrada")
	var lucio = null
	M.cargar_mapa("riberos_tajo", 4, 19, "abajo")
	await cuadros(3)
	lucio = persona("barquero_lucio")
	var v: Array = await hacer(func(): await Barca.al_hablar(M, lucio))
	ok(lucio != null and v.is_empty(), "y el tío Lucio no ofrece el viaje")
	Partida.poner_bandera("hecha_correo_herminia")
	var pisables := true
	for id in emb:
		M.cargar_mapa(str(emb[id]["mapa"]), int(emb[id]["x"]), int(emb[id]["y"]), "abajo")
		await cuadros(2)
		if not M.transitable(int(emb[id]["x"]), int(emb[id]["y"])) or M.objeto_en(int(emb[id]["x"]), int(emb[id]["y"])) != null:
			pisables = false
	ok(pisables, "en los tres embarcaderos se baja a una casilla libre")
	M.cargar_mapa("garrovillas", 19, 7, "arriba")
	await cuadros(3)
	var barca = M.objeto_en(19, 6)
	ok(barca != null and str(barca.get("barca", "")) == "garrovillas", "con el correo cumplido aparece la barca amarrada en Garrovillas")
	var marca := vistos.size()
	v = await hacer(func(): await Barca.al_hablar(M, barca), ["Alcántara"])
	ok(v.size() == 1 and v[0].size() == 3 and str(v[0][2]) == "Me quedo aquí" and aqui("riberos_tajo", 4, 19) and dicho("Subes a la barca.", marca) and dicho("Bajas en Alcántara (los Riberos).", marca), "pregunta adónde, y a Alcántara se baja junto al tío Lucio (%s) %s" % [donde(), str(v)])
	lucio = persona("barquero_lucio")
	v = await hacer(func(): await Barca.al_hablar(M, lucio), ["Villarreal"])
	ok(aqui("salto_gitano", 13, 8) and M.objeto_en(13, 9) != null, "desde el tío Lucio se va al Salto del Gitano, junto a la otra barca (%s)" % donde())
	v = await hacer(func(): await Barca.al_hablar(M, M.objeto_en(13, 9)))
	ok(aqui("salto_gitano", 13, 8) and v.size() == 1, "y con «Me quedo aquí» no se va a ningún sitio")

	# ---------------- 3. Las cosas de los mapas: se miran o se recogen, y cuentan
	var bien := true
	var detalle: Array = []
	for c in COSAS:
		M.cargar_mapa(str(c[0]), 1, 1, "abajo")
		await cuadros(2)
		var o = M.objeto_en(int(c[1]), int(c[2]))
		var antes: int = M.cuenta(str(c[3]))
		if o == null or str(o.get("tipo", "")) != "recoger":
			bien = false
			detalle.append("%s %d,%d no está" % [c[0], c[1], c[2]])
			continue
		await hacer(func(): await M._guion(o))
		var luego = M.objeto_en(int(c[1]), int(c[2]))
		var queda: bool = luego != null and str(luego.get("tipo", "")) == "cosa"
		if M.cuenta(str(c[3])) != antes + 1 or queda != bool(c[4]) or (luego == null) == bool(c[4]):
			bien = false
			detalle.append("%s %d,%d cuenta %d->%d queda %s" % [c[0], c[1], c[2], antes, M.cuenta(str(c[3])), str(queda)])
	ok(bien, "las 16 cosas cuentan una vez cada una; los nidos, sellos y perchas se quedan a la vista y los enjambres se recogen %s" % str(detalle))
	ok(dicho("un nido de cigüeña negra") and dicho("Lo metes despacio en el corcho de la Maruja.") and dicho("emperador Trajano") and dicho("anilla amarilla"), "cada una dice lo suyo")

	# ---------------- 4. Los recados: quien los da, los empieza y los paga
	var perras0: int = Partida.cuantos("perras")
	var fina0: int = Partida.cuantos("red_fina")
	marca = vistos.size()
	await habla_mision("salto_gitano", "ulpiano_reto")
	ok(Misiones.estado("el_censo_de_nidos") != "" and dicho("el censo de nidos", marca), "Ulpiano, vencido en su pelea amistosa, encarga el censo (%s)" % Misiones.estado("el_censo_de_nidos"))
	await habla_mision("salto_gitano", "ulpiano_reto")
	ok(Misiones.estado("el_censo_de_nidos") == "hecha" and Partida.cuantos("red_fina") == fina0 + 2 and Partida.cuantos("perras") == perras0 + 100 and dicho("todas caben en el mismo río", marca), "con los seis nidos apuntados paga 2 redes finas y 100 perras")
	marca = vistos.size()
	await habla_mision("jaraltajo_1", "maruja")
	await habla_mision("jaraltajo_1", "maruja")
	ok(Misiones.estado("los_enjambres_de_la_maruja") == "hecha" and Partida.cuantos("miel") == 3 and dicho("se me han ido cuatro enjambres", marca) and dicho("la reina vieja se va con la mitad", marca), "la Maruja encarga los enjambres y da 3 tarros de miel")
	marca = vistos.size()
	perras0 = Partida.cuantos("perras")
	await habla_mision("riberos_tajo", "barquero_lucio")
	await habla_mision("riberos_tajo", "barquero_lucio")
	ok(Misiones.estado("los_tres_puentes_romanos") == "hecha" and Partida.cuantos("perras") == perras0 + 150 and dicho("El que pisa los tres ya sabe por dónde iban los romanos.", marca), "el tío Lucio encarga los tres puentes y paga 150 perras y una red fina")
	Partida.datos["misiones"]["la_anilla_viajera"] = "activa"
	marca = vistos.size()
	await habla_mision("salto_gitano", "ulpiano_reto")
	ok(Misiones.estado("la_anilla_viajera") == "hecha" and dicho("Por eso anillamos", marca), "la anilla viajera se cumple con las tres perchas vistas")
	marca = vistos.size()
	perras0 = Partida.cuantos("perras")
	await habla_mision("salto_gitano", "herminia_buitrera")
	ok(Misiones.estado("los_tres_hermanos_del_agua") == "activa" and dicho("los tres de agua", marca), "Herminia manda recado a su hermano Remigio (%s)" % Misiones.estado("los_tres_hermanos_del_agua"))
	var esta: bool = await habla_mision("badajoz", "remigio")
	ok(esta and Misiones.estado("los_tres_hermanos_del_agua") == "vuelta" and dicho("Dile que voy.", marca), "Remigio, en Badajoz, contesta que sube (%s)" % Misiones.estado("los_tres_hermanos_del_agua"))
	await habla_mision("salto_gitano", "herminia_buitrera")
	ok(Misiones.estado("los_tres_hermanos_del_agua") == "hecha" and Partida.cuantos("perras") == perras0 + 200 and Partida.cuantos("miel") == 4 and Partida.bandera("hermanos_juntos"), "y Herminia paga 200 perras y un tarro de miel")
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
