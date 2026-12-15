extends Node
## Prueba de la REPUTACIÓN ambiental (15-12, solo beta; D-POKEHISPANIA-REPUTACION).
## Uso: godot --headless --path . -- --prueba=res://pruebas/reputacion.gd --guardado=<copia de la partida de humo>
const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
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
	return (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima()

func _apuntar() -> void:
	var t = arriba()
	if (t is Dialogo or t is MenuPausa) and not t.paginas.is_empty():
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


const Rep = preload("res://codigo/reputacion.gd")
const Herbario = preload("res://codigo/herbario.gd")
const Estudio = preload("res://codigo/estudio.gd")

func _junto(x: int, y: int) -> Array:
	for par in [["arriba", Vector2i(0, 1)], ["abajo", Vector2i(0, -1)], ["izquierda", Vector2i(1, 0)], ["derecha", Vector2i(-1, 0)]]:
		var p: Vector2i = Vector2i(x, y) + par[1]
		if M.transitable(p.x, p.y) and M.objeto_en(p.x, p.y) == null:
			return [p.x, p.y, par[0]]
	return []

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	M.sin_encuentros = 99999
	Datos._noche_forzada = 0
	Partida.poner_bandera("cuaderno")
	var B: Dictionary = Partida.datos["banderas"]
	for k in B.keys():
		if str(k).begins_with("planta_") or str(k) == "reputacion_presentada":
			B.erase(k)
	Partida.datos.erase("reputacion")
	Partida.datos.erase("reputacion_dia")
	Rep._avisos.clear()
	Rep._presentar = false

	# ---------------- 1. Empieza en 40, de 0 a 100, con su hojita de cinco tonos
	var ini: int = Rep.valor()
	Rep.reputacion(-200, "prueba")
	var cero: int = Rep.valor()
	var t0: int = Rep.tono()
	Rep.reputacion(500, "prueba")
	var cien: int = Rep.valor()
	var t4: int = Rep.tono()
	Partida.datos["reputacion"] = 40
	ok(ini == 40 and cero == 0 and cien == 100 and t0 == 0 and t4 == 4 and Rep.tono() == 2 and Rep.TONOS.size() == 5, "una partida de antes empieza con 40; no baja de 0 ni pasa de 100; la hojita tiene cinco tonos")
	Rep._avisos.clear()
	Rep._presentar = false
	B.erase("reputacion_presentada")

	# ---------------- 2. Lo que la mueve: planta nueva +2, foto +5, arrancar −20, estudiada +2
	Herbario.apuntar("encina")
	var tras_planta: int = Rep.valor()
	Herbario.apuntar("encina")
	var aviso: String = str(Rep._avisos.back()[0])
	Partida.datos["estudio_avisos"] = ["gazapin"]
	Estudio.avisar(P)
	await pasar_textos()
	await cerrar_todo()
	ok(tras_planta == 42 and Rep.valor() == 44 and aviso == "+2 · Planta nueva apuntada", "apuntar una planta nueva da +2 (una vez) y una especie estudiada, +2; el aviso dice «+2 · Planta nueva apuntada»")
	await en("sierra_san_pedro", 28, 2, "derecha")
	M.dir = "derecha"
	await cuadros(1)
	var marca := vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	var ops: Array = arriba().opciones.duplicate() if con_opciones() else []
	await elige(ops.find("Arrancarla"))
	await pasar_textos()
	await cerrar_todo()
	ok(Rep.valor() == 44 + 2 - 20 and dicho("En tu Cuaderno hay una nota de la Profesora Encina", marca) and Partida.bandera("reputacion_presentada"), "querer arrancar la orquídea quita 20 (y apuntarla da 2); la primera vez que cambia, la Profesora Encina la presenta (%d)" % Rep.valor())
	await cuadros(3)
	await foto("1_aviso_reputacion")

	# ---------------- 3. Las tres tareas: una al día como mucho, +5
	Partida.datos["reputacion"] = 40
	Rep._avisos.clear()
	await en("llanos", 11, 4, "arriba")
	var caja = M.objeto_en(11, 3)
	var s: Array = _junto(11, 3)
	await en("llanos", s[0], s[1], s[2])
	M.dir = s[2]
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	await elige(0)
	await pasar_textos()
	await cerrar_todo()
	var una: int = Rep.valor()
	var s2: Array = _junto(26, 3)
	await en("llanos", s2[0], s2[1], s2[2])
	marca = await habla(s2[2])
	var misma: bool = Rep.valor() == 45 and dicho("Hoy ya has hecho tu parte por el campo", marca) and not con_opciones()
	Partida.datos["reputacion_dia"] = "2026-01-01"
	M.dir = s2[2]
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	await elige(0)
	await pasar_textos()
	await cerrar_todo()
	ok(caja != null and una == 45 and misma and Rep.valor() == 50, "arreglar la caja nido de Ulpiano da +5; el mismo día el puesto de aves ya no cuenta; otro día, +5 (%d)" % Rep.valor())
	await en("badajoz", 11, 76, "izquierda")
	var bas = M.objeto_en(10, 76)
	Partida.datos["reputacion_dia"] = "2026-01-02"
	M.dir = "izquierda"
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	await elige(0)
	await pasar_textos()
	await cerrar_todo()
	await cuadros(2)
	await foto("2_basura_orilla")
	ok(bas != null and str(bas.get("tarea", "")) == "basura" and Rep.valor() == 55, "recoger la basura de la orilla del Guadiana da +5 (%d)" % Rep.valor())

	# ---------------- 4. Para qué sirve: pista con 60, descuento con 80; nunca bloquea
	var guarda := {"id": "guarda_x", "pista_campo": "Guarda: A ti sí te lo digo."}
	marca = vistos.size()
	Rep.pista(M, guarda)
	await cuadros(3)
	await cerrar_todo()
	var sin_pista: bool = not dicho("A ti sí te lo digo", marca)
	Partida.datos["reputacion"] = 60
	Rep.pista(M, guarda)
	await pasar_textos()
	await cerrar_todo()
	var en_mapa := false
	for o in Datos.mapa("salto_gitano").get("objetos", []):
		if str(o.get("id", "")) == "guarda_salto" and str(o.get("pista_campo", "")) != "":
			en_mapa = true
	ok(sin_pista and dicho("A ti sí te lo digo", marca) and en_mapa, "con menos de 60 no hay pista; con 60, quien la lleva la dice (el guarda del Salto del Gitano tiene la suya)")
	Partida.datos["reputacion"] = 79
	var caro: int = Rep.precio(100)
	Partida.datos["reputacion"] = 80
	ok(caro == 100 and Rep.precio(100) == 90 and Rep.precio(15) == 14, "con 80 o más las tiendas descuentan un 10 %% (100 → 90); con 79, no")

	# ---------------- 5. El Menú: la hojita con su número y las perras
	Partida.datos["reputacion"] = 62
	Rep._avisos.clear()
	var cab: Dictionary = P.cabecera_menu()
	await en("llanos", 12, 4, "abajo")
	P.pulsar("menu")
	await cuadros(4)
	await foto("3_menu_hojita")
	ok(int(cab.get("hoja_campo", -1)) == 62 and str(cab.get("dato", "")).contains("perras") and Rep.tono() == 3, "el Menú lleva la hojita con el número (62, cuarto tono) y las perras")
	await cerrar_todo()
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
