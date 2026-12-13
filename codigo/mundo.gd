extends Node2D
## El mapa por casillas: caminar, hablar, cambiar de zona y encuentros en la hierba alta.

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")

const T := 48
const VEL := 6.0  # casillas por segundo
var pantalla := Vector2(960, 720)  ## trozo de mapa que se ve; en el móvil en vertical es más alto
const VEC := {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}

var principal
var mapa_id := ""
var mapa := {}
var filas: Array = []
var ancho := 0
var alto := 0
var jx := 0
var jy := 0
var dir := "abajo"
var pos_visual := Vector2.ZERO
var moviendo := false
var bloqueado := false
var rotulo_t := 0.0
var sin_encuentros := 0
var _en_salida := {}       ## casillas de salida del mapa actual: Vector2i -> true
var _flechas: Array = []   ## la flecha de la misión en sus ocho direcciones (0 = derecha, y sigue como el reloj)

func cargar_mapa(id: String, x: int, y: int, d: String = "") -> void:
	mapa_id = id
	mapa = Datos.mapa(id)
	filas = mapa.get("filas", [])
	alto = filas.size()
	ancho = str(filas[0]).length() if alto > 0 else 0
	_en_salida.clear()
	for s in mapa.get("salidas", []):
		_en_salida[Vector2i(int(s["x"]), int(s["y"]))] = true
	jx = x
	jy = y
	if d != "":
		dir = d
	pos_visual = Vector2(jx, jy) * T
	moviendo = false
	rotulo_t = 2.5 if str(mapa.get("rotulo", "")) != "" else 0.0
	_anotar()
	queue_redraw()

func _anotar() -> void:
	Partida.datos["mapa"] = mapa_id
	Partida.datos["x"] = jx
	Partida.datos["y"] = jy
	Partida.datos["dir"] = dir
	if typeof(Partida.datos.get("visitados")) != TYPE_DICTIONARY:
		Partida.datos["visitados"] = {}
	Partida.datos["visitados"][mapa_id] = true

func letra(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= ancho or y >= alto:
		return ""
	return str(filas[y])[x]

func casilla(x: int, y: int) -> Dictionary:
	var l := letra(x, y)
	if l == "":
		return {"solido": true}
	return Datos.casillas.get(l, {})

func objeto_visible(o: Dictionary) -> bool:
	if o.has("si_bandera") and not Partida.bandera(o["si_bandera"]):
		return false
	if o.has("si_no_bandera") and Partida.bandera(o["si_no_bandera"]):
		return false
	return true

func objeto_en(x: int, y: int) -> Variant:
	for o in mapa.get("objetos", []):
		if o["x"] == x and o["y"] == y and objeto_visible(o):
			return o
	return null

func transitable(x: int, y: int) -> bool:
	if casilla(x, y).get("solido", false):
		return false
	if Nube.creador:
		return true  # perfil de creador: atraviesa cadenas, vallas, ovejas y personas
	return objeto_en(x, y) == null

func activo() -> bool:
	return visible and not bloqueado and not moviendo and principal.pila.is_empty()

func _process(delta: float) -> void:
	if not visible:
		return
	if rotulo_t > 0.0:
		rotulo_t -= delta
		queue_redraw()
	if moviendo:
		var destino := Vector2(jx, jy) * T
		pos_visual = pos_visual.move_toward(destino, VEL * Partida.factor_paso() * T * delta)
		if pos_visual.distance_to(destino) < 0.01:
			pos_visual = destino
			moviendo = false
			_al_llegar()
		queue_redraw()
	elif activo():
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			if Input.is_action_pressed(d):
				mover(d)
				break

## Gira hacia d y, si se puede, empieza a andar una casilla. Devuelve si se ha movido.
func mover(d: String) -> bool:
	dir = d
	var v: Vector2i = VEC[d]
	queue_redraw()
	if not transitable(jx + v.x, jy + v.y):
		return false
	jx += v.x
	jy += v.y
	moviendo = true
	return true

## Para pruebas: da un paso entero de golpe, sin animación, y espera a lo que provoque.
func paso(d: String) -> bool:
	if not mover(d):
		return false
	pos_visual = Vector2(jx, jy) * T
	moviendo = false
	await _al_llegar()
	return true

func _al_llegar() -> void:
	Partida.datos["pasos"] += 1
	_anotar()
	for s in mapa.get("salidas", []):
		if s["x"] == jx and s["y"] == jy:
			cargar_mapa(s["a"], s["ax"], s["ay"], str(s.get("dir", dir)))
			Partida.guardar_solo()
			await _al_entrar()
			await _misiones_al_pisar()
			return
	if await _misiones_al_pisar():
		return
	if casilla(jx, jy).get("encuentro", false) and not (Nube.creador and bool(Partida.datos.get("amuleto", true))):
		if sin_encuentros > 0:
			sin_encuentros -= 1
			return
		var zona := str(mapa.get("encuentros", {}).get(letra(jx, jy), ""))
		if zona != "" and Partida.rng.randf() < float(Datos.cfg("prob_encuentro", 0.14)):
			sin_encuentros = 3
			bloqueado = true
			await principal.iniciar_encuentro(zona)
			bloqueado = false

## Texto que sale una sola vez al entrar en un mapa (campo "al_entrar" del mapa: {texto, bandera}).
func _al_entrar() -> void:
	var ae: Dictionary = mapa.get("al_entrar", {})
	var b := str(ae.get("bandera", ""))
	if not ae.has("texto") or b == "" or Partida.bandera(b):
		return
	Partida.poner_bandera(b)
	bloqueado = true
	await principal.decir(ae["texto"])
	bloqueado = false

## Misiones que empiezan solas o que se cumplen al llegar a un sitio. Devuelve si ha pasado algo.
func _misiones_al_pisar() -> bool:
	if not Misiones.algo_al_pisar(mapa_id, jx, jy):
		return false
	bloqueado = true
	await Misiones.al_pisar(principal, mapa_id, jx, jy)
	bloqueado = false
	queue_redraw()
	return true

func entrada(a: String) -> void:
	if not activo():
		return
	if a == "aceptar":
		interactuar()
	elif a == "menu" or a == "cancelar":
		principal.abrir_menu()

## Se pone o se quita las zapatillas (ir al trote).
func alternar_calzado() -> void:
	if not activo() or not Partida.tiene_calzado():
		return
	Partida.datos["corriendo"] = not bool(Partida.datos.get("corriendo", false))

## Desplegable del calzado: puesto o quitado.
func elegir_calzado() -> void:
	if not activo() or not Partida.tiene_calzado():
		return
	bloqueado = true
	var k: int = await principal.elegir("¿Cómo vas calzado?", ["Zapatillas puestas (al trote)", "Zapatillas quitadas (al paso)"], true, 0 if Partida.datos.get("corriendo", false) else 1)
	if k >= 0:
		Partida.datos["corriendo"] = k == 0
	bloqueado = false

## Usa el objeto especial del atajo rápido.
func usar_atajo() -> void:
	if not activo():
		return
	var id := str(Partida.datos.get("atajo", ""))
	if id == "" or Partida.cuantos(id) <= 0 or not Datos.objetos.has(id):
		return
	var P = principal
	var o: Dictionary = Datos.objetos[id]
	bloqueado = true
	match str(o.get("uso", "")):
		"pescar":
			var v: Vector2i = VEC[dir]
			if not casilla(jx + v.x, jy + v.y).get("agua", false):
				await P.decir("Para pescar hay que ponerse mirando al agua.")
			elif str(mapa.get("pesca", "")) == "" or Partida.primera_en_pie() < 0:
				await P.decir("Echas la caña... Aquí no pica nada.")
			else:
				await P.decir("Echas la caña y esperas...")
				if Partida.rng.randf() < float(o.get("prob", 0.6)):
					await P.decir("¡Algo tira del sedal!")
					await P.iniciar_encuentro(str(mapa["pesca"]))
				else:
					await P.decir("No pica nada.")
		"otear":
			var nombres: Array = []
			var zonas: Array = mapa.get("encuentros", {}).values()
			if str(mapa.get("pesca", "")) != "":
				zonas.append(mapa["pesca"])
			for z in zonas:
				for e in Datos.encuentros.get(z, []):
					var esp := str(e.get("id", ""))
					if not Datos.alimanas.has(esp):
						continue
					var n := str(Datos.alimanas[esp]["nombre"]) if Partida.datos["cuaderno"].has(esp) else "???"
					if not nombres.has(n):
						nombres.append(n)
			var ocultas := 0
			for z in zonas:
				for e in Datos.encuentros.get(z, []):
					if Datos.alimanas.has(str(e.get("id", ""))) and not Partida.datos["cuaderno"].has(str(e.get("id", ""))):
						ocultas += 1
			nombres.erase("???")
			if ocultas > 0:
				nombres.append("%d que aún no conoces" % ocultas)
			if nombres.is_empty():
				await P.decir("Miras con los prismáticos. Por aquí no se ve ninguna alimaña.")
			else:
				await P.decir("Miras con los prismáticos. Por esta zona viven: %s." % ", ".join(nombres))
		_:
			await P.decir("%s: aquí no sirve de nada." % str(o.get("nombre", id)))
	bloqueado = false
	queue_redraw()

## Elige qué objeto especial va en el atajo rápido.
func elegir_atajo() -> void:
	if not activo():
		return
	var ids: Array = Partida.especiales()
	if ids.is_empty():
		return
	bloqueado = true
	var nombres: Array = []
	for id in ids:
		nombres.append(str(Datos.objetos[id]["nombre"]))
	var k: int = await principal.elegir("¿Qué objeto llevas a mano?", nombres, true, max(0, ids.find(Partida.datos.get("atajo", ""))))
	if k >= 0:
		Partida.datos["atajo"] = ids[k]
	bloqueado = false

func interactuar() -> void:
	var v: Vector2i = VEC[dir]
	var o = objeto_en(jx + v.x, jy + v.y)
	if o == null:
		return
	bloqueado = true
	await _guion(o)
	bloqueado = false
	queue_redraw()

# ---------------------------------------------------------------- guiones

func _guion(o: Dictionary) -> void:
	var P = principal
	if await Misiones.al_hablar(P, o):
		return
	match str(o.get("guion", "")):
		"curar":
			await P.decir(o.get("texto", ["Descansáis un rato."]))
			Partida.curar_equipo()
			if not Partida.datos["equipo"].is_empty():
				await P.decir("Tus alimañas han recuperado las fuerzas.")
		"profesora":
			await _guion_profesora()
		"inicial":
			await _guion_inicial(o)
		"ayudante":
			await _guion_ayudante()
		"tienda":
			await _guion_tienda()
		"arca":
			await P.decir(o.get("texto", ["..."]))
			await _arca()
		"combate":
			await _guion_combate(o)
		_:
			await P.decir(o.get("texto", ["..."]))

func _guion_profesora() -> void:
	var P = principal
	if not Partida.bandera("inicial_elegido"):
		await P.decir([
			"Profesora Encina: ¡Por fin! Te estaba esperando.",
			"Llevo media vida estudiando las alimañas de Extremadura y me hacen falta ojos en el campo.",
			"En las cestas de la mesa hay tres crías que hemos sacado adelante aquí: un lince, una nutria y un lagarto ocelado.",
			"Elige una. Será tu compañera de viaje.",
		])
		return
	var vistas := 0
	var capturadas := 0
	for id in Partida.datos["cuaderno"]:
		vistas += 1
		if Partida.datos["cuaderno"][id] == "capturada":
			capturadas += 1
	await P.decir([
		"Profesora Encina: ¿Qué tal va ese Cuaderno de campo?",
		"Llevas %d alimañas vistas y %d capturadas, de las %d que tengo fichadas." % [vistas, capturadas, Datos.orden_alimanas.size()],
		"Lo que captures lo medimos, lo anotamos y lo cuidamos. Aquí no se abate nada.",
	])

func _guion_inicial(o: Dictionary) -> void:
	var P = principal
	var especie := str(o.get("especie", ""))
	if not Datos.alimanas.has(especie):
		await P.decir("La cesta está vacía.")
		return
	var f: Dictionary = Datos.alimanas[especie]
	if Partida.bandera("inicial_elegido"):
		await P.decir("%s duerme hecha un ovillo. Ya tienes compañera de viaje." % f["nombre"])
		return
	if not Partida.bandera("hablo_profesora_cestas"):
		Partida.poner_bandera("hablo_profesora_cestas")
	await P.decir("En la cesta hay una cría: %s. %s, alimaña de tipo %s." % [f["nombre"], f["nombre_comun"], Datos.nombre_tipo(f["tipo"]).to_lower()])
	var op: int = await P.elegir("¿Te llevas a %s?" % f["nombre"], ["Sí", "No"], true)
	if op != 0:
		return
	Partida.aniadir(Alimana.crear(especie, int(Datos.cfg("nivel_inicial", 5))))
	Partida.poner_bandera("inicial_elegido")
	Partida.datos["banderas"]["inicial"] = especie
	var redes := int(Datos.cfg("redes_iniciales", 0))
	var ung := int(Datos.cfg("unguentos_iniciales", 3))
	var perras := int(Datos.cfg("perras_iniciales", 0))
	Partida.sumar("red", redes)
	Partida.sumar("unguento", ung)
	Partida.sumar("perras", perras)
	var especiales: Array = Partida.dar_especiales()
	var regalo: Array = []
	if redes > 0:
		regalo.append("%d redes de captura" % redes)
	if ung > 0:
		regalo.append("%d ungüentos" % ung)
	if perras > 0:
		regalo.append("%d perras para tus gastos" % perras)
	var texto: Array = ["¡%s se viene contigo!" % f["nombre"]]
	if not regalo.is_empty():
		texto.append("Profesora Encina: Buena elección. Toma: %s." % ", ".join(regalo))
	if not especiales.is_empty():
		texto.append("Y llévate esto también: %s." % ", ".join(especiales).to_lower())
	await P.decir(texto)
	# Si la Profesora tiene una misión que dar, la da ahora mismo.
	await Misiones.al_hablar(P, {"id": "profesora"})

func _guion_ayudante() -> void:
	var P = principal
	if not Partida.bandera("inicial_elegido"):
		await P.decir("Ayudante: La profesora te espera junto a la mesa de las cestas.")
		return
	var precio := int(Datos.articulo("red").get("precio", 10))
	if Partida.tiene_cuaderno() and Partida.cuantos("red") + Partida.cuantos("red_fina") == 0 and Partida.cuantos("perras") < precio:
		Partida.sumar("red", 2)
		await P.decir("Ayudante: ¿Sin redes y sin perras? Toma estas dos, que estaban para tirar. Y véncele a algún guarda del coto, que pagan bien.")
	else:
		await P.decir("Ayudante: El arca de la doctora Blanco también se abre desde aquí. Las alimañas que no te quepan en el equipo, aquí están bien cuidadas.")
	await _arca()

## El arca: las alimañas que no caben en el equipo. Se abre en el laboratorio y en el puesto de la Dra. Blanco.
func _arca() -> void:
	var P = principal
	var caja: Array = Partida.datos["caja"]
	var equipo: Array = Partida.datos["equipo"]
	while not caja.is_empty():
		var nombres: Array = []
		for ind in caja:
			nombres.append("%s  Nv %d" % [Alimana.nombre(ind), ind["nivel"]])
		nombres.append("Dejarlo así")
		var k: int = await P.elegir("En el arca hay %d de tus alimañas. ¿Te llevas alguna?" % caja.size(), nombres, true, nombres.size() - 1)
		if k < 0 or k >= caja.size():
			break
		var elegida: Dictionary = caja[k]
		if equipo.size() < 6:
			caja.remove_at(k)
			equipo.append(elegida)
			await P.decir("%s vuelve a tu equipo." % Alimana.nombre(elegida))
		else:
			await P.decir("Tu equipo está completo. Elige quién se queda en el arca en su lugar.")
			var i: int = await P.ver_equipo("dejar", 0)
			if i < 0:
				continue
			caja[k] = equipo[i]
			equipo[i] = elegida
			Alimana.curar(caja[k])
			await P.decir("%s se queda en el arca y %s vuelve contigo." % [Alimana.nombre(caja[k]), Alimana.nombre(elegida)])

## Tienda: artículos, precios y lo que dice quien vende están en datos/tienda.json.
func _guion_tienda() -> void:
	var P = principal
	var t: Dictionary = Datos.tienda
	var txt: Dictionary = t.get("textos", {})
	var moneda := str(t.get("moneda", "perras"))
	var arts: Array = t.get("articulos", [])
	await P.decir(str(txt.get("entrar", "¿Qué va a ser?")))
	var sel := 0
	var comprados := {}
	while true:
		var ops: Array = []
		for a in arts:
			ops.append("%s · %d" % [a["nombre"], int(a["precio"])])
		ops.append("Nada más")
		var k: int = await P.elegir("¿Qué te llevas? Tienes %d %s." % [Partida.cuantos("perras"), moneda], ops, true, sel)
		if k < 0 or k >= arts.size():
			break
		sel = k
		var a: Dictionary = arts[k]
		var id := str(a["id"])
		if str(a.get("necesita_bandera", "")) != "" and not Partida.bandera(str(a["necesita_bandera"])):
			await P.decir(str(txt.get("sin_bandera", "Eso todavía no te lo puedo vender.")))
			continue
		if Partida.cuantos("perras") < int(a["precio"]):
			await P.decir(str(txt.get("sin_dinero", "No te llega.")))
			continue
		Partida.sumar("perras", -int(a["precio"]))
		Partida.sumar(id, 1)
		print("TIENDA compra ", id, " quedan ", Partida.cuantos("perras"))
		var frase := str(txt.get("otra", "Otra."))
		if not comprados.has(id):
			frase = str(txt.get("compra_" + id, txt.get("compra", "Aquí tienes.")))
		comprados[id] = true
		await P.decir([frase, "Compras: %s. Llevas %d. %s" % [a["nombre"], Partida.cuantos(id), str(a.get("descripcion", ""))]])
	await P.decir(str(txt.get("salir", "Hasta luego.")))
	Partida.guardar_solo()

## Combate fijo contra alguien del mapa (un guarda, un animal que cierra el paso). No se puede capturar ni huir.
## Al vencer queda la bandera «vencido_<id>» y, si el objeto lo dice, se cobran perras.
## La alimaña de un combate fijo. «ataques: embestida | cornada» en el mapa le pone esos ataques en vez de los de su ficha.
func rival_de(o: Dictionary) -> Dictionary:
	var rival := Alimana.crear(str(o.get("especie", "")), int(o.get("nivel", 5)))
	if str(o.get("mote", "")) != "":
		rival["mote"] = str(o["mote"])
	var propios: Array = []
	for a in str(o.get("ataques", "")).split("|"):
		if Datos.ataques.has(a.strip_edges()):
			propios.append(a.strip_edges())
	if not propios.is_empty():
		rival["ataques"] = propios
	if str(o.get("entrada", "")) != "":
		rival["entrada"] = str(o["entrada"])  # cómo entra en combate: «coto» (por defecto) o «jefe»
	return rival

## «a | b» o ["a", "b"] -> ["a", "b"]
func _trozos(v) -> Array:
	if v is Array:
		return v
	var r: Array = []
	for t in str(v).split("|"):
		if t.strip_edges() != "":
			r.append(t.strip_edges())
	return r

## Las alimañas que salen detrás de la primera en un combate fijo: «equipo: especie:nivel:Mote | especie:nivel:Mote».
func _reserva_de(o: Dictionary) -> Array:
	var r: Array = []
	for t in _trozos(o.get("equipo", "")):
		var p: PackedStringArray = str(t).split(":")
		if p.size() >= 2 and Datos.alimanas.has(p[0].strip_edges()):
			var ind := Alimana.crear(p[0].strip_edges(), int(p[1]))
			if p.size() >= 3 and p[2].strip_edges() != "":
				ind["mote"] = p[2].strip_edges()
			# «ataques:» vale para todas las del combate, no solo para la primera.
			var propios: Array = []
			for at in str(o.get("ataques", "")).split("|"):
				if Datos.ataques.has(at.strip_edges()):
					propios.append(at.strip_edges())
			if not propios.is_empty():
				ind["ataques"] = propios
			r.append(ind)
	return r

func _guion_combate(o: Dictionary) -> void:
	var P = principal
	var b := "vencido_" + str(o.get("id", ""))
	if Partida.bandera(b):
		await P.decir(o.get("texto_despues", ["..."]))
		return
	await P.decir(o.get("texto", ["..."]))
	if Partida.primera_en_pie() < 0:
		await P.decir("Tus alimañas no están para combatir.")
		return
	var rival := rival_de(o)
	var captura: bool = str(o.get("captura", "")) == "si"
	var res: String = await P.combatir(rival, false, str(o.get("aviso_red", "")), str(o.get("al_perder", "")), {"reserva": _reserva_de(o), "frases": _trozos(o.get("texto_entre", "")), "captura": captura})
	if captura:
		# Combate para capturar, marcar y soltar: debilitarla no vale.
		if res == "victoria":
			await P.decir(_trozos(o.get("texto_debilitado", "Se sacude y se aparta. Para esto hace falta la red.")))
		if res != "captura":
			return
		if str(o.get("marca", "")) != "":
			Partida.poner_marca(str(o.get("especie", "")), str(o["marca"]))
	elif res != "victoria":
		return
	Partida.poner_bandera(b)
	print("COMBATE vencido ", o.get("id", ""))
	var texto: Array = (o.get("texto_gana", []) as Array).duplicate()
	var premio := int(o.get("perras", 0))
	if premio > 0:
		Partida.sumar("perras", premio)
		texto.append("Recibes %d perras." % premio)
	if not texto.is_empty():
		await P.decir(texto)
	Partida.guardar_solo()

# ---------------------------------------------------------------- pintar

func camara() -> Vector2:
	var tam := Vector2(ancho, alto) * T
	var c := pos_visual + Vector2(T, T) / 2.0 - pantalla / 2.0
	for eje in 2:
		if tam[eje] <= pantalla[eje]:
			c[eje] = (tam[eje] - pantalla[eje]) / 2.0
		else:
			c[eje] = clampf(c[eje], 0.0, tam[eje] - pantalla[eje])
	return c.round()

func _pintar_casilla(l: String, p: Vector2) -> void:
	var c: Dictionary = Datos.casillas.get(l, {})
	if c.has("base"):
		_pintar_casilla(c["base"], p)
	var tex := Arte.textura(str(c.get("sprite", "")))
	if tex != null:
		draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
	else:
		draw_rect(Rect2(p, Vector2(T, T)), Color(str(c.get("color", "ff00ff"))))

## Número fijo para cada casilla: el mismo adorno sale siempre en el mismo sitio.
func _azar(x: int, y: int, sal: int = 0) -> int:
	return abs((x * 73856093) ^ (y * 19349663) ^ ((sal + mapa_id.hash()) * 83492791)) % 100

func _es_agua(x: int, y: int) -> bool:
	return casilla(x, y).get("agua", false)

func _pintar_jugador(pj: Vector2) -> void:
	var nombre_sprite := "personas/jugador_lado" if dir in ["izquierda", "derecha"] else "personas/jugador_" + dir
	var tj := Arte.textura(nombre_sprite)
	if tj != null:
		UI.sprite(self, tj, pj, float(T) / tj.get_width(), dir == "derecha")
	else:
		draw_rect(Rect2(pj + Vector2(10, 4), Vector2(T - 20, T - 8)), Color("3f8fc0"))
		draw_rect(Rect2(pj + Vector2(8, 0), Vector2(T - 16, 12)), Color("e0a030"))

## Adornos que no están en el mapa: matas, flores y piedras en la hierba; orilla de arena, juncos,
## nenúfares y rocas en el agua. Salen de la posición de la casilla, no hay que colocarlos a mano.
func _adornar(l: String, x: int, y: int, p: Vector2) -> void:
	var c: Dictionary = Datos.casillas.get(l, {})
	var adornos: Array = c.get("adornos", [])
	if not adornos.is_empty():
		var tirada := _azar(x, y)
		for a in adornos:
			tirada -= int(a.get("de_cada_100", 0))
			if tirada < 0:
				var tex := Arte.textura(str(a.get("sprite", "")))
				if tex != null and not (a.get("lejos_de_orilla", false) and _toca_tierra(x, y)):
					draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
				break
	if not c.get("agua", false):
		return
	# Orilla: franja de arena con entrantes, por cada lado que da a tierra.
	var arena := Color("e6cfa3")
	var borde := Color("c9a26b")
	var px := T / 16.0
	for lado in 4:
		var v: Vector2i = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)][lado]
		if _es_agua(x + v.x, y + v.y) or casilla(x + v.x, y + v.y).is_empty() or _es_puente(x + v.x, y + v.y):
			continue
		for k in 4:
			var hondo := px * (3 + (_azar(x * 4 + k, y * 4 + lado, 9) % 3))
			var r: Rect2
			match lado:
				0: r = Rect2(p.x + k * 4 * px, p.y, 4 * px, hondo)
				1: r = Rect2(p.x + k * 4 * px, p.y + T - hondo, 4 * px, hondo)
				2: r = Rect2(p.x, p.y + k * 4 * px, hondo, 4 * px)
				_: r = Rect2(p.x + T - hondo, p.y + k * 4 * px, hondo, 4 * px)
			draw_rect(r.grow(px) .intersection(Rect2(p, Vector2(T, T))), borde)
			draw_rect(r, arena)
	# Esquinas: tierra solo en diagonal.
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			if _es_agua(x + dx, y) and _es_agua(x, y + dy) and not _es_agua(x + dx, y + dy) and not casilla(x + dx, y + dy).is_empty():
				var q := Rect2(p.x + (T - 4 * px if dx > 0 else 0.0), p.y + (T - 4 * px if dy > 0 else 0.0), 4 * px, 4 * px)
				draw_rect(q, borde)
				draw_rect(Rect2(q.position + Vector2(px if dx > 0 else 0.0, px if dy > 0 else 0.0), q.size - Vector2(px, px)), arena)
	if _toca_tierra(x, y) and _azar(x, y, 3) < int(c.get("juncos_de_cada_100", 0)):
		var tj := Arte.textura("casillas/junco")
		if tj != null:
			draw_texture_rect(tj, Rect2(p, Vector2(T, T)), false)
	# Debajo de un puente de piedra se ven sus arcos sobre el agua.
	if _es_puente(x, y - 1):
		var ta := Arte.textura("casillas/arcos_puente")
		if ta != null:
			draw_texture_rect(ta, Rect2(p, Vector2(T, T)), false)

func _es_puente(x: int, y: int) -> bool:
	return casilla(x, y).get("puente", false)

func _toca_tierra(x: int, y: int) -> bool:
	for v in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if not _es_agua(x + v.x, y + v.y) and not casilla(x + v.x, y + v.y).is_empty() and not _es_puente(x + v.x, y + v.y):
			return true
	return false

## Letra para pintar: en exteriores, fuera del mapa hay árboles; pero el camino de una salida sigue recto
## hasta el borde de la pantalla, para que la salida no sea un hueco entre copas.
func _letra_vista(x: int, y: int) -> String:
	var l := letra(x, y)
	if l == "" and not bool(mapa.get("interior", false)):
		var cx := clampi(x, 0, ancho - 1)
		var cy := clampi(y, 0, alto - 1)
		if (cx == x or cy == y) and _en_salida.has(Vector2i(cx, cy)):
			return letra(cx, cy)
		return "E"
	return l

## Hacia dónde sale del mapa una salida pegada al borde ("" si no está en el borde, como la puerta de una casa).
func lado_de_salida(x: int, y: int) -> String:
	if y >= alto - 1:
		return "abajo"
	if y <= 0:
		return "arriba"
	if x <= 0:
		return "izquierda"
	if x >= ancho - 1:
		return "derecha"
	return ""

## La flecha de la misión girada: 0 derecha, 1 abajo a la derecha, 2 abajo... 7 arriba a la derecha.
func _flecha(k: int) -> Texture2D:
	if _flechas.is_empty():
		_flechas.resize(8)
		var bases := {0: Arte.textura("iconos/flecha_guia"), 7: Arte.textura("iconos/flecha_guia_diag")}
		for primera in bases:
			if bases[primera] == null:
				continue
			var img: Image = bases[primera].get_image()
			for giro in 4:
				_flechas[(primera + giro * 2) % 8] = ImageTexture.create_from_image(img)
				img = img.duplicate()
				img.rotate_90(CLOCKWISE)
	return _flechas[posmod(k, 8)]

## Pinta una textura centrada en c con el lado pedido, a píxeles enteros de pantalla (transformación sin el acercamiento).
func _pintar_icono(tex: Texture2D, c: Vector2, lado: float, tinte: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var l := UI.lado_entero(float(tex.get_width()), lado)
	var p := ((c - Vector2(l, l) / 2.0) * UI.factor).round() / UI.factor
	draw_texture_rect(tex, Rect2(p, Vector2(l, l * tex.get_height() / tex.get_width())), false, tinte)

## Cartelitos con nombre encima de los carteles que llevan «rotulo:» en el mapa (los de las salidas).
func _pintar_rotulos_de_carteles(cam: Vector2, margen_arriba: float = 4.0) -> void:
	var z: float = scale.x
	var vista := pantalla * z
	var tam := int(roundf(14.0 * z))   # letra pequeña, en proporción a la casilla
	var alto_r := tam + 12.0
	for o in mapa.get("objetos", []):
		var nombre := str(o.get("rotulo", ""))
		if nombre == "" or str(o.get("tipo", "")) == "invisible" or not objeto_visible(o):
			continue
		var arriba := (Vector2(o["x"], o["y"]) * T - cam) * z   # esquina de la casilla, en pantalla
		if arriba.x < 0.0 or arriba.y < 0.0 or arriba.x + T * z > vista.x or arriba.y + T * z > vista.y:
			continue   # el cartel no se ve entero: sin rótulo suelto en el borde
		var w := UI.ancho_texto(nombre, tam) + 20.0
		var r := Rect2(arriba.x + T * z / 2.0 - w / 2.0, arriba.y - alto_r + 4.0, w, alto_r)
		# Va debajo del cartel si arriba taparía al jugador, a alguien, o quedaría tras el nombre del mapa y el botón Menú.
		var gente_arriba: bool = jy == int(o["y"]) - 1 and absi(jx - int(o["x"])) <= 2
		for k in [-1, 0, 1]:
			var v = objeto_en(int(o["x"]) + k, int(o["y"]) - 1)
			if v != null and objeto_visible(v):
				gente_arriba = true
		if r.position.y < margen_arriba or gente_arriba:
			r.position.y = arriba.y + T * z - 4.0
		r.position.x = clampf(r.position.x, 4.0, maxf(4.0, vista.x - w - 4.0))
		r.position = (r.position * UI.factor).round() / UI.factor
		UI.panel(self, r, UI.PAPEL, UI.TINTA, 3)
		UI.texto(self, r.position + Vector2(10, 3), nombre, tam)

## En las casas, una flecha en el felpudo: por ahí se sale.
func _pintar_salidas_interior(cam: Vector2) -> void:
	for c in _en_salida:
		var k: int = {"derecha": 0, "abajo": 2, "izquierda": 4, "arriba": 6}.get(lado_de_salida(c.x, c.y), -1)
		var tex: Texture2D = _flecha(k) if k >= 0 else null
		if tex == null:
			continue
		var kp: float = scale.x * UI.factor
		var lado: float = maxf(1.0, roundf(22.0 * kp / tex.get_width())) * tex.get_width() / kp
		var p := Vector2(c) * T - cam + Vector2(T - lado, T - lado) / 2.0
		p = (p * kp).round() / kp
		draw_texture_rect(tex, Rect2(p, Vector2(lado, lado)), false)

## Flecha de la misión: en el borde de la pantalla, hacia la salida que lleva al siguiente paso; si el paso está
## a la vista (una persona, una puerta), encima de él. Se apaga en el menú. Se pinta sin el acercamiento del mapa.
func _pintar_guia(cam: Vector2, margen_arriba: float) -> void:
	if not Partida.guia_activa() or bloqueado or principal == null or not principal.pila.is_empty():
		return
	var g: Dictionary = Misiones.guia(mapa_id, jx, jy)
	if g.is_empty():
		return
	var z: float = scale.x
	var vista := pantalla * z
	var medio := Vector2(T, T) * z / 2.0
	var meta := (Vector2(int(g["x"]), int(g["y"])) * T - cam) * z + medio
	var yo := (pos_visual - cam) * z + medio
	var lado := 33.0
	var en_borde: bool = str(g.get("clase", "")) == "salida" and lado_de_salida(int(g["x"]), int(g["y"])) != ""
	if not en_borde and Rect2(Vector2.ZERO, vista).grow(-T * z / 2.0).has_point(meta):
		# A la vista: una flecha hacia abajo sobre la persona, la puerta o la casilla.
		var c := Vector2(meta.x, maxf(margen_arriba, meta.y - T * z - 6.0))
		_pintar_icono(_flecha(2), c, lado)
		return
	var v := meta - yo
	if en_borde:
		# Las salidas del borde del mapa: la flecha mira hacia fuera, más allá de la salida.
		v += Vector2(VEC[lado_de_salida(int(g["x"]), int(g["y"]))]) * T * z * 2.0
	if v.length() < 1.0:
		return
	var caja := Rect2(44.0, margen_arriba, vista.x - 88.0, vista.y - margen_arriba - 44.0)
	var centro := Vector2(clampf(yo.x, caja.position.x, caja.end.x), clampf(yo.y, caja.position.y, caja.end.y))
	# Punto donde la recta del jugador a la meta corta el borde de la caja.
	var t := INF
	if v.x > 0.0:
		t = minf(t, (caja.end.x - centro.x) / v.x)
	elif v.x < 0.0:
		t = minf(t, (caja.position.x - centro.x) / v.x)
	if v.y > 0.0:
		t = minf(t, (caja.end.y - centro.y) / v.y)
	elif v.y < 0.0:
		t = minf(t, (caja.position.y - centro.y) / v.y)
	var punto := centro + v * t
	_pintar_icono(_flecha(int(roundf(v.angle() / (PI / 4.0)))), punto, lado)

func _es_edificio(x: int, y: int) -> bool:
	var l := letra(x, y)
	return l != "" and "T#PW".contains(l)

## Casas: línea oscura por fuera y alero donde acaba el tejado. Caminos: esquinas redondeadas contra la hierba.
func _perfilar(l: String, x: int, y: int, p: Vector2) -> void:
	var px := T / 16.0
	if l != "" and "T#PW".contains(l):
		var tinta := Color("14201b")
		if l == "T" and letra(x, y + 1) != "T":
			draw_rect(Rect2(p.x, p.y + T - 3 * px, T, 2 * px), Color("9c2d22"))
			draw_rect(Rect2(p.x, p.y + T - px, T, px), tinta)
		if not _es_edificio(x - 1, y):
			draw_rect(Rect2(p.x, p.y, px, T), tinta)
		if not _es_edificio(x + 1, y):
			draw_rect(Rect2(p.x + T - px, p.y, px, T), tinta)
		if not _es_edificio(x, y - 1):
			draw_rect(Rect2(p.x, p.y, T, px), tinta)
		if not _es_edificio(x, y + 1):
			draw_rect(Rect2(p.x, p.y + T - px, T, px), tinta)
	elif l == ",":
		var hierba := Color("74c365")
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				if _es_hierba(x + dx, y) and _es_hierba(x, y + dy):
					var ex := p.x + (T - px if dx > 0 else 0.0)
					var ey := p.y + (T - px if dy > 0 else 0.0)
					draw_rect(Rect2(p.x + (T - 3 * px if dx > 0 else 0.0), ey, 3 * px, px), hierba)
					draw_rect(Rect2(ex, p.y + (T - 3 * px if dy > 0 else 0.0), px, 3 * px), hierba)
					draw_rect(Rect2(p.x + (T - 2 * px if dx > 0 else 0.0), p.y + (T - 2 * px if dy > 0 else 0.0), 2 * px, 2 * px), hierba)

func _es_hierba(x: int, y: int) -> bool:
	var l := letra(x, y)
	return l != "" and ".fjrbEviyGntu".contains(l)

func _draw() -> void:
	if not bool(mapa.get("interior", false)):
		draw_rect(Rect2(Vector2.ZERO, pantalla), Color("1f4a2c"))  # más allá del mapa, arboleda
	if ancho == 0:
		return
	var cam := camara()
	var exterior: bool = not bool(mapa.get("interior", false))
	# En exteriores, lo que queda fuera del mapa también se pinta: es arboleda.
	var x0: int = int(floor(cam.x / T)) if exterior else max(0, int(floor(cam.x / T)))
	var y0: int = int(floor(cam.y / T)) if exterior else max(0, int(floor(cam.y / T)))
	var x1: int = int((cam.x + pantalla.x) / T) if exterior else min(ancho - 1, int((cam.x + pantalla.x) / T))
	var y1: int = int((cam.y + pantalla.y) / T) if exterior else min(alto - 1, int((cam.y + pantalla.y) / T))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var l := _letra_vista(x, y)
			var p := Vector2(x, y) * T - cam
			if exterior and Datos.casillas.get(l, {}).get("alto", false):
				_pintar_casilla(str(Datos.casillas[l].get("base", ".")), p)  # el árbol se pinta luego, por filas
			else:
				_pintar_casilla(l, p)
			if exterior:
				_adornar(l, x, y, p)
				_perfilar(l, x, y, p)
	if not exterior:
		_pintar_salidas_interior(cam)
	for o in mapa.get("objetos", []):
		var tipo := str(o.get("tipo", ""))
		if tipo == "invisible" or not objeto_visible(o):
			continue
		var p := Vector2(o["x"], o["y"]) * T - cam
		var ruta := str(o.get("sprite", "casillas/cartel" if tipo == "cartel" else ""))
		var tex := Arte.textura(ruta)
		if tex != null:
			draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
		else:
			draw_rect(Rect2(p + Vector2(8, 4), Vector2(T - 16, T - 8)), Color("e6cfa3") if tipo == "cartel" else Color("8a5a9a"))
		if Misiones.marca(o) != "":
			# Aviso amarillo sobre la cabeza: tiene una misión que dar o se le puede entregar una.
			var c := p + Vector2(T / 2.0, -T * 0.22)
			draw_circle(c, T * 0.26, UI.TINTA)
			draw_circle(c, T * 0.2, UI.OCRE)
			draw_rect(Rect2(c + Vector2(-T * 0.04, -T * 0.13), Vector2(T * 0.08, T * 0.15)), UI.TINTA)
			draw_rect(Rect2(c + Vector2(-T * 0.04, T * 0.06), Vector2(T * 0.08, T * 0.07)), UI.TINTA)
	# Árboles y jugador, de arriba abajo: lo de más abajo tapa a lo de más arriba.
	var pj := pos_visual - cam
	var fila_j := int(ceil(pos_visual.y / T - 0.001))
	var pintado := false
	for y in range(y0, y1 + 2):
		if exterior:
			for x in range(x0 - 1, x1 + 2):
				var c: Dictionary = Datos.casillas.get(_letra_vista(x, y), {})
				if not c.get("alto", false):
					continue
				var tex := Arte.textura(str(c.get("sprite", "")))
				if tex == null:
					continue
				var grande: float = T * (1.3 + 0.12 * (_azar(x, y, 5) % 3))
				var kp: float = scale.x * UI.factor  # píxeles de pantalla por unidad del mapa
				if kp > 0.0 and tex != null:
					grande = maxf(1.0, roundf(grande * kp / tex.get_width())) * tex.get_width() / kp  # cada punto de la copa, un número entero de píxeles
				var base := Vector2(x, y) * T - cam + Vector2(T / 2.0, T)
				draw_texture_rect(tex, Rect2(base - Vector2(grande / 2.0, grande), Vector2(grande, grande)), false)
		if y == fila_j:
			_pintar_jugador(pj)
			pintado = true
	if not pintado:
		_pintar_jugador(pj)
	# La hierba alta tapa los pies
	if not moviendo and casilla(jx, jy).get("encuentro", false):
		var th := Arte.textura(str(casilla(jx, jy).get("sprite", "")))
		if th != null:
			var tw := th.get_size()
			draw_texture_rect_region(th, Rect2(pj + Vector2(0, T * 0.62), Vector2(T, T * 0.38)), Rect2(0, tw.y * 0.62, tw.x, tw.y * 0.38))
	if not mapa.get("interior", false) and Datos.es_de_noche():
		draw_rect(Rect2(Vector2.ZERO, pantalla), Color(0.04, 0.07, 0.28, 0.42))
	var rot := str(mapa.get("rotulo", ""))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / scale)  # el rótulo no crece con el acercamiento del mapa
	var fijo: bool = principal != null and principal.panel != null and principal.panel.visible
	_pintar_rotulos_de_carteles(cam, 112.0 if fijo or rotulo_t > 0.0 else 4.0)
	if Nube.creador:
		UI.texto(self, Vector2(10, pantalla.y * scale.y - 30), "Modo creador", 20, UI.PAPEL)
	_pintar_guia(cam, 112.0 if fijo or rotulo_t > 0.0 else 44.0)
	if rot != "" and (rotulo_t > 0.0 or fijo):
		var tam := 34
		var w := UI.ancho_texto(rot, tam) + 104
		var caja := StyleBoxFlat.new()
		caja.bg_color = UI.PAPEL
		caja.border_color = UI.TINTA
		caja.set_border_width_all(5)
		caja.set_corner_radius_all(16)
		draw_style_box(caja, Rect2(16, 16, w, 76))
		UI.sprite(self, Arte.textura("iconos/bellota"), Vector2(34, 30), 4.0)
		UI.texto(self, Vector2(88, 32), rot, tam)
