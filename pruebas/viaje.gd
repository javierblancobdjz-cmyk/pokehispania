extends Node
## Prueba del recorrido y las primeras misiones (encargos 3 y 3B): tienda, Vegas, Mérida, Siberia, jaral,
## claro del venado, perro del cazador y mapa de la región.
## Uso: godot --headless --path . -- --prueba=res://pruebas/viaje.gd --guardado=<copia de la partida que deja humo.gd>
## Parte de una partida con la inicial, el Cuaderno ya recibido y el jugador en las Vegas.
## Anda de verdad por las salidas de los mapas y habla de verdad con la gente; para no depender de la suerte,
## se coloca junto a cada persona y sube de nivel al equipo antes del venado (se dice en cada paso).

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")

var P
var M
var fallos := 0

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

func arriba():
	return P.pila.back() if not P.pila.is_empty() else null

func con_opciones() -> bool:
	var t = arriba()
	return t is Dialogo and not t.opciones.is_empty() and t._ultima()

## Pasa textos hasta que no quede nada en pantalla o haya que elegir algo.
func pasar_textos() -> void:
	for i in 600:
		await cuadros(2)
		if con_opciones():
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

## Se pone debajo de la persona de ese id, mirándola, y le habla.
func hablar_con(id: String) -> void:
	var p: Dictionary = Datos.personas[id]
	M.cargar_mapa(p["mapa"], int(p["x"]), int(p["y"]) + 1, "arriba")
	await cuadros(2)
	P.pulsar("aceptar")
	await pasar_textos()

## Da un paso de verdad desde esa casilla (para cruzar una salida) y pasa los textos que salten.
func paso_desde(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(2)
	M.sin_encuentros = 9
	M.mover(d)
	await pasar_textos()

## Lleva un combate hasta el final atacando siempre. Devuelve el resultado.
func combatir() -> String:
	var c = null
	for n in P.pila:
		if n is Combate:
			c = n
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 4000:
		if res[0] != "":
			break
		if con_opciones():
			await elige(0)  # Luchar, y luego el primer ataque
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	await pasar_textos()
	return res[0]

func _flores(mapa: String) -> Dictionary:
	var f: Array = Datos.mapa(mapa)["filas"]
	return {"arriba": str(f[1])[5], "izquierda": str(f[4])[1], "derecha": str(f[4])[11]}

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	ok(not Partida.datos["equipo"].is_empty() and Partida.tiene_cuaderno() and Misiones.estado("cuaderno_dra_blanco") == "hecha", "partida de partida: con equipo, Cuaderno y misión 1 cumplida (lo hace la prueba humo.gd andando)")

	# ---- mapa de la región, antes de conocer Mérida
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	ok(reg.sitio_actual() == "vegas", "región: el punto actual es las Vegas (%s)" % reg.sitio_actual())
	ok(reg.visitado("badajoz") and reg.se_puede_viajar("badajoz"), "región: Badajoz está visitado y se puede viajar")
	ok(not reg.visitado("merida") and not reg.se_puede_viajar("merida") and not reg.se_puede_viajar("siberia"), "región: Mérida y la Siberia, sin visitar, no dejan viajar")
	reg.sel = reg.orden.find("merida")
	var emitido := [false]
	reg.cerrado.connect(func(_v): emitido[0] = true)
	reg.entrada("aceptar")
	ok(not emitido[0] and reg.aviso != "", "región: pedir viaje a un sitio sin visitar no viaja y lo dice: «%s»" % reg.aviso)
	ok(not reg.se_puede_viajar("caceres"), "región: Cáceres sale en el mapa pero no se puede viajar (sin dibujar)")
	P.cerrar(reg)
	P.ver_region()  # como desde el menú
	await cuadros(3)
	var r2 = arriba()
	r2.sel = r2.orden.find("badajoz")
	r2.entrada("aceptar")
	await cuadros(4)
	# desde el 15-12 (PLANO-CIUDADES) elegir el sitio abre su plano, y se viaja con «Viajar aquí»
	var su_plano = P.pila.back() if not P.pila.is_empty() else null
	if su_plano != null and su_plano.has_method("rect_mapa"):
		var era_creador: bool = Nube.creador
		Nube.creador = true  # viajar por el mapa es solo del creador (DENSIDAD-Y-BICI, 15-12)
		su_plano.pulsa("viajar")
		Nube.creador = era_creador
	await cuadros(4)
	ok(M.mapa_id == "badajoz" and M.jx == 51 and M.jy == 21, "región: viajar a Badajoz deja al jugador en su entrada (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])

	# ---- tienda
	var sal_directa := false
	for s in Datos.mapa("badajoz")["salidas"]:
		if s["a"] == "siberia":
			sal_directa = true
	ok(not sal_directa, "ya no hay paso directo de Badajoz a la Siberia")
	await paso_desde("badajoz", 63, 21, "arriba")
	ok(M.mapa_id == "tienda", "la casa del centro de Badajoz tiene puerta y es la tienda (mapa: %s)" % M.mapa_id)
	Partida.datos["banderas"].erase("cuaderno")
	Partida.datos["objetos"]["perras"] = 30
	var redes: int = Partida.cuantos("red")
	var ung: int = Partida.cuantos("unguento")
	await hablar_con("tia_paca")
	ok(con_opciones(), "la tía Paca enseña lo que vende")
	await elige(0)  # red de esparto, sin cuaderno
	await pasar_textos()
	ok(Partida.cuantos("red") == redes and Partida.cuantos("perras") == 30, "sin Cuaderno, la tía Paca no vende redes")
	await elige(2)  # ungüento
	await pasar_textos()
	ok(Partida.cuantos("unguento") == ung + 1 and Partida.cuantos("perras") == 22, "ungüento sí vende desde el principio, y el dinero baja (30 → %d)" % Partida.cuantos("perras"))
	Partida.poner_bandera("cuaderno")
	await elige(0)
	await pasar_textos()
	ok(Partida.cuantos("red") == redes + 1 and Partida.cuantos("perras") == 12, "con el Cuaderno, vende redes (quedan %d perras)" % Partida.cuantos("perras"))
	await elige(1)  # red fina, 25 perras: no llega
	await pasar_textos()
	ok(Partida.cuantos("red_fina") == 0 and Partida.cuantos("perras") == 12, "sin dinero bastante, no deja comprar")
	await elige(4)  # nada más
	await pasar_textos()

	# ---- andando: Badajoz → Vegas → Mérida → Siberia
	await paso_desde("badajoz", 76, 61, "derecha")
	ok(M.mapa_id == "vegas", "de Badajoz, por el este, se llega andando a las Vegas (%s)" % M.mapa_id)
	ok(Datos.personas["dra_blanco"]["mapa"] == "vegas", "la Dra. Blanco está en las Vegas")
	ok(Misiones.estado("ovejas_en_la_calzada") == "", "la misión de las ovejas no ha empezado antes de llegar a Mérida")
	await paso_desde("vegas", 24, 7, "derecha")
	ok(M.mapa_id == "merida", "de las Vegas se llega andando a Mérida (%s)" % M.mapa_id)
	ok(Misiones.estado("ovejas_en_la_calzada") == "activa", "al entrar en Mérida empieza sola «Ovejas en la calzada»")
	ok(not M.transitable(26, 5) and M.objeto_en(25, 1) == null, "las ovejas tapan la calzada del norte y el cartel de la Vía de la Plata aún no está")
	await paso_desde("merida", 46, 15, "derecha")
	ok(M.mapa_id == "siberia" and M.jx == 1, "de Mérida, por el este, se llega andando a la Siberia (%s)" % M.mapa_id)
	ok(M.objeto_en(10, 21) != null, "la entrada al jaral está cerrada con cadena antes de hablar con el pastor")

	# ---- misión 2 y 3
	var perras: int = Partida.cuantos("perras")
	await hablar_con("tio_anselmo")
	ok(Misiones.estado("ovejas_en_la_calzada") == "hecha" and Partida.bandera("jaral_abierto") and Partida.cuantos("perras") == perras + 15, "hablar con el tío Anselmo cumple la misión 2, da 15 perras y abre el jaral")
	ok(Misiones.estado("cencerro_del_manso") == "activa", "en la misma conversación Anselmo da «El cencerro del manso»")
	await hablar_con("tio_anselmo")
	ok(Misiones.estado("cencerro_del_manso") == "activa", "sin el cencerro, Anselmo sigue esperando")

	# ---- guardas del coto: se gana dinero
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	print("       (la prueba sube el equipo a nivel 30 para no depender de la suerte en los combates)")
	perras = Partida.cuantos("perras")
	var pg: Dictionary = Datos.personas["guarda_coto"]
	M.cargar_mapa("siberia", int(pg["x"]), int(pg["y"]) + 1, "arriba")
	await cuadros(2)
	P.pulsar("aceptar")
	await pasar_textos()
	var rg: String = await combatir()
	ok(rg == "victoria" and Partida.cuantos("perras") == perras + 30 and Partida.bandera("vencido_guarda_coto"), "vencer al guarda del coto da 30 perras (%s; %d → %d)" % [rg, perras, Partida.cuantos("perras")])
	await hablar_con("guarda_coto")
	ok(Partida.cuantos("perras") == perras + 30, "el guarda ya vencido no vuelve a pagar")

	# ---- jaral
	ok(M.objeto_en(10, 21) == null or M.mapa_id != "siberia", "preparado para entrar al jaral")
	M.cargar_mapa("siberia", 10, 20, "abajo")
	await cuadros(2)
	ok(M.objeto_en(10, 21) == null, "con la misión 2 cumplida, la cadena del jaral ya no está")
	await paso_desde("siberia", 10, 21, "abajo")
	ok(M.mapa_id == "jaral_1", "por el sur de la Siberia se entra al jaral (%s)" % M.mapa_id)
	ok(M.jx == 6 and M.jy == 1 and M.dir == "abajo", "se entra al jaral por ARRIBA, mirando hacia dentro: seguir bajando no te saca (%d,%d %s)" % [M.jx, M.jy, M.dir])
	ok(int(Partida.datos.get("lab_vueltas", -1)) == 0, "al entrar desde la Siberia, las vueltas del jaral empiezan en 0")
	await paso_desde("jaral_1", 6, 1, "arriba")
	ok(M.mapa_id == "siberia", "la senda del norte de la primera sala vuelve a la Siberia (%s)" % M.mapa_id)
	await paso_desde("siberia", 10, 21, "abajo")
	var camino := {"jaral_1": "izquierda", "jaral_2": "arriba", "jaral_3": "derecha", "jaral_4": "arriba"}
	var bien := true
	for sala in camino:
		var fl := _flores(sala)
		for d in fl:
			if (fl[d] == "X") != (d == camino[sala]):
				bien = false
	ok(bien, "en cada sala, las flores con lunares están solo en la salida buena y las lisas en las demás")
	ok(Arte.textura("casillas/flor_manchada") != null and Arte.textura("casillas/flor_lisa") != null, "las dos flores tienen su dibujo")
	var puerta := {"arriba": [6, 1], "izquierda": [1, 5], "derecha": [11, 5]}
	await paso_desde("jaral_1", 11, 5, "derecha")
	ok(M.mapa_id == "jaral_1" and M.jx == 6 and M.jy == 1, "un camino de flores lisas devuelve a la entrada del jaral (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(int(Partida.datos.get("lab_vueltas", 0)) == 1, "perderse cuenta una vuelta (sale la frase de «perdido»)")
	await paso_desde("jaral_1", 1, 5, "izquierda")
	ok(M.mapa_id == "jaral_2" and M.jx == 11 and M.jy == 5 and M.dir == "izquierda", "sala 1: flores con lunares → sala 2, por el lado por el que se iba (%d,%d %s)" % [M.jx, M.jy, M.dir])
	# el cazador
	await hablar_con("cazador")
	ok(Misiones.estado("perro_del_cazador") == "activa", "el cazador perdido da «El perro del cazador»")
	await paso_desde("jaral_2", 1, 5, "izquierda")
	ok(M.mapa_id == "jaral_1", "sala 2: flores lisas → otra vez a la entrada")
	await paso_desde("jaral_2", 6, 1, "arriba")
	ok(M.mapa_id == "jaral_3", "sala 2: flores con lunares → sala 3")
	await paso_desde("jaral_3", 1, 5, "izquierda")
	ok(M.mapa_id == "jaral_perro", "sala 3: un camino de flores lisas lleva al rincón del perro")
	var fina: int = Partida.cuantos("red_fina")
	await hablar_con("perro_canelo")
	ok(Misiones.estado("perro_del_cazador") == "vuelta", "encontrar a Canelo deja la misión pendiente de volver con el cazador")
	await hablar_con("cazador")
	ok(Misiones.estado("perro_del_cazador") == "hecha" and Partida.cuantos("red_fina") == fina + 1, "al volver con el cazador, misión cumplida y una red fina")
	await paso_desde("jaral_3", 11, 5, "derecha")
	ok(M.mapa_id == "jaral_4", "sala 3: flores con lunares → sala 4")
	await paso_desde("jaral_4", 6, 1, "arriba")
	ok(M.mapa_id == "claro" and Partida.bandera("oyo_cencerro"), "sala 4: flores con lunares → el claro, y se oye el cencerro")

	# ---- el venado
	ok(M.objeto_en(7, 3) != null, "en el claro está el venado viejo")
	var pv: Dictionary = Datos.personas["venado_viejo"]
	M.cargar_mapa("claro", int(pv["x"]), int(pv["y"]) + 1, "arriba")
	await cuadros(2)
	P.pulsar("aceptar")
	await pasar_textos()
	var comb = null
	for n in P.pila:
		if n is Combate:
			comb = n
	ok(comb != null and not comb.salvaje and comb.rival["nivel"] > 7, "hablarle al venado abre un combate fijo, más duro que los normales (nivel %d)" % (comb.rival["nivel"] if comb != null else 0))
	await elige(1)  # lanzar red
	await pasar_textos()
	ok(comb.rival["vida"] > 0 and Partida.datos["equipo"].size() < 6 and not Partida.bandera("vencido_venado_viejo"), "al venado no se le puede capturar")
	var rv: String = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_venado_viejo"), "vencer al venado deja el cencerro (%s)" % rv)
	M.cargar_mapa("claro", 7, 5, "arriba")
	await cuadros(2)
	ok(M.objeto_en(7, 3) == null, "el venado vencido ya no está en el claro")
	await paso_desde("claro", 7, 11, "abajo")
	ok(M.mapa_id == "siberia", "del claro se sale a la Siberia (%s)" % M.mapa_id)
	perras = Partida.cuantos("perras")
	fina = Partida.cuantos("red_fina")
	await hablar_con("tio_anselmo")
	ok(Misiones.estado("cencerro_del_manso") == "hecha" and Partida.bandera("calzada_abierta") and Partida.cuantos("perras") == perras + 60 and Partida.cuantos("red_fina") == fina + 2, "entregar el cencerro cumple la misión 3, da 60 perras y 2 redes finas y abre la calzada")
	ok(M.transitable(26, 5) and M.objeto_en(25, 1) != null, "las ovejas se han ido de la calzada y está el cartel de la Vía de la Plata")

	# ---- diario, guardar y volver a abrir
	var diario: Array = Misiones.diario()
	ok(str(diario.back()).contains("Cumplidas (4 de %d)" % Misiones.lista().size()), "el diario enseña las cumplidas: %s" % str(diario.back()))
	Partida.datos["misiones"].erase("perro_del_cazador")
	await hablar_con("cazador")
	ok(str(Misiones.diario()[0]).contains("En marcha (1 de 1): «El perro del cazador»"), "el diario enseña la que está abierta: %s" % str(Misiones.diario()[0]))
	ok(Partida.guardar() and Partida.cargar(), "se guarda y se vuelve a cargar la partida")
	M.cargar_mapa("merida", 26, 9, "arriba")
	await cuadros(2)
	ok(Partida.bandera("calzada_abierta") and M.transitable(26, 5) and Misiones.estado("cencerro_del_manso") == "hecha" and Misiones.estado("perro_del_cazador") == "activa", "tras guardar y volver a abrir, la calzada sigue abierta y las misiones como estaban")

	# ---- partida guardada de antes, dentro de la Siberia
	var vieja := {"version": 1, "nombre": "Antiguo", "mapa": "siberia", "x": 24, "y": 11, "dir": "abajo", "equipo": [{"especie": "ocelin", "mote": "", "nivel": 7, "exp": 0, "vida": 20, "ataques": []}], "caja": [], "cuaderno": {"ocelin": "capturada", "berreon": "vista"}, "banderas": {"inicial_elegido": true, "inicial": "ocelin"}, "objetos": {"red": 3, "unguento": 1}, "pasos": 500}
	ok(Partida.aplicar(vieja) and Partida.datos["mapa"] == "siberia" and Partida.datos["x"] == 24, "una partida guardada de antes, con el jugador en la Siberia, se abre en su sitio")
	ok(Partida.tiene_cuaderno() and Partida.datos["cuaderno"].get("berreon", "") == "vista" and Partida.cuantos("red") == 3, "esa partida conserva su Cuaderno, sus fichas y sus redes")
	M.cargar_mapa("siberia", 24, 11, "abajo")
	await cuadros(3)
	ok(M.mapa_id == "siberia" and M.ancho == 40, "y el mapa de la Siberia se pinta entero")
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
