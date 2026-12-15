extends Node
## Prueba del ASCENSOR (15-12, solo beta; D-POKEHISPANIA-ASCENSOR): al pisar su felpudo sale «¿A qué planta?» con
## todas las plantas, la de ahora marcada; se va a la que se elige (cualquiera, no solo a la calle); «Quedarme aquí»
## y cancelar dejan delante de la puerta; suena el timbre; y lo mismo en las torres de Santa Marina.
## Uso: godot --headless --path . -- --prueba=res://pruebas/ascensor.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


const Ascensor := preload("res://codigo/ascensor.gd")

func cuadro():
	var d = P.pila.back() if not P.pila.is_empty() else null
	return d if d is Dialogo and not d.opciones.is_empty() else null

## Pisa el felpudo desde abajo y espera al cuadro.
func entrar() -> bool:
	M.paso("arriba")
	for i in 80:
		await cuadros(1)
		if cuadro() != null and con_opciones():
			await cuadros(2)
			return true
	return false

func elegir(empieza: String) -> bool:
	var d = cuadro()
	if d == null:
		return false
	for k in d.opciones.size():
		if str(d.opciones[k]).begins_with(empieza):
			d.sel = k
			await cuadros(2)
			P.pulsar("aceptar")
			for i in 200:
				await cuadros(1)
				if P.pila.is_empty() and not M.bloqueado:
					break
			await cuadros(3)
			return true
	return false

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	var plantas := ["alimana_inglesa", "alimana_inglesa_1", "alimana_inglesa_2", "alimana_inglesa_3", "alimana_inglesa_4"]

	# ---------------- 1. Los datos: cada ascensor tiene sus plantas, sus felpudos son salidas y se llega a casilla pisable
	var d: Dictionary = Ascensor.datos()
	var mal: Array = []
	var cuantos := 0
	for id in d:
		if str(id).begins_with("_"):
			continue
		cuantos += 1
		var pl: Array = d[id]["plantas"]
		for i in pl.size():
			var m: Dictionary = Datos.mapa(str(pl[i]["mapa"]))
			if m.is_empty() or str(pl[i].get("rotulo", "")) == "":
				mal.append("%s: planta %d sin mapa o sin rótulo" % [id, i])
				continue
			for desde in pl.size():
				var q: Vector2i = Ascensor.llegada(pl, i, desde)
				var l := str(m["filas"][q.y])[q.x]
				if bool(Datos.casillas.get(l, {}).get("solido", false)):
					mal.append("%s planta %d: se llega a una casilla que no se pisa %s" % [id, i, str(q)])
			for f in pl[i]["felpudos"]:
				if Ascensor.de(str(pl[i]["mapa"]), int(f[0]), int(f[1])).get("planta", -1) != i:
					mal.append("%s planta %d: el felpudo %s no se reconoce" % [id, i, str(f)])
	ok(cuantos == 3 and mal.is_empty(), "hay tres ascensores (almacenes y las dos torres) y sus datos cuadran %s" % str(mal))
	ok(Ascensor.de("alimana_inglesa", 1, 5).is_empty() and Ascensor.de("alimana_inglesa_2", 2, 5).is_empty(), "la escalera mecánica no es ascensor: sigue subiendo y bajando de una en una")
	ok(Sonido.EFECTOS.has("ascensor_timbre") and Sonido.EFECTOS.has("ascensor_puertas") and Sonido.onda_efecto("ascensor_timbre") != null, "el ascensor tiene su timbre y su ruido de puertas")
	ok(Ascensor.duracion(1) < Ascensor.duracion(4) and Ascensor.duracion(4) <= 1.3, "el viaje dura más cuantas más plantas, sin pasarse (%.2f s una, %.2f s cuatro)" % [Ascensor.duracion(1), Ascensor.duracion(4)])

	# ---------------- 2. En la planta baja: sale el cuadro con las cinco plantas y la de ahora marcada
	await en(plantas[0], 3, 4, "arriba")
	var viajes0: int = M.viajes_ascensor
	ok(await entrar(), "al pisar el felpudo del ascensor sale el cuadro, no te lleva sin preguntar")
	var c = cuadro()
	var ops: Array = c.opciones if c != null else []
	ok(ops.size() == 6 and str(ops[0]).begins_with("4.ª · Caldos y cafetería") and str(ops[4]) == "Planta baja · Objetos  (estás aquí)" and str(ops[5]) == "Quedarme aquí", "están las cinco plantas, de arriba abajo, con lo que hay en cada una, la tuya marcada y «Quedarme aquí» %s" % str(ops))
	ok(c != null and c.sel == 4 and M.bloqueado, "el cursor empieza en tu planta y mientras eliges no te mueves")
	await cuadros(4)
	await foto("1_a_que_planta")

	# ---------------- 3. Se va a la planta que se elige: a la segunda, que antes no se podía
	ok(await elegir("2.ª"), "se elige la segunda")
	ok(aqui(plantas[2], 3, 4) and M.dir == "abajo" and M.viajes_ascensor == viajes0 + 1 and not M.bloqueado and P.pila.is_empty(), "y sales en la segunda, delante del ascensor (%s)" % donde())
	ok(M.aviso_corto == "2.ª · Ataques" and M.aviso_corto_t > 0.0, "al llegar dice la planta («%s»)" % M.aviso_corto)
	await cuadros(3)
	await foto("2_llega_a_la_segunda")

	# ---------------- 4. Desde la segunda: quedarse, cancelar, y a la cuarta por el otro felpudo
	await entrar()
	c = cuadro()
	ok(c != null and str(c.opciones[2]) == "2.ª · Ataques  (estás aquí)" and c.sel == 2, "desde la segunda, la marcada es la segunda")
	ok(await elegir("Quedarme aquí") and aqui(plantas[2], 3, 4) and M.viajes_ascensor == viajes0 + 1 and not M.bloqueado, "«Quedarme aquí» te deja delante de la puerta, sin viajar (%s)" % donde())
	await entrar()
	P.pulsar("cancelar")
	for i in 40:
		await cuadros(1)
		if P.pila.is_empty() and not M.bloqueado:
			break
	ok(aqui(plantas[2], 3, 4) and M.viajes_ascensor == viajes0 + 1, "cancelar hace lo mismo (%s)" % donde())
	await entrar()
	ok(await elegir("2.ª") and aqui(plantas[2], 3, 4) and M.viajes_ascensor == viajes0 + 1, "elegir tu propia planta tampoco viaja")
	await en(plantas[2], 4, 4, "arriba")
	await entrar()
	ok(await elegir("4.ª") and aqui(plantas[4], 3, 4), "por el otro felpudo, a la cuarta (%s)" % donde())
	await entrar()
	ok(await elegir("1.ª") and aqui(plantas[1], 3, 4), "de la cuarta a la primera, sin pasar por la calle (%s)" % donde())
	await entrar()
	ok(await elegir("Planta baja") and aqui(plantas[0], 3, 4) and M.viajes_ascensor == viajes0 + 4, "y a la calle (%s)" % donde())

	# ---------------- 5. La escalera mecánica sigue igual
	await en(plantas[0], 1, 6, "arriba")
	M.paso("arriba")
	for i in 40:
		await cuadros(1)
		if M.mapa_id == plantas[1]:
			break
	await cuadros(4)
	ok(M.mapa_id == plantas[1] and cuadro() == null, "la escalera mecánica sube una planta sin preguntar (%s)" % donde())

	# ---------------- 6. Las torres de Santa Marina: del portal al segundo de una vez, y la puerta según se suba o se baje
	await en("torre1_portal", 10, 2, "arriba")
	ok(await entrar(), "en el portal de la torre también sale el cuadro")
	c = cuadro()
	ok(c != null and c.opciones == ["Segundo", "Primero", "Portal  (estás aquí)", "Quedarme aquí"], "con sus tres pisos %s" % str(c.opciones if c != null else []))
	await cuadros(4)
	await foto("3_torre")
	ok(await elegir("Segundo") and aqui("torre1_piso2", 1, 2), "del portal al segundo de una vez (%s)" % donde())
	await en("torre1_piso2", 1, 2, "arriba")
	await entrar()
	ok(await elegir("Primero") and aqui("torre1_piso1", 10, 2), "bajando al primero se sale por la puerta de ese lado (%s)" % donde())
	await en("torre1_piso1", 1, 2, "arriba")
	await entrar()
	ok(await elegir("Portal") and aqui("torre1_portal", 10, 2), "y del primero al portal (%s)" % donde())
	await en("torre2_portal", 10, 2, "arriba")
	await entrar()
	ok(await elegir("Primero") and aqui("torre2_piso1", 1, 2), "en la otra torre, subiendo al primero se sale por su puerta (%s)" % donde())
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
