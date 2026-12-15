extends Node
## Prueba de los CAMBIOS DE ALIMAÑAS (15-12, solo beta; D-POKEHISPANIA-TAJO-ARRIBA-TEXTOS, pieza 5): cuatro casas con
## alguien que cambia («si me traes X, te doy Y»); sin la que pide no propone nada; con ella pregunta, y la que da
## llega con mote, con el nivel de la entregada y «criada» (aprende la mitad más deprisa); una sola vez.
## Uso: godot --headless --path . -- --prueba=res://pruebas/cambios.gd --guardado=<copia de la partida de humo>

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


const Cambios = preload("res://codigo/cambios.gd")
const CASAS := [["riberos_tajo", "mujer_lucio", "zancanegra", "barbillo", "Perrunilla"], ["casa_lucia", "lucia_cambio", "gazapin", "galapozo", "Don Pacho"], ["casa_cesareo", "cesareo_cambio", "rabonegro", "perdigon", "Calcetín"], ["ermita_castillo", "ermitano_cambio", "anillona", "granduque", "Silencio"]]

func cosa_de(mapa: String, id: String) -> Dictionary:
	for o in Datos.mapa(mapa)["objetos"]:
		if str(o.get("id", "")) == id:
			return o
	return {}

func tiene(especie: String) -> int:
	var n := 0
	for sitio in ["equipo", "caja"]:
		for ind in Partida.datos[sitio]:
			if str(ind["especie"]) == especie:
				n += 1
	return n

## Como hablarle. elige_k: qué opción se elige si pregunta (-1 = la última, «Ahora no»). Devuelve [preguntó, opciones].
func visita(o: Dictionary, elige_k: int) -> Array:
	var fin := [false]
	var r := [false, []]
	var f := func():
		await M._guion(o)
		await Cambios.al_hablar(M, o)
		fin[0] = true
	f.call()
	for i in 500:
		await cuadros(2)
		_apuntar()
		if fin[0]:
			break
		if con_opciones():
			r[0] = true
			r[1] = arriba().opciones.duplicate()
			await elige(elige_k if elige_k >= 0 else arriba().opciones.size() - 1)
		elif not P.pila.is_empty():
			P.pulsar("aceptar")
	await cuadros(2)
	return r

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	for c in CASAS:
		Partida.datos["banderas"].erase("cambio_" + str(c[1]))
		for sitio in ["equipo", "caja"]:
			for i in range(Partida.datos[sitio].size() - 1, -1, -1):
				if str(Partida.datos[sitio][i]["especie"]) in [c[2], c[3]] and (sitio == "caja" or Partida.datos["equipo"].size() > 1):
					Partida.datos[sitio].remove_at(i)

	# ---------------- 1. Las cuatro casas
	var mal: Array = []
	for c in CASAS:
		var o := cosa_de(c[0], c[1])
		var d := cosa_de(c[0], str(c[1]) + "_hecho")
		if o.is_empty() or str(o.get("cambia_pide", "")) != c[2] or str(o.get("cambia_da", "")) != c[3] or str(o.get("cambia_mote", "")) != c[4] or d.is_empty() or str(d.get("si_bandera", "")) != "cambio_" + str(c[1]) or not Datos.alimanas.has(c[2]) or not Datos.alimanas.has(c[3]):
			mal.append(c[1])
	ok(mal.is_empty(), "hay cuatro personas que cambian: en los Riberos, en Garrovillas, en Villarreal y en la ermita del castillo %s" % str(mal))

	# ---------------- 2. Sin la que pide, solo dice lo suyo
	var lucia := cosa_de("casa_lucia", "lucia_cambio")
	await en("casa_lucia", 6, 5, "arriba")
	var marca := vistos.size()
	var r: Array = await visita(lucia, -1)
	ok(not r[0] and dicho("Si me traes un Gazapín, te lo cambio.", marca) and Cambios.ofrece(lucia) and Cambios.candidatas(lucia).is_empty(), "sin Gazapín, Lucía dice lo que quiere y no pregunta nada")

	# ---------------- 3. Con ella pregunta; se puede decir que no
	var g: Dictionary = Alimana.crear("gazapin", 9)
	g["mote"] = "Orejas"
	Partida.datos["equipo"].append(g)
	var g2: Dictionary = Alimana.crear("gazapin", 5)
	Partida.datos["caja"].append(g2)
	var n_eq: int = Partida.datos["equipo"].size()
	marca = vistos.size()
	r = await visita(lucia, -1)
	ok(r[0] and (r[1] as Array).size() == 3 and str(r[1][0]) == "Dar a Orejas (nv. 9)" and str(r[1][1]).ends_with("en el arca)") and str(r[1][2]) == "Ahora no" and tiene("gazapin") == 2 and not Partida.bandera("cambio_lucia_cambio"), "con dos Gazapines pregunta cuál dar; «Ahora no» lo deja todo igual %s" % str(r[1]))

	# ---------------- 4. Hecho el cambio: mote, nivel, criada, cuaderno, una sola vez
	Partida.datos["cuaderno"].erase("galapozo")
	marca = vistos.size()
	r = await visita(lucia, 0)
	var nueva: Dictionary = Partida.datos["equipo"][n_eq - 1]
	ok(r[0] and str(nueva["especie"]) == "galapozo" and str(nueva["mote"]) == "Don Pacho" and int(nueva["nivel"]) == 9 and bool(nueva.get("criada", false)) and Partida.datos["equipo"].size() == n_eq and tiene("gazapin") == 1, "se entrega a Orejas y llega Don Pacho, un Galapozo de nivel 9, criado, en su mismo hueco del equipo")
	ok(dicho("Lucía: ¡Un conejino! ¡Qué orejas!", marca) and dicho("Entregas a Orejas y recibes a Don Pacho (Galapozo, nivel 9).", marca) and Partida.bandera("cambio_lucia_cambio") and str(Partida.datos["cuaderno"].get("galapozo", "")) == "capturada", "lo dice, queda la marca y el Galapozo cuenta como capturado en el Cuaderno")
	ok(int(nueva["vida"]) == Alimana.vida_max(nueva) and not (nueva["ataques"] as Array).is_empty(), "llega sana y con sus ataques")
	await en("casa_lucia", 6, 5, "arriba")
	var ahora = M.objeto_en(6, 3)
	ok(ahora != null and str(ahora.get("id", "")) == "lucia_cambio_hecho" and not Cambios.ofrece(lucia), "después Lucía dice otra cosa y no vuelve a cambiar, aunque quede otro Gazapín")

	# ---------------- 5. La criada aprende la mitad más deprisa
	var a: Dictionary = Alimana.crear("galapozo", 9)
	var b: Dictionary = Alimana.crear("galapozo", 9)
	b["criada"] = true
	Alimana.ganar_exp(a, 10)
	Alimana.ganar_exp(b, 10)
	ok(int(a["exp"]) == 10 and int(b["exp"]) == 15, "con 10 de experiencia, la criada se apunta 15 (%d y %d)" % [int(a["exp"]), int(b["exp"])])

	# ---------------- 6. Las otras tres, desde el arca
	var hechos := 0
	for c in CASAS:
		if str(c[1]) == "lucia_cambio":
			continue
		Partida.datos["caja"].append(Alimana.crear(str(c[2]), 12))
		r = await visita(cosa_de(c[0], c[1]), 0)
		var esta := false
		for ind in Partida.datos["caja"]:
			if str(ind["especie"]) == c[3] and str(ind["mote"]) == c[4] and int(ind["nivel"]) == 12:
				esta = true
		if r[0] and esta and Partida.bandera("cambio_" + str(c[1])) and tiene(str(c[2])) == 0:
			hechos += 1
	ok(hechos == 3, "los otros tres cambios se hacen igual, también con la alimaña en el arca (%d de 3)" % hechos)
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
