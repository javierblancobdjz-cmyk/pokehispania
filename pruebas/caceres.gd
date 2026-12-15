extends Node
## Prueba del tramo de Cáceres (misiones 5 a 12): calzada arriba, Llanos, Cáceres, el revolcadero y la cetrera.
## Uso: godot --headless --path . -- --prueba=res://pruebas/caceres.gd --guardado=<copia de la partida que deja humo.gd>
## Parte de una partida con la inicial y el Cuaderno; la prueba da por cumplidas las misiones 2 y 3 (ya las recorre viaje.gd),
## sube el equipo de nivel para no depender de la suerte y se coloca junto a cada persona. Cruza de verdad las salidas.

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

## Se pone en esa casilla mirando hacia d y pulsa.
func hablar_desde(mapa: String, x: int, y: int, d: String) -> void:
	M.cargar_mapa(mapa, x, y, d)
	await cuadros(2)
	P.pulsar("aceptar")
	await pasar_textos()

func el_combate():
	for n in P.pila:
		if n is Combate:
			return n
	return null

## Lanza redes hasta que el combate acabe (o se acaben los intentos). Devuelve el resultado.
func a_redes(intentos: int = 80) -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	var tiradas := 0
	for i in 6000:
		if res[0] != "" or tiradas > intentos:
			break
		if con_opciones():
			for ind in Partida.datos["equipo"]:
				Alimana.curar(ind)
			tiradas += 1
			await elige(1)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	await pasar_textos()
	return res[0]

## Casillas a las que se llega andando desde esa, tal como está ahora el mapa (con sus personas y cosas).
func _alcance(x: int, y: int) -> Dictionary:
	var vistos := {Vector2i(x, y): true}
	var cola: Array = [Vector2i(x, y)]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_back()
		for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = p + v
			if not vistos.has(q) and M.transitable(q.x, q.y):
				vistos[q] = true
				cola.append(q)
	return vistos

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	for id in ["ovejas_en_la_calzada", "cencerro_del_manso"]:
		Partida.datos["misiones"][id] = "hecha"
	for b in ["jaral_abierto", "calzada_abierta", "vencido_venado_viejo"]:
		Partida.poner_bandera(b)
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	Partida.datos["objetos"]["red"] = 0
	Partida.datos["objetos"]["red_fina"] = 90
	print("       (la prueba da por hechas las misiones 2 y 3, sube el equipo a nivel 30 y lleva 90 redes finas)")
	var total: int = Misiones.lista().size()
	ok(total == 38, "hay 38 misiones (%d)" % total)

	# ---- misión 5: calzada arriba
	M.cargar_mapa("merida", 14, 8, "arriba")
	await cuadros(2)
	ok(Misiones.estado("calzada_arriba") == "", "«Calzada arriba» no empieza lejos de la calzada del norte")
	ok(M.objeto_en(13, 1) != null and M.transitable(14, 1), "Mérida: el cartel de la Vía de la Plata está a un lado y la calzada queda libre")
	await paso_desde("merida", 14, 5, "arriba")
	ok(Misiones.estado("calzada_arriba") == "activa", "al pisar la calzada del norte empieza sola «Calzada arriba»")
	var perras: int = Partida.cuantos("perras")
	await paso_desde("merida", 14, 1, "arriba")
	ok(M.mapa_id == "llanos" and M.jx == 14 and M.jy == 19, "por el norte de Mérida se llega andando a los Llanos (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(Misiones.estado("calzada_arriba") == "hecha" and Partida.bandera("llanos_visitados") and Partida.cuantos("perras") == perras + 20, "llegar a los Llanos cumple la misión 5 y da 20 perras")
	await paso_desde("llanos", 14, 19, "abajo")
	ok(M.mapa_id == "merida" and M.jx == 14 and M.jy == 1, "y de los Llanos se vuelve a Mérida (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])

	# ---- Llanos: cartel de Ulpiano, guarda, Barrigón antes de tiempo
	M.cargar_mapa("llanos", 14, 4, "arriba")
	await cuadros(2)
	ok(not M.transitable(14, 2), "el cartel de Ulpiano corta el camino a Cáceres")
	var bar = M.objeto_en(18, 5)
	ok(bar != null and str(bar.get("guion", "")) == "" and M.objeto_en(19, 8) == null, "antes del nido, Barrigón solo se mira y la Dra. Blanco no está en la charca")
	ok(Datos.encuentros.has("llanos") and Datos.encuentros.has("llanos_charca") and M.mapa["encuentros"]["j"] == "llanos" and M.mapa["encuentros"]["r"] == "llanos_charca", "las dos zonas de hierba de los Llanos existen")
	perras = Partida.cuantos("perras")
	await hablar_desde("llanos", 15, 13, "arriba")
	var rg: String = await combatir()
	ok(rg == "victoria" and Partida.cuantos("perras") == perras + 40, "vencer al guarda de campo da 40 perras (%s)" % rg)

	# ---- misión 6: el sisón
	await hablar_con("ulpiano")
	ok(Misiones.estado("pedorreta_del_llano") == "activa", "Ulpiano da «La pedorreta del llano»")
	await hablar_con("ulpiano")
	ok(Misiones.estado("pedorreta_del_llano") == "activa", "sin sisón, Ulpiano sigue esperando")
	var antes: int = Partida.datos["equipo"].size()
	Partida.aniadir(Alimana.crear("pedorrin", 8))
	print("       (la prueba mete un Pedorrín capturado en el equipo)")
	perras = Partida.cuantos("perras")
	await hablar_con("ulpiano")
	var queda := false
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if ind["especie"] == "pedorrin":
			queda = true
	ok(Misiones.estado("pedorreta_del_llano") == "hecha" and Partida.bandera("sison_anillado") and Partida.cuantos("perras") == perras + 50, "con el sisón, misión 6 cumplida y 50 perras")
	ok(not queda and Partida.datos["equipo"].size() == antes and Partida.marca_de("pedorrin") == "anillado" and str(Partida.datos["cuaderno"].get("pedorrin", "")) == "capturada", "el Pedorrín se suelta, y en el Cuaderno queda capturado y «anillado»")
	M.cargar_mapa("llanos", 14, 4, "arriba")
	await cuadros(2)
	ok(M.transitable(14, 2), "el cartel de Ulpiano ya no corta el camino")

	# ---- misión 7: Cáceres
	await paso_desde("llanos", 14, 1, "arriba")
	ok(M.mapa_id == "caceres" and M.jx == 12 and M.jy == 28, "por el norte de los Llanos se entra en Cáceres (%s %d,%d)" % [M.mapa_id, M.jx, M.jy])
	ok(Misiones.estado("nido_por_los_suelos") == "activa", "al entrar en Cáceres empieza sola «Nido por los suelos»")
	ok(not M.transitable(4, 3) and M.objeto_en(12, 3) == null and M.objeto_en(17, 2) == null and M.objeto_en(17, 5) != null, "el vigilante tapa la escalera, no hay cartel del norte ni Crotora, y el nido está en el suelo")
	var sale := false
	for s in M.mapa["salidas"]:
		if not ["llanos", "parque", "fruteria", "casa_petra", "posada", "palacio", "halconera"].has(str(s["a"])):
			sale = true
	ok(not sale, "Cáceres solo sale a los Llanos, al parque y a sus cinco casas: a ningún mapa que no exista")
	# ---- la ciudad: plaza con fuente, bancos y soportales; reja del norte; escalera de piedra; calles que conectan; premio del callejón
	ok(M.letra(11, 12) == "F" and not M.transitable(11, 12) and not M.transitable(9, 10) and not M.transitable(13, 10) and not M.transitable(10, 9), "la plaza: la fuente, los dos bancos y los soportales no se atraviesan")
	ok(M.letra(12, 2) == "V" and not M.transitable(12, 2) and M.letra(4, 2) == "H" and M.letra(4, 3) == "H", "la puerta del norte es un arco con reja cerrada y la escalera de la muralla es de piedra")
	ok(not M.transitable(5, 12) and not M.transitable(14, 26) and not M.transitable(7, 17) and not M.transitable(1, 12), "el contenedor y los carteles no se atraviesan")
	var llega := _alcance(12, 28)
	ok(llega.has(Vector2i(11, 13)) and llega.has(Vector2i(12, 4)) and llega.has(Vector2i(18, 6)) and llega.has(Vector2i(4, 4)) and llega.has(Vector2i(2, 14)) and llega.has(Vector2i(20, 28)) and llega.has(Vector2i(19, 16)), "desde el arco se llega andando a la plaza, a la puerta del norte, al campanario, al pie de la escalera, a la puerta del parque, al niño y al callejón")
	ok(not llega.has(Vector2i(5, 1)) and not llega.has(Vector2i(0, 14)), "y ni a lo alto de la muralla (vigilante) ni al parque (cadena) se pasa todavía")
	var finas: int = Partida.cuantos("red_fina")
	await paso_desde("caceres", 19, 16, "derecha")
	ok(Partida.cuantos("red_fina") == finas + 2 and Partida.bandera("cogido_caceres_20_16") and M.transitable(20, 16), "el premio del callejón: una bolsa con 2 redes finas, que se coge una vez")
	await hablar_con("campanero")
	ok(Misiones.estado("nido_por_los_suelos") == "hecha" and Partida.bandera("caceres_visitado") and Misiones.estado("ramas_de_higuera") == "activa", "el campanero cumple la 7 y da la 8 en la misma conversación")

	# ---- misiones 8, 9 y 10
	var ung: int = Partida.cuantos("unguento")
	await hablar_con("frutera")
	ok(Misiones.estado("ramas_de_higuera") == "vuelta", "la frutera da las ramas: toca volver")
	await hablar_con("campanero")
	ok(Misiones.estado("ramas_de_higuera") == "hecha" and Partida.cuantos("unguento") == ung + 2 and Misiones.estado("sarmientos_del_banco") == "activa", "misión 8 cumplida (2 ungüentos) y el campanero da la 9")
	var caldo: int = Partida.cuantos("caldo")
	await hablar_con("abuelo_banco")
	await hablar_con("campanero")
	ok(Misiones.estado("sarmientos_del_banco") == "hecha" and Partida.cuantos("caldo") == caldo + 1 and Misiones.estado("nino_del_tirachinas") == "activa", "misión 9 cumplida (1 caldo) y el campanero da la 10")
	await hablar_con("campanero")
	ok(Misiones.estado("nino_del_tirachinas") == "activa", "sin ganar al niño, el campanero espera")
	perras = Partida.cuantos("perras")
	# 15-12: el niño ya no reta junto a la muralla sino en los Llanos, a la salida de la puerta del sur (en la ciudad no se pelea).
	ok(Datos.mapa("caceres")["objetos"].all(func(o): return str(o.get("guion", "")) != "combate"), "en Cáceres no queda ningún combate")
	await hablar_desde("llanos", 12, 1, "izquierda")
	var rn: String = await combatir()
	ok(rn == "victoria" and Partida.bandera("vencido_nino_tirachinas") and Partida.cuantos("perras") == perras + 30, "ganar al niño del tirachinas da 30 perras (%s)" % rn)
	await hablar_con("campanero")
	ok(Misiones.estado("nino_del_tirachinas") == "hecha" and Partida.bandera("nido_puesto"), "misión 10 cumplida: nido puesto")
	M.cargar_mapa("caceres", 17, 6, "arriba")
	await cuadros(2)
	ok(M.objeto_en(17, 5) == null and M.objeto_en(17, 2) != null, "el nido caído ya no está y la Crotora está en lo alto del campanario")
	ok(not M.transitable(4, 3), "el vigilante sigue en la escalera hasta lo del collar")

	# ---- misión 11: el revolcadero
	M.cargar_mapa("llanos", 17, 5, "derecha")
	await cuadros(2)
	bar = M.objeto_en(18, 5)
	ok(bar != null and str(bar.get("id", "")) == "barrigon" and M.objeto_en(19, 8) != null, "con el nido puesto, Barrigón es un combate y la Dra. Blanco está en la charca")
	await hablar_con("dra_blanco_charca")
	ok(Misiones.estado("el_revolcadero") == "activa", "la Dra. Blanco da «El revolcadero»")
	await hablar_desde("llanos", 17, 5, "derecha")
	var c = el_combate()
	ok(c != null and c.captura_fija and c.rival["nivel"] == 10 and Alimana.nombre(c.rival) == "Barrigón", "Barrigón: combate fijo con red, nivel 10")
	var rb: String = await combatir()
	ok(rb == "victoria" and not Partida.bandera("vencido_barrigon"), "debilitar a Barrigón no vale (%s)" % rb)
	await hablar_con("dra_blanco_charca")
	ok(Misiones.estado("el_revolcadero") == "activa", "y la Dra. Blanco sigue esperando")
	antes = Partida.datos["equipo"].size() + Partida.datos["caja"].size()
	await hablar_desde("llanos", 17, 5, "derecha")
	var rc: String = await a_redes()
	ok(rc == "captura" and Partida.bandera("vencido_barrigon") and Partida.marca_de("hozon") == "con collar" and Partida.datos["equipo"].size() + Partida.datos["caja"].size() == antes, "capturar a Barrigón con la red sí vale, queda «con collar» y no entra en el equipo (%s)" % rc)
	M.cargar_mapa("llanos", 17, 5, "derecha")
	await cuadros(2)
	ok(M.objeto_en(18, 5) == null, "Barrigón, en la red, no está en el barro")
	perras = Partida.cuantos("perras")
	await hablar_con("dra_blanco_charca")
	ok(Misiones.estado("el_revolcadero") == "hecha" and Partida.bandera("collar_puesto") and Partida.cuantos("perras") == perras + 80, "misión 11 cumplida: collar puesto y 80 perras")
	M.cargar_mapa("llanos", 17, 5, "derecha")
	await cuadros(2)
	bar = M.objeto_en(18, 5)
	ok(bar != null and str(bar.get("guion", "")) == "", "Barrigón vuelve a su barro, ya sin combate")

	# ---- misión 12: la cetrera
	M.cargar_mapa("caceres", 4, 4, "arriba")
	await cuadros(2)
	ok(M.transitable(4, 3) and M.transitable(4, 2) and M.transitable(5, 1), "sin vigilante, se sube por la escalera a lo alto de la muralla")
	await hablar_desde("caceres", 21, 1, "derecha")
	ok(Misiones.estado("cetrera_de_la_muralla") == "activa", "Aldonza da «La cetrera de la muralla»")
	await hablar_desde("caceres", 21, 1, "derecha")
	ok(Misiones.estado("cetrera_de_la_muralla") == "activa" and el_combate() == null, "sin ganarle, Aldonza espera")
	perras = Partida.cuantos("perras")
	# 15-12: las aves de Aldonza ya no pelean en lo alto de la muralla sino en los Llanos; ella sigue arriba.
	await hablar_desde("llanos", 16, 1, "derecha")
	c = el_combate()
	ok(c != null and not c.captura_fija and Alimana.nombre(c.rival) == "Chispa" and c.reserva.size() == 2, "las aves de Aldonza: sale Chispa y quedan dos detrás")
	var ra: String = await combatir()
	ok(ra == "victoria" and Partida.bandera("vencido_cetrera_aldonza") and Partida.cuantos("perras") == perras + 200, "ganar a las tres aves da 200 perras (%s)" % ra)
	await hablar_desde("caceres", 21, 1, "derecha")
	ok(Misiones.estado("cetrera_de_la_muralla") == "hecha" and Partida.bandera("muralla_ganada"), "al volver a hablarle, misión 12 cumplida")
	M.cargar_mapa("caceres", 12, 4, "arriba")
	await cuadros(2)
	ok(M.objeto_en(12, 3) != null and not M.transitable(12, 2), "la puerta del norte sigue cerrada: ahora la tapa la valla de la agente municipal (tercera parte, pruebas/parque.gd)")

	# ---- región y diario
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	ok(reg.sitio_actual() == "caceres" and reg.visitado("llanos") and reg.se_puede_viajar("llanos") and not reg.se_puede_viajar("plasencia"), "región: Cáceres y los Llanos visitados; Plasencia sigue sin mapa")
	P.cerrar(reg)
	ok(str(Misiones.diario().back()).contains("Cumplidas (11 de 38)"), "diario: %s" % str(Misiones.diario().back()))
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
