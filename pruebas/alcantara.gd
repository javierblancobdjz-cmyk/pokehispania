extends Node
## Prueba de la ruta Badajoz → dehesa → Alburquerque → Sierra de San Pedro (con su cueva) → Alcántara, y de las
## mecánicas de «mapas con barreras»: entrenadores que te ven, entrenadores y pruebas que tapan el paso, cosas que se
## recogen, paso oculto, objetos del suelo, bancales, cueva oscura y despertar en el castillo.
## Uso: godot --headless --path . -- --prueba=res://pruebas/alcantara.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## La ruta se recorre ANDANDO, casilla a casilla, con el mismo mover() del juego (un buscador de caminos elige los pasos),
## chocando con lo que tapa el paso y cruzando las salidas. Lo que la prueba FUERZA A MANO (no lo juega):
##  - pone la bandera «muralla_ganada» (la da la misión 12, que ya recorre caceres.gd) y empieza junto al laboratorio de Badajoz;
##  - sube el equipo a nivel 30 para ganar siempre (el equilibrio se mide aparte, con el combate de verdad);
##  - apaga los encuentros de la hierba mientras anda (M.sin_encuentros), salvo en el trozo que los prueba;
##  - para la derrota, deja al equipo sin fuerzas a propósito, y luego le devuelve su nivel;
##  - la oscuridad de la cueva solo se comprueba como dato del mapa (sin ventana no se pinta): hay capturas aparte.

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

## A dónde lleva dar un paso hacia d desde p (null si el juego no deja): un paso normal o el salto de un bancal.
func _destino(p: Vector2i, d: String) -> Variant:
	var v: Vector2i = M.VEC[d]
	if d == "abajo" and M.casilla(p.x, p.y + 1).get("bancal", false):
		return Vector2i(p.x, p.y + 2) if M.transitable(p.x, p.y + 2) else null
	var q := p + v
	return q if M.transitable(q.x, q.y) else null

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
	print("       (la prueba sube el equipo a nivel 30, anda con los encuentros de la hierba apagados y pone a mano «muralla_ganada»)")

	# ---- datos: letras, alimañas, zonas, región
	var c: Dictionary = Datos.casillas
	ok(c["Y"].get("solido", false) and c["Y"].get("alto", false) and c["Z"].get("solido", false) and c["U"].get("bancal", false) and c["q"].get("solido", false) and c["z"].get("encuentro", false) and not c["o"].get("solido", false) and not c["w"].get("solido", false), "letras nuevas: Y alcornoque, Z granito, U bancal, o boca de cueva, q pared, w suelo y z pedregal de cueva")
	ok(str(c["G"].get("sprite", "")) == "casillas/hozado", "la G sigue siendo el césped hozado del parque (por eso el granito es la Z)")
	var nuevas := true
	for id in ["meloncin", "ginetilla", "negrota", "barbazon"]:
		if not Datos.alimanas.has(id) or str(Datos.alimanas[id]["fuente"]) != "Sin contrastar" or Arte.textura("alimanas/" + id) == null:
			nuevas = false
	ok(nuevas and Datos.alimanas["meloncin"]["tipo"] == "tierra" and Datos.alimanas["ginetilla"]["tipo"] == "noche" and Datos.alimanas["negrota"]["tipo"] == "aire" and Datos.alimanas["barbazon"]["tipo"] == "agua", "las cuatro alimañas nuevas tienen ficha («Sin contrastar»), tipo y dibujo")
	var barbo := Alimana.crear("barbillo", 11)
	var ev: Array = Alimana.ganar_exp(barbo, Alimana.exp_para_subir(11))
	ok(barbo["especie"] == "barbazon" and barbo["nivel"] == 12 and ev.any(func(e): return e["tipo"] == "etapa"), "un Barbillo que llega al nivel 12 se convierte en Barbazón")
	ok(Datos.encuentros.has("dehesa") and Datos.encuentros.has("sierra_san_pedro") and Datos.encuentros.has("cueva_san_pedro"), "hay zonas de alimañas para la dehesa, la sierra y la cueva")
	var sitios: Dictionary = Datos.region["sitios"]
	ok(sitios.has("dehesa_norte") and sitios["alburquerque"]["tipo"] == "ciudad" and sitios["sierra_san_pedro"]["tipo"] == "sierra" and (sitios["sierra_san_pedro"]["mapas"] as Array).has("cueva_san_pedro") and sitios["alcantara"]["tipo"] == "ciudad" and Arte.textura("iconos/sitio_sierra") != null, "el mapa de la región tiene la dehesa, Alburquerque, la sierra (con su cueva) y Alcántara, cada uno con su tipo")
	ok(Misiones.lista().size() == 19, "sigue habiendo 19 misiones: las pruebas de la ruta no son misiones (%d)" % Misiones.lista().size())

	# ---- ninguna pantalla de texto de los mapas nuevos pasa de tres líneas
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
	for extra in ["Corchero: Se me han caído tres panas de corcho monte abajo. Sin ellas no me muevo de aquí.", "Llevas 2 de 3.", "Encuentras 2 redes finas.", "Recibes 2 redes finas."]:
		if UI.alto_parrafo(extra, 864, 30) > 134.0:
			largos.append(extra)
	ok(largos.is_empty() and cuantos_textos > 60, "las %d pantallas de texto de los mapas de la ruta caben en tres líneas %s" % [cuantos_textos, str(largos)])

	# ---- Badajoz: la salida del norte y su cancela
	M.cargar_mapa("badajoz", 22, 9, "arriba")
	await cuadros(2)
	ok(M.letra(24, 0) == "," and M.letra(24, 4) == "," and M.letra(20, 5) == "," and str(M.objeto_en(23, 1).get("rotulo", "")) == "Alburquerque", "Badajoz: la salida del norte tiene su camino y su cartel con flecha")
	ok(camino(24, 0) == null and M.objeto_en(24, 1) != null and str(M.objeto_en(24, 1).get("sprite", "")) == "casillas/cancela", "sin «muralla_ganada», la cancela cierra el camino del norte")
	var marca := vistos.size()
	await ir_y_tocar(24, 2, "arriba")
	P.pulsar("aceptar")   # la cancela es una cosa corriente: se mira pulsando
	await pasar_textos()
	ok(aqui("badajoz", 24, 2) and dicho("Una cancela con candado.", marca), "se llega andando hasta la cancela y no se pasa (%s)" % donde())
	Partida.poner_bandera("muralla_ganada")
	var g0: Dictionary = Misiones.guia("badajoz", 24, 2)
	var r: String = await ir_a(24, 0)
	ok(r == "mapa" and aqui("dehesa_norte", 21, 30), "con «muralla_ganada» la cancela se abre y por el norte se sale andando a la dehesa (%s, %s)" % [r, donde()])
	ok(M.al_perder_del_mapa() == "", "antes de conocer Alburquerque, perder en la dehesa manda a casa (no vale para saltarse al vaquero)")

	# ---- dehesa: carteles, hierba, bancal y el vaquero que tapa el paso
	ok(str(M.objeto_en(20, 30).get("rotulo", "")) == "Badajoz" and str(M.objeto_en(6, 1).get("rotulo", "")) == "Alburquerque" and M.letra(21, 31) == "," and M.letra(5, 0) == ",", "dehesa: las dos salidas tienen camino y cartel con flecha")
	ok(str(M.mapa["encuentros"].get("j", "")) == "dehesa" and str(M.mapa.get("pesca", "")) == "dehesa_charca", "dehesa: la jara es la zona «dehesa» y en la charca se pesca")
	ok(camino(26, 17) == null and camino(5, 1) == null, "dehesa: sin ganar al vaquero no se llega arriba del bancal ni a la salida del norte")
	var cam = camino(26, 19)
	var por_jara := 0
	var p := Vector2i(M.jx, M.jy)
	for d in cam:
		p = _destino(p, d)
		if M.letra(p.x, p.y) == "j":
			por_jara += 1
	var sin_jara = camino(26, 19, casillas_con("j"))
	print("       (dehesa: hasta el vaquero, el camino más corto son %d pasos, %d por jara; sin pisar jara: %s)" % [cam.size(), por_jara, "no hay camino" if sin_jara == null else "%d pasos" % sin_jara.size()])
	ok(cam.size() >= 30 and sin_jara == null, "dehesa: para llegar al vaquero es obligado cruzar jara (no hay camino que la evite)")
	r = await ir_a(10, 19)
	M.sin_encuentros = 9
	var subio: bool = M.mover("arriba")
	await cuadros(2)
	ok(r == "llega" and not subio and aqui("dehesa_norte", 10, 19), "el bancal no se sube: desde abajo es un muro (%s)" % donde())
	r = await ir_a(26, 19)
	var vaq := cosa("vaquero_paso")
	ok(r == "llega" and int(vaq["x"]) == 26 and int(vaq["y"]) == 18 and not M.transitable(26, 18), "el vaquero está en el paso canadiense y lo tapa")
	marca = vistos.size()
	await tocar("arriba")   # chocar con él basta: no hace falta pulsar
	var cv = el_combate()
	ok(cv != null and cv.reserva.size() == 2 and not cv.salvaje and dicho("Vaquero:", marca), "al chocar con el vaquero empieza el combate: lleva tres alimañas (%s y dos más)" % (str(cv.rival["especie"]) if cv != null else "?"))
	var perras: int = Partida.cuantos("perras")
	var rv: String = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_vaquero_paso") and Partida.cuantos("perras") > perras, "se le gana y paga (%s)" % rv)
	ok(int(vaq["x"]) == 27 and int(vaq["y"]) == 19 and M.transitable(26, 18), "al perder, el vaquero se aparta a 27,19 y el paso queda libre (%d,%d)" % [vaq["x"], vaq["y"]])
	marca = vistos.size()
	r = await ir_a(26, 17)
	ok(r == "llega", "por el paso canadiense se sube andando al otro lado del bancal (%s)" % r)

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
	M.paso("arriba")   # entra en su línea de vista (mira a la izquierda, cuatro casillas)
	var alerta: bool = M._alerta != null and str(M._alerta.get("id", "")) == "pescador_charca"
	await cuadros(1)
	await pasar_textos()
	var cp = el_combate()
	ok(alerta and cp != null and cp.reserva.size() == 1 and int(pes["x"]) == 19 and int(pes["y"]) == 13 and M.dir == "derecha" and dicho("Pescador:", marca), "al entrar en su línea sale el «!», el pescador se acerca hasta ponerse al lado y hay combate sin pulsar nada")
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_pescador_charca") and int(pes["x"]) == 20 and int(pes["y"]) == 13, "se le gana y vuelve a su puesto (%s; %d,%d)" % [rv, pes["x"], pes["y"]])
	await ir_a(18, 12)
	r = await ir_a(18, 13)
	ok(r == "llega" and el_combate() == null and M.quien_me_ve() == null, "una vez vencido, ya no llama al pasar por delante")

	# ---- objetos del suelo: uno a la vista y uno escondido
	var finas: int = Partida.cuantos("red_fina")
	marca = vistos.size()
	r = await ir_y_tocar(25, 24, "abajo")
	ok(r == "llega" and Partida.cuantos("red_fina") == finas + 1 and M.objeto_en(25, 25) == null and dicho("Encuentras 1 red fina.", marca), "la bolsa del callejón del sureste se coge al chocar con ella: 1 red fina, una sola vez")
	var ung: int = Partida.cuantos("unguento")
	var esc = M.objeto_en(22, 1)
	ok(esc != null and str(esc.get("oculto", "")) == "si" and M.transitable(22, 1), "en el rincón del norte hay algo escondido que no se ve ni estorba")

	# ---- la pastora: se la esquiva dando el rodeo por la jara
	var linea_pastora: Array = [Vector2i(9, 5), Vector2i(10, 5), Vector2i(11, 5), Vector2i(12, 5), Vector2i(13, 5)]
	var pisa_linea := true
	for q in linea_pastora:
		if M.letra(q.x, q.y) != ",":
			pisa_linea = false
	var pst := cosa("pastora_dehesa")
	ok(pisa_linea and int(pst.get("vista", 0)) == 5 and str(pst.get("mira", "")) == "derecha" and int(pst["x"]) == 8 and int(pst["y"]) == 5, "el camino de tierra a Alburquerque pasa por delante de la pastora (mira a la derecha, 5 casillas)")
	marca = vistos.size()
	r = await ir_a(22, 1, linea_pastora)
	ok(r == "llega" and Partida.cuantos("unguento") == ung + 1 and M.objeto_en(22, 1) == null and dicho("Encuentras 1 ungüento.", marca), "al pisar el rincón aparece el ungüento escondido")
	r = await ir_a(9, 4, linea_pastora)
	ok(r == "llega" and el_combate() == null and not Partida.bandera("vencido_pastora_dehesa"), "dando el rodeo por la jara se llega al otro lado sin que la pastora te vea (%s)" % r)
	r = await ir_a(5, 0, linea_pastora)
	ok(r == "mapa" and aqui("alburquerque", 12, 14), "por el norte de la dehesa se entra andando en Alburquerque (%s, %s)" % [r, donde()])

	# ---- Alburquerque: carteles, puesto, castillo (curación)
	ok(str(M.objeto_en(13, 14).get("rotulo", "")) == "Badajoz" and str(M.objeto_en(23, 1).get("rotulo", "")) == "Sierra de San Pedro" and M.letra(12, 15) == "," and M.letra(22, 0) == ",", "Alburquerque: las dos salidas tienen camino y cartel con flecha")
	ok(str(M.objeto_en(5, 6).get("texto", [""])[0]) == "Castillo de Luna, siglo XV. Desde la torre se ve Portugal.", "el cartel del castillo dice lo del diseño")
	marca = vistos.size()
	r = await ir_y_tocar(9, 9, "arriba")
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and dicho("Tendera: Redes y ungüentos", marca) and con_opciones(), "el puesto de Alburquerque vende (con su tendera, no con la tía Paca)")
	await elige(arriba().opciones.size() - 1)
	await pasar_textos()
	ok(dicho("Tendera: Ojo en la sierra.", marca) and not dicho("Tía Paca", marca), "y se despide ella")
	Partida.datos["equipo"][0]["vida"] = 3
	marca = vistos.size()
	r = await ir_y_tocar(3, 3, "arriba")
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and Partida.datos["equipo"][0]["vida"] == Alimana.vida_max(Partida.datos["equipo"][0]) and dicho("Tus alimañas han recuperado las fuerzas.", marca), "en el patio del castillo, la guardesa cura al equipo")
	ok(M.objeto_en(5, 2) == null, "la Dra. Blanco no está en el castillo hasta acabar lo del parque (parque_limpio)")
	r = await ir_a(22, 0)
	ok(r == "mapa" and aqui("sierra_san_pedro", 3, 28), "por el norte de Alburquerque se entra andando en la sierra (%s, %s)" % [r, donde()])
	ok(M.al_perder_del_mapa() == "alburquerque 4,4 arriba", "conocido Alburquerque, quien pierde en la sierra despierta en el castillo")

	# ---- sierra: el corchero (prueba que tapa el paso) y sus tres panas
	ok(str(M.objeto_en(4, 28).get("rotulo", "")) == "Alburquerque" and str(M.objeto_en(31, 1).get("rotulo", "")) == "Alcántara" and M.letra(3, 29) == "," and M.letra(32, 0) == ",", "sierra: las dos salidas tienen camino y cartel con flecha")
	ok(camino(26, 19) == null and camino(8, 14) == null and camino(32, 1) == null, "sierra: sin el corchero no se pasa al campo de granito, ni más allá")
	marca = vistos.size()
	r = await ir_y_tocar(26, 21, "arriba")
	ok(r == "llega" and el_combate() == null and dicho("Corchero: Se me han caído tres panas", marca) and dicho("Llevas 0 de 3.", marca) and not M.transitable(26, 20), "el corchero no deja pasar sin las tres panas (dice cuántas llevas)")
	for sitio in [[20, 22, "izquierda"], [14, 27, "abajo"], [25, 27, "abajo"]]:
		var rp: String = await ir_y_tocar(sitio[0], sitio[1], sitio[2])
		if rp != "llega":
			print("       (pana de %s: %s, en %s)" % [str(sitio), rp, donde()])
	ok(M.cuenta("pana") == 3 and M.objeto_en(19, 22) == null and M.objeto_en(14, 28) == null and M.objeto_en(25, 28) == null, "las tres panas se recogen al chocar con ellas y desaparecen (%d de 3)" % M.cuenta("pana"))
	var cor := cosa("corchero")
	ung = Partida.cuantos("unguento")
	marca = vistos.size()
	r = await ir_y_tocar(26, 21, "arriba")
	ok(r == "llega" and Partida.bandera("hecha_corchero") and Partida.cuantos("unguento") == ung + 2 and dicho("Corchero: ¡Las tres!", marca) and dicho("Recibes 2 ungüentos.", marca), "con las tres, el corchero da la prueba por cumplida y regala 2 ungüentos")
	ok(int(cor["x"]) == 27 and int(cor["y"]) == 19 and M.transitable(26, 20), "y se aparta a 27,19: el paso queda libre")

	# ---- furtivo del campo de granito: se le esquiva por la jara de arriba
	var fg := cosa("furtivo_granito")
	var linea_fg: Array = [Vector2i(16, 16), Vector2i(16, 17)]
	ok(camino(8, 14, casillas_con("j") + linea_fg) == null and camino(8, 14, linea_fg) != null and int(fg.get("vista", 0)) == 4 and str(fg.get("mira", "")) == "abajo", "para llegar al paso del oeste hay que pasar por delante del furtivo del granito o dar el rodeo por la jara (mira abajo, 4 casillas)")
	r = await ir_a(8, 14, linea_fg)
	ok(r == "llega" and el_combate() == null and not Partida.bandera("vencido_furtivo_granito"), "por la jara de arriba se le esquiva: no te ve (%s)" % r)

	# ---- furtivo del paso: tapa la subida; primero se pierde a propósito (despertar en el castillo)
	var fp := cosa("furtivo_paso")
	ok(not M.transitable(8, 13) and camino(8, 12) == null, "el furtivo del paso tapa la única subida al claro")
	var guardado: Array = []
	for ind in Partida.datos["equipo"]:
		guardado.append(ind["nivel"])
		ind["nivel"] = 2
		ind["vida"] = 1
	marca = vistos.size()
	await tocar("arriba")
	var cf = el_combate()
	var equipo_fp: Array = []
	if cf != null:
		equipo_fp = [cf.rival["especie"]]
		for ind in cf.reserva:
			equipo_fp.append(ind["especie"])
	ok(cf != null and equipo_fp == ["meloncin", "ginetilla", "hozon"] and dicho("Guarda: Paso cerrado", marca), "al chocar con él hay combate: meloncillo, gineta y jabalí (%s)" % str(equipo_fp))
	var rd: String = await combatir()
	ok(rd == "derrota" and aqui("alburquerque", 4, 4) and not Partida.bandera("vencido_furtivo_paso") and Partida.datos["equipo"][0]["vida"] > 1, "si se pierde, se despierta en el patio del castillo de Alburquerque con las alimañas curadas (%s, %s)" % [rd, donde()])
	for k in Partida.datos["equipo"].size():
		Partida.datos["equipo"][k]["nivel"] = guardado[k]
		Alimana.curar(Partida.datos["equipo"][k])
	r = await ir_a(22, 0)
	var r2: String = await ir_a(8, 14, linea_fg)
	ok(r == "mapa" and r2 == "llega" and int(fp["x"]) == 8 and int(fp["y"]) == 13, "se vuelve andando desde el castillo hasta el furtivo, que sigue en su paso (%s, %s)" % [r, r2])
	await tocar("arriba")
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_furtivo_paso") and int(fp["x"]) == 9 and int(fp["y"]) == 14 and M.transitable(8, 13), "a la segunda se le gana, se aparta a 9,14 y deja subir (%s)" % rv)

	# ---- huellas del lince y furtivo de la charca (te ve: no hay rodeo corto)
	var mata = M.objeto_en(3, 12)
	r = await ir_a(8, 11)
	ok(r == "llega" and mata != null and str(mata.get("tipo", "")) == "paso_oculto" and not M.transitable(3, 12) and M.letra(3, 12) == "o", "la boca oeste de la cueva está tapada por una mata de jara (paso oculto)")
	await ir_y_tocar(9, 11, "derecha")
	ok(M.cuenta("huella") == 1 and M.objeto_en(10, 11) == null, "primera huella del lince, en el pasillo")
	var fc := cosa("furtivo_charca")
	ok(not M.transitable(12, 9) and int(fc.get("vista", 0)) == 5 and str(fc.get("mira", "")) == "derecha", "el furtivo de la charca está plantado en la orilla norte y la vigila entera (mira a la derecha, 5 casillas)")
	r = await ir_a(18, 9)
	ok(r == "llega" and el_combate() == null and not Partida.bandera("vencido_furtivo_charca"), "a la otra punta de la charca se llega dando la vuelta por el norte, sin que te vea (%s, %s)" % [r, donde()])
	marca = vistos.size()
	M.sin_encuentros = 9
	M.paso("izquierda")   # un paso más por la orilla y entra en su línea
	var alerta2: bool = M._alerta != null and str(M._alerta.get("id", "")) == "furtivo_charca"
	await cuadros(1)
	await pasar_textos()
	var cch = el_combate()
	ok(alerta2 and cch != null and aqui("sierra_san_pedro", 17, 9) and int(fc["y"]) == 9 and int(fc["x"]) == 16 and dicho("Guarda: ¡Eh! Los ciervos son míos.", marca), "al pisar la orilla norte, el furtivo te ve desde cinco casillas, se acerca y hay combate (%s)" % donde())
	rv = await combatir()
	ok(rv == "victoria" and int(fc["x"]) == 12 and int(fc["y"]) == 9, "se le gana y vuelve a su puesto (%s)" % rv)
	await ir_y_tocar(18, 10, "abajo")
	ok(M.cuenta("huella") == 2, "segunda huella, en el barro de la charca")
	marca = vistos.size()
	await ir_y_tocar(5, 10, "abajo")
	ok(M.cuenta("huella") == 3 and dicho("detrás hay una boca de cueva", marca) and M.objeto_en(3, 12) == null and M.transitable(3, 12), "con la tercera huella la mata desaparece y deja ver la boca de la cueva")

	# ---- ovejas del pastor (dos fuera, una en el bolsillo de la cueva) y objetos de la sierra
	finas = Partida.cuantos("red_fina")
	await ir_y_tocar(15, 4, "izquierda")
	await ir_y_tocar(15, 3, "izquierda")
	ok(Partida.cuantos("red_fina") == finas + 1 and M.cuenta("oveja") == 1, "en el rincón del noroeste: una red fina a la vista y la primera oveja")
	await ir_y_tocar(27, 4, "arriba")
	ok(M.cuenta("oveja") == 2 and M.objeto_en(26, 1) != null, "segunda oveja, en el risco de los buitres")
	marca = vistos.size()
	r = await ir_y_tocar(31, 6, "arriba")
	ok(r == "llega" and dicho("Pastor: Me faltan tres ovejas.", marca) and dicho("Llevas 2 de 3.", marca) and not M.transitable(31, 5) and camino(32, 1) == null, "el pastor no abre la cancela con dos ovejas: falta la del bolsillo")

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
	ok(["pinchurro", "ginetilla", "granduque"].has(salto), "andando por el pedregal de la cueva salta una alimaña de la zona (%s)" % salto)
	await pasar_textos()
	await combatir()
	var caldos: int = Partida.cuantos("caldo")
	await ir_y_tocar(12, 10, "abajo")
	ok(Partida.cuantos("caldo") == caldos + 1, "en el rincón de la cueva hay un premio (1 caldo)")
	r = await ir_a(20, 12)
	ok(r == "mapa" and aqui("sierra_san_pedro", 32, 26), "por la boca este se sale andando al bolsillo del arroyo (%s, %s)" % [r, donde()])
	ok(camino(31, 6, [Vector2i(31, 28), Vector2i(32, 28), Vector2i(33, 28)]) == null and camino(31, 6) != null, "del bolsillo solo se sale saltando el bancal (o volviendo por la cueva)")
	await ir_y_tocar(32, 24, "arriba")
	ok(M.cuenta("oveja") == 3, "tercera oveja, la del bolsillo")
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
	ung = Partida.cuantos("unguento")
	r = await ir_a(3, 17, linea_fg)
	M.dir = "arriba"
	marca = vistos.size()
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and Partida.cuantos("unguento") == ung + 2 and dicho("Encuentras 2 ungüentos.", marca), "en el cuarto de granito del oeste, mirando la casilla, aparecen 2 ungüentos escondidos")

	# ---- el pastor abre la cancela
	var pas := cosa("pastor_sierra")
	finas = Partida.cuantos("red_fina")
	marca = vistos.size()
	r = await ir_y_tocar(31, 6, "arriba", linea_fg)
	ok(r == "llega" and Partida.bandera("hecha_pastor_sierra") and Partida.cuantos("red_fina") == finas + 2 and dicho("Pastor: ¡Las tres!", marca), "con las tres ovejas, el pastor abre y regala 2 redes finas (%s)" % r)
	ok(int(pas["x"]) == 30 and int(pas["y"]) == 6 and M.transitable(31, 5), "y se aparta a 30,6")
	ok(not Partida.bandera("vencido_furtivo_granito"), "toda la sierra se ha cruzado sin combatir con el furtivo del granito (el que se esquiva)")
	r = await ir_a(32, 0)
	ok(r == "mapa" and aqui("alcantara", 14, 16), "por el norte de la sierra se entra andando en Alcántara (%s, %s)" % [r, donde()])

	# ---- Alcántara: curación, cartel y el barquero (jefe)
	ok(str(M.objeto_en(15, 16).get("rotulo", "")) == "Sierra de San Pedro" and M.letra(14, 17) == ",", "Alcántara: la salida a la sierra tiene camino y cartel con flecha")
	ok(str(M.objeto_en(16, 7).get("texto", [""])[0]).begins_with("Puente de Alcántara, año 104") and M.letra(14, 3) == "B", "el puente romano cruza el Tajo y tiene su cartel")
	Partida.datos["equipo"][0]["vida"] = 2
	r = await ir_y_tocar(16, 13, "arriba")
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and Partida.datos["equipo"][0]["vida"] == Alimana.vida_max(Partida.datos["equipo"][0]), "en la plaza de Alcántara se cura el equipo")
	ok(M.al_perder_del_mapa() == "alcantara 16,13 arriba", "quien pierde con el barquero despierta en la plaza de Alcántara")
	var bar := cosa("barquero_alcantara")
	ok(camino(14, 4) == null and not M.transitable(14, 5) and not M.transitable(15, 5), "el barquero y su barca tapan las dos mitades de la cabecera del puente")
	perras = Partida.cuantos("perras")
	marca = vistos.size()
	r = await ir_y_tocar(14, 6, "arriba")
	var cb = el_combate()
	var equipo_b: Array = []
	if cb != null:
		equipo_b = [cb.rival["especie"]]
		for ind in cb.reserva:
			equipo_b.append(ind["especie"])
	ok(r == "llega" and cb != null and equipo_b == ["nutrio", "negrota", "barbazon"] and str(cb.rival.get("entrada", "")) == "jefe" and dicho("Barquero: Este puente lleva dos mil años aquí", marca), "al chocar con el barquero empieza el combate del jefe: nutria, cigüeña negra y barbo gigante (%s)" % str(equipo_b))
	rv = await combatir()
	ok(rv == "victoria" and Partida.bandera("vencido_barquero_alcantara") and Partida.cuantos("perras") > perras + 100, "se gana al barquero y paga (%s, +%d perras)" % [rv, Partida.cuantos("perras") - perras])
	ok(int(bar["x"]) == 16 and int(bar["y"]) == 6 and M.objeto_en(15, 5) == null and M.transitable(14, 5), "el barquero se aparta a 16,6 y su barca ya no estorba")
	r = await ir_a(14, 1)
	ok(r == "llega" and str(M.objeto_en(17, 1).get("texto", [""])[0]) == "Monfragüe, río arriba (próximamente)." and not M.transitable(14, 0), "se cruza el puente andando hasta la valla y el cartel de Monfragüe (%s)" % r)

	# ---- después: la partida guardada y vuelta a cargar recuerda todo
	ok(Partida.guardar() and Partida.cargar(), "la partida se guarda y se vuelve a cargar")
	M.cargar_mapa("sierra_san_pedro", 26, 21, "arriba")
	await cuadros(2)
	ok(M.cuenta("pana") == 3 and M.cuenta("oveja") == 3 and M.cuenta("huella") == 3 and M.transitable(26, 20) and M.transitable(31, 5) and M.transitable(8, 13) and M.transitable(3, 12) and M.objeto_en(27, 19) != null and M.objeto_en(9, 14) != null and M.objeto_en(19, 22) == null, "al cargar: las cuentas, los pasos abiertos, la gente apartada y lo recogido siguen igual")
	marca = vistos.size()
	await tocar("arriba")
	await tocar("arriba")
	ok(aqui("sierra_san_pedro", 26, 19), "y por el paso del corchero se anda sin que diga nada")
	M.cargar_mapa("sierra_san_pedro", 26, 18, "abajo")
	await cuadros(2)
	M.dir = "derecha"
	await ir_a(27, 18)
	M.dir = "abajo"
	P.pulsar("aceptar")
	await pasar_textos()
	ok(dicho("Corchero: El alcornoque se pela cada nueve años.", marca), "el corchero, apartado, dice su frase de después")

	# ---- el mapa de la región y la flecha de la misión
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
	var bien_guia := true
	var destinos := {}
	for mp in ["dehesa_norte", "alburquerque", "sierra_san_pedro", "cueva_san_pedro", "alcantara"]:
		var g: Dictionary = Misiones.guia(mp, 5, 5)
		var sig: Dictionary = Misiones.paso_siguiente(mp)
		destinos[mp] = "%s→%s" % [str(sig.get("mapa", "nada")), str(g.get("clase", "nada"))]
		if not sig.is_empty() and g.is_empty():
			bien_guia = false
		if not g.is_empty() and str(g.get("clase", "")) != "salida":
			bien_guia = false
	ok(bien_guia and not g0.is_empty(), "la flecha de la misión funciona desde los cinco mapas nuevos: señala la salida de vuelta hacia la misión en marcha %s" % str(destinos))
	print("       (pasos andados por la ruta: %d)" % pasos_dados)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
