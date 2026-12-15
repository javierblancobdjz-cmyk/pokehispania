extends Node
## Prueba de la RIBERA de Badajoz (15-12, solo beta; D-POKEHISPANIA-MAPAS-MEJORES-RESTO): pretil en el Puente de Palmas y
## álamos entre el carrizal de las orillas del Guadiana. El trazado de la ciudad no cambia.
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_ribera.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


func mirar_en(x: int, y: int) -> String:
	var t: Array = M.texto_mirar(x, y)
	return "" if t.is_empty() else str(t[0])

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	await en("badajoz", 12, 9, "arriba")

	ok(M.ancho == 87 and M.alto == 126, "Badajoz no cambia de tamaño (%dx%d)" % [M.ancho, M.alto])
	var puente := true
	for y in range(3, 16):
		for x in range(10, 15):
			puente = puente and M.letra(x, y) == "ŕ" and not bool(M.casilla(x, y).get("solido", false)) and bool(M.casilla(x, y).get("pretil_lados", false)) and bool(M.casilla(x, y).get("puente", false))
	ok(puente and not M.transitable(9, 8) and not M.transitable(15, 8), "el Puente de Palmas se cruza igual que antes (cinco de ancho) y ahora lleva pretil a los dos lados")
	var otro := true
	for y in range(2, 15):
		for x in range(71, 74):
			otro = otro and M.letra(x, y) == "á" and not bool(M.casilla(x, y).get("solido", false)) and bool(M.casilla(x, y).get("pretil_lados", false))
	ok(otro, "el otro puente también lleva pretil")
	var alamos := 0
	var solidos := true
	var en_orilla := true
	for y in M.alto:
		for x in M.ancho:
			if M.letra(x, y) == "ǻ":
				alamos += 1
				solidos = solidos and not M.transitable(x, y)
				var agua := false
				for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					agua = agua or bool(M.casilla(x + v.x, y + v.y).get("agua", false)) or M.letra(x + v.x, y + v.y) in ["~", "ň"]
				en_orilla = en_orilla and agua
	ok(alamos == 51 and solidos and en_orilla, "51 álamos, todos pegados al agua del Guadiana y ninguno se atraviesa (%d)" % alamos)
	ok(M.letra(25, 15) == "ǻ" and mirar_en(25, 15).begins_with("Un álamo") and M.letra(24, 15) == "&", "en la orilla de la Alcazaba los álamos salen entre el carrizal, y al mirarlos se cuenta lo suyo")
	ok(Arte.textura("casillas/alamo") != null, "el álamo tiene su dibujo")

	for f in [["badajoz_ribera_1_puente_palmas", 12, 9, "arriba"], ["badajoz_ribera_2_orilla", 28, 16, "arriba"], ["badajoz_ribera_3_cabecera", 12, 2, "abajo"]]:
		await en("badajoz", f[1], f[2], f[3])
		await foto(f[0])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
