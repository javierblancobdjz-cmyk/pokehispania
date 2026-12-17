extends Node
## Prueba de la ruta de Alcántara: las misiones 20 a 29 (guion «Ruta de las dehesas, el lince y Alcántara») ANDADAS de punta
## a punta, de Badajoz a la dehesa, Alburquerque, la Sierra de San Pedro (con su cueva) y Alcántara, y las mecánicas de
## «mapas con barreras»: entrenadores que te ven, entrenadores y pruebas que tapan el paso, cosas que se recogen, paso
## oculto, objetos del suelo, bancales, cueva oscura, despertar en el castillo, rastro de huellas, fundido y ovejas que siguen.
## Uso: godot --headless --path . -- --prueba=res://pruebas/alcantara.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## La ruta se recorre ANDANDO, casilla a casilla, con el mismo mover() del juego (un buscador de caminos elige los pasos),
## chocando con lo que tapa el paso, hablando con la gente y cruzando las salidas. Lo que la prueba FUERZA A MANO (no lo juega):
##  - da por hechas las misiones 1 a 19 con sus banderas (las recorren humo, viaje, caceres y parque) y empieza junto al
##    laboratorio de Badajoz;
##  - sube el equipo a nivel 30 para ganar siempre (el equilibrio se mide aparte, con el combate de verdad);
##  - apaga los encuentros de la hierba mientras anda (M.sin_encuentros), salvo donde los prueba (la cueva y el Gazapín);
##  - para capturar el Gazapín de la misión 23 se pone 90 redes finas y ninguna corriente;
##  - para la derrota, deja al equipo sin fuerzas a propósito, y luego le devuelve su nivel;
##  - la oscuridad de la cueva y el fundido solo se comprueban como dato (sin ventana no se pintan): hay capturas aparte.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")
const UI = preload("res://codigo/ui.gd")

var P
var M
var fallos := 0
var vistos: Array = []   ## todas las pantallas de texto que han salido, en orden
var _apuntadas := {}
var pasos_dados := 0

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

## Pasa textos hasta que no quede nada en pantalla, haya que elegir algo o se abra un combate.
func pasar_textos() -> void:
	for i in 900:
		await cuadros(2)
		_apuntar()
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

## Lleva un combate hasta el final atacando siempre. Devuelve el resultado.
func combatir() -> String:
	var c = el_combate()
	if c == null:
		return "sin_combate"
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 6000:
		if res[0] != "":
			break
		_apuntar()
		if con_opciones():
			await elige(0)  # Luchar, y luego el primer ataque
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:      # lo que se dice después (premio, quien se aparta andando)
		await cuadros(2)
		_apuntar()
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

# ---------------------------------------------------------------- andar

## A dónde lleva dar un paso hacia d desde p (null si el juego no deja): un paso normal o el salto de un bancal o de un murito.
func _destino(p: Vector2i, d: String) -> Variant:
	var q: Vector2i = M.destino_paso(p.x, p.y, d)  # lo mismo que decide mover(): bancales y muritos de lado incluidos
	return q if q.x >= 0 else null

## Camino de pasos hasta (x,y) por donde el juego deja. No pisa salidas (salvo que sean el destino) ni las casillas de «evitar».
func camino(x: int, y: int, evitar: Array = []) -> Variant:
	var ini := Vector2i(M.jx, M.jy)
	var fin := Vector2i(x, y)
	if ini == fin:
		return []
	var previo := {ini: null}
	var cola: Array = [ini]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			var q = _destino(p, d)
			if q == null or previo.has(q):
				continue
			if q != fin and (M._en_salida.has(q) or evitar.has(q)):
				continue
			previo[q] = [p, d]
			if q == fin:
				var r: Array = []
				var k: Vector2i = q
				while previo[k] != null:
					r.push_front(previo[k][1])
					k = previo[k][0]
				return r
			cola.append(q)
	return null

## Anda hasta (x,y). Devuelve "llega", "sin_camino", "combate" (algo ha saltado por el camino) o "mapa" (ha cruzado una salida).
func ir_a(x: int, y: int, evitar: Array = []) -> String:
	var c = camino(x, y, evitar)
	if c == null:
		return "sin_camino"
	var mapa0: String = M.mapa_id
	for d in c:
		M.sin_encuentros = 9
		M.paso(d)   # sin esperar: lo que salte (textos, combates) lo lleva la prueba
		pasos_dados += 1
		await cuadros(1)
		if el_combate() != null or M._alerta != null:
			await pasar_textos()
			return "combate"
		if not P.pila.is_empty() or M.bloqueado:
			await pasar_textos()
			if el_combate() != null:
				return "combate"
		if M.mapa_id != mapa0:
			return "mapa"
	return "llega" if M.jx == x and M.jy == y else "sin_camino"

## Choca contra lo que haya hacia d (o da el paso, si no hay nada) y pasa los textos.
func tocar(d: String) -> void:
	M.sin_encuentros = 9
	M.paso(d)
	await cuadros(1)
	await pasar_textos()

## Va a la casilla (x,y) y desde allí choca hacia d.
func ir_y_tocar(x: int, y: int, d: String, evitar: Array = []) -> String:
	var r: String = await ir_a(x, y, evitar)
	if r != "llega":
		return r
	await tocar(d)
	return "llega"

## Todas las casillas del mapa con esa letra (para pedir caminos que las eviten).
func casillas_con(letra: String) -> Array:
	var r: Array = []
	var filas: Array = M.mapa["filas"]
	for y in filas.size():
		for x in str(filas[y]).length():
			if str(filas[y])[x] == letra:
				r.append(Vector2i(x, y))
	return r

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id:
			return o
	return {}

func _textos_de(v) -> Array:
	if v is Array:
		return v
	var r: Array = []
	for t in str(v).split("|"):
		r.append(t.strip_edges())
	return r

## Lanza redes hasta que el combate acabe (curando al equipo entre tiradas). Devuelve el resultado.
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
		_apuntar()
		if con_opciones():
			for ind in Partida.datos["equipo"]:
				Alimana.curar(ind)
			tiradas += 1
			await elige(1)
		else:
			P.pulsar("aceptar")
			await cuadros(2)
	for i in 900:
		await cuadros(2)
		_apuntar()
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if con_opciones():
			await elige(1)
		elif not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

## Mira hacia d y pulsa (hablar con alguien o mirar una cosa que no tapa el paso).
func hablar(d: String) -> void:
	M.dir = d
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()

## Va a (x,y) y desde allí habla hacia d.
func ir_y_hablar(x: int, y: int, d: String, evitar: Array = []) -> String:
	var r: String = await ir_a(x, y, evitar)
	if r != "llega":
		r = await ir_a(x, y, evitar)   # si algo ha saltado por el camino (una misión que empieza o se cumple), se sigue
	if r != "llega":
		return r
	await hablar(d)
	return "llega"

func _tengo(especie: String) -> bool:
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if ind["especie"] == especie:
			return true
	return false

## El equipo del combate abierto, como ["especie:nivel", ...].
func equipo_rival() -> Array:
	var c = el_combate()
	if c == null:
		return []
	var r: Array = ["%s:%d" % [c.rival["especie"], int(c.rival["nivel"])]]
	for ind in c.reserva:
		r.append("%s:%d" % [ind["especie"], int(ind["nivel"])])
	return r

func mision(id: String) -> Dictionary:
	for m in Misiones.lista():
		if m["id"] == id:
			return m
	return {}

## ¿Han salido en pantalla, desde la marca, todas las pantallas de ese texto de la ficha (texto_inicio, texto_fin), enteras y por su orden?
func dichas(id: String, campo: String, desde: int) -> bool:
	var k := desde
	# sin las órdenes de escena de delante ({entra=…}, {sale}, {voz}), que no se ven (codigo/escena.gd)
	for pag in load("res://codigo/escena.gd").separar(Misiones.paginas(str(mision(id).get(campo, ""))))["paginas"]:
		var esta := false
		while k < vistos.size():
			k += 1
			if str(vistos[k - 1]) == str(pag):
				esta = true
				break
		if not esta:
			return false
	return true

func cuantos(id: String) -> int:
	return Partida.cuantos(id)

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	Partida.datos["visitados"]["badajoz"] = true
	print("       (la prueba sube el equipo a nivel 30, anda con los encuentros de la hierba apagados y da por hechas las misiones 1 a 19)")

	# ---- la flecha de la misión desde los cinco mapas de la ruta, con la partida tal como la deja humo (misión en marcha lejos)
	var g0: Dictionary = Misiones.guia("badajoz", 10, 2)
	var bien_guia := true
	var destinos := {}
	for mp in ["dehesa_norte", "alburquerque", "sierra_san_pedro", "cueva_san_pedro", "alcantara"]:
		var g: Dictionary = Misiones.guia(mp, 5, 5)
		var sig: Dictionary = Misiones.paso_siguiente(mp)
		destinos[mp] = "%s→%s" % [str(sig.get("mapa", "nada")), str(g.get("clase", "nada"))]
		if sig.is_empty() or g.is_empty() or str(g.get("clase", "")) != "salida":
			bien_guia = false
	ok(bien_guia and not g0.is_empty(), "la flecha de la misión funciona desde los cinco mapas de la ruta: señala la salida de vuelta hacia la misión en marcha %s" % str(destinos))

	# ---- datos: letras, alimañas, zonas, región
	var c: Dictionary = Datos.casillas
	ok(c["Y"].get("solido", false) and c["Y"].get("alto", false) and c["Z"].get("solido", false) and c["U"].get("bancal", false) and c["q"].get("solido", false) and c["z"].get("encuentro", false) and not c["o"].get("solido", false) and not c["w"].get("solido", false), "letras nuevas: Y alcornoque, Z granito, U bancal, o boca de cueva, q pared, w suelo y z pedregal de cueva")
	ok(str(c["G"].get("sprite", "")) == "casillas/hozado", "la G sigue siendo el césped hozado del parque (por eso el granito es la Z)")
	var nuevas := true
	for id in ["rabonegro", "anillona", "zancanegra"]:
		if not Datos.alimanas.has(id) or str(Datos.alimanas[id]["fuente"]) != "Sin contrastar" or Arte.textura("alimanas/" + id) == null:
			nuevas = false
	ok(nuevas and Datos.alimanas["rabonegro"]["tipo"] == "tierra" and Datos.alimanas["anillona"]["tipo"] == "noche" and Datos.alimanas["zancanegra"]["tipo"] == "aire", "las tres alimañas nuevas (Rabonegro, Anillona y Zancanegra) tienen ficha («Sin contrastar»), tipo y dibujo")
	ok(str(Datos.alimanas["rabonegro"]["nombre"]) == "Rabonegro" and str(Datos.alimanas["anillona"]["nombre"]) == "Anillona" and str(Datos.alimanas["zancanegra"]["nombre"]) == "Zancanegra", "y se llaman como en el guion")
	var viejas := false
	for id in ["meloncin", "ginetilla", "negrota", "barbazon"]:
		if Datos.alimanas.has(id):
			viejas = true
	ok(not viejas, "no queda ninguna especie con los nombres del piloto (ni Barbazón)")
	var barbo := Alimana.crear("barbillo", 11)
	var ev: Array = Alimana.ganar_exp(barbo, Alimana.exp_para_subir(11))
	ok(barbo["especie"] == "barbillo" and barbo["nivel"] == 12 and not ev.any(func(e): return e["tipo"] == "etapa"), "un Barbillo que llega al nivel 12 sigue siendo Barbillo (ya no hay Barbazón)")
	ok(Datos.encuentros.has("dehesa") and Datos.encuentros.has("sierra_san_pedro") and Datos.encuentros.has("cueva_san_pedro"), "hay zonas de alimañas para la dehesa, la sierra y la cueva")
	var sitios: Dictionary = Datos.region["sitios"]
	ok(sitios.has("dehesa_norte") and sitios["alburquerque"]["tipo"] == "ciudad" and sitios["sierra_san_pedro"]["tipo"] == "sierra" and (sitios["sierra_san_pedro"]["mapas"] as Array).has("cueva_san_pedro") and sitios["alcantara"]["tipo"] == "ciudad" and Arte.textura("iconos/sitio_sierra") != null, "el mapa de la región tiene la dehesa, Alburquerque, la sierra (con su cueva) y Alcántara, cada uno con su tipo")
	Partida.datos["misiones"]["las_zapatillas_de_jorge"] = "hecha"
	var lista: Array = Misiones.lista().filter(func(m): return str(m["id"]) != "las_zapatillas_de_jorge")  # sin contar la 0, «Las zapatillas de Jorge» (16-12): los números de misión siguen igual
	var ids: Array = []
	for m in lista.slice(19, 29):
		ids.append(m["id"])
	ok(lista.size() == 38 and str(lista[37]["id"]) == "correo_herminia" and str(lista[29]["id"]) == "lata_de_lucio" and ids == ["cancela_del_norte", "paso_canadiense", "castillo_de_alburquerque", "sin_conejos_no_hay_lince", "el_descorche", "pistas_y_lazos", "siguiendo_las_huellas", "la_foto", "ovejas_de_anselmo", "barquero_del_tajo"], "hay 38 misiones (de la 30 a la 38, Tajo arriba; la última, el correo de Herminia): las diez de la ruta van de la 20 a la 29, por su orden (%d)" % lista.size())
	var cadena := true
	for k in range(19, 29):
		if str(lista[k].get("despues_de", "")) != str(lista[k - 1]["id"]):
			cadena = false
	ok(cadena and str(lista[19]["despues_de"]) == "matriarca_del_parque", "cada una sale al acabar la anterior, y la 20 al acabar la matriarca del parque")
	var nombres_propios := false
	for m in lista:
		for k in m:
			if str(m[k]).contains("Dra. ") and not str(m[k]).contains("Dra. Blanco"):
				nombres_propios = true
	ok(not nombres_propios, "en las misiones la doctora es siempre «Dra. Blanco»")

	# ---- ninguna pantalla de texto de los mapas ni de las misiones de la ruta pasa de tres líneas
	var largos: Array = []
	var cuantos_textos := 0
	for mp in ["dehesa_norte", "alburquerque", "sierra_san_pedro", "cueva_san_pedro", "alcantara", "badajoz"]:
		for o in Datos.mapa(mp)["objetos"]:
			for k in o:
				if str(k).begins_with("texto"):
					for pag in _textos_de(o[k]):
						cuantos_textos += 1
						if UI.alto_parrafo(str(pag), 864, 30) > 134.0:
							largos.append("%s %d,%d %s" % [mp, o["x"], o["y"], k])
	for k in Datos.tienda["textos_alburquerque"]:
		if UI.alto_parrafo(str(Datos.tienda["textos_alburquerque"][k]), 864, 30) > 134.0:
			largos.append("tienda " + str(k))
	var paginas_mision := 0
	for m in lista.slice(19, 29):
		for k in ["texto_inicio", "texto_pendiente", "texto_persona", "texto_fin"]:
			for pag in str(m.get(k, "")).split("|", false):
				var t := pag.strip_edges()
				if t.begins_with("{"):
					t = t.substr(t.find("}") + 1).strip_edges()
				paginas_mision += 1
				if UI.alto_parrafo(t, 864, 30) > 134.0:
					largos.append("%s %s" % [m["id"], k])
		var premio: String = Misiones._texto_recompensa(m)
		for t in ["Misión nueva: «%s». %s" % [m["titulo"], Misiones.resumen(m)], "Misión cumplida: «%s».%s" % [m["titulo"], (" Recibes %s." % premio) if premio != "" else ""]]:
			if UI.alto_parrafo(t, 864, 30) > 134.0:
				largos.append("%s aviso" % m["id"])
	for extra in ["Llevas 2 de 3.", "Encuentras 2 redes finas.", "Te has salido del rastro y lo pierdes.", "Vuelves al último bolo de granito."]:
		if UI.alto_parrafo(extra, 864, 30) > 134.0:
			largos.append(extra)
	ok(largos.is_empty() and cuantos_textos > 60 and paginas_mision >= 40, "las %d pantallas de texto de los mapas de la ruta y las %d de sus misiones caben en tres líneas %s" % [cuantos_textos, paginas_mision, str(largos)])

	# ---- a mano: misiones 1 a 18 hechas y la 19 (la matriarca) en marcha
	for k in 18:
		Partida.datos["misiones"][lista[k]["id"]] = "hecha"
		for campo in ["bandera", "bandera_inicio"]:
			if str(lista[k].get(campo, "")) != "":
				Partida.poner_bandera(str(lista[k][campo]))
	Partida.datos["misiones"]["matriarca_del_parque"] = "activa"
	Partida.poner_bandera("muralla_ganada")

	# ---- Badajoz: la salida del norte y su cancela
	# Desde la mudanza (14-12) Badajoz es el mapa de la maqueta: por el norte se sale por el Puente de la Autonomía
	# (columnas 84 a 86), y la cancela está en el propio puente. El laboratorio tiene la puerta en 41,37.
	M.cargar_mapa("badajoz", 64, 28, "arriba")
	await cuadros(2)
	ok(M.transitable(72, 2) and M.objeto_en(72, 1) != null and str(M.objeto_en(72, 1).get("sprite", "")) == "casillas/cancela", "Badajoz: la salida del norte es el Puente de la Autonomía, con su cancela")
	ok(camino(72, 0) == null and camino(71, 0) == null and camino(73, 0) == null, "aun con «muralla_ganada», sin la misión 20 la cancela cierra el camino del norte")
	var marca := vistos.size()
	await ir_y_tocar(72, 2, "arriba")
	P.pulsar("aceptar")   # la cancela es una cosa corriente: se mira pulsando
	await pasar_textos()
	ok(aqui("badajoz", 72, 2) and dicho("Una cancela con candado.", marca), "se llega andando desde el laboratorio hasta la cancela y no se pasa (%s)" % donde())
	M.cargar_mapa("badajoz", 64, 28, "arriba")
	await cuadros(2)

	# ---- misión 20: la cancela del norte (la Profesora Encina, en el laboratorio)
	var r: String = await ir_a(64, 27)
	ok(r == "mapa" and aqui("laboratorio", 5, 7), "se entra andando en el laboratorio (%s, %s)" % [r, donde()])
	await ir_y_hablar(5, 2, "izquierda")
	if con_opciones():
		await elige(arriba().opciones.size() - 1)
		await pasar_textos()
	ok(Misiones.estado("cancela_del_norte") == "" and not Partida.bandera("cancela_norte"), "con la matriarca del parque sin acabar, la Profesora no da «La cancela del norte»")
	Partida.datos["misiones"]["matriarca_del_parque"] = "hecha"
	Partida.poner_bandera("parque_limpio")
	var perras: int = cuantos("perras")
	var ung: int = cuantos("unguento")
	marca = vistos.size()
	await hablar("izquierda")
	ok(Misiones.estado("cancela_del_norte") == "hecha" and Partida.bandera("cancela_norte") and dichas("cancela_del_norte", "texto_inicio", marca) and dicho("Misión cumplida: «La cancela del norte».", marca), "misión 20: acabada la matriarca, la Profesora dice lo del guion y la misión empieza y se cumple en la misma conversación")
	ok(cuantos("perras") == perras + 50 and cuantos("unguento") == ung + 2, "misión 20: 50 perras y 2 ungüentos (+%d, +%d)" % [cuantos("perras") - perras, cuantos("unguento") - ung])
	var dra_parque := {}
	for o in Datos.mapa("parque")["objetos"]:
		if str(o.get("id", "")) == "dra_blanco_parque":
			dra_parque = o
	ok(not dra_parque.is_empty() and not M.objeto_visible(dra_parque), "con la cancela abierta, la Dra. Blanco ya no está en el parque de Cáceres (se ha ido a Alburquerque)")
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("badajoz", 64, 28), "se sale andando del laboratorio (%s, %s)" % [r, donde()])
	var g1: Dictionary = Misiones.guia("badajoz", 64, 28)
	ok(str(g1.get("clase", "")) == "salida" and int(g1.get("y", -1)) == 0, "la flecha de la misión señala ahora la salida del norte de Badajoz (%s)" % str(g1))
	r = await ir_a(72, 0)
	ok(r == "mapa" and aqui("dehesa_norte", 22, 30), "con «cancela_norte» la cancela se abre y por el Puente de la Autonomía se sale andando a la dehesa (%s, %s)" % [r, donde()])
	ok(M.al_perder_del_mapa() == "", "antes de conocer Alburquerque, perder en la dehesa manda a casa (no vale para saltarse a Cipriano)")

	# ---- dehesa: carteles, hierba, bancal y Cipriano, que tapa el paso canadiense (misión 21)
	ok(str(M.objeto_en(20, 30).get("rotulo", "")) == "Badajoz" and str(M.objeto_en(6, 1).get("rotulo", "")) == "Alburquerque" and M.letra(21, 31) == "," and M.letra(5, 0) == ",", "dehesa: las dos salidas tienen camino y cartel con flecha")
	ok(str(M.mapa["encuentros"].get("j", "")) == "dehesa" and str(M.mapa.get("pesca", "")) == "dehesa_charca", "dehesa: la jara es la zona «dehesa» y en la charca se pesca")
	ok(camino(26, 17) == null and camino(5, 1) == null, "dehesa: sin ganar a Cipriano no se llega arriba del bancal ni a la salida del norte")
	var cam = camino(26, 19)
	var por_jara := 0
	var p := Vector2i(M.jx, M.jy)
	for d in cam:
		p = _destino(p, d)
		if M.letra(p.x, p.y) == "j":
			por_jara += 1
	var sin_jara = camino(26, 19, casillas_con("j"))
	print("       (dehesa: hasta Cipriano, el camino más corto son %d pasos, %d por jara; sin pisar jara: %s)" % [cam.size(), por_jara, "no hay camino" if sin_jara == null else "%d pasos" % sin_jara.size()])
	ok(cam.size() >= 30 and sin_jara == null, "dehesa: para llegar a Cipriano es obligado cruzar jara (no hay camino que la evite)")
	r = await ir_a(10, 19)
	M.sin_encuentros = 9
	var subio: bool = M.mover("arriba")
	await cuadros(2)
	ok(r == "llega" and not subio and aqui("dehesa_norte", 10, 19), "el bancal no se sube: desde abajo es un muro (%s)" % donde())
	r = await ir_a(25, 19)
	var vaq := cosa("vaquero_cipriano")
	ok(r == "llega" and int(vaq["x"]) == 26 and int(vaq["y"]) == 18 and not M.transitable(26, 18) and str(vaq.get("nombre", "")) == "Cipriano, el vaquero" and Misiones.estado("paso_canadiense") == "", "Cipriano está en el paso canadiense y lo tapa; su misión aún no ha empezado")
	var g2: Dictionary = Misiones.guia("dehesa_norte", 25, 19)
	ok(str(g2.get("clase", "")) == "meta" and int(g2.get("x", -1)) == 26 and int(g2.get("y", -1)) == 18, "la flecha de la misión señala a Cipriano (%s)" % str(g2))
	perras = cuantos("perras")
	marca = vistos.size()
	M.sin_encuentros = 9
	M.paso("derecha")   # entra en su línea de vista (mira abajo, dos casillas)
	var alerta0: bool = M._alerta != null and str(M._alerta.get("id", "")) == "vaquero_cipriano"
	await cuadros(1)
	await pasar_textos()
	var cv = el_combate()
	ok(alerta0 and cv != null and not cv.salvaje and Misiones.estado("paso_canadiense") == "activa" and dichas("paso_canadiense", "texto_inicio", marca) and dicho("Misión nueva: «El paso canadiense».", marca), "misión 21: Cipriano te reta al verte, dice lo del guion, empieza la misión y hay combate sin pulsar nada")
	ok(equipo_rival() == ["gazapin:8", "hozon:9"], "Cipriano lleva Gazapín de nivel 8 y Hozón de nivel 9 (%s)" % str(equipo_rival()))
	var rv: String = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_vaquero_cipriano") and Misiones.estado("paso_canadiense") == "hecha" and dichas("paso_canadiense", "texto_fin", marca) and dicho("Misión cumplida: «El paso canadiense».", marca), "misión 21: se le gana, explica el paso canadiense y la dehesa, avisa de los guardas y la misión se cumple sola (%s)" % rv)
	ok(cuantos("perras") == perras + 60, "misión 21: 60 perras (+%d)" % (cuantos("perras") - perras))
	ok(int(vaq["x"]) == 27 and int(vaq["y"]) == 19 and M.transitable(26, 18), "al perder, Cipriano se aparta a 27,19 y el paso queda libre (%d,%d)" % [vaq["x"], vaq["y"]])
	marca = vistos.size()
	r = await ir_a(26, 17)
	ok(r == "llega", "por el paso canadiense se sube andando al otro lado del bancal (%s)" % r)
	ok(Misiones.estado("castillo_de_alburquerque") == "activa" and dicho("Misión nueva: «El castillo de Alburquerque».", marca), "misión 22: empieza sola al dar el primer paso tras ganar a Cipriano")
	await ir_y_hablar(26, 19, "derecha")
	ok(dicho("Cipriano: Ojo en la sierra: hay unos guardas nuevos que no dejan pasar a nadie.", marca), "Cipriano, apartado, repite el aviso de los guardas")

	# ---- bancal: se baja de un salto y se vuelve por el paso
	await ir_a(10, 17)
	M.sin_encuentros = 9
	var bajo: bool = M.paso("abajo")
	await cuadros(2)
	ok(bajo and aqui("dehesa_norte", 10, 19), "el bancal se baja de un salto: de 10,17 a 10,19 (%s)" % donde())
	r = await ir_a(10, 17)
	ok(r == "llega", "y se vuelve arriba dando la vuelta por el paso (%s)" % r)

	# ---- el pescador: te ve y te llama
	var pes := cosa("pescador_charca")
	r = await ir_a(18, 14)
	ok(r == "llega" and M.quien_me_ve() == null, "junto a la charca, fuera de su línea, el pescador no te ve")
	marca = vistos.size()
	M.sin_encuentros = 9
	M.paso("arriba")   # entra en la que era su línea de vista (miraba a la izquierda, cuatro casillas)
	await cuadros(1)
	await pasar_textos()
	# Desde el 15-12 (MENOS-COMBATES) ya no para al pasar: lleva un bocadillo de combate y pelea solo si se le habla.
	ok(M._alerta == null and el_combate() == null and str(pes.get("reta", "")) == "hablando" and not pes.has("vista"), "al entrar en la que era su línea el pescador ya no te para: pelea solo si le hablas")
	r = await ir_y_hablar(19, 13, "derecha")
	var cp = el_combate()
	ok(r == "llega" and cp != null and cp.reserva.size() == 1 and int(pes["x"]) == 20 and int(pes["y"]) == 13 and dicho("Pescador:", marca), "hablándole dice lo suyo y hay combate, sin moverse de su puesto")
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_pescador_charca") and int(pes["x"]) == 20 and int(pes["y"]) == 13, "se le gana y sigue en su puesto (%s; %d,%d)" % [rv, pes["x"], pes["y"]])
	await ir_a(18, 12)
	r = await ir_a(18, 13)
	ok(r == "llega" and el_combate() == null and M.quien_me_ve() == null, "una vez vencido, ya no llama al pasar por delante")

	# ---- objetos del suelo: uno a la vista y uno escondido
	var finas: int = cuantos("red_fina")
	marca = vistos.size()
	r = await ir_y_tocar(25, 24, "abajo")
	ok(r == "llega" and cuantos("red_fina") == finas + 1 and M.objeto_en(25, 25) == null and dicho("Encuentras 1 red fina.", marca), "la bolsa del callejón del sureste se coge al chocar con ella: 1 red fina, una sola vez")
	ung = cuantos("unguento")
	var esc = M.objeto_en(22, 1)
	ok(esc != null and str(esc.get("oculto", "")) == "si" and M.transitable(22, 1), "en el rincón del norte hay algo escondido que no se ve ni estorba")

	# ---- la pastora y el guarda falso de la dehesa alta: se les esquiva
	var linea_pastora: Array = [Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 5)]
	var linea_fd: Array = [Vector2i(19, 6), Vector2i(20, 6), Vector2i(21, 6)]
	var pisa_linea := true
	for q in linea_pastora:
		if M.letra(q.x, q.y) != ",":
			pisa_linea = false
	var pst := cosa("pastora_dehesa")
	ok(pisa_linea and str(pst.get("reta", "")) == "hablando" and str(pst.get("mira", "")) == "derecha" and int(pst["x"]) == 8 and int(pst["y"]) == 5, "el camino de tierra a Alburquerque pasa por delante de la pastora (mira a la derecha, 5 casillas)")
	var fd := cosa("furtivo_dehesa")
	ok(M.letra(19, 6) == "," and str(fd.get("reta", "")) == "hablando" and str(fd.get("mira", "")) == "izquierda" and int(fd["x"]) == 22 and int(fd["y"]) == 6, "el camino que sube a la dehesa alta pasa por delante de un guarda falso (mira a la izquierda, 3 casillas)")
	marca = vistos.size()
	r = await ir_a(22, 1, linea_pastora + linea_fd)
	ok(r == "llega" and cuantos("unguento") == ung + 1 and M.objeto_en(22, 1) == null and dicho("Encuentras 1 ungüento.", marca) and not Partida.bandera("vencido_furtivo_dehesa"), "saliéndose del camino se esquiva al guarda falso, y al pisar el rincón aparece el ungüento escondido")
	r = await ir_a(19, 7, linea_pastora + linea_fd)
	marca = vistos.size()
	M.sin_encuentros = 9
	M.paso("arriba")
	await cuadros(1)
	await pasar_textos()
	var libre_fd: bool = M._alerta == null and el_combate() == null
	var r_fd: String = await ir_y_hablar(21, 6, "derecha")
	ok(r == "llega" and libre_fd and r_fd == "llega" and el_combate() != null and equipo_rival() == ["rabonegro:9", "hozon:9"] and int(fd["x"]) == 22 and dicho("Guarda: ¡Alto! Zona cerrada.", marca), "por el camino, el guarda falso ya no te para; hablándole dice «¡Alto! Zona cerrada.» y hay combate: Rabonegro y Hozón de nivel 9 (%s)" % str(equipo_rival()))
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_furtivo_dehesa") and int(fd["x"]) == 22 and int(fd["y"]) == 6, "se le gana y sigue en su puesto (%s)" % rv)
	r = await ir_a(9, 4, linea_pastora)
	ok(r == "llega" and el_combate() == null and not Partida.bandera("vencido_pastora_dehesa"), "dando el rodeo por la jara se llega al otro lado sin que la pastora te vea (%s)" % r)
	r = await ir_a(5, 0, linea_pastora)
	ok(r == "mapa" and aqui("alburquerque", 12, 24), "por el norte de la dehesa se entra andando en Alburquerque (%s, %s)" % [r, donde()])

	# ---- Alburquerque: carteles, puesto, castillo (misión 22 y curación)
	ok(str(M.objeto_en(13, 24).get("rotulo", "")) == "Badajoz" and str(M.objeto_en(23, 1).get("rotulo", "")) == "Sierra de San Pedro" and M.letra(12, 25) == "," and M.letra(22, 0) == ",", "Alburquerque: las dos salidas tienen camino y cartel con flecha")
	ok(str(M.objeto_en(5, 6).get("texto", [""])[0]) == "Castillo de Luna, siglo XV. Desde la torre se ve Portugal.", "el cartel del castillo dice lo del diseño")
	marca = vistos.size()
	r = await ir_y_tocar(8, 11, "arriba")
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and dicho("Tendera: Redes y ungüentos", marca) and con_opciones(), "el puesto de Alburquerque vende (con su tendera, no con la tía Paca)")
	await elige(arriba().opciones.size() - 1)
	await pasar_textos()
	ok(dicho("Tendera: Ojo en la sierra.", marca) and not dicho("Tía Paca", marca), "y se despide ella")
	var caldos: int = cuantos("caldo")
	marca = vistos.size()
	r = await ir_a(4, 4)
	ok(r == "llega" and Misiones.estado("castillo_de_alburquerque") == "hecha" and Partida.bandera("alburquerque") and dichas("castillo_de_alburquerque", "texto_fin", marca) and dicho("Misión cumplida: «El castillo de Alburquerque».", marca), "misión 22: al entrar en el patio del castillo, la Dra. Blanco dice lo del guion y la misión se cumple")
	ok(cuantos("caldo") == caldos + 2, "misión 22: 2 caldos (+%d)" % (cuantos("caldo") - caldos))
	var dra_c = M.objeto_en(5, 2)
	ok(dra_c != null and str(dra_c.get("id", "")) == "dra_blanco_castillo" and str(dra_c.get("guion", "")) == "arca" and str(dra_c.get("texto", [""])[0]) == "Dra. Blanco: Si te cansas, vuelve al castillo: aquí se cura todo.", "la Dra. Blanco está en el patio del castillo, con el arca")
	Partida.datos["equipo"][0]["vida"] = 3
	marca = vistos.size()
	r = await ir_y_hablar(3, 3, "arriba")
	ok(r == "llega" and Partida.datos["equipo"][0]["vida"] == Alimana.vida_max(Partida.datos["equipo"][0]) and dicho("Tus alimañas han recuperado las fuerzas.", marca), "en el patio del castillo, la guardesa cura al equipo")

	# ---- misión 23: sin conejos no hay lince (capturar un Gazapín y enseñárselo)
	marca = vistos.size()
	r = await ir_y_hablar(5, 3, "arriba")
	ok(r == "llega" and Misiones.estado("sin_conejos_no_hay_lince") == "activa" and dichas("sin_conejos_no_hay_lince", "texto_inicio", marca) and dicho("Misión nueva: «Sin conejos no hay lince».", marca), "misión 23: la Dra. Blanco pide un conejo con lo del guion")
	marca = vistos.size()
	await hablar("arriba")
	ok(Misiones.estado("sin_conejos_no_hay_lince") == "activa" and dicho("Captura un Gazapín", marca), "sin Gazapín, la Dra. Blanco recuerda el encargo")
	r = await ir_a(22, 0)
	ok(r == "mapa" and aqui("sierra_san_pedro", 3, 28), "por el norte de Alburquerque se entra andando en la sierra (%s, %s)" % [r, donde()])
	ok(M.al_perder_del_mapa() == "alburquerque 4,4 arriba", "conocido Alburquerque, quien pierde en la sierra despierta en el castillo")

	# ---- sierra: Ramiro, el corchero, tapa el paso; antes de la misión 23 no atiende
	ok(str(M.objeto_en(4, 28).get("rotulo", "")) == "Alburquerque" and str(M.objeto_en(31, 1).get("rotulo", "")) == "Alcántara" and M.letra(3, 29) == "," and M.letra(32, 0) == ",", "sierra: las dos salidas tienen camino y cartel con flecha")
	ok(camino(26, 19) == null and camino(8, 14) == null and camino(32, 1) == null, "sierra: sin Ramiro no se pasa al campo de granito, ni más allá")
	marca = vistos.size()
	r = await ir_y_hablar(26, 21, "arriba")
	ok(r == "llega" and dicho("Ramiro: Ahora no puedo atenderte.", marca) and Misiones.estado("el_descorche") == "" and not M.transitable(26, 20) and M.objeto_en(9, 22) == null, "antes de lo de los conejos, Ramiro tapa el paso y no da su misión (ni hay panas)")
	Partida.datos["objetos"]["red"] = 0
	Partida.datos["objetos"]["red_fina"] = 90
	await ir_a(3, 27)
	var capturado := false
	var combates := 0
	var salieron := {}
	for vuelta in 80:
		if capturado:
			break
		var salto_g := false
		for k in 400:
			M.sin_encuentros = 0
			M.paso("arriba" if (k / 4) % 2 == 0 else "abajo")
			await cuadros(1)
			if el_combate() != null or arriba() != null:
				salto_g = true
				break
		if not salto_g:
			break
		await pasar_textos()
		var cg = el_combate()
		if cg == null:
			continue
		combates += 1
		salieron[cg.rival["especie"]] = true
		if cg.rival["especie"] == "gazapin":
			var rr: String = await a_redes()
			capturado = rr == "captura" and _tengo("gazapin")
		else:
			await combatir()
		Partida.curar_equipo()
	ok(capturado and str(Partida.datos["cuaderno"].get("gazapin", "")) == "capturada", "andando por la jara de la sierra sale un Gazapín y se captura con la red (%d combates; salieron %s)" % [combates, str(salieron.keys())])
	M.sin_encuentros = 9
	r = await ir_a(3, 29)
	ok(r == "mapa" and aqui("alburquerque", 22, 1), "se vuelve andando a Alburquerque (%s, %s)" % [r, donde()])
	var redes: int = cuantos("red")
	marca = vistos.size()
	r = await ir_y_hablar(5, 3, "arriba")
	ok(r == "llega" and Misiones.estado("sin_conejos_no_hay_lince") == "hecha" and Partida.bandera("conejos_sanos") and dichas("sin_conejos_no_hay_lince", "texto_fin", marca), "misión 23: al enseñarle el Gazapín, la Dra. Blanco dice lo del guion y la misión se cumple")
	ok(cuantos("red") == redes + 3 and not _tengo("gazapin") and str(Partida.datos["cuaderno"].get("gazapin", "")) == "capturada", "misión 23: 3 redes; el Gazapín se suelta y queda apuntado en el Cuaderno (+%d)" % (cuantos("red") - redes))
	r = await ir_a(22, 0)

	# ---- misión 24: el descorche (Ramiro pide las tres panas)
	marca = vistos.size()
	r = await ir_y_tocar(26, 21, "arriba")
	ok(r == "llega" and el_combate() == null and Misiones.estado("el_descorche") == "activa" and Partida.bandera("descorche_pedido") and dichas("el_descorche", "texto_inicio", marca) and dicho("Misión nueva: «El descorche».", marca), "misión 24: al chocar con Ramiro pide ayuda con lo del guion y empieza la misión")
	ok(dicho("Ramiro: El hacha, sin tocar la capa de abajo, que es la que vive.", marca) and dicho("Llevas 0 de 3.", marca) and not M.transitable(26, 20), "Ramiro no deja pasar sin las tres panas (dice lo del hacha y cuántas llevas)")
	ok(M.objeto_en(9, 22) != null and M.objeto_en(14, 28) != null and M.objeto_en(25, 28) != null and M.letra(9, 23) == "Y" and M.letra(14, 29) == "Y" and M.letra(25, 29) == "Y", "salen las tres panas, cada una al pie de un alcornoque")
	var g3: Dictionary = Misiones.guia("sierra_san_pedro", 26, 21)
	ok(str(g3.get("clase", "")) == "meta" and M.objeto_en(int(g3.get("x", -1)), int(g3.get("y", -1))) != null and str(M.objeto_en(int(g3["x"]), int(g3["y"])).get("objeto_mision", "")) == "pana", "la flecha de la misión señala una pana que falta (%s)" % str(g3))
	for sitio in [[10, 22, "izquierda"], [14, 27, "abajo"], [25, 27, "abajo"]]:
		var rp: String = await ir_y_tocar(sitio[0], sitio[1], sitio[2])
		if rp != "llega":
			print("       (pana de %s: %s, en %s)" % [str(sitio), rp, donde()])
	ok(M.cuenta("pana") == 3 and M.objeto_en(9, 22) == null and M.objeto_en(14, 28) == null and M.objeto_en(25, 28) == null, "las tres panas se recogen al chocar con ellas y desaparecen (%d de 3)" % M.cuenta("pana"))
	var cor := cosa("ramiro")
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "ramiro" and str(o.get("tipo", "")) == "prueba":
			cor = o
	ung = cuantos("unguento")
	perras = cuantos("perras")
	marca = vistos.size()
	r = await ir_y_tocar(26, 21, "arriba")
	ok(r == "llega" and Partida.bandera("hecha_ramiro") and Misiones.estado("el_descorche") == "hecha" and Partida.bandera("descorche") and dichas("el_descorche", "texto_fin", marca) and dicho("Misión cumplida: «El descorche».", marca), "misión 24: con las tres, Ramiro explica el descorche, habla de las huellas y la misión se cumple sola")
	ok(cuantos("unguento") == ung + 2 and cuantos("perras") == perras + 80, "misión 24: 80 perras y 2 ungüentos (+%d, +%d)" % [cuantos("perras") - perras, cuantos("unguento") - ung])
	ok(int(cor["x"]) == 27 and int(cor["y"]) == 19 and M.transitable(26, 20), "y Ramiro se aparta a 27,19: el paso queda libre")

	# ---- misión 25: pistas y lazos (la Dra. Blanco, en el alcornocal)
	marca = vistos.size()
	r = await ir_y_hablar(27, 18, "derecha")
	ok(r == "llega" and Misiones.estado("pistas_y_lazos") == "activa" and Partida.bandera("pistas_buscadas") and dichas("pistas_y_lazos", "texto_inicio", marca) and dicho("Misión nueva: «Pistas y lazos».", marca), "misión 25: la Dra. Blanco, que ha llegado al alcornocal, pide las tres pistas con lo del guion")
	ok(str(M.objeto_en(13, 16).get("sprite", "")) == "casillas/huella" and str(M.objeto_en(22, 15).get("sprite", "")) == "casillas/excremento" and str(M.objeto_en(20, 9).get("sprite", "")) == "casillas/alambrada_pelos", "salen las tres pistas: la huella, el excremento y los pelos en la alambrada")
	ok(M.letra(22, 15) == "," and M.letra(21, 15) == "," and M.letra(23, 15) == "," and M.letra(22, 14) == "," and M.letra(22, 16) == ",", "el excremento está en un cruce de caminos")
	var fg := cosa("furtivo_granito")
	var linea_fg: Array = [Vector2i(16, 16), Vector2i(16, 17)]
	ok(camino(8, 14, casillas_con("j") + linea_fg) == null and camino(8, 14, linea_fg) != null and str(fg.get("reta", "")) == "hablando" and str(fg.get("mira", "")) == "abajo", "para llegar al paso del oeste hay que pasar por delante del guarda falso del granito o dar el rodeo por la jara (mira abajo, 4 casillas)")
	ok(str(fg.get("especie", "")) == "rabonegro" and int(fg.get("nivel", 0)) == 9 and str(fg.get("equipo", "")).begins_with("anillona:10") and str(fg.get("texto", [""])[0]) == "Guarda: ¡Alto! Zona cerrada.", "el guarda falso del granito lleva Rabonegro 9 y Anillona 10 y dice «¡Alto! Zona cerrada.»")
	marca = vistos.size()
	r = await ir_y_tocar(22, 16, "arriba")
	ok(r == "llega" and M.cuenta("pista") == 1 and dicho("Un excremento en un cruce de caminos.", marca), "primera pista: el excremento del cruce")
	r = await ir_y_tocar(14, 16, "izquierda", linea_fg)
	ok(r == "llega" and M.cuenta("pista") == 2 and dicho("Una huella redonda de cuatro dedos y sin uñas.", marca) and el_combate() == null and not Partida.bandera("vencido_furtivo_granito"), "segunda pista: la huella; por la jara de arriba se esquiva al guarda del granito (%s)" % r)
	r = await ir_a(8, 14, linea_fg)
	ok(r == "llega", "se llega al pie del paso del oeste (%s)" % r)

	# ---- guarda falso del paso: tapa la subida; primero se pierde a propósito (despertar en el castillo)
	var fp := cosa("furtivo_paso")
	ok(not M.transitable(8, 13) and camino(8, 12) == null, "el guarda falso del paso tapa la única subida al claro")
	var guardado: Array = []
	for ind in Partida.datos["equipo"]:
		guardado.append(ind["nivel"])
		ind["nivel"] = 2
		ind["vida"] = 1
	marca = vistos.size()
	await tocar("arriba")
	ok(el_combate() != null and equipo_rival() == ["rabonegro:9", "anillona:9", "hozon:10"] and dicho("Guarda: ¡Alto! Zona cerrada.", marca), "al chocar con él hay combate: Rabonegro 9, Anillona 9 y Hozón 10 (%s)" % str(equipo_rival()))
	var rd: String = await combatir()
	ok(rd == "derrota" and aqui("alburquerque", 4, 4) and not Partida.bandera("vencido_furtivo_paso") and Partida.datos["equipo"][0]["vida"] > 1, "si se pierde, se despierta en el patio del castillo de Alburquerque con las alimañas curadas (%s, %s)" % [rd, donde()])
	for k in Partida.datos["equipo"].size():
		Partida.datos["equipo"][k]["nivel"] = guardado[k]
		Alimana.curar(Partida.datos["equipo"][k])
	r = await ir_a(22, 0)
	var r2: String = await ir_a(8, 14, linea_fg)
	ok(r == "mapa" and r2 == "llega" and int(fp["x"]) == 8 and int(fp["y"]) == 13, "se vuelve andando desde el castillo hasta el guarda, que sigue en su paso (%s, %s)" % [r, r2])
	await tocar("arriba")
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_furtivo_paso") and int(fp["x"]) == 9 and int(fp["y"]) == 14 and M.transitable(8, 13), "a la segunda se le gana, se aparta a 9,14 y deja subir (%s)" % rv)

	# ---- el claro de la charca: la mata de jara, los pelos, Anselmo antes de tiempo y el guarda que huye
	var mata = M.objeto_en(3, 12)
	r = await ir_a(8, 11)
	ok(r == "llega" and mata != null and str(mata.get("tipo", "")) == "paso_oculto" and not M.transitable(3, 12) and M.letra(3, 12) == "o", "la boca oeste de la cueva está tapada por una mata de jara (paso oculto)")
	var fc := cosa("furtivo_charca")
	var linea_fc: Array = [Vector2i(13, 9), Vector2i(14, 9), Vector2i(15, 9), Vector2i(16, 9), Vector2i(17, 9)]
	ok(not M.transitable(12, 9) and int(fc.get("vista", 0)) == 5 and str(fc.get("mira", "")) == "derecha", "el guarda falso de la charca está plantado en la orilla norte y la vigila entera (mira a la derecha, 5 casillas)")
	finas = cuantos("red_fina")
	await ir_y_tocar(15, 4, "izquierda", linea_fc)
	ok(cuantos("red_fina") == finas + 1 and M.objeto_en(14, 3) == null, "en el rincón del noroeste hay una red fina a la vista (y todavía ninguna oveja)")
	marca = vistos.size()
	r = await ir_y_hablar(31, 6, "arriba", linea_fc)
	ok(r == "llega" and dicho("Tío Anselmo: La cancela está cerrada.", marca) and Misiones.estado("ovejas_de_anselmo") == "" and not M.transitable(31, 5) and camino(32, 1) == null and M.objeto_en(26, 1) != null, "antes de la foto, Anselmo tapa la cancela final y no da su misión (y los buitres están en su risco)")
	marca = vistos.size()
	r = await ir_y_tocar(20, 10, "arriba", linea_fc)
	ok(r == "llega" and M.cuenta("pista") == 3 and dicho("Pelos en una alambrada.", marca) and not Partida.bandera("vencido_furtivo_charca"), "tercera pista: los pelos de la alambrada, a la otra punta de la charca, dando la vuelta por el norte (%s, %s)" % [r, donde()])
	var g4: Dictionary = Misiones.guia("sierra_san_pedro", M.jx, M.jy)
	ok(str(g4.get("clase", "")) == "meta" and int(g4.get("x", -1)) == 12 and int(g4.get("y", -1)) == 9, "con las tres pistas, la flecha de la misión señala al guarda de la charca: falta el lazo (%s)" % str(g4))
	r = await ir_a(18, 9, linea_fc)
	marca = vistos.size()
	M.sin_encuentros = 9
	M.paso("izquierda")   # un paso más por la orilla y entra en su línea
	var alerta2: bool = M._alerta != null and str(M._alerta.get("id", "")) == "furtivo_charca"
	await cuadros(1)
	await pasar_textos()
	ok(r == "llega" and alerta2 and el_combate() != null and aqui("sierra_san_pedro", 17, 9) and int(fc["y"]) == 9 and int(fc["x"]) == 16 and dicho("Guarda: ¡Alto! Zona cerrada.", marca), "al pisar la orilla norte, el guarda te ve desde cinco casillas, se acerca y hay combate (%s)" % donde())
	ok(equipo_rival() == ["anillona:9", "rabonegro:10"], "lleva Anillona 9 y Rabonegro 10 (%s)" % str(equipo_rival()))
	rv = await combatir()
	var lazo = M.objeto_en(12, 9)
	ok(rv == "victoria" and dicho("El guarda huye y se le cae algo: un lazo de alambre.", marca) and not M.objeto_visible(fc) and M.objeto_en(16, 9) == null and lazo != null and str(lazo.get("sprite", "")) == "casillas/lazo", "se le gana, huye (ya no está) y donde estaba queda un lazo de alambre (%s)" % rv)
	marca = vistos.size()
	r = await ir_y_tocar(13, 9, "izquierda")
	ok(r == "llega" and M.cuenta("lazo") == 1 and M.objeto_en(12, 9) == null and dicho("Un lazo de alambre.", marca), "se recoge el lazo")
	perras = cuantos("perras")
	finas = cuantos("red_fina")
	marca = vistos.size()
	r = await ir_y_hablar(27, 18, "derecha", linea_fg)
	ok(r == "llega" and Misiones.estado("pistas_y_lazos") == "hecha" and Partida.bandera("pistas_lince") and dichas("pistas_y_lazos", "texto_fin", marca) and dicho("Misión cumplida: «Pistas y lazos».", marca), "misión 25: con las tres pistas y el lazo, la Dra. Blanco dice lo del guion (son furtivos) y la misión se cumple")
	ok(cuantos("perras") == perras + 80 and cuantos("red_fina") == finas + 1, "misión 25: 80 perras y 1 red fina (+%d, +%d)" % [cuantos("perras") - perras, cuantos("red_fina") - finas])

	# ---- misión 26: siguiendo las huellas (el rastro, la jara de la boca oeste, la cueva y la cámara en el arroyo)
	ok(Misiones.estado("siguiendo_las_huellas") == "activa" and Partida.bandera("rastro_lince") and dichas("siguiendo_las_huellas", "texto_inicio", marca) and dicho("Misión nueva: «Siguiendo las huellas».", marca), "misión 26: en la misma conversación, la Dra. Blanco manda seguir las huellas con lo del guion")
	var huellas: Array = M._huellas()
	var sitios_h: Array = []
	for h in huellas:
		sitios_h.append(Vector2i(int(h["x"]), int(h["y"])))
	ok(sitios_h == [Vector2i(13, 16), Vector2i(12, 14), Vector2i(10, 14), Vector2i(7, 10), Vector2i(5, 10), Vector2i(4, 12)] and not M.transitable(13, 16), "sale el rastro: seis huellas, de donde estaba la primera pista hasta la mata de jara de la boca oeste; no se pisan")
	r = await ir_a(14, 16, linea_fg)
	ok(r == "llega" and M._rastro_en and M._rastro_k >= 0, "al llegar junto a la primera huella se coge el rastro (huella %d)" % (M._rastro_k + 1))
	await ir_a(13, 18)
	var k_antes: int = M._rastro_k
	marca = vistos.size()
	r = await ir_a(13, 19)
	ok(aqui("sierra_san_pedro", 13, 18) and dicho("Te has salido del rastro y lo pierdes.", marca) and dicho("Vuelves al último bolo de granito.", marca) and M._rastro_k == k_antes and M.letra(14, 18) == "Z", "si te sales del rastro lo pierdes y vuelves al último bolo de granito por el que pasaste (%s, %s)" % [r, donde()])
	marca = vistos.size()
	r = await ir_a(13, 19)
	ok(r == "llega" and vistos.size() == marca and not M._rastro_en, "a la segunda sin avanzar ya no te devuelve: te deja ir (%s)" % r)
	for paso_r in [[13, 15], [11, 15], [8, 15], [8, 11]]:
		await ir_a(paso_r[0], paso_r[1])
	ok(aqui("sierra_san_pedro", 8, 11) and M._rastro_en and M._rastro_k == 3 and not Partida.bandera("seguido_lince") and not M.transitable(3, 12), "siguiendo las huellas por su orden se sube al claro: van cuatro de seis y la mata sigue cerrada (%s, huella %d)" % [donde(), M._rastro_k + 1])
	marca = vistos.size()
	r = await ir_a(5, 11)
	ok(aqui("sierra_san_pedro", 5, 11) and Partida.bandera("seguido_lince") and dicho("detrás hay una boca de cueva", marca) and M.objeto_en(3, 12) == null and M.transitable(3, 12) and M._huellas().is_empty() and M.objeto_en(13, 16) == null, "al llegar a la última huella, la mata de jara se quita, deja ver la boca de la cueva y las huellas desaparecen (%s)" % donde())

	# ---- la cueva: oscura, con pedregal obligado; lleva al bolsillo del arroyo
	r = await ir_a(3, 12)
	ok(r == "mapa" and aqui("cueva_san_pedro", 2, 12), "por la boca oeste se entra andando en la cueva (%s, %s)" % [r, donde()])
	ok(bool(M.mapa.get("oscuro", false)) and bool(M.mapa.get("interior", false)) and str(M.mapa["encuentros"].get("z", "")) == "cueva_san_pedro", "la cueva es un interior oscuro y su pedregal es la zona «cueva_san_pedro»")
	var por_z := 0
	var cc = camino(19, 12)
	p = Vector2i(M.jx, M.jy)
	for d in cc:
		p = _destino(p, d)
		if M.letra(p.x, p.y) == "z":
			por_z += 1
	ok(por_z >= 4, "cruzar la cueva obliga a pisar %d casillas de pedregal" % por_z)
	# encuentros de verdad en el pedregal
	await ir_a(4, 7)
	var salto := ""
	for vuelta in 200:
		M.sin_encuentros = 0
		M.paso("derecha" if M.jx < 8 else "izquierda")
		await cuadros(1)
		if el_combate() != null:
			salto = str(el_combate().rival["especie"])
			break
		if M.jx >= 8:
			for k in 3:
				M.sin_encuentros = 0
				M.paso("izquierda")
				await cuadros(1)
				if el_combate() != null:
					break
			if el_combate() != null:
				salto = str(el_combate().rival["especie"])
				break
	ok(["pinchurro", "anillona", "granduque"].has(salto), "andando por el pedregal de la cueva salta una alimaña de la zona (%s)" % salto)
	await pasar_textos()
	await combatir()
	caldos = cuantos("caldo")
	await ir_y_tocar(12, 10, "abajo")
	ok(cuantos("caldo") == caldos + 1, "en el rincón de la cueva hay un premio (1 caldo)")
	r = await ir_a(20, 12)
	ok(r == "mapa" and aqui("sierra_san_pedro", 32, 26), "por la boca este se sale andando al bolsillo del arroyo (%s, %s)" % [r, donde()])
	ok(camino(31, 6, [Vector2i(31, 28), Vector2i(32, 28), Vector2i(33, 28)]) == null and camino(31, 6) != null, "del bolsillo solo se sale saltando el bancal (o volviendo por la cueva)")
	ok(M.letra(30, 21) == "~" and M.letra(32, 21) == "~" and M.letra(34, 21) == "~" and M.objeto_en(32, 21) == null, "en el bolsillo corre un arroyo (y todavía no hay cámara)")
	perras = cuantos("perras")
	marca = vistos.size()
	r = await ir_a(32, 23)
	if r != "llega":
		r = await ir_a(32, 23)
	ok(r == "llega" and Misiones.estado("siguiendo_las_huellas") == "hecha" and Partida.bandera("camara_puesta") and dicho("Pones la cámara trampa en el arroyo.", marca) and dicho("Misión cumplida: «Siguiendo las huellas».", marca), "misión 26: al llegar al arroyo se pone la cámara trampa y la misión se cumple (%s)" % r)
	var camara = M.objeto_en(32, 21)
	ok(cuantos("perras") == perras + 60 and camara != null and str(camara.get("sprite", "")) == "casillas/camara_trampa", "misión 26: 60 perras, y la cámara queda puesta en el arroyo (+%d)" % (cuantos("perras") - perras))

	# ---- misión 27: la foto (fundido «Al día siguiente», la foto, el cabecilla y Tomasa)
	ok(str(mision("la_foto").get("fundido", "")) == "Al día siguiente" and M.objeto_en(33, 22) == null and M.objeto_en(30, 6) == null, "antes de mirar la cámara no están ni la Dra. Blanco en el arroyo ni el cabecilla en el paso del norte")
	marca = vistos.size()
	r = await ir_y_hablar(32, 22, "arriba")
	ok(r == "llega" and Misiones.estado("la_foto") == "activa" and Partida.bandera("foto_vista") and dichas("la_foto", "texto_inicio", marca) and dicho("Misión nueva: «La foto».", marca) and M._fundido == 0.0 and not M.bloqueado, "misión 27: al mirar la cámara pasa un día (fundido), sale la foto de la lince con sus cachorros y la Dra. Blanco dice lo del guion")
	ok(dicho("una lince con dos cachorros bebiendo en el arroyo", marca) and dicho("Dra. Blanco: Y esos buitres negros anidan en lo alto de los alcornoques de esta sierra.", marca) and not dicho("Pincelín", marca), "sale la foto y lo de los buitres negros; con otra inicial que no es el lince, no se habla de Pincelín")
	var mia: String = str(Partida.datos["banderas"].get("inicial", ""))
	Partida.datos["banderas"]["inicial"] = "pincelin"
	var con_lince: Array = Misiones.paginas(str(mision("la_foto")["texto_inicio"]))
	Partida.datos["banderas"]["inicial"] = mia
	var sin_lince: Array = Misiones.paginas(str(mision("la_foto")["texto_inicio"]))
	ok(mia != "pincelin" and con_lince.size() == sin_lince.size() + 1 and str(con_lince.back()) == "Dra. Blanco: ...ahora entiendo por qué tu Pincelín estaba tan inquieto.", "a quien eligió la línea del lince, la Dra. Blanco le dice además lo de su Pincelín (inicial de esta partida: %s)" % mia)
	var dra_a = M.objeto_en(33, 22)
	var cabe = M.objeto_en(30, 6)
	ok(dra_a != null and str(dra_a.get("id", "")) == "dra_blanco_arroyo" and cabe != null and str(cabe.get("id", "")) == "cabecilla_furtivos" and M.objeto_en(28, 18) == null, "ahora la Dra. Blanco está junto al arroyo (ya no en el alcornocal) y el cabecilla tapa el paso del norte")
	marca = vistos.size()
	await hablar("derecha")
	ok(dicho("Dra. Blanco: Esto no se cuenta por ahí, ¿eh? Ni el sitio ni la hora.", marca), "la Dra. Blanco, en el arroyo, repite que el sitio no se cuenta")
	await ir_a(32, 26)
	M.sin_encuentros = 9
	bajo = M.paso("abajo")
	await cuadros(2)
	ok(bajo and aqui("sierra_san_pedro", 32, 28), "del bolsillo se sale bajando el bancal: de 32,26 a 32,28 (%s)" % donde())
	M.sin_encuentros = 9
	subio = M.mover("arriba")
	await cuadros(2)
	ok(not subio and aqui("sierra_san_pedro", 32, 28), "y ya no se puede volver a subir")

	# ---- objeto escondido que se encuentra mirando la casilla
	ung = cuantos("unguento")
	r = await ir_a(3, 17, linea_fg)
	marca = vistos.size()
	await hablar("arriba")
	ok(r == "llega" and cuantos("unguento") == ung + 2 and dicho("Encuentras 2 ungüentos.", marca), "en el cuarto de granito del oeste, mirando la casilla, aparecen 2 ungüentos escondidos")

	# ---- el cabecilla de los furtivos y Tomasa, la guarda de verdad
	ok(camino(31, 6, linea_fg) == null and not M.transitable(30, 6), "con el cabecilla en el paso del norte no se llega a la cancela de Anselmo")
	perras = cuantos("perras")
	finas = cuantos("red_fina")
	caldos = cuantos("caldo")
	marca = vistos.size()
	r = await ir_y_tocar(29, 6, "derecha", linea_fg)
	ok(r == "llega" and el_combate() != null and equipo_rival() == ["hozon:10", "anillona:10", "rabonegro:10"] and dicho("Cabecilla: Esa foto no sale de aquí.", marca), "al chocar con el cabecilla dice lo del guion y hay combate: Hozón, Anillona y Rabonegro de nivel 10 (%s)" % str(equipo_rival()))
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_cabecilla_furtivos") and Misiones.estado("la_foto") == "hecha" and Partida.bandera("foto_lince") and dichas("la_foto", "texto_fin", marca) and dicho("Misión cumplida: «La foto».", marca), "misión 27: se le gana, llega Tomasa, dice lo del guion y la misión se cumple sola (%s)" % rv)
	ok(cuantos("perras") == perras + 120 and cuantos("red_fina") == finas + 2 and cuantos("caldo") == caldos + 2, "misión 27: 120 perras, 2 redes finas y 2 caldos (+%d, +%d, +%d)" % [cuantos("perras") - perras, cuantos("red_fina") - finas, cuantos("caldo") - caldos])
	var tom = M.objeto_en(31, 7)
	ok(M.objeto_en(30, 6) == null and M.transitable(30, 6) and tom != null and str(tom.get("id", "")) == "tomasa" and str(tom.get("sprite", "")) == "personas/tomasa" and Arte.textura("personas/tomasa") != null, "el cabecilla ya no está y Tomasa, la guarda de verdad, se queda junto al corral")

	# ---- misión 28: las ovejas de Anselmo
	marca = vistos.size()
	r = await ir_y_tocar(31, 6, "arriba", linea_fg)
	ok(r == "llega" and Misiones.estado("ovejas_de_anselmo") == "activa" and Partida.bandera("ovejas_buscadas") and dichas("ovejas_de_anselmo", "texto_inicio", marca) and dicho("Misión nueva: «Las ovejas del tío Anselmo».", marca) and dicho("Llevas 0 de 3.", marca), "misión 28: al chocar con Anselmo cuenta lo de sus ovejas con lo del guion y empieza la misión")
	ok(not M.transitable(31, 5) and camino(32, 1) == null and M.objeto_en(14, 3) != null and M.objeto_en(12, 12) != null and M.objeto_en(30, 15) != null, "Anselmo sigue tapando la cancela, y salen las tres ovejas: en el alcornocal, junto a la charca y entre los granitos")
	marca = vistos.size()
	await ir_y_hablar(31, 6, "abajo", linea_fg)
	ok(dicho("Tomasa: Por cierto, los guardas de verdad llevamos uniforme verde y placa", marca), "Tomasa repite lo del uniforme verde y la placa")
	marca = vistos.size()
	await ir_y_tocar(15, 3, "izquierda", linea_fg)
	ok(M.cuenta("oveja") == 1 and M.objeto_en(14, 3) == null and M._seguidores().size() == 1 and dicho("La oveja te sigue.", marca), "primera oveja, la del alcornocal: al tocarla te sigue")
	await ir_y_tocar(12, 11, "abajo", linea_fg)
	ok(M.cuenta("oveja") == 2 and M._seguidores().size() == 2, "segunda oveja, la de la charca")
	marca = vistos.size()
	r = await ir_y_tocar(31, 6, "arriba", linea_fg)
	ok(r == "llega" and dicho("Llevas 2 de 3.", marca) and not M.transitable(31, 5) and camino(32, 1) == null, "Anselmo no abre la cancela con dos ovejas: falta la de los granitos")
	await ir_y_tocar(30, 16, "arriba", linea_fg)
	ok(M.cuenta("oveja") == 3 and M._seguidores().size() == 3, "tercera oveja, la de los granitos")
	var pas := cosa("anselmo")
	for o in M.mapa["objetos"]:
		if str(o.get("id", "")) == "anselmo" and str(o.get("tipo", "")) == "prueba":
			pas = o
	perras = cuantos("perras")
	caldos = cuantos("caldo")
	marca = vistos.size()
	r = await ir_y_tocar(31, 6, "arriba", linea_fg)
	ok(r == "llega" and Partida.bandera("hecha_anselmo") and Misiones.estado("ovejas_de_anselmo") == "hecha" and Partida.bandera("ovejas_anselmo") and dichas("ovejas_de_anselmo", "texto_fin", marca) and dicho("Misión cumplida: «Las ovejas del tío Anselmo».", marca), "misión 28: con las tres ovejas, Anselmo dice lo del guion y la misión se cumple sola (%s)" % r)
	ok(cuantos("perras") == perras + 60 and cuantos("caldo") == caldos + 1, "misión 28: 60 perras y 1 caldo (+%d, +%d)" % [cuantos("perras") - perras, cuantos("caldo") - caldos])
	ok(int(pas["x"]) == 31 and int(pas["y"]) == 2 and M.transitable(31, 5) and M._seguidores().is_empty() and M.objeto_en(32, 6) != null and M.objeto_en(33, 6) != null and M.objeto_en(33, 7) != null, "Anselmo se aparta a 31,2 y las tres ovejas quedan en el corral (ya no te siguen)")
	ok(not Partida.bandera("vencido_furtivo_granito"), "toda la sierra se ha cruzado sin combatir con el guarda falso del granito (el que se esquiva)")
	r = await ir_a(32, 0)
	ok(r == "mapa" and aqui("alcantara", 12, 20), "por el norte de la sierra se entra andando en Alcántara (%s, %s)" % [r, donde()])

	# ---- Alcántara (mapa rehecho el 15-12, maqueta v3): curación, carteles, el puente con su arco, el guardia y el camión.
	# El tío Lucio, el barquero (misión 29, jefe), ya no pelea en el pueblo: espera al otro lado del puente, en los Riberos.
	ok(str(M.objeto_en(15, 20).get("rotulo", "")) == "Sierra de San Pedro" and M.letra(14, 21) == ",", "Alcántara: la salida a la sierra tiene camino y cartel con flecha")
	ok(str(M.objeto_en(16, 9).get("texto", [""])[0]).begins_with("Puente de Alcántara, año 104") and M.letra(13, 3) == "!" and M.letra(14, 3) == "!" and M.letra(15, 3) == "!", "el puente romano cruza el Tajo con tres casillas de ancho y tiene su cartel")
	Partida.datos["equipo"][0]["vida"] = 2
	r = await ir_y_hablar(18, 16, "abajo")
	ok(r == "llega" and Partida.datos["equipo"][0]["vida"] == Alimana.vida_max(Partida.datos["equipo"][0]), "en la plaza de Alcántara se cura el equipo (%s)" % r)
	ok(M.al_perder_del_mapa() == "alcantara 18,16 abajo" and str(Datos.mapa("riberos_tajo").get("al_perder", "")) == "alcantara 18,16 abajo", "quien pierde con el barquero despierta en la plaza de Alcántara, delante de la hospedera")
	ok(cosa("barquero_lucio").is_empty() and Datos.mapa("alcantara")["objetos"].all(func(o): return str(o.get("guion", "")) != "combate"), "en Alcántara ya no hay barquero ni ningún combate")
	r = await ir_a(14, 1)
	ok(r == "llega" and str(M.objeto_en(17, 1).get("texto", [""])[0]) == "Al norte, los Riberos del Tajo. Río arriba, Monfragüe." and M.transitable(14, 0) and Datos.mapa("alcantara")["salidas"].any(func(s): return int(s["x"]) == 14 and int(s["y"]) == 0 and str(s["a"]) == "riberos_tajo"), "se cruza el puente andando, por debajo del arco, hasta el cartel y el camino a los Riberos del Tajo (%s)" % r)
	r = await ir_a(14, 0)
	ok(r == "mapa" and aqui("riberos_tajo", 4, 22), "y al otro lado del puente se entra en los Riberos (%s, %s)" % [r, donde()])
	var bar := cosa("barquero_lucio")
	ok(camino(4, 19) == null and not M.transitable(3, 21) and not M.transitable(4, 21) and not M.transitable(5, 21) and not M.transitable(2, 21) and not M.transitable(6, 21) and str(bar.get("nombre", "")) == "el tío Lucio, el barquero", "nada más cruzar, el tío Lucio, su barca y el cesto de las redes tapan el camino entre dos berrocales")
	perras = cuantos("perras")
	finas = cuantos("red_fina")
	caldos = cuantos("caldo")
	marca = vistos.size()
	await tocar("arriba")
	await pasar_textos()
	var cb = el_combate()
	ok(cb != null and str(cb.rival.get("entrada", "")) == "jefe" and Misiones.estado("barquero_del_tajo") == "activa" and dichas("barquero_del_tajo", "texto_inicio", marca) and dicho("Misión nueva: «El barquero del Tajo».", marca), "misión 29: al chocar con el tío Lucio habla del puente con lo del guion, empieza la misión y hay combate de jefe")
	ok(equipo_rival() == ["chapotin:11", "zancanegra:11", "barbillo:12"] and cb != null and cb.reserva.size() == 2 and str(cb.reserva[1].get("mote", "")) == "El Abuelo", "lleva Chapotín 11, Zancanegra 11 y «el Abuelo», un Barbillo de nivel 12 (%s)" % str(equipo_rival()))
	rv = await combatir()
	ok(dicho("Tío Lucio: La cigüeña negra no es como la de los campanarios: es tímida, anida en los cortados del río y hay pocas parejas.", marca) and dicho("Tío Lucio: A este barbo lo llamo el Abuelo. Los barbos suben el río a frezar, y los pantanos les cortan el camino.", marca), "entre alimaña y alimaña dice lo de la cigüeña negra y lo del Abuelo")
	ok(rv == "victoria" and Partida.bandera("vencido_barquero_lucio") and Misiones.estado("barquero_del_tajo") == "hecha" and dichas("barquero_del_tajo", "texto_fin", marca) and dicho("Misión cumplida: «El barquero del Tajo».", marca), "misión 29: se gana al tío Lucio, señala Monfragüe y la misión se cumple sola (%s)" % rv)
	ok(cuantos("perras") == perras + 200 and cuantos("red_fina") == finas + 3 and cuantos("caldo") == caldos + 2, "misión 29: 200 perras, 3 redes finas y 2 caldos (+%d, +%d, +%d)" % [cuantos("perras") - perras, cuantos("red_fina") - finas, cuantos("caldo") - caldos])
	ok(int(bar["x"]) == 2 and int(bar["y"]) == 20 and M.objeto_en(3, 21) == null and M.objeto_en(5, 21) == null and M.transitable(4, 21) and camino(4, 19) != null, "el tío Lucio se aparta a 2,20, y su barca y su cesto ya no estorban")
	marca = vistos.size()
	await ir_y_hablar(3, 20, "izquierda")
	ok(dicho("Tío Lucio: Río arriba, siguiendo el Tajo, está Monfragüe, y allí sí que vas a ver buitres.", marca), "apartado, repite lo de Monfragüe")
	M.cargar_mapa("alcantara", 14, 1, "abajo")
	await cuadros(2)
	var todas := true
	for m in Misiones.lista():
		if Misiones.estado(m["id"]) != "hecha" and Misiones.lista().find(m) < 31:   # de la 31 en adelante es Tajo arriba: aún no se ha ido
			todas = false
	var sigue: Dictionary = Misiones.paso_siguiente("alcantara")
	print("       (siguiente paso: %s)" % str(sigue).substr(0, 160))
	ok(todas and Misiones.estado("lata_de_lucio") == "hecha" and Partida.bandera("lata_lucio"), "las 29 misiones hasta Alcántara están hechas y Lucio ya ha dado la lata (la 30)")

	# ---- después: la partida guardada y vuelta a cargar recuerda todo
	ok(Partida.guardar() and Partida.cargar(), "la partida se guarda y se vuelve a cargar")
	M.cargar_mapa("sierra_san_pedro", 26, 21, "arriba")
	await cuadros(2)
	ok(M.cuenta("pana") == 3 and M.cuenta("oveja") == 3 and M.cuenta("pista") == 3 and M.cuenta("lazo") == 1 and M.transitable(26, 20) and M.transitable(31, 5) and M.transitable(8, 13) and M.transitable(3, 12) and M.transitable(30, 6) and M.objeto_en(27, 19) != null and M.objeto_en(9, 14) != null and M.objeto_en(31, 2) != null and M.objeto_en(9, 22) == null and M.objeto_en(12, 9) == null and M._huellas().is_empty() and M._seguidores().is_empty(), "al cargar: las cuentas, los pasos abiertos, la gente apartada y lo recogido siguen igual")
	marca = vistos.size()
	await tocar("arriba")
	await tocar("arriba")
	ok(aqui("sierra_san_pedro", 26, 19), "y por el paso de Ramiro se anda sin que diga nada")
	# Desde el 15-12 Ramiro, apartado, reta a la prueba de planta (pruebas/tipos.gd la pasa); ganada, dice su frase de siempre.
	Partida.poner_bandera("vencido_ramiro_reto")
	await ir_y_hablar(27, 18, "abajo")
	ok(dicho("Ramiro: No se tala el árbol: el corcho vuelve a crecer y dentro de nueve años lo saco otra vez.", marca) and el_combate() == null, "Ramiro, apartado y con su prueba de planta ganada, dice su frase de después")

	# ---- el mapa de la región
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	ok(reg.sitio_actual() == "sierra_san_pedro" and reg.se_puede_viajar("alburquerque") and reg.se_puede_viajar("alcantara") and reg.se_puede_viajar("dehesa_norte") and reg.orden.has("alcantara"), "región: se está en la sierra y se puede viajar a la dehesa, Alburquerque y Alcántara, ya pisados")
	P.cerrar(reg)
	M.cargar_mapa("cueva_san_pedro", 2, 12, "derecha")
	reg = PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	ok(reg.sitio_actual() == "sierra_san_pedro", "región: la cueva cuenta como la sierra")
	P.cerrar(reg)
	print("       (pasos andados por la ruta: %d)" % pasos_dados)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
