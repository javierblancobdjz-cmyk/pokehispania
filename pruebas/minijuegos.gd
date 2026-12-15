extends Node
## Prueba de los MINIJUEGOS a pantalla completa (15-12, solo beta; D-POKEHISPANIA-MINIJUEGOS): Vuelo del Tajo, Térmicas,
## Los Escobazos y La cueva. Reglas de la maqueta, récord y premios en la partida, «de prueba» en el laboratorio del
## creador, lo que hace falta llevar, y quien los ofrece en el mapa. El tiempo se pasa a mano (avanzar), sin azar suelto.
## Uso: godot --headless --path . -- --prueba=res://pruebas/minijuegos.gd --guardado=<copia de la partida de humo> [--cap=carpeta]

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


const MJ = preload("res://codigo/minijuegos.gd")
const DT := 1.0 / 60.0

func abre(id: String, de_prueba: bool = false, semilla: int = 7) -> Control:
	var mj: Control = MJ.abrir(P, id, de_prueba, semilla)
	mj.manual = true
	await cuadros(2)
	return mj

func corre(mj: Control, segundos: float) -> void:
	var n := int(segundos / DT)
	for i in n:
		if mj.estado != "jugando":
			return
		mj.avanzar(DT)

func toca(mj: Control, x: float, y: float) -> void:
	mj.dedo_baja(Vector2(x, y))
	mj.dedo_sube(Vector2(x, y))

func cierra(mj: Control) -> void:
	if is_instance_valid(mj) and not mj.is_queued_for_deletion():
		mj.salir()
	await cuadros(3)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	M.sin_encuentros = 99999
	Vida.cfg["pasea_persona"] = 0
	Vida.cfg["pasea_animal"] = 0
	Partida.datos.erase("minijuegos")
	Partida.datos["banderas"].erase("termicas_llegada")
	await en("alcantara", 13, 19, "arriba")
	var pila0: int = P.pila.size()

	# ---------------- 1. La pantalla: completa, por encima de todo, con «Toca para empezar»
	var mj: Control = await abre("tajo")
	var v: Vector2 = mj.get_viewport_rect().size
	ok(P.pila.back() == mj and mj.capa.layer == 20 and mj.mouse_filter == Control.MOUSE_FILTER_STOP and mj.size == v and absf(mj.H * mj.S - v.y) < 1.0 and mj.W == 360.0, "el minijuego va en su capa, por encima del mapa y de los mandos, y ocupa toda la pantalla (%s; %s capa %d filtro %d H %.1f S %.3f)" % [str(v), str(mj.size), mj.capa.layer, mj.mouse_filter, mj.H, mj.S])
	ok(mj.estado == "listo" and (MJ.JUEGOS["tajo"]["instr"] as Array).size() >= 3 and str(MJ.JUEGOS["tajo"]["instr"][-1]) == "Toca para volar", "empieza en «Toca para empezar», con sus líneas de instrucciones")
	await foto("1_tajo_listo")
	mj.avanzar(1.0)
	ok(float(mj.g["t"]) == 0.0, "hasta que no se toca, el tiempo no corre")
	toca(mj, 180, 300)
	ok(mj.estado == "jugando" and int(mj.g["carril"]) == 1 and int(mj.g["vidas"]) == 3, "al tocar empieza: buitre en el carril del centro, con 3 vidas")

	# ---------------- 2. Vuelo del Tajo
	toca(mj, 60, 400)
	ok(int(mj.g["carril"]) == 0, "tocar la mitad izquierda cambia al carril de la izquierda")
	toca(mj, 60, 400)
	ok(int(mj.g["carril"]) == 0, "y no se sale del cañón")
	mj.dedo_baja(Vector2(100, 400))
	mj.dedo_sube(Vector2(190, 400))
	ok(int(mj.g["carril"]) == 1, "deslizar a la derecha cambia de carril aunque el dedo esté en la mitad izquierda")
	P.pulsar("derecha")
	P.pulsar("izquierda")
	P.pulsar("izquierda")
	ok(int(mj.g["carril"]) == 0, "con el teclado, las flechas cambian de carril")
	mj.g["sale"] = 999.0
	mj.g["obs"] = []
	await corre(mj, 0.6)
	var py: float = mj.H * 0.78
	mj.g["obs"] = [{"k": "plu", "l": 0, "y": py - 40.0}]
	await corre(mj, 0.3)
	ok(int(mj.g["plumas"]) == 1 and int(mj.g["vidas"]) == 3, "una pluma en tu carril se coge")
	mj.g["obs"] = [{"k": "roca", "l": 0, "y": py - 40.0}]
	var vib: int = mj.vibraciones
	await corre(mj, 0.3)
	ok(int(mj.g["vidas"]) == 2 and float(mj.g["inv"]) > 0.9 and mj.vibraciones == vib + 1, "una roca en tu carril quita una vida, vibra y deja 1,3 s de invulnerable")
	mj.g["obs"] = [{"k": "roca", "l": 0, "y": py - 40.0}]
	await corre(mj, 0.3)
	ok(int(mj.g["vidas"]) == 2, "mientras dura, otra roca no hace nada")
	await corre(mj, 1.2)
	mj.g["obs"] = [{"k": "roca", "l": 2, "y": py - 40.0}]
	await corre(mj, 0.3)
	ok(int(mj.g["vidas"]) == 2, "una roca en otro carril no toca")
	mj.g["obs"] = [{"k": "agu", "l": 0, "y": -30.0, "aviso": 0.8}]
	await corre(mj, 0.7)
	ok(float(mj.g["obs"][0]["y"]) == -30.0 and float(mj.g["obs"][0]["aviso"]) > 0.0, "el águila avisa con el «!» 0,8 s sobre tu carril antes de bajar")
	await foto("2_tajo_aviso_aguila")
	mj.mover_carril(1)
	await corre(mj, 2.5)
	ok(int(mj.g["vidas"]) == 2, "si te cambias de carril a tiempo, el águila pasa de largo")
	mj.g["obs"] = [{"k": "band", "hueco": 2, "y": py - 40.0}]
	await corre(mj, 0.3)
	ok(int(mj.g["vidas"]) == 1, "la bandada de grajillas tapa dos carriles: fuera del hueco, golpe")
	await corre(mj, 1.5)
	mj.g["obs"] = [{"k": "band", "hueco": 1, "y": py - 40.0}]
	await corre(mj, 0.3)
	ok(int(mj.g["vidas"]) == 1, "por el hueco de la bandada se pasa")
	var sp0: float = mj.g["sp"]
	ok(sp0 > 170.0, "la velocidad sube con el tiempo (%d)" % int(sp0))
	var perras: int = Partida.cuantos("perras")
	var metros: int = 0
	mj.g["obs"] = [{"k": "roca", "l": 1, "y": py - 40.0}]
	for i in 40:
		if mj.estado != "jugando":
			break
		metros = int(float(mj.g["dist"]) / 10.0)
		mj.avanzar(DT)
	metros = int(float(mj.g["dist"]) / 10.0)
	ok(mj.estado == "fin" and int(mj.fin["puntos"]) == metros + 10 and str(mj.fin["linea"]) == "%d m volados y 1 plumas" % metros, "sin vidas se acaba: puntos = metros + plumas × 10 (%d)" % int(mj.fin.get("puntos", -1)))
	ok(MJ.record("tajo") == metros + 10 and Partida.cuantos("perras") == perras + MJ.PREMIO_PRIMERA and int(mj.fin["premio"]) == MJ.PREMIO_PRIMERA, "queda el récord en la partida y, por estrenarlo, 50 perras")
	await foto("3_tajo_fin")
	toca(mj, 300, mj.H * 0.5 + 80.0)
	ok(mj.estado == "fin", "un toque de más justo al salir el panel no lo cierra")
	mj.avanzar(0.5)
	var b: Array = mj._botones_fin()
	toca(mj, (b[1] as Rect2).get_center().x, (b[1] as Rect2).get_center().y)
	ok(mj.estado == "listo" and int(mj.g["vidas"]) == 3 and float(mj.g["dist"]) == 0.0, "«Otra vez» vuelve a empezar")
	# una partida entera sin tocar nada: el azar pone rocas, plumas, águilas y bandadas hasta que se acaba
	toca(mj, 180, 300)
	var clases := {}
	for i in 60 * 120:
		if mj.estado != "jugando":
			break
		mj.avanzar(DT)
		for o in mj.g["obs"]:
			clases[str(o["k"])] = true
	perras = Partida.cuantos("perras")
	ok(mj.estado == "fin" and clases.has("roca"), "una partida sin tocar nada acaba sola (salieron: %s)" % str(clases.keys()))
	var rec: int = MJ.record("tajo")
	ok(rec >= metros + 10 and int(mj.fin["premio"]) == (MJ.PREMIO_RECORD if bool(mj.fin["nuevo"]) else 0), "la segunda vez solo hay premio (20 perras) si se bate el récord (%d; premio %d)" % [rec, int(mj.fin["premio"])])
	var cerrados := []
	mj.cerrado.connect(func(r): cerrados.append(r))
	mj.avanzar(0.5)
	toca(mj, (b[0] as Rect2).get_center().x, (b[0] as Rect2).get_center().y)
	await cuadros(3)
	ok(cerrados.size() == 1 and str(cerrados[0]["id"]) == "tajo" and P.pila.size() == pila0 and not is_instance_valid(mj), "«Salir» cierra el minijuego y se vuelve al mapa")

	# ---------------- 3. Térmicas
	mj = await abre("termicas")
	toca(mj, 180, 300)
	ok(mj.estado == "jugando" and float(mj.g["fuerza"]) == 100.0, "Térmicas: se despega con 100 de fuerza")
	await corre(mj, 0.5)
	var y0: float = mj.g["y"]
	toca(mj, 180, 300)
	ok(float(mj.g["fuerza"]) == 88.0 and float(mj.g["vy"]) == -150.0, "tocar = Vuelo: empujón hacia arriba que gasta 12 de fuerza")
	await corre(mj, 0.4)
	ok(float(mj.g["y"]) < y0, "y sube")
	mj.g["fuerza"] = 5.0
	var vy1: float = mj.g["vy"]
	toca(mj, 180, 300)
	ok(float(mj.g["fuerza"]) == 5.0 and float(mj.g["vy"]) == vy1, "sin fuerza (menos de 12) no hay empujón")
	var c0: Dictionary = mj.g["corrientes"][0]
	mj.g["cx"] = float(c0["x"]) - 100.0 - 10.0
	mj.g["vy"] = 40.0
	mj.g["y"] = mj.H * 0.4
	await corre(mj, 0.25)
	ok(bool(mj.g["dentro"]) and float(mj.g["fuerza"]) > 5.0 and float(mj.g["vy"]) < 0.0, "dentro de una corriente subes y recargas fuerza")
	await foto("4_termicas_corriente")
	ok(mj.suelo(3950.0) < mj.suelo(2000.0) - 40.0 and mj.suelo(5900.0) < mj.suelo(2000.0) - 80.0, "el suelo tiene relieve: Monfragüe y Gredos son más altos")
	mj.g["cx"] = 1400.0
	mj.g["y"] = mj.suelo(1500.0) - 14.0
	mj.g["vy"] = 50.0
	await corre(mj, 1.0)
	ok(mj.estado == "fin" and str(mj.fin["titulo"]) == "Te posaste" and str(mj.fin["linea"]) == "Te has tenido que posar cerca de Cáceres." and str(mj.fin["unidad"]) == "km", "al tocar el suelo te posas, y dice cerca de dónde (%s)" % str(mj.fin.get("linea", "")))
	await cierra(mj)
	# un vuelo entero con un piloto sencillo: aletea cuando baja de media altura
	mj = await abre("termicas", false, 11)
	toca(mj, 180, 300)
	perras = Partida.cuantos("perras")
	for i in 60 * 120:
		if mj.estado != "jugando":
			break
		var bx: float = float(mj.g["cx"]) + 100.0
		if float(mj.g["vy"]) > 20.0 and float(mj.g["y"]) > minf(mj.H * 0.42, mj.suelo(bx + 60.0) - 150.0) and not bool(mj.g["dentro"]):
			mj.toque(Vector2(180, 300))
		mj.avanzar(DT)
	ok(mj.estado == "fin" and str(mj.fin["titulo"]) == "¡Llegaste!" and str(mj.fin["linea"]).begins_with("¡Llegaste a La Vera con ") and int(mj.fin["puntos"]) >= 120, "con cabeza se llega a La Vera: puntos = km + la fuerza que sobra (%s; %s)" % [str(mj.fin.get("titulo", "")), str(mj.fin.get("linea", ""))])
	ok(Partida.bandera("termicas_llegada") and Partida.cuantos("perras") == perras + MJ.PREMIO_RECORD + MJ.PREMIO_VERA, "llegar da su premio (100 perras, una vez) además del récord (+%d)" % (Partida.cuantos("perras") - perras))
	await foto("5_termicas_llegada")
	await cierra(mj)

	# ---------------- 4. Los Escobazos
	mj = await abre("escobazos")
	ok((mj.g["huecos"] as Array).size() == 9, "Escobazos: 9 huecos (6 balcones y 3 esquinas)")
	toca(mj, 180, 300)
	mj.g["sale"] = 999.0
	var hu: Array = mj.g["huecos"]
	mj.g["cosas"] = [{"h": 0, "k": "esc", "estado": "fuera", "vida": 1.0, "edad": 0.4}, {"h": 4, "k": "esc", "estado": "fuera", "vida": 1.0, "edad": 0.4}]
	toca(mj, (hu[0] as Vector2).x, (hu[0] as Vector2).y - 12.0)
	ok(int(mj.g["pts"]) == 10 and int(mj.g["racha"]) == 2 and str(mj.g["cosas"][0]["estado"]) == "ardiendo" and int(mj.g["encendidas"]) == 1, "tocar una escoba la enciende: +10 y la racha sube a x2")
	toca(mj, (hu[4] as Vector2).x + 6.0, (hu[4] as Vector2).y - 20.0)
	ok(int(mj.g["pts"]) == 30 and int(mj.g["racha"]) == 3, "la siguiente vale 10 × la racha (+20)")
	await foto("6_escobazos")
	mj.g["racha"] = 5
	mj.g["cosas"] = [{"h": 1, "k": "esc", "estado": "fuera", "vida": 1.0, "edad": 0.4}]
	toca(mj, (hu[1] as Vector2).x, (hu[1] as Vector2).y - 12.0)
	ok(int(mj.g["pts"]) == 80 and int(mj.g["racha"]) == 5, "la racha llega como mucho a x5")
	mj.g["cosas"] = [{"h": 2, "k": "vec", "estado": "fuera", "vida": 1.0, "edad": 0.4}]
	toca(mj, (hu[2] as Vector2).x, (hu[2] as Vector2).y - 12.0)
	ok(int(mj.g["pts"]) == 65 and int(mj.g["racha"]) == 1 and str(mj.g["fx"][-1]["txt"]) == "¡Que me chamuscas!" and int(mj.g["sustos"]) == 1, "tocar a un vecino: «¡Que me chamuscas!», −15 y la racha vuelve a x1")
	mj.g["racha"] = 3
	mj.g["cosas"] = [{"h": 7, "k": "gat", "estado": "fuera", "vida": 1.0, "edad": 0.4}]
	toca(mj, (hu[7] as Vector2).x, (hu[7] as Vector2).y - 12.0)
	ok(int(mj.g["pts"]) == 50 and int(mj.g["racha"]) == 1 and str(mj.g["fx"][-1]["txt"]) == "¡Miau!", "tocar a un gato: «¡Miau!», −15 y racha a x1")
	var pts0: int = mj.g["pts"]
	toca(mj, 180, mj.H * 0.95)
	ok(int(mj.g["pts"]) == pts0, "tocar donde no hay nada ni suma ni resta")
	mj.g["racha"] = 4
	mj.g["cosas"] = [{"h": 3, "k": "esc", "estado": "fuera", "vida": 0.1, "edad": 0.4}]
	await corre(mj, 0.3)
	ok(int(mj.g["racha"]) == 1 and (mj.g["cosas"] as Array).is_empty(), "una escoba que se va sin encender corta la racha")
	mj.g["sale"] = 0.0
	var cuenta := {"esc": 0, "vec": 0, "gat": 0}
	for i in 60 * 30:
		mj.avanzar(DT)
		for c in mj.g["cosas"]:
			if not c.has("contada"):
				c["contada"] = true
				cuenta[str(c["k"])] += 1
		if mj.estado != "jugando":
			break
	var total: int = cuenta["esc"] + cuenta["vec"] + cuenta["gat"]
	ok(total >= 20 and cuenta["esc"] > cuenta["vec"] and cuenta["vec"] >= cuenta["gat"] and cuenta["esc"] * 100 / total >= 50, "asoman sobre todo escobas, luego vecinos y gatos (%s)" % str(cuenta))
	await corre(mj, 46.0)
	ok(mj.estado == "fin" and str(mj.fin["titulo"]) == "¡Se acabó la noche!" and int(mj.fin["puntos"]) == pts0 and str(mj.fin["unidad"]) == "puntos", "a los 45 segundos se acaba la noche")
	await cierra(mj)

	# ---------------- 5. La cueva
	mj = await abre("cueva")
	toca(mj, 180, 300)
	ok(mj.estado == "jugando" and float(mj.g["vy"]) == -265.0, "La cueva: el primer toque ya es un aletazo")
	await corre(mj, 10.0)
	ok(mj.estado == "fin" and str(mj.fin["titulo"]) == "¡Pum, contra la piedra!" and int(mj.fin["puntos"]) == 0, "sin aletear se cae al suelo y se acaba")
	mj.avanzar(0.5)
	P.pulsar("aceptar")
	ok(mj.estado == "listo", "con el teclado, aceptar es «Otra vez»")
	P.pulsar("aceptar")
	var pasados := 0
	for i in 60 * 40:
		if mj.estado != "jugando":
			break
		var meta: float = mj.H * 0.45
		for c in mj.g["cols"]:
			if float(c["x"]) > 60.0:
				meta = float(c["gy"])
				break
		if float(mj.g["y"]) > meta + 14.0 and float(mj.g["vy"]) > -50.0:
			P.pulsar("aceptar")
		mj.avanzar(DT)
		pasados = int(mj.g["pts"])
		if pasados >= 8:
			break
	ok(pasados >= 8 and int(mj.g["mosq"]) >= 4 and mj.estado == "jugando", "aleteando a tiempo se pasan los huecos y se cogen mosquitos (%d huecos, %d mosquitos)" % [pasados, int(mj.g["mosq"])])
	await foto("7_cueva")
	var mosq: int = mj.g["mosq"]
	mj.g["y"] = 10.0
	mj.avanzar(DT)
	ok(mj.estado == "fin" and int(mj.fin["puntos"]) == int(mj.g["pts"]) + mosq * 2 and str(mj.fin["linea"]) == "%d pasos y %d mosquitos." % [int(mj.g["pts"]), mosq], "tocar el techo es el fin: puntos = huecos + mosquitos × 2 (%d)" % int(mj.fin.get("puntos", -1)))
	P.pulsar("cancelar")
	await cuadros(3)
	ok(P.pila.size() == pila0, "con el teclado, cancelar sale")

	# ---------------- 6. De prueba (laboratorio del creador): ni récord ni premio
	var antes: String = JSON.stringify(Partida.datos["minijuegos"])
	perras = Partida.cuantos("perras")
	mj = await abre("cueva", true)
	toca(mj, 180, 300)
	await corre(mj, 10.0)
	ok(mj.estado == "fin" and JSON.stringify(Partida.datos["minijuegos"]) == antes and Partida.cuantos("perras") == perras and int(mj.fin["premio"]) == 0, "de prueba no guarda récord ni da perras")
	await cierra(mj)
	MJ.menu_prueba(P)
	await cuadros(4)
	var lista = arriba()
	var nombres: Array = []
	if lista != null and lista.get("opciones") != null:
		for o in lista.opciones:
			nombres.append(str(o[0]) if typeof(o) == TYPE_ARRAY else str(o))
	ok(nombres == ["Vuelo del Tajo", "Térmicas", "Los Escobazos", "La cueva", "Atrás"], "la lista del laboratorio trae los cuatro (%s)" % str(nombres))
	await elige(2)
	var arr = arriba()
	ok(arr != null and arr.get("id") == "escobazos" and arr.get("de_prueba") == true, "y desde ella se abre el que se elija, de prueba")
	arr.salir()
	await cuadros(4)
	await elige(4)
	await cerrar_todo()
	var lab: String = FileAccess.get_file_as_string("res://codigo/laboratorio.gd")
	ok(lab.contains('"Minijuegos",') and lab.contains("menu_prueba(P)"), "el laboratorio del creador tiene la entrada «Minijuegos»")

	# ---------------- 7. Lo que hace falta llevar, y quien los ofrece en el mapa
	var equipo0: Array = Partida.datos["equipo"].duplicate(true)
	Partida.datos["equipo"] = [Alimana.crear("hozon", 12)]
	ok(MJ.falta("tajo") != "" and MJ.falta("termicas") != "" and MJ.falta("escobazos") != "" and MJ.falta("cueva") != "", "con solo un jabalí no se puede jugar a ninguno")
	Partida.datos["equipo"] = [Alimana.crear("raposin", 12), Alimana.crear("granduque", 12)]
	ok(MJ.falta("escobazos") == "" and MJ.falta("cueva") == "", "con Raposín (fuego) se juega a los Escobazos; con un búho (noche), a La cueva")
	Partida.datos["equipo"][1]["ataques"] = ["vuelo"]
	ok(MJ.falta("tajo") == "" and MJ.falta("termicas") == "", "y con una alimaña que sepa Vuelo, a los dos de volar")
	var sitios_bien := true
	for c in [["alcantara", 6, 7, "tajo"], ["sierra_san_pedro", 16, 2, "termicas"], ["sierra_san_pedro", 33, 25, "cueva"], ["plasencia", 9, 18, "escobazos"]]:
		var esta := false
		for o in Datos.mapa(str(c[0]))["objetos"]:
			if int(o["x"]) == int(c[1]) and int(o["y"]) == int(c[2]) and str(o.get("guion", "")) == "minijuego" and str(o.get("juego", "")) == str(c[3]):
				esta = true
		if not esta:
			sitios_bien = false
			print("       falta quien ofrece ", c[3])
	ok(sitios_bien, "cada minijuego tiene quien lo ofrece: el mirador de Alcántara, el collado y la cueva de la sierra, y un verato en Plasencia")
	Partida.datos["equipo"] = [Alimana.crear("hozon", 12)]
	await en("alcantara", 5, 7, "derecha")
	var marca := vistos.size()
	await hablar("derecha")
	await pasar_textos()
	await cerrar_todo()
	ok(dicho("Guarda: Desde este mirador se ve el Tajo", marca) and dicho("Para esto hace falta llevar una alimaña que sepa Vuelo.", marca) and P.pila.size() == pila0, "sin Vuelo, el guarda del mirador lo cuenta y dice qué hace falta")
	Partida.datos["equipo"] = [Alimana.crear("granduque", 12)]
	Partida.datos["equipo"][0]["ataques"] = ["vuelo"]
	marca = vistos.size()
	await hablar("derecha")
	await pasar_textos()
	var op = arriba()
	ok(op != null and con_opciones(), "con Vuelo, ofrece jugar")
	await elige(0)
	await cuadros(3)
	arr = arriba()
	ok(arr != null and arr.get("id") == "tajo" and arr.get("de_prueba") == false, "y al decir «Jugar» se abre Vuelo del Tajo, de verdad")
	if arr != null and arr.has_method("salir"):
		arr.salir()
	await cuadros(4)
	await cerrar_todo()
	ok(P.pila.size() == pila0 and aqui("alcantara", 5, 7) and M.activo() and M.transitable(5, 7) and M.transitable(7, 7), "al salir se vuelve al mirador y se puede seguir andando")
	Partida.datos["equipo"] = equipo0
	M.sin_encuentros = 0
	Datos._noche_forzada = -1
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
