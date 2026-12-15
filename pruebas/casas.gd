extends Node
## Prueba de las cinco casas de Cáceres y sus misiones secundarias (S1 a S5).
## Uso: godot --headless --path . -- --prueba=res://pruebas/casas.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Se recorre ANDANDO, casilla a casilla, con el mismo mover() del juego (un buscador de caminos elige los pasos): se entra
## por la puerta de cada casa, se habla, se combate y se sale por el felpudo. Lo que la prueba FUERZA A MANO (no lo juega):
##  - da por hechas las misiones 2 a 11 de la historia y deja la 12 en marcha (ya las recorre caceres.gd); a mitad de la
##    prueba pone «vencido_cetrera_aldonza» y da la 12 por cumplida (muralla_ganada), para que Aldonza baje a su halconera;
##  - sube el equipo a nivel 30 para ganar siempre (los niveles del campeón y de la revancha se miden aparte);
##  - mete una Crotora capturada en el equipo (la cigüeña no sale en Cáceres: sale en los carrizos del Guadiana);
##  - deja a una alimaña con un punto de vida para ver que la posadera cura;
##  - al final enciende la marca de creador en memoria (sin servidor) para ver cómo deja las secundarias su perfil.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const PantallaCuaderno = preload("res://codigo/pantalla_cuaderno.gd")
const Alimana = preload("res://codigo/alimana.gd")
const Creador = preload("res://codigo/creador.gd")
const UI = preload("res://codigo/ui.gd")

const SECUNDARIAS := ["melon_del_campanero", "por_san_blas", "campeon_del_barrio", "visita_guiada", "la_revancha"]
const CASAS := ["fruteria", "casa_petra", "posada", "palacio", "halconera"]

var P
var M
var fallos := 0
var vistos: Array = []   ## todas las pantallas de texto que han salido, en orden
var _apuntadas := {}
var pasos_dados := 0
var evitar: Array = []   ## casillas que la prueba no pisa: las que arrancan la misión 13 de la historia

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
	for i in 900:      # lo que se dice después
		await cuadros(2)
		_apuntar()
		if P.pila.is_empty() and not M.bloqueado and not M.moviendo:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	return res[0]

# ---------------------------------------------------------------- andar

## Camino de pasos hasta (x,y) por donde el juego deja. No pisa salidas (salvo que sean el destino) ni las casillas de «evitar».
func camino(x: int, y: int) -> Variant:
	var ini := Vector2i(M.jx, M.jy)
	var fin := Vector2i(x, y)
	if ini == fin:
		return []
	var previo := {ini: null}
	var cola: Array = [ini]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			var q: Vector2i = p + M.VEC[d]
			if not M.transitable(q.x, q.y) or previo.has(q):
				continue
			if q != fin and (M._en_salida.has(q) or (M.mapa_id == "caceres" and evitar.has(q))):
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

## Anda hasta (x,y), pasando los textos que salten. Devuelve "llega", "sin_camino" o "mapa" (ha cruzado una salida).
func ir_a(x: int, y: int) -> String:
	var c = camino(x, y)
	if c == null:
		return "sin_camino"
	var mapa0: String = M.mapa_id
	for d in c:
		M.paso(d)   # sin esperar: lo que salte lo lleva la prueba
		pasos_dados += 1
		await cuadros(1)
		if not P.pila.is_empty() or M.bloqueado:
			await pasar_textos()
		if M.mapa_id != mapa0:
			return "mapa"
	return "llega" if M.jx == x and M.jy == y else "sin_camino"

## Choca contra lo que haya hacia d (o da el paso, si no hay nada) y pasa los textos.
func tocar(d: String) -> void:
	M.paso(d)
	pasos_dados += 1
	await cuadros(1)
	await pasar_textos()

## Va a (x,y), se gira hacia d y pulsa «Hablar · Ver».
func ir_y_hablar(x: int, y: int, d: String) -> String:
	var r: String = await ir_a(x, y)
	if r != "llega":
		return r
	M.mover(d)   # delante hay alguien: solo se gira
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	return "llega"

func aqui(mapa: String, x: int, y: int) -> bool:
	return M.mapa_id == mapa and M.jx == x and M.jy == y

func donde() -> String:
	return "%s %d,%d" % [M.mapa_id, M.jx, M.jy]

func cosa(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return {}

func _textos_de(v) -> Array:
	if v is Array:
		return v
	var r: Array = []
	for t in str(v).split("|"):
		if t.strip_edges() != "":
			r.append(t.strip_edges())
	return r

## Entra andando por la puerta (px,py) de Cáceres, desde la casilla de debajo. Comprueba mapa, rótulo y sitio de la región.
func entrar(casa: String, px: int, py: int, rotulo: String) -> void:
	var r: String = await ir_a(px, py + 1)
	var puerta: bool = "P3đ".contains(M.letra(px, py))  # 15-12: puertas verdes y portada de granito (aspecto nuevo de Cáceres)
	if r == "llega":
		await tocar("arriba")
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	var sitio: String = reg.sitio_actual()
	P.cerrar(reg)
	await cuadros(2)
	ok(r == "llega" and puerta and aqui(casa, 4, 6) and str(M.mapa.get("rotulo", "")) == rotulo and M.rotulo_t > 0.0 and bool(M.mapa.get("interior", false)) and sitio == "caceres", "%s: se entra andando por su puerta (%d,%d) y arriba sale el rótulo «%s»; en el mapa de la región cuenta como Cáceres (%s, %s)" % [casa, px, py, rotulo, donde(), sitio])

## Sale andando por el felpudo y comprueba que deja delante de la puerta, mirando a la calle.
func salir(casa: String, px: int, py: int) -> void:
	var r: String = await ir_a(4 if M.jx <= 4 else 5, 7)
	ok(r == "mapa" and aqui("caceres", px, py + 1) and M.dir == "abajo", "%s: se sale andando por el felpudo y se queda delante de la puerta (%s)" % [casa, donde()])

func historia() -> Dictionary:
	var h := {}
	for m in Misiones.lista():
		h[str(m["id"])] = Misiones.estado(str(m["id"]))
	return h

func paso_de_historia() -> String:
	var p: Dictionary = Misiones.paso_siguiente("caceres")
	if p.is_empty():
		return "nada"
	return "%s en %s %s,%s" % [str(p["mision"]["id"]), str(p["mapa"]), str(p.get("x", "-")), str(p.get("y", "-"))]

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	for id in ["ovejas_en_la_calzada", "cencerro_del_manso", "calzada_arriba", "pedorreta_del_llano", "nido_por_los_suelos", "ramas_de_higuera", "sarmientos_del_banco", "nino_del_tirachinas", "el_revolcadero"]:
		Partida.datos["misiones"][id] = "hecha"
	Partida.datos["misiones"]["cetrera_de_la_muralla"] = "activa"
	for b in ["jaral_abierto", "calzada_abierta", "vencido_venado_viejo", "llanos_visitados", "sison_anillado", "caceres_visitado", "nido_puesto", "vencido_nino_tirachinas", "vencido_barrigon", "collar_puesto"]:
		Partida.poner_bandera(b)
	for sitio in ["badajoz", "vegas", "merida", "llanos", "caceres"]:
		Partida.datos["visitados"][sitio] = true
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	print("       (la prueba da por hechas las misiones 2 a 11, deja la 12 en marcha y sube el equipo a nivel 30)")
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			evitar.append(Vector2i(12 + dx, 4 + dy))   # junto a 12,4 empieza sola la misión 13: la prueba no pasa por ahí

	# ---- las fichas: historia y secundarias, por separado
	var n_historia: int = Misiones.lista().size()
	var sec: Array = []
	for m in Misiones.secundarias():
		sec.append(str(m["id"]))
	ok(sec.slice(0, 5) == SECUNDARIAS and sec.size() == 32 and Misiones.todas().size() == n_historia + 32, "hay 32 misiones secundarias: las cinco de Cáceres, las nueve de Badajoz, el balón del Nuevo Vivero, el salto de leyenda de Monfragüe, las ocho de la Plaza de los Vecinos y las dos de Tajo arriba (%s), aparte de las %d de la historia" % [str(sec), n_historia])
	var limpias := true
	for m in Misiones.lista():
		if bool(m.get("secundaria", false)) or sec.has(str(m.get("despues_de", ""))):
			limpias = false
	for m in Misiones.secundarias():
		# Una secundaria solo puede ir detrás de otra secundaria (la riada de Badajoz son tres seguidas), y su bandera no la pide la historia.
		if (str(m.get("despues_de", "")) != "" and not sec.has(str(m.get("despues_de", "")))) or str(m.get("la_da", "")) == "":
			limpias = false
		for h in Misiones.lista():
			if str(m.get("bandera", "")) != "" and str(h.get("necesita_bandera", "")) == str(m.get("bandera", "")):
				limpias = false
	ok(limpias, "ninguna misión de la historia es secundaria ni depende de una ni de su bandera; las secundarias solo van «después de» otra secundaria y las da alguien")

	# ---- ninguna pantalla de texto nueva pasa de tres líneas
	var largos: Array = []
	var cuantos_textos := 0
	var paginas: Array = []
	for mp in CASAS:
		for o in Datos.mapa(mp)["objetos"]:
			for k in o:
				if str(k).begins_with("texto"):
					for pag in _textos_de(o[k]):
						paginas.append(["%s %d,%d %s" % [mp, o["x"], o["y"], k], str(pag)])
	for o in Datos.mapa("caceres")["objetos"]:
		if (int(o["y"]) >= 22 and int(o["x"]) >= 7 and int(o["x"]) <= 11) or (int(o["x"]) == 21 and int(o["y"]) == 13):
			for pag in _textos_de(o.get("texto", [])):
				paginas.append(["caceres %d,%d" % [o["x"], o["y"]], str(pag)])
	for m in Misiones.secundarias():
		for k in ["texto_inicio", "texto_pendiente", "texto_persona", "texto_fin"]:
			for pag in _textos_de(m.get(k, "")):
				paginas.append(["%s %s" % [m["id"], k], str(pag)])
		paginas.append([str(m["id"]) + " misión nueva", "Misión nueva: «%s». %s" % [m["titulo"], Misiones.resumen(m)]])
		var premio: String = Misiones._texto_recompensa(m)
		paginas.append([str(m["id"]) + " misión cumplida", "Misión cumplida: «%s». Recibes %s." % [m["titulo"], premio]])
		paginas.append([str(m["id"]) + " diario", "Secundaria en marcha (1 de 1): «%s». %s" % [m["titulo"], Misiones.resumen(m)]])
	paginas.append(["diario secundarias", "Secundarias cumplidas (5 de 5): El melón del campanero, Por San Blas, El campeón del barrio, Visita guiada, La revancha."])
	for par in paginas:
		cuantos_textos += 1
		if UI.alto_parrafo(str(par[1]), 864, 30) > 134.0:
			largos.append(par[0])
	ok(largos.is_empty() and cuantos_textos > 80, "las %d pantallas de texto de las casas, de lo nuevo de Cáceres y de las secundarias caben en tres líneas %s" % [cuantos_textos, str(largos)])

	# ---- Cáceres: tres casas menos; en su sitio, huerto, naranjos y pozo
	M.cargar_mapa("caceres", 12, 28, "arriba")
	await cuadros(2)
	var tejados := 0
	var puertas: Array = []
	for y in M.alto:
		for x in M.ancho:
			if "P3đ".contains(M.letra(x, y)):
				puertas.append("%d,%d" % [x, y])
	# Casas: grupos de fachada contados por su primera casilla de la fila de abajo (la de la puerta). Desde el 15-12 las casas
	# de Cáceres son de granito y dos plantas: fachada «6», «2», «3», «đ»; encima, el piso alto («6», «5», «2»).
	var fach := "W#P632đ"
	for y in M.alto:
		for x in M.ancho:
			# (de tres casillas de ancho o más: la torre del campanario, de una, no es una casa)
			if fach.contains(M.letra(x, y)) and "T652".contains(M.letra(x, y - 1)) and not fach.contains(M.letra(x, y + 1)) and not fach.contains(M.letra(x - 1, y)) and fach.contains(M.letra(x + 1, y)) and fach.contains(M.letra(x + 2, y)):
				tejados += 1
	ok(tejados == 5 and puertas == ["21,5", "2,11", "16,14", "3,17", "17,25"], "en Cáceres quedan 5 casas y las 5 tienen puerta (%d casas; puertas en %s)" % [tejados, str(puertas)])
	var huecos := true
	for c in [[8, 22, 11, 24], [7, 26, 10, 28], [19, 12, 22, 14]]:
		for y in range(c[1], c[3] + 1):
			for x in range(c[0], c[2] + 1):
				if "T#WP".contains(M.letra(x, y)):
					huecos = false
	ok(huecos, "donde estaban las tres casas quitadas (filas 22-24, 26-28 y 12-14 al este) ya no hay tejado ni fachada")
	ok(M.letra(8, 22) == "h" and M.letra(10, 23) == "h" and not M.transitable(9, 22) and not M.transitable(9, 24), "en el sitio de la primera hay un huerto con su cartel, que no se pisan")
	var naranjos := true
	for c in [[8, 26], [10, 26], [8, 28], [10, 28]]:
		var o = M.objeto_en(c[0], c[1])
		if o == null or str(o.get("sprite", "")) != "casillas/naranjo" or M.transitable(c[0], c[1]):
			naranjos = false
	var pozo = M.objeto_en(21, 13)
	ok(naranjos and pozo != null and str(pozo.get("sprite", "")) == "casillas/pozo" and not M.transitable(21, 13) and M.letra(22, 12) == "n" and not M.transitable(22, 12), "en el de la segunda, cuatro naranjos; en el de la tercera, un pozo y un banco: nada se atraviesa")
	var ung0: int = Partida.cuantos("unguento")
	var r: String = await ir_a(9, 27)
	ok(r == "llega" and Partida.cuantos("unguento") == ung0 + 1 and Partida.bandera("cogido_caceres_9_27") and dicho("Entre los cuatro naranjos"), "entre los naranjos hay un tarro escondido: se encuentra al pisar las flores (1 ungüento, una vez)")
	r = await ir_a(9, 26)
	r = await ir_a(9, 27)
	ok(Partida.cuantos("unguento") == ung0 + 1, "y al volver a pisar ya no da nada")
	ok(M.objeto_en(3, 12) == null and M.transitable(3, 12) and str(Datos.personas["frutera"]["mapa"]) == "fruteria", "la frutera ya no está en la plaza: está dentro de su frutería")

	# ---- la historia, antes de tocar nada
	var historia0: Dictionary = historia()
	var paso0: String = paso_de_historia()
	var ultima0: String = str(Misiones.diario().back())
	print("       (historia antes: paso siguiente = %s; diario: %s)" % [paso0, ultima0])

	# ---- la halconera antes de ganar a la cetrera: sin Aldonza y sin revancha
	await entrar("halconera", 21, 5, "HALCONERA")
	var marca := vistos.size()
	r = await ir_y_hablar(2, 5, "arriba")
	ok(r == "llega" and dicho("Mozo: Aldonza está arriba, en la muralla", marca) and M.objeto_en(6, 3) == null and M.objeto_en(7, 3) == null and Misiones.estado("la_revancha") == "", "sin haber ganado a la cetrera, en la halconera solo está el mozo: ni Aldonza, ni sus aves, ni revancha")
	var m5: Dictionary = {}
	for m in Misiones.secundarias():
		if str(m["id"]) == "la_revancha":
			m5 = m
	ok(not Misiones.disponible(m5), "«La revancha» no se ofrece sin la bandera vencido_cetrera_aldonza")
	marca = vistos.size()
	r = await ir_y_hablar(2, 2, "arriba")
	ok(r == "llega" and dicho("Un cernícalo joven, con su caperuza.", marca) and not M.transitable(2, 1) and not M.transitable(4, 1) and not M.transitable(6, 1), "las perchas con aves se miran y no se atraviesan")
	await salir("halconera", 21, 5)
	Partida.poner_bandera("vencido_cetrera_aldonza")
	Partida.datos["misiones"]["cetrera_de_la_muralla"] = "hecha"
	Partida.poner_bandera("muralla_ganada")
	print("       (la prueba pone a mano «vencido_cetrera_aldonza» y da por cumplida la misión 12: muralla_ganada)")
	historia0 = historia()
	paso0 = paso_de_historia()
	ultima0 = str(Misiones.diario().back())
	print("       (historia antes de las secundarias: paso siguiente = %s; diario: %s)" % [paso0, ultima0])

	# ---- S1 · la frutería: «El melón del campanero» (llevar)
	await entrar("fruteria", 2, 11, "FRUTERÍA")
	ok(str(cosa("frutera").get("sprite", "")) == "personas/frutera" and Misiones.marca(cosa("frutera")) == "!", "dentro está la frutera, con su aviso amarillo de misión")
	marca = vistos.size()
	var perras: int = Partida.cuantos("perras")
	var finas: int = Partida.cuantos("red_fina")
	r = await ir_y_hablar(5, 4, "arriba")
	ok(r == "llega" and Misiones.estado("melon_del_campanero") == "activa" and dicho("Frutera: Dile al campanero que me debe dos melones. Mejor: llévale este y que me pague con perras.", marca) and dicho("Misión nueva: «El melón del campanero».", marca), "la frutera da «El melón del campanero» con su frase")
	ok(Misiones.encargos() == ["un melón (para el campanero)"], "el melón va en la mochila como encargo: %s" % str(Misiones.encargos()))
	ok(str(Misiones.diario()[0]).begins_with("No tienes ninguna misión en marcha") or str(Misiones.diario()[0]).begins_with("En marcha"), "el diario sigue empezando por la historia")
	var en_diario := false
	for pag in Misiones.diario():
		if str(pag).begins_with("Secundaria en marcha (1 de 1): «El melón del campanero».") :
			en_diario = true
	ok(en_diario and str(Misiones.diario().back()) == ultima0, "en el diario sale como «Secundaria en marcha» y la última página (las cumplidas de la historia) no cambia")
	marca = vistos.size()
	r = await ir_y_hablar(3, 2, "arriba")
	ok(r == "llega" and dicho("Naranjas de zumo.", marca) and not M.transitable(3, 1) and not M.transitable(4, 1) and not M.transitable(6, 1), "los cajones de fruta se miran y no se atraviesan")
	await salir("fruteria", 2, 11)
	marca = vistos.size()
	r = await ir_y_hablar(18, 6, "arriba")
	ok(r == "llega" and Misiones.estado("melon_del_campanero") == "vuelta" and dicho("Campanero: ...¿Dos? Yo solo me comí uno. El otro se lo comió la cigüeña.", marca) and dicho("Llévale esta red fina", marca), "el campanero recibe el melón y paga con una red fina y su frase (%s)" % donde())
	ok(Partida.cuantos("perras") == perras and Partida.cuantos("red_fina") == finas, "hasta volver con la frutera no se cobra nada")
	await entrar("fruteria", 2, 11, "FRUTERÍA")
	marca = vistos.size()
	r = await ir_y_hablar(5, 4, "arriba")
	ok(r == "llega" and Misiones.estado("melon_del_campanero") == "hecha" and Partida.cuantos("perras") == perras + 40 and Partida.cuantos("red_fina") == finas + 1 and dicho("Misión cumplida: «El melón del campanero». Recibes 40 perras y 1 red fina.", marca), "S1 cumplida al volver: 40 perras y la red fina del campanero")
	marca = vistos.size()
	r = await ir_y_hablar(5, 4, "arriba")
	ok(dicho("Frutera: El campanero ya no me debe melones.", marca) and Misiones.marca(cosa("frutera")) == "", "después la frutera dice lo suyo y ya no lleva aviso")
	await salir("fruteria", 2, 11)

	# ---- S2 · la casa de la abuela Petra: «Por San Blas» (capturar)
	await entrar("casa_petra", 3, 17, "CASA DE PETRA")
	ok(str(Partida.datos["cuaderno"].get("crotora", "")) != "capturada", "la partida de la prueba no trae ninguna Crotora capturada")
	marca = vistos.size()
	finas = Partida.cuantos("red_fina")
	r = await ir_y_hablar(3, 4, "arriba")
	ok(r == "llega" and Misiones.estado("por_san_blas") == "activa" and dicho("Enséñame una Crotora de cerca", marca), "la abuela Petra da «Por San Blas»")
	marca = vistos.size()
	r = await ir_y_hablar(3, 4, "arriba")
	ok(Misiones.estado("por_san_blas") == "activa" and dicho("Petra: Una Crotora, cielo.", marca), "sin Crotora, Petra sigue esperando")
	marca = vistos.size()
	r = await ir_y_hablar(4, 2, "arriba")
	ok(r == "llega" and dicho("La lumbre, encendida.", marca) and not M.transitable(4, 1) and not M.transitable(2, 3), "la lumbre y la mecedora se miran y no se atraviesan")
	Partida.aniadir(Alimana.crear("crotora", 6))
	print("       (la prueba mete una Crotora capturada en el equipo)")
	marca = vistos.size()
	r = await ir_y_hablar(3, 4, "arriba")
	ok(r == "llega" and Misiones.estado("por_san_blas") == "hecha" and Partida.cuantos("red_fina") == finas + 2 and dicho("Petra: Mi Manolo dice que llegan por San Blas, a primeros de febrero.", marca) and dicho("Petra: Las de ahora muchas ni se van: se quedan en los vertederos.", marca), "S2 cumplida al enseñarle la Crotora: 2 redes finas y su frase")
	var sigue := false
	for ind in Partida.datos["equipo"] + Partida.datos["caja"]:
		if ind["especie"] == "crotora":
			sigue = true
	ok(sigue, "la Crotora no se suelta: sigue contigo")
	await salir("casa_petra", 3, 17)

	# ---- S3 · la posada: curar y «El campeón del barrio» (vencer)
	await entrar("posada", 17, 25, "POSADA")
	var herida: Dictionary = Partida.datos["equipo"][0]
	herida["vida"] = 1
	print("       (la prueba deja a la primera alimaña con 1 punto de vida)")
	marca = vistos.size()
	r = await ir_y_hablar(5, 4, "arriba")
	ok(r == "llega" and int(herida["vida"]) == Alimana.vida_max(herida) and dicho("Posadera: ¿Cansados?", marca) and dicho("Tus alimañas han recuperado las fuerzas.", marca), "la posadera cura al equipo: en Cáceres ya hay donde descansar")
	marca = vistos.size()
	perras = Partida.cuantos("perras")
	r = await ir_y_hablar(1, 4, "abajo")
	ok(r == "llega" and Misiones.estado("campeon_del_barrio") == "activa" and dicho("Aquí el campeón del barrio soy yo.", marca), "el campeón del barrio reta desde su mesa: da «El campeón del barrio»")
	r = await ir_y_hablar(1, 4, "abajo")
	ok(Misiones.estado("campeon_del_barrio") == "activa" and el_combate() == null, "sin ganarle, el campeón espera")
	marca = vistos.size()
	# 15-12: dentro de las casas no se pelea. Las tres alimañas del campeón esperan en los Llanos desde que él te reta.
	ok(M.objeto_en(3, 5) == null and Partida.bandera("campeon_retado"), "en la posada ya no están sus alimañas, y al retarte queda la bandera campeon_retado")
	M.cargar_mapa("llanos", 10, 9, "arriba")
	await cuadros(3)
	P.pulsar("aceptar")
	await pasar_textos()
	r = "llega"
	var c = el_combate()
	var bien3: bool = c != null and not c.captura_fija and c.rival["especie"] == "gazapin" and c.rival["nivel"] == 9 and Alimana.nombre(c.rival) == "Orejas" and c.reserva.size() == 2
	if bien3:
		bien3 = c.reserva[0]["especie"] == "pinchurro" and c.reserva[0]["nivel"] == 9 and Alimana.nombre(c.reserva[0]) == "Púas" and c.reserva[1]["especie"] == "anillona" and c.reserva[1]["nivel"] == 10 and Alimana.nombre(c.reserva[1]) == "Sombra"
	ok(r == "llega" and bien3, "sus tres alimañas, en los Llanos: Orejas (Gazapín 9), Púas (Pinchurro 9) y Sombra (Anillona 10)")
	var r3: String = await combatir()
	ok(r3 == "victoria" and Partida.bandera("vencido_campeon_del_barrio") and Partida.cuantos("perras") == perras and dicho("Campeón: Hoy me dolía un poco la muñeca.", marca), "se le gana (%s); el combate no da perras: las da la misión" % r3)
	marca = vistos.size()
	M.cargar_mapa("posada", 1, 4, "abajo")
	await cuadros(3)
	r = await ir_y_hablar(1, 4, "abajo")
	ok(r == "llega" and Misiones.estado("campeon_del_barrio") == "hecha" and Partida.cuantos("perras") == perras + 150 and dicho("Misión cumplida: «El campeón del barrio». Recibes 150 perras.", marca), "S3 cumplida al volver a hablarle: 150 perras")
	marca = vistos.size()
	M.cargar_mapa("llanos", 10, 9, "arriba")
	await cuadros(3)
	P.pulsar("aceptar")
	await pasar_textos()
	ok(el_combate() == null and dicho("Orejas, Púas y Sombra descansan a la sombra.", marca), "ya vencidas, sus alimañas no vuelven a combatir")
	M.cargar_mapa("posada", 4, 5, "abajo")
	await cuadros(3)
	ok(not M.transitable(7, 1) and not M.transitable(8, 1) and not M.transitable(2, 5), "los barriles y la mesa no se atraviesan")
	await salir("posada", 17, 25)

	# ---- S4 · el palacio: «Visita guiada» (mirar los tres cuadros)
	await entrar("palacio", 16, 14, "PALACIO")
	marca = vistos.size()
	finas = Partida.cuantos("red_fina")
	var ung: int = Partida.cuantos("unguento")
	r = await ir_y_hablar(3, 3, "arriba")
	ok(r == "llega" and Misiones.estado("visita_guiada") == "activa" and dicho("tres cuadros, en la pared del fondo", marca), "la guía da «Visita guiada»")
	marca = vistos.size()
	r = await ir_a(2, 1)
	await tocar("arriba")
	ok(r == "llega" and M.cuenta("cuadro_palacio") == 1 and dicho("«Primilla en la torre».", marca) and dicho("vuelven al mismo tejado", marca), "el cuadro de la primilla se lee al chocar con él (1 de 3)")
	marca = vistos.size()
	r = await ir_y_hablar(3, 3, "arriba")
	ok(Misiones.estado("visita_guiada") == "activa" and dicho("Guía: Son tres:", marca), "con un cuadro visto, la guía espera")
	marca = vistos.size()
	r = await ir_a(5, 2)
	r = await ir_a(5, 1)   # llega subiendo: ya mira al cuadro, sin chocar con él
	P.pulsar("aceptar")
	await pasar_textos()
	ok(r == "llega" and M.dir == "arriba" and M.cuenta("cuadro_palacio") == 2 and dicho("«Cigüeña en el campanario».", marca) and dicho("por San Blas", marca), "el de la cigüeña, mirándolo con «Hablar · Ver» (2 de 3)")
	marca = vistos.size()
	r = await ir_a(8, 1)
	await tocar("arriba")
	ok(r == "llega" and M.cuenta("cuadro_palacio") == 3 and dicho("Muralla almohade, del siglo XII", marca) and dicho("Patrimonio de la Humanidad desde 1986", marca), "y el de la muralla (3 de 3)")
	marca = vistos.size()
	M.mover("arriba")
	await cuadros(1)
	P.pulsar("aceptar")
	await pasar_textos()
	var cuelgan := true
	for x in [2, 5, 8]:
		var q = M.objeto_en(x, 0)
		if q == null or str(q.get("tipo", "")) != "cosa" or not str(q.get("sprite", "")).begins_with("casillas/cuadro_"):
			cuelgan = false
	ok(cuelgan and M.cuenta("cuadro_palacio") == 3 and dicho("«La muralla».", marca), "los cuadros siguen colgados: se pueden volver a leer y ya no cuentan otra vez")
	marca = vistos.size()
	r = await ir_y_hablar(3, 3, "arriba")
	ok(r == "llega" and Misiones.estado("visita_guiada") == "hecha" and Partida.cuantos("red_fina") == finas + 1 and Partida.cuantos("unguento") == ung + 2 and dicho("Misión cumplida: «Visita guiada». Recibes 1 red fina y 2 ungüentos.", marca), "S4 cumplida al volver con la guía: 1 red fina y 2 ungüentos")
	var ap: Array = Misiones.apuntes()
	var cua := PantallaCuaderno.new()
	P.abrir(cua)
	await cuadros(2)
	var n_ap: int = cua.apuntes.size()
	var sel_ini: int = cua.sel
	P.pulsar("arriba")
	await cuadros(2)
	var sel_ap: int = cua.sel
	P.cerrar(cua)
	await cuadros(2)
	ok(ap.size() == 1 and str(ap[0]).begins_with("Visita al palacio de Cáceres") and n_ap == 1 and sel_ini == 4 and sel_ap == 3, "y deja una línea en el Cuaderno de campo: la fila «Apuntes», encima de la primera alimaña y debajo de «Leyendas», «Tabla de tipos» y «Herbario» (%s)" % str(ap))
	ok(not M.transitable(2, 3) and not M.transitable(7, 5), "las vitrinas no se atraviesan")
	await salir("palacio", 16, 14)

	# ---- S5 · la halconera: «La revancha» (vencer), ya con la cetrera vencida
	await entrar("halconera", 21, 5, "HALCONERA")
	ok(not cosa("aldonza_halconera").is_empty() and cosa("revancha_aldonza").is_empty() and Misiones.disponible(m5) and Misiones.marca(cosa("aldonza_halconera")) == "!", "con la cetrera vencida, Aldonza está en la halconera (sus aves, ya no: pelean en los Llanos) y lleva el aviso de misión")
	marca = vistos.size()
	r = await ir_y_hablar(2, 5, "arriba")
	ok(dicho("Mozo: Desde que le ganaste no para de entrenar.", marca), "el mozo dice su frase nueva")
	marca = vistos.size()
	perras = Partida.cuantos("perras")
	r = await ir_y_hablar(6, 4, "arriba")
	ok(r == "llega" and Misiones.estado("la_revancha") == "activa" and dicho("Aldonza: Me ganaste una vez. Con viento de cara es otra cosa.", marca), "Aldonza da «La revancha» con su frase")
	marca = vistos.size()
	# 15-12: la revancha ya no es dentro de la halconera sino en los Llanos.
	M.cargar_mapa("llanos", 16, 1, "derecha")
	await cuadros(3)
	P.pulsar("aceptar")
	await pasar_textos()
	r = "llega"
	c = el_combate()
	var bien5: bool = c != null and not c.captura_fija and c.rival["especie"] == "uniblanca" and c.rival["nivel"] == 10 and Alimana.nombre(c.rival) == "Chispa" and c.reserva.size() == 3
	if bien5:
		bien5 = c.reserva[0]["especie"] == "granduque" and c.reserva[0]["nivel"] == 11 and Alimana.nombre(c.reserva[0]) == "Don Mochuelo" and c.reserva[1]["especie"] == "barbona" and c.reserva[1]["nivel"] == 11 and Alimana.nombre(c.reserva[1]) == "La Gorda" and c.reserva[2]["especie"] == "zancanegra" and c.reserva[2]["nivel"] == 11 and Alimana.nombre(c.reserva[2]) == "Sotana"
	var muralla: Dictionary = {}
	for o in Datos.mapa("llanos")["objetos"]:
		if str(o.get("id", "")) == "cetrera_aldonza":
			muralla = o
	ok(r == "llega" and bien5 and int(muralla.get("nivel", 0)) == 7, "la revancha: Chispa (10), Don Mochuelo (11), La Gorda (11) y una cuarta, Sotana (Zancanegra 11); en la muralla eran 7, 8 y 8")
	var r5: String = await combatir()
	ok(r5 == "victoria" and Partida.bandera("vencido_revancha_aldonza") and Partida.cuantos("perras") == perras and dicho("Aldonza: ...Otra vez. Y esta vez a campo abierto.", marca) and M.objeto_en(17, 1) == null, "se le gana otra vez (%s); el combate no da perras y las aves se retiran" % r5)
	marca = vistos.size()
	M.cargar_mapa("halconera", 6, 4, "arriba")
	await cuadros(3)
	r = await ir_y_hablar(6, 4, "arriba")
	ok(r == "llega" and Misiones.estado("la_revancha") == "hecha" and Partida.cuantos("perras") == perras + 300 and dicho("Misión cumplida: «La revancha». Recibes 300 perras.", marca), "S5 cumplida al volver a hablarle: 300 perras")
	await salir("halconera", 21, 5)

	# ---- la historia no se ha movido
	var hechas := 0
	for id in SECUNDARIAS:
		if Misiones.estado(id) == "hecha":
			hechas += 1
	ok(hechas == 5, "las cinco secundarias están cumplidas (%d de 5)" % hechas)
	ok(historia() == historia0 and Misiones.lista().size() == n_historia, "la historia está como antes: sus %d misiones, cada una en el mismo estado" % n_historia)
	ok(paso_de_historia() == paso0 and paso0.begins_with("camino_cortado"), "el aviso de misión y la marca del mapa siguen señalando lo mismo de la historia (%s)" % paso_de_historia())
	var d: Array = Misiones.diario()
	# El diario va por páginas que caben en la caja: las secundarias cumplidas delante y, al final, las de la historia.
	var sec_txt := ""
	for pag in d:
		if str(pag).begins_with("Secundarias cumplidas (5 de 32)"):
			sec_txt += str(pag)
	var sec_bien := true
	for t in ["El melón del campanero", "Por San Blas", "El campeón del barrio", "Visita guiada", "La revancha"]:
		sec_bien = sec_bien and sec_txt.contains(t)
	ok(str(d.back()) == ultima0 and sec_bien, "diario: las secundarias en su página y la última, la de la historia, igual que antes (%s)" % str(d.back()))
	var reg := PantallaRegion.new()
	P.abrir(reg)
	await cuadros(2)
	var sitio_m: String = reg.sitio_de_mision()
	P.cerrar(reg)
	await cuadros(2)
	ok(Misiones.estado("camino_cortado") == "" and sitio_m == "caceres", "«Camino cortado» (misión 13) sigue sin empezar y es lo que marca el mapa de la región (%s)" % sitio_m)
	# Con una misión de la historia que pasa por la frutera, el aviso señala la puerta de la frutería.
	var g: Dictionary = {}
	Partida.datos["misiones"]["ramas_de_higuera"] = "activa"
	g = Misiones.guia("caceres", 5, 13)
	Partida.datos["misiones"]["ramas_de_higuera"] = "hecha"
	ok(str(g.get("clase", "")) == "salida" and int(g.get("x", -1)) == 2 and int(g.get("y", -1)) == 11 and M.lado_de_salida(2, 11) == "", "si la historia manda a la frutera (misión 8), el aviso señala la puerta de la frutería (%s)" % str(g))

	# ---- al cargar la partida, todo sigue igual
	Partida.guardar()
	Partida.cargar()
	await cuadros(2)
	hechas = 0
	for id in SECUNDARIAS:
		if Misiones.estado(id) == "hecha":
			hechas += 1
	ok(hechas == 5 and M.cuenta("cuadro_palacio") == 3 and Partida.bandera("vencido_revancha_aldonza") and Partida.bandera("cogido_caceres_9_27") and Misiones.apuntes().size() == 1, "al guardar y cargar: las cinco cumplidas, los cuadros vistos, la revancha ganada, el tarro cogido y el apunte")

	# ---- el perfil de creador
	var copia: Dictionary = Partida.datos.duplicate(true)
	for id in SECUNDARIAS:
		Partida.datos["misiones"].erase(id)
	Nube.creador = true
	Creador.preparar()
	Nube.creador = false
	hechas = 0
	for id in SECUNDARIAS:
		if Misiones.estado(id) == "hecha":
			hechas += 1
	ok(hechas == 5 and Partida.bandera("vencido_campeon_del_barrio") and Partida.bandera("vencido_revancha_aldonza"), "el perfil de creador (preparar(), sin tocarlo) da también por hechas las cinco secundarias (%d de 5)" % hechas)
	Partida.datos = copia
	print("       (pasos andados: %d)" % pasos_dados)
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
