extends Node
## Prueba del ASPECTO NUEVO de Cáceres (15-12, solo beta; D-POKEHISPANIA-PUEBLOS-COMO-BADAJOZ con MAPAS-MEJORES-RESTO dentro): mismo
## trazado; casas de granito de dos plantas, portada del palacio, mercadillo y farola en la plaza, berrocal y textos de mirar.
## Uso: godot --headless --path . -- --prueba=res://pruebas/caceres_aspecto.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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
	await en("caceres", 12, 28, "arriba")
	# ---------------- 1. Mismo trazado
	ok(M.ancho == 24 and M.alto == 30, "Cáceres sigue midiendo 24x30: no se ha movido el trazado")
	var puertas := true
	for p in [[21, 5], [2, 11], [16, 14], [3, 17], [17, 25]]:
		puertas = puertas and M.transitable(p[0], p[1]) and "3đ".contains(M.letra(p[0], p[1]))
	ok(puertas, "las cinco puertas están donde estaban y se pisan (cuatro verdes y la portada de granito del palacio)")
	var dos_plantas := true
	for c in [[20, 3], [1, 9], [15, 12], [2, 15], [16, 23]]:
		dos_plantas = dos_plantas and "87".contains(M.letra(c[0], c[1])) and "652".contains(M.letra(c[0], c[1] + 1)) and M.letra(c[0], c[1] + 2) == "6" and not M.transitable(c[0], c[1] + 1)
	ok(dos_plantas, "las cinco casas son de granito y dos plantas: tejado, piso alto con balcón o reja y esquinas de sillar, y no se atraviesan")
	# ---------------- 2. La plaza con vida y el berrocal
	ok(M.letra(9, 13) == "Đ" and M.letra(13, 14) == "Đ" and M.letra(14, 12) == "¡" and not M.transitable(9, 13) and not M.transitable(13, 14) and M.objeto_en(9, 12) != null and M.objeto_en(13, 13) != null and M.transitable(9, 14) and M.transitable(13, 12) and M.transitable(11, 13), "en la plaza hay dos puestos de mercadillo, cada uno delante de su vecino, y una farola; se sigue pasando por la plaza")
	var berrocal := 0
	for y in M.alto:
		for x in M.ancho:
			if M.letra(x, y) == "0":
				berrocal += 1
	ok(berrocal == 8, "hay ocho bolos de berrocal en los rincones (%d)" % berrocal)
	# ---------------- 3. Mirar
	var t: Array = M.texto_mirar(9, 13)
	var t2: Array = M.texto_mirar(14, 29)
	var t3: Array = M.texto_mirar(5, 0)
	ok(not t.is_empty() and str(t[0]).contains("mercadillo") and not t2.is_empty() and str(t2[0]).begins_with("El Arco de la Estrella") and not t3.is_empty() and str(t3[0]).begins_with("La muralla de Cáceres."), "al mirar un puesto, el Arco de la Estrella y la muralla se cuenta lo suyo")
	var t4: Array = M.texto_mirar(10, 29)
	ok(not t4.is_empty() and str(t4[0]).contains("Bujaco"), "y la torre de Bujaco sigue diciendo lo suyo")
	# ---------------- 4. Fotos (solo con --cap y con ventana)
	for f in [["caceres_1_plaza", 11, 13, "arriba"], ["caceres_2_arco_y_posada", 14, 26, "abajo"], ["caceres_3_fruteria_y_petra", 5, 14, "izquierda"], ["caceres_4_calle_alta", 18, 6, "arriba"]]:
		await en("caceres", f[1], f[2], f[3])
		await foto(f[0])
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
