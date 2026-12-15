extends Node
## Prueba de las diez MISIONES SUELTAS de naturalista (15-12, solo beta; D-POKEHISPANIA-MISIONES-NATURALISTA).
## Uso: godot --headless --path . -- --prueba=res://pruebas/campo.gd --guardado=<copia de la partida de humo>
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


const Campo = preload("res://codigo/campo.gd")
const Rep = preload("res://codigo/reputacion.gd")

func _junto(x: int, y: int) -> Array:
	for par in [["arriba", Vector2i(0, 1)], ["abajo", Vector2i(0, -1)], ["izquierda", Vector2i(1, 0)], ["derecha", Vector2i(-1, 0)]]:
		var p: Vector2i = Vector2i(x, y) + par[1]
		if M.transitable(p.x, p.y) and M.objeto_en(p.x, p.y) == null:
			return [p.x, p.y, par[0]]
	return []

## Va junto a la cosa de (x, y), la mira y pulsa Aceptar. Devuelve la marca de lo dicho.
func _toca(mapa: String, x: int, y: int) -> int:
	if M.mapa_id != mapa:
		M.cargar_mapa(mapa, x, y, "abajo")
		await cuadros(2)
	var s: Array = _junto(x, y)
	await en(mapa, s[0], s[1], s[2])
	M.dir = s[2]
	await cuadros(1)
	var marca := vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	return marca

## Habla con quien da la misión sin pasar por su historia (hay personajes con otras misiones delante).
func _dice(o: Dictionary) -> int:
	var marca := vistos.size()
	Campo.al_hablar(M, o)
	await pasar_textos()
	return marca

func _fin() -> void:
	await pasar_textos()
	await cerrar_todo()

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	Datos._noche_forzada = 0
	var B: Dictionary = Partida.datos["banderas"]
	for k in B.keys():
		if str(k).begins_with("campo_") or str(k).begins_with("planta_orquidea") or str(k) in ["camara", "parcela_bellotas", "dra_en_caceres", "pista_viejo_risco"]:
			B.erase(k)
	for k in ["cuaderno", "riada_palmas", "vencido_guarda_salto", "vencido_cabecilla_furtivos", "vencido_capataza", "descorche", "reputacion_presentada"]:
		Partida.poner_bandera(k)
	Partida.datos["reputacion"] = 40
	Partida.datos["corriendo"] = false
	Rep._avisos.clear()
	Rep._presentar = false
	var marca := 0
	var r0 := 0
	ok(Campo.misiones().size() == 10, "hay diez misiones sueltas de naturalista (%d)" % Campo.misiones().size())

	# ---------------- 1. Los de Florida
	var aviso: bool = Misiones.marca({"id": "vicente_orilla"}) == "!"
	marca = await _toca("badajoz", 12, 44)
	await _fin()
	var dada: bool = Campo.es("florida", "dada") and dicho("Ya no suelto ninguno", marca)
	for c in [[9, 42], [9, 48], [10, 46]]:
		await _toca("badajoz", c[0], c[1])
		await _fin()
	var lista: bool = Campo.es("florida", "lista")
	Partida.datos["vistas"].erase("orejarroja") if Partida.datos.has("vistas") and Partida.datos["vistas"] is Dictionary else null
	marca = await _toca("badajoz", 12, 44)
	await _fin()
	ok(aviso and dada and lista and Campo.es("florida", "hecha") and Rep.valor() == 50 and dicho("aviso al centro de recuperación", marca) and M.objeto_en(9, 48) == null, "1 · Los de Florida: Vicente la da, se miran los tres galápagos, él avisa al centro; +10 (%d)" % Rep.valor())
	await foto("1_florida")

	# ---------------- 2. La señal de alarma: cogerlo no castiga; avisar da +10
	# Hablando de verdad con el guarda (ya vencido): primero dice lo suyo y, en la misma charla, da la misión.
	marca = await _toca("salto_gitano", 20, 16)
	await _fin()
	ok(dicho("Así somos los de verdad", marca) and dicho("Hoy no se ven buitres donde siempre", marca) and Campo.es("alarma", "dada"), "quien ya tenía su oficio dice primero lo suyo y después da la misión, en la misma charla")
	marca = await _toca("salto_gitano", 21, 8)
	await foto("2_cebo")
	await elige(1)
	await _fin()
	var sin_castigo: bool = dicho("Eso no se coge nunca", marca) and Rep.valor() == 50 and not Campo.es("alarma", "lista")
	await _toca("salto_gitano", 21, 8)
	await elige(0)
	await _fin()
	marca = await _dice({"id": "guarda_salto", "guion": "combate"})
	await _fin()
	ok(sin_castigo and Campo.es("alarma", "hecha") and Rep.valor() == 60 and dicho("Eso es un cebo, y no se toca", marca), "2 · La señal de alarma: coger el cebo se explica y no quita nada; avisar al guarda da +10 (%d)" % Rep.valor())

	# ---------------- 3. El visitante de las pinzas rojas
	marca = await _dice({"id": "dra_blanco", "guion": "arca"})
	await _fin()
	await _toca("vegas", 5, 3)
	await elige(1)
	await _fin()
	var no_coge: bool = dicho("si lo llevas a otra charca", marca) and Campo.contadas(Campo.mision("pinzas")) == 0
	for x in [5, 14, 21]:
		await _toca("vegas", x, 3)
		await elige(0)
		await _fin()
	await foto("3_cangrejos")
	marca = await _dice({"id": "dra_blanco", "guion": "arca"})
	await _fin()
	ok(no_coge and Campo.es("pinzas", "hecha") and Rep.valor() == 70 and dicho("la mano buena es la que no coge nada", marca), "3 · Las pinzas rojas: no deja coger el cangrejo; contados los tres, +10 (%d)" % Rep.valor())

	# ---------------- 4. Una charca con vida: basura fuera, dos piedras, volver al rato
	await _toca("dehesa_norte", 10, 12)
	await _fin()
	for c in [[11, 11], [17, 13], [16, 14], [17, 11], [11, 14]]:
		await _toca("dehesa_norte", c[0], c[1])
		await _fin()
	var piedra = M.objeto_en(17, 11)
	marca = await _toca("dehesa_norte", 10, 12)
	await _fin()
	var espera: bool = dicho("Las charcas no se arreglan en un día", marca) and not Campo.es("charca", "hecha")
	Tiempo.pasar(160)
	marca = await _toca("dehesa_norte", 10, 12)
	await _fin()
	await cuadros(2)
	await foto("4_charca_con_vida")
	ok(piedra != null and str(piedra.get("sprite", "")) == "casillas/piedras" and espera and Campo.es("charca", "hecha") and Rep.valor() == 85 and M.objeto_en(10, 13) != null and dicho("Eso es una charca con vida", marca), "4 · Una charca con vida: basura fuera y dos piedras; hay que volver al rato; juncos nuevos y +15 (%d)" % Rep.valor())

	# ---------------- 5. El cervatillo solo
	Partida.datos["reputacion"] = 40
	await _toca("sierra_san_pedro", 8, 22)
	await _fin()
	marca = await _toca("sierra_san_pedro", 11, 22)
	await elige(1)
	await _fin()
	var parado: bool = dicho("Si lo tocas, la madre lo puede dejar", marca) and not Campo.es("cervatillo", "lista")
	await _toca("sierra_san_pedro", 11, 22)
	await elige(0)
	await _fin()
	marca = await _toca("sierra_san_pedro", 11, 22)
	await _fin()
	var de_dia: bool = dicho("volvieras al anochecer", marca) and not Campo.es("cervatillo", "hecha")
	Datos._noche_forzada = 1
	marca = await _toca("sierra_san_pedro", 11, 22)
	await _fin()
	Datos._noche_forzada = 0
	ok(parado and de_dia and Campo.es("cervatillo", "hecha") and Rep.valor() == 50 and dicho("la cierva ha vuelto", marca), "5 · El cervatillo: Remedios no deja cogerlo; de día sigue solo; al anochecer está la cierva, +10 (%d)" % Rep.valor())

	# ---------------- 6. Los murciélagos: corriendo se espantan y se vuelve a empezar
	await _dice({"id": "tomasa"})
	await _fin()
	await _toca("cueva_san_pedro", 3, 2)
	await _fin()
	await foto("6_grieta")
	var una: int = Campo.contadas(Campo.mision("murcielagos"))
	var calzado := ""
	for id in Datos.objetos:
		if not str(id).begins_with("_") and Datos.objetos[id].get("clase", "") == "calzado":
			calzado = str(id)
	Partida.sumar(calzado, 1)
	Partida.datos["corriendo"] = true
	marca = vistos.size()
	Campo.al_pisar(M)
	await _fin()
	var espanto: bool = una == 1 and Campo.contadas(Campo.mision("murcielagos")) == 0 and dicho("Has entrado corriendo", marca) and aqui("cueva_san_pedro", 2, 12) and not bool(Partida.datos["corriendo"])
	for c in [[3, 2], [9, 4], [15, 6], [18, 9]]:
		await _toca("cueva_san_pedro", c[0], c[1])
		await _fin()
	marca = await _dice({"id": "tomasa"})
	await _fin()
	ok(espanto and Campo.es("murcielagos", "hecha") and Rep.valor() == 60 and dicho("el camino es de puntillas", marca), "6 · Los murciélagos: entrar corriendo los espanta y se empieza otra vez desde la entrada; despacio, cuatro grietas y +10 (%d)" % Rep.valor())

	# ---------------- 7. Las grullas: solo en invierno; asomarse las espanta
	Campo._mes_forzado = 7
	var verano: bool = not Campo.marca("ulpiano") and not Campo.disponible(Campo.mision("grullas"))
	Campo._mes_forzado = 1
	await _dice({"id": "ulpiano"})
	await _fin()
	marca = await _toca("llanos", 27, 9)
	await elige(1)
	await _fin()
	var se_van: bool = dicho("el bando entero levanta el vuelo", marca) and not Campo.es("grullas", "lista")
	await _toca("llanos", 27, 9)
	await elige(0)
	await pasar_textos()
	await elige(0)
	await _fin()
	marca = await _dice({"id": "ulpiano"})
	await _fin()
	ok(verano and se_van and Campo.es("grullas", "hecha") and Rep.valor() == 65 and dicho("pareces un ornitólogo", marca), "7 · Las grullas: en julio no se ofrece; asomarse las espanta; contados los tres bandos, +5 (%d)" % Rep.valor())

	# ---------------- 8. La orquídea: arrancar −20 y las bellotas devuelven +10; la foto, +5
	Partida.datos["reputacion"] = 40
	await _toca("sierra_san_pedro", 24, 6)
	await _fin()
	marca = await _toca("sierra_san_pedro", 29, 2)
	var ops: Array = arriba().opciones.duplicate() if con_opciones() else []
	await elige(ops.find("Arrancarla"))
	await _fin()
	var tras_arrancar: int = Rep.valor()
	var tarea: bool = dicho("siembra cinco bellotas en la parcela del laboratorio", marca) and Partida.bandera("parcela_bellotas") and bool(Partida.datos["bellotas_deuda"])
	await _toca("jardin_encina", 3, 6)
	await _fin()
	var tras_bellotas: int = Rep.valor()
	await _toca("jardin_encina", 3, 6)
	await _fin()
	var una_vez: bool = Rep.valor() == tras_bellotas
	await _toca("sierra_san_pedro", 29, 2)
	ops = arriba().opciones.duplicate() if con_opciones() else []
	await elige(ops.find("Hacerle una foto"))
	await _fin()
	marca = await _toca("sierra_san_pedro", 24, 6)
	await _fin()
	ok(ops.has("Hacerle una foto") and tras_arrancar == 40 + 2 - 20 and tarea and tras_bellotas == tras_arrancar + 10 and una_vez and Rep.valor() == tras_bellotas + 5 and Campo.es("orquidea", "hecha") and dicho("Al herbario. Ahí no se marchita", marca), "8 · La orquídea: arrancarla quita 20 y manda a sembrar bellotas (+10, una vez); la foto se puede hacer sin cámara propia, +5 (%d)" % Rep.valor())

	# ---------------- 9 y 10. Las cámaras esperan a que hagas otra cosa; los polinizadores
	Partida.datos["reputacion"] = 40
	await _dice({"id": "dra_blanco_sierra"})
	await _fin()
	for c in [[30, 22], [30, 24], [34, 24]]:
		await _toca("sierra_san_pedro", c[0], c[1])
		await _fin()
	var puesta = M.objeto_en(30, 22)
	await foto("9_camaras")
	marca = await _dice({"id": "dra_blanco_sierra"})
	await _fin()
	await _dice({"id": "dra_blanco_sierra"})
	await _fin()
	var espera_c: bool = dicho("te vas a hacer otra cosa", marca) and not Campo.es("camaras", "hecha") and puesta != null and str(puesta.get("sprite", "")) == "casillas/camara_trampa"
	marca = await _dice({"id": "capataza", "guion": "combate"})
	await elige(1)  # el cerezo no es de la mariposa
	await pasar_textos()
	var pista: bool = dicho("Piensa en quien hace la miel", marca) and con_opciones()
	await elige(0)
	await pasar_textos()
	await elige(1)
	await pasar_textos()
	await elige(2)
	await _fin()
	var poli: bool = Campo.es("polinizadores", "hecha") and Rep.valor() == 45 and dicho("La abeja trabaja más que mi cuadrilla", marca)
	ok(pista and poli, "10 · Los polinizadores: si fallas, la capataza da otra pista; cerezo-abeja, cantueso-mariposa, castaño-abejorro; +5 (%d)" % Rep.valor())
	marca = await _dice({"id": "dra_blanco_sierra"})
	await _fin()
	ok(espera_c and Campo.es("camaras", "hecha") and Rep.valor() == 55 and Partida.bandera("pista_viejo_risco") and dicho("Unas orejas con pinceles", marca), "9 · La cámara invisible: puestas las tres, hay que hacer otra misión antes; luego +10 y la pista del Viejo del Risco (%d)" % Rep.valor())

	# ---------------- El diario las cuenta
	var diario: String = " ".join(Misiones.diario())
	ok(diario.contains("De naturalista, cumplidas (10 de 10)") and not Campo.marca("vicente_orilla"), "el diario del Menú dice «De naturalista, cumplidas (10 de 10)» y nadie lleva ya aviso")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
