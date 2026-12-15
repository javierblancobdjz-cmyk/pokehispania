extends Node
## Prueba del encargo D-POKEHISPANIA-EQUIPO-PRUEBA-VUELO (14-12):
##  1) la partida de creador queda, UNA sola vez, con Lincandela + Zancanegra de nivel 40 (con Vuelo) y lo demás en el arca,
##     sin que la regla de «mejor < 25 → iniciales» vuelva a meter nada;
##  2) el ataque Vuelo y «Volar» fuera de combate (Menú > Equipo > la alimaña > Volar): lleva a un sitio ya visitado del mapa
##     de la región, junto a su punto de curar o a su entrada; no desde una casa, una cueva ni a mitad
##     de un rastro; no a sitios sin visitar. Vale para cualquier partida con un ave que sepa Vuelo, no solo la de creador.
## Uso: godot --headless --path . -- --prueba=res://pruebas/vuelo.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> deja capturas (móvil: --resolution 540x1170 --tactil=1).
## Lo que la prueba FUERZA A MANO: enciende y apaga la marca de creador (Nube.creador; sin servidor), pone a mano las
## alimañas y los sitios visitados de cada caso, y coloca al jugador en cada mapa con cargar_mapa.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Alimana = preload("res://codigo/alimana.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const PantallaEquipo = preload("res://codigo/pantalla_equipo.gd")
const Vuelo = preload("res://codigo/vuelo.gd")
const Creador = preload("res://codigo/creador.gd")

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

## Espera a que salga algo concreto: «opciones» (una lista), «equipo», «region» o «nada» (todo cerrado).
## Los textos sueltos que salgan por el camino se aceptan.
func esperar(que: String, tope: int = 600) -> bool:
	for i in tope:
		await cuadros(2)
		_apuntar()
		var t = arriba()
		match que:
			"opciones":
				if (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima():
					return true
				if t != null and t.has_method("botones") and t.get("acciones") != null:
					return true  # la ficha de la alimaña, con sus botones (desde el 15-12)
			"equipo":
				if t is PantallaEquipo:
					return true
			"region":
				if t is PantallaRegion:
					return true
			"nada":
				if t == null and not M.bloqueado:
					return true
		if (t is Dialogo or t is MenuPausa) and (t.opciones.is_empty() or not t._ultima()) and not t.auto:
			P.pulsar("aceptar")
	return false

func opciones() -> Array:
	var t = arriba()
	if t != null and t.has_method("botones") and t.get("acciones") != null:
		var l: Array = []  # la ficha de la alimaña (desde el 15-12): sus botones de acción
		for b in t.acciones:
			l.append(str(b["txt"]))
		return l
	return t.opciones if (t is Dialogo or t is MenuPausa) else []

func elegir(texto: String) -> bool:
	var ficha = arriba()
	if ficha != null and ficha.has_method("botones") and ficha.get("acciones") != null:
		for b in ficha.botones():
			if str(b.get("txt", "")).begins_with(texto):
				ficha.pulsa(b)
				await cuadros(3)
				return true
		return false
	var ops := opciones()
	for k in ops.size():
		if str(ops[k]).begins_with(texto):
			var t = arriba()
			t.sel = k
			t.cerrado.emit(k)
			await cuadros(3)
			return true
	return false

func cerrar_todo() -> void:
	for i in 60:
		await cuadros(2)
		var t = arriba()
		if t == null and not M.bloqueado:
			return
		if (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima():
			if t.cancelable:
				t.cerrado.emit(-1)
			else:
				t.cerrado.emit(t.opciones.size() - 1)
		elif (t is Dialogo or t is MenuPausa):
			P.pulsar("aceptar")
		elif t != null:
			P.pulsar("cancelar")

## Abre Menú > Equipo y elige la alimaña k. Devuelve las opciones que salen para ella.
func menu_alimana(k: int) -> Array:
	var f := func(): await P.abrir_menu()
	f.call()
	if not await esperar("opciones"):
		return []
	await elegir("Equipo")
	if not await esperar("equipo"):
		return []
	var pe = arriba()
	pe.sel = k
	await foto_si("equipo_k%d" % k)
	pe.cerrado.emit(k)
	if not await esperar("opciones"):
		return []
	return opciones()

var _fotos_pedidas := {}
func foto_si(nombre: String) -> void:
	if _fotos_pedidas.has(nombre):
		await foto(_fotos_pedidas[nombre])
		_fotos_pedidas.erase(nombre)

func indice_de(especie: String) -> int:
	var eq: Array = Partida.datos["equipo"]
	for i in eq.size():
		if eq[i]["especie"] == especie:
			return i
	return -1

## Intenta volar con la alimaña de esa especie a ese sitio. Devuelve lo que pasó: "volado", "no_deja" (aviso sin mapa),
## "no_viaja" (se abre el mapa pero ese sitio no admite viaje) o "sin_opcion".
var vio_jinete := false   ## durante el último vuelo: se vio al jugador subido en el ave
var vio_cielo := false    ## ... y el cielo tapándolo todo
var vio_suelto := false   ## ... y en algún momento se pudo andar (no debe)

func volar(especie: String, sitio: String, foto_menu: String = "", foto_llegada: String = "") -> String:
	var k := indice_de(especie)
	var ops := await menu_alimana(k)
	if not ops.has("Volar"):
		await cerrar_todo()
		return "sin_opcion"
	if foto_menu != "":
		await foto(foto_menu)
	await elegir("Volar")
	for i in 200:
		await cuadros(2)
		_apuntar()
		if arriba() is PantallaRegion:
			break
		if (arriba() is Dialogo or arriba() is MenuPausa) and arriba().opciones.is_empty():
			# aviso: no se puede volar desde aquí
			await cerrar_todo()
			return "no_deja"
	var reg = arriba()
	if not (reg is PantallaRegion):
		await cerrar_todo()
		return "no_deja"
	reg.tocar(sitio)
	await cuadros(2)
	if foto_menu != "":
		await foto(foto_menu + "_mapa")
	reg.tocar(sitio)
	await cuadros(3)
	if arriba() is PantallaRegion:
		print("       aviso del mapa: «%s»" % reg.aviso)
		reg.entrada("cancelar")
		await cerrar_todo()
		return "no_viaja"
	var filmar: bool = foto_llegada != "" and Partida.args.has("cap") and DisplayServer.get_name() != "headless"
	var n_foto := 0
	for i in 3000:
		if filmar:
			# Película del vuelo: una captura cada pocos cuadros mientras dura la animación.
			await cuadros(4)
			if not M._vuelo.is_empty():
				await RenderingServer.frame_post_draw
				n_foto += 1
				get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join("%s_vuelo_%02d_%s.png" % [foto_llegada, n_foto, str(Vuelo.fases.back()) if not Vuelo.fases.is_empty() else ""]))
		else:
			await cuadros(2)
		_apuntar()
		if not M._vuelo.is_empty():
			if bool(M._vuelo.get("jinete", false)):
				vio_jinete = true
			if float(M._vuelo.get("cielo", 0.0)) >= 1.0:
				vio_cielo = true
			if not M.bloqueado:
				vio_suelto = true
		if (arriba() is Dialogo or arriba() is MenuPausa) and str(arriba().paginas.back()).contains("te deja en"):
			if foto_llegada != "":
				await foto(foto_llegada)
			break
	await cerrar_todo()
	return "volado"

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	Datos._hora_forzada = 12

	# ---------------------------------------------------------------- 0. el ataque Vuelo
	var v: Dictionary = Datos.ataques.get("vuelo", {})
	ok(str(v.get("nombre", "")) == "Vuelo" and str(v.get("tipo", "")) == "aire" and int(v.get("potencia", 0)) == 65 and int(v.get("precision", 0)) == 95 and str(v.get("efecto", "x")) == "", "ataque Vuelo: aire, 65 de fuerza (medio), 95 de puntería")
	var aprenden := {}
	for id in Datos.alimanas:
		for a in Datos.alimanas[id]["aprende"]:
			if a["id"] == "vuelo":
				aprenden[id] = int(a["nivel"])
	ok(aprenden.get("zancanegra", 0) == 24 and aprenden.get("crotora", 0) == 21 and aprenden.get("crotorin", 0) == 21 and aprenden.get("granduque", 0) == 20 and aprenden.get("ululin", 0) == 20 and aprenden.get("calvorote", 0) == 27 and aprenden.get("abantillo", 0) == 24 and aprenden.get("capuchon", 0) == 29 and aprenden.get("hombrera", 0) == 25 and aprenden.size() == 9, "lo aprenden Zancanegra (24), Crotora y su pollo (21) y Granduque y su pollo (20): %s" % str(aprenden))
	var crot := Alimana.crear("crotora", 20)
	var ev := Alimana.ganar_exp(crot, Alimana.exp_para_subir(20))
	ok(crot["ataques"].has("vuelo") and ev.any(func(e): return e["tipo"] == "ataque" and e["ataque"] == "vuelo"), "una Crotora que sube al 21 aprende Vuelo: %s" % str(crot["ataques"]))

	# ---------------------------------------------------------------- 1. el equipo de la partida de creador
	var antes_eq: Array = Partida.datos["equipo"].duplicate(true)
	var antes_caja: Array = Partida.datos["caja"].duplicate(true)
	var cuantas_antes: int = antes_eq.size() + antes_caja.size()
	print("       (partida de humo: equipo %s, arca %d)" % [str(antes_eq.map(func(i): return "%s %d" % [i["especie"], i["nivel"]])), antes_caja.size()])
	Partida.datos["banderas"].erase("equipo_vuelo_hecho")
	Nube.creador = true
	Creador.preparar()
	var eq: Array = Partida.datos["equipo"]
	var zanca: Dictionary = eq[1] if eq.size() > 1 else {}
	ok(eq.size() == 2 and eq[0]["especie"] == "lincandela" and int(eq[0]["nivel"]) == 40 and zanca.get("especie", "") == "zancanegra" and int(zanca["nivel"]) == 40 and str(zanca["mote"]) == "" and zanca["ataques"].has("vuelo"), "creador: el equipo queda en Lincandela 40 + Zancanegra 40 sin mote y con Vuelo (%s)" % str(eq.map(func(i): return "%s %d %s" % [i["especie"], i["nivel"], str(i["ataques"])])))
	ok(Partida.datos["caja"].size() == cuantas_antes, "las que había (%d) pasan al arca: no se pierde ninguna (%d)" % [cuantas_antes, Partida.datos["caja"].size()])
	ok(Partida.bandera("equipo_vuelo_hecho"), "queda la bandera «equipo_vuelo_hecho»")
	var disco = JSON.parse_string(FileAccess.get_file_as_string(Partida.ruta_guardado))
	ok(disco is Dictionary and bool(disco["banderas"].get("equipo_vuelo_hecho", false)) and (disco["equipo"] as Array).size() == 2 and disco["equipo"][1]["especie"] == "zancanegra", "y se guarda por la vía normal (el fichero del guardado ya lo trae)")
	# Una segunda vez (otro menú, otra entrada) no cambia nada, aunque el equipo baje de nivel 25.
	eq[0]["nivel"] = 10
	eq[1]["nivel"] = 10
	var foto_eq: String = JSON.stringify(Partida.datos["equipo"]) + JSON.stringify(Partida.datos["caja"])
	Creador.preparar()
	ok(JSON.stringify(Partida.datos["equipo"]) + JSON.stringify(Partida.datos["caja"]) == foto_eq, "al volver a preparar (menú o entrada) no se repite, y la regla de «mejor < 25» no vuelve a meter las iniciales")
	var f0 := func(): await P.abrir_menu()
	f0.call()
	await esperar("opciones")
	ok(Partida.datos["equipo"].size() == 2 and opciones().has("Creador"), "al abrir el menú de creador sigue habiendo dos en el equipo")
	await cerrar_todo()
	eq[0]["nivel"] = 40
	eq[1]["nivel"] = 40
	# Partida de creador de antes (con la Lincandela que le puso preparar() y otras dos iniciales a 40): la Lincandela se queda.
	var linc_vieja := Alimana.crear("lincandela", 40)
	linc_vieja["mote"] = "Gata"
	Partida.datos["equipo"] = [Alimana.crear("ocelin", 9), linc_vieja, Alimana.crear("lutragua", 40), Alimana.crear("dragojara", 40)]
	Partida.datos["caja"] = [Alimana.crear("lincandela", 12)]
	Partida.datos["banderas"].erase("equipo_vuelo_hecho")
	Creador.preparar()
	eq = Partida.datos["equipo"]
	ok(eq.size() == 2 and is_same(eq[0], linc_vieja) and eq[0]["mote"] == "Gata" and eq[1]["especie"] == "zancanegra" and Partida.datos["caja"].size() == 4, "con una Lincandela ya en el equipo, se queda esa (la de más nivel, con su mote) y las otras cuatro van al arca")
	# Sin la marca de creador no pasa nada
	Nube.creador = false
	Partida.datos["banderas"].erase("equipo_vuelo_hecho")
	Partida.datos["equipo"] = antes_eq.duplicate(true)
	Partida.datos["caja"] = antes_caja.duplicate(true)
	Creador.preparar()
	Creador.equipo_vuelo()
	ok(Partida.datos["equipo"].size() == antes_eq.size() and not Partida.bandera("equipo_vuelo_hecho"), "sin la marca de creador (servidor) no se toca el equipo")

	# ---------------------------------------------------------------- 2. Volar (partida normal, sin creador)
	var crotora := Alimana.crear("crotora", 25)
	Partida.datos["equipo"] = antes_eq.duplicate(true)
	while Partida.datos["equipo"].size() >= 6:
		Partida.datos["equipo"].pop_back()
	Partida.datos["equipo"].append(crotora)
	Partida.datos["visitados"] = {"badajoz": true, "casa": true, "laboratorio": true, "vegas": true, "alburquerque": true, "sierra_san_pedro": true, "cueva_san_pedro": true, "tienda": true}
	ok(Vuelo.sabe_volar(crotora) and not Vuelo.sabe_volar(Partida.datos["equipo"][0]), "partida normal: la Crotora de nivel 25 sabe Vuelo; la inicial no")
	M.cargar_mapa("vegas", 11, 7, "derecha")
	var ops0 := await menu_alimana(0)
	ok(not ops0.has("Volar") and not ops0.is_empty(), "una alimaña sin Vuelo no tiene «Volar» en su menú: %s" % str(ops0))
	await cerrar_todo()
	_fotos_pedidas["equipo_k%d" % indice_de("crotora")] = "8_equipo_crotora"
	var marca := vistos.size()
	var r := await volar("crotora", "badajoz", "9_menu_volar", "10_llegada_badajoz")
	var lb: Array = Vuelo.llegada("badajoz")
	ok(r == "volado" and M.mapa_id == "badajoz" and M.jx == int(lb[1]) and M.jy == int(lb[2]), "desde las Vegas, Volar lleva a Badajoz (visitado), a su entrada %d,%d (%s %d,%d)" % [lb[1], lb[2], M.mapa_id, M.jx, M.jy])
	ok(Sonido.cuenta.get("aleteo", 0) >= 2 and dicho("Crotora te deja en Badajoz.", marca), "con aleteo (%d) y «Crotora te deja en Badajoz.»" % int(Sonido.cuenta.get("aleteo", 0)))
	ok(Partida.datos["mapa"] == "badajoz" and M._fundido == 0.0 and not M.bloqueado and P.pila.is_empty(), "la partida queda en Badajoz, el fundido acabado y se puede andar")
	# La animación (añadido del 14-12): despega, cielo, aterriza y polvillo, por ese orden; acaba mirando abajo.
	ok(Vuelo.fases == ["despega", "cielo", "aterriza", "polvo"] and M._vuelo.is_empty() and M.dir == "abajo" and Partida.datos["dir"] == "abajo" and not vio_suelto,
		"se ve echar a volar: fases %s, sin poder andar mientras, y el jugador queda mirando abajo (%s)" % [str(Vuelo.fases), M.dir])
	ok(Vuelo.dibujo_de(crotora) == "vuelo/ciguena" and Vuelo.dibujo_de({"especie": "zancanegra"}) == "vuelo/ciguena_negra" and Vuelo.dibujo_de({"especie": "granduque"}) == "vuelo/buho" and Vuelo.dibujo_de({"especie": "otra"}) == "vuelo/ciguena",
		"cada ave que vuela tiene su dibujo de aleteo: cigüeña blanca, cigüeña negra y búho")
	var dibujos := 0
	for ave in ["ciguena", "ciguena_negra", "buho"]:
		for k in [1, 2, 3]:
			var tx = Arte.textura("vuelo/%s_%d" % [ave, k])
			if tx != null and tx.get_size() == Vector2(48, 32):
				dibujos += 1
	ok(dibujos == 9, "los 9 dibujos de aleteo existen y miden 48 × 32 (%d)" % dibujos)
	# Con el ritmo de verdad dura entre 2 y 3 segundos, y se ve al jugador subido y el cielo.
	Partida.args["ritmo"] = 1.0
	vio_jinete = false
	vio_cielo = false
	vio_suelto = false
	M.cargar_mapa("vegas", 11, 7, "derecha")
	var t0 := Time.get_ticks_msec()
	r = await volar("crotora", "badajoz", "", "12_pelicula")
	var seg: float = (Time.get_ticks_msec() - t0) / 1000.0
	Partida.args.erase("ritmo")
	ok(r == "volado" and vio_jinete and vio_cielo and not vio_suelto and M.mapa_id == "badajoz" and M.dir == "abajo", "a ritmo normal se ve al jugador subido en el ave y el cielo con nubes, y no se puede andar mientras (%s)" % r)
	print("       (el vuelo entero, con elegir destino y pasar el texto: %.1f s)" % seg)
	r = await volar("crotora", "alburquerque", "", "11_llegada_alburquerque")
	var la: Array = Vuelo.llegada("alburquerque")
	var curador = null
	for o in Datos.mapa("alburquerque")["objetos"]:
		if str(o.get("guion", "")) == "curar":
			curador = o
	ok(r == "volado" and M.mapa_id == "alburquerque" and M.jx == int(la[1]) and M.jy == int(la[2]) and curador != null and absi(M.jx - int(curador["x"])) + absi(M.jy - int(curador["y"])) == 1, "a Alburquerque llega junto a su punto de curar (%s %d,%d; cura en %d,%d)" % [M.mapa_id, M.jx, M.jy, int(curador["x"]) if curador else -1, int(curador["y"]) if curador else -1])
	var o_frente = M.objeto_en(M.jx + {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}[M.dir].x, M.jy + {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}[M.dir].y)
	ok(M.dir == "abajo" and (o_frente == null or str(o_frente.get("guion", "")) != "curar"), "y queda mirando abajo (añadido del 14-12), con quien cura al lado")
	r = await volar("crotora", "alcantara")
	ok(r == "no_viaja" and M.mapa_id == "alburquerque", "a un sitio sin visitar (Alcántara) no se vuela (%s)" % r)
	r = await volar("crotora", "zafra")
	ok(r == "no_viaja" and M.mapa_id == "alburquerque", "ni a un sitio sin mapa (Zafra)")
	# Desde dentro de una casa y desde la cueva
	M.cargar_mapa("tienda", 4, 2, "abajo")
	marca = vistos.size()
	r = await volar("crotora", "vegas")
	ok(r == "no_deja" and M.mapa_id == "tienda" and dicho("Bajo techo no se puede volar.", marca), "desde dentro de una casa (la espartería) no se vuela: «Bajo techo no se puede volar.»")
	M.cargar_mapa("cueva_san_pedro", 2, 12, "derecha")
	marca = vistos.size()
	r = await volar("crotora", "vegas")
	ok(r == "no_deja" and M.mapa_id == "cueva_san_pedro" and dicho("cueva no se ve el cielo", marca), "desde la cueva tampoco")
	# Con animales detrás (ya se puede) y a mitad del rastro del lince (no)
	M.cargar_mapa("sierra_san_pedro", 14, 4, "abajo")
	Partida.datos["banderas"]["ovejas_buscadas"] = true
	Partida.datos["banderas"]["foto_lince"] = true
	Partida.datos["banderas"]["cogido_sierra_san_pedro_14_3"] = true
	var B: Dictionary = Partida.datos["banderas"]
	var cuenta_antes = B.get("cuenta_oveja")
	B["cuenta_oveja"] = 1
	ok(M._seguidores().size() == 1 and Vuelo.motivo_no(M) == "", "con una oveja siguiéndote ya se puede volar (D-POKEHISPANIA-VOLAR-CON-ANIMALES)")
	marca = vistos.size()
	r = await volar("crotora", "vegas")
	ok(r == "volado" and M.mapa_id == "vegas" and dicho("La oveja se vuelve al prao", marca), "vuela y al despegar lo dice: «La oveja se vuelve al prao.»")
	ok(not Partida.bandera("cogido_sierra_san_pedro_14_3") and M.cuenta("oveja") == 0 and Partida.bandera("ovejas_buscadas"), "la oveja ya no cuenta como cogida y el recado sigue")
	M.cargar_mapa("sierra_san_pedro", 14, 4, "abajo")
	ok(M.objeto_en(14, 3) != null and M._seguidores().is_empty(), "y está otra vez donde se encontró")
	for b in ["ovejas_buscadas", "foto_lince", "cogido_sierra_san_pedro_14_3", "cuenta_oveja"]:
		B.erase(b)
	if cuenta_antes != null:
		B["cuenta_oveja"] = cuenta_antes
	# El caso de Javier: en Badajoz, con dos pavos de Castelar y con Canelo
	var guardadas := {}
	for b in ["pavos_buscados", "pavos_castelar", "hecha_jardinero_castelar", "cuenta_pavo_castelar", "cogido_badajoz_26_34", "cogido_badajoz_37_47", "cogido_badajoz_14_24", "cogido_jaraltajo_centro_8_3", "cuenta_canelo", "hecha_eusebio"]:
		guardadas[b] = B.get(b)
		B.erase(b)
	for b in ["pavos_buscados", "cogido_badajoz_26_34", "cogido_badajoz_37_47", "cogido_jaraltajo_centro_8_3"]:
		B[b] = true
	B["cuenta_pavo_castelar"] = 2
	B["cuenta_canelo"] = 1
	M.cargar_mapa("badajoz", 61, 45, "abajo")
	ok(M._seguidores().size() == 3, "en Badajoz, con dos pavos y Canelo detrás")
	marca = vistos.size()
	r = await volar("crotora", "alburquerque")
	ok(r == "volado" and M.mapa_id == "alburquerque" and dicho("Los pavos se vuelven a su sitio", marca) and not dicho("ovejas", marca) and not dicho("Canelo", marca), "se vuela; habla de los pavos y de nadie más")
	ok(M.cuenta("pavo_castelar") == 0 and not Partida.bandera("cogido_badajoz_26_34") and not Partida.bandera("cogido_badajoz_37_47") and Partida.bandera("pavos_buscados"), "los pavos se descuentan y el recado sigue empezado")
	var con: Array = M._seguidores()
	var sitio: Vector2i = M._estela.back() if not M._estela.is_empty() else Vector2i(-9, -9)
	ok(con.size() == 1 and str(con[0].get("objeto_mision", "")) == "canelo" and M.cuenta("canelo") == 1, "Canelo ha volado contigo y su misión sigue igual")
	ok(absi(sitio.x - M.jx) + absi(sitio.y - M.jy) == 1 and M.transitable(sitio.x, sitio.y), "y aparece a tu lado nada más aterrizar")
	await foto("13_canelo_al_aterrizar")
	M.cargar_mapa("badajoz", 61, 45, "abajo")
	ok(M.objeto_en(26, 34) != null and M.objeto_en(37, 47) != null and M.objeto_en(14, 24) != null and M._seguidores().size() == 1, "en Badajoz los tres pavos están otra vez en su sitio")
	for b in guardadas:
		if guardadas[b] == null:
			B.erase(b)
		else:
			B[b] = guardadas[b]
	M.cargar_mapa("sierra_san_pedro", 14, 4, "abajo")
	M._rastro_k = 2
	ok(Vuelo.motivo_no(M).contains("rastro"), "a mitad de un rastro de huellas tampoco: «%s»" % Vuelo.motivo_no(M))
	M._rastro_k = -1
	ok(Vuelo.motivo_no(M) == "", "en la sierra, sin nada de eso, sí")
	r = await volar("crotora", "vegas")
	ok(r == "volado" and M.mapa_id == "vegas", "y desde la sierra vuela a las Vegas")
	# Una partida guardada se carga con su ave y sigue volando (Vuelo va en sus ataques)
	Partida.guardar()
	ok(Partida.cargar() and Vuelo.sabe_volar(Partida.datos["equipo"][indice_de("crotora")]), "guardada y cargada, la Crotora sigue sabiendo Vuelo")

	# ---------------------------------------------------------------- 3. el creador también vuela
	Nube.creador = true
	Partida.datos["banderas"].erase("equipo_vuelo_hecho")
	Creador.preparar()
	M.cargar_mapa("vegas", 11, 7, "derecha")
	r = await volar("zancanegra", "alburquerque", "12_menu_volar_creador")
	ok(r == "volado" and M.mapa_id == "alburquerque", "el creador vuela con su Zancanegra")
	Nube.creador = false
	Datos._hora_forzada = -1

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
