extends Node
## Prueba del Badajoz nuevo y de «La riada del Puente de Palmas» (D-POKEHISPANIA-BADAJOZ-MONUMENTOS-RIADA, 14-12).
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_riada.gd --guardado=<copia de la partida que deja humo.gd> --semilla=7
## Con ventana y --cap=<carpeta> [--pref=<prefijo>] deja capturas.
## Se recorre ANDANDO (los ayudantes son los de pruebas/alcantara.gd): de tu casa al laboratorio, la espartería, el museo de la
## Alcazaba, las Vegas y, por el Puente de Palmas, la dehesa; los dos entrenadores que te ven; los nueve Hablar · Ver del
## diseño, letra por letra; las secundarias S6 a S9 jugadas enteras; y las partidas guardadas en casillas del Badajoz viejo.
## Lo que la prueba FUERZA A MANO: sube el equipo a nivel 30, apaga los encuentros de la hierba y pone la bandera de la cancela.

const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")
const PantallaRegion = preload("res://codigo/pantalla_region.gd")
const Alimana = preload("res://codigo/alimana.gd")
const UI = preload("res://codigo/ui.gd")

var P
var M
var fallos := 0
var ung0 := 0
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



func captura(nombre: String) -> void:
	if not Partida.args.has("cap") or DisplayServer.get_name() == "headless":
		return
	await cuadros(8)
	get_viewport().get_texture().get_image().save_png(str(Partida.args["cap"]).path_join(str(Partida.args.get("pref", "")) + nombre + ".png"))

func visible_en(x: int, y: int, sprite: String) -> bool:
	for o in M.mapa.get("objetos", []):
		if int(o["x"]) == x and int(o["y"]) == y and str(o.get("sprite", "")) == sprite and M.objeto_visible(o):
			return true
	return false

func persona(id: String) -> Dictionary:
	for o in M.mapa.get("objetos", []):
		if str(o.get("id", "")) == id and M.objeto_visible(o):
			return o
	return {}

func zona(x1: int, y1: int, x2: int, y2: int) -> Array:
	var r: Array = []
	for y in range(y1, y2 + 1):
		for x in range(x1, x2 + 1):
			r.append(Vector2i(x, y))
	return r

const VER := {
	"puente": "Puente de Palmas, el primero que cruzó el Guadiana en Badajoz. Se terminó en 1596 tras siglos de obras. | Cada riada se llevó arcos y cada siglo se volvieron a poner: hoy tiene 32 ojos y unos 600 metros.",
	"puerta": "Puerta de Palmas, del siglo XVI. Fue la entrada del puente y un arco de triunfo en honor de Carlos I. | Una lápida de 1551 nombra a su hijo Felipe. Sus dos torreones redondos son hoy el símbolo de Badajoz.",
	"hornabeque": "Hornabeque de la cabeza del puente. Fortín levantado desde 1658, tras un asedio portugués, para que nadie tomara el puente.",
	"alcazaba": "Alcazaba de Badajoz. Ibn Marwan fundó aquí la ciudad en el año 875. | Las murallas que ves son almohades, del siglo XII. Es de las alcazabas más grandes de Europa.",
	"espantaperros": "Torre de Espantaperros, de 1169. Ocho lados y unos 20 metros, obra almohade. | Es medio siglo más vieja que la Torre del Oro de Sevilla, que se le parece. El templete de arriba es del siglo XVI y guardaba la campana que avisaba a toda la ciudad.",
	"capitel": "Puerta del Capitel, la entrada de la Alcazaba desde la Plaza Alta.",
	"plaza": "Plaza Alta, la plaza mayor del Badajoz antiguo: mercado, fiestas y toros. | Fíjate en las fachadas coloradas y en los soportales.",
	"catedral": "Catedral de San Juan Bautista, empezada en el siglo XIII. Parece una fortaleza: muros gruesos y torre maciza. | Las cigüeñas lo saben y anidan arriba.",
	"cartel": "El Guadiana. Entre los carrizos viven galápagos, ranas y garzas. | Ojo con el camalote: una planta de América que llegó al río hacia 2004, tapa el agua y se amontona contra los puentes.",
}

func mision(id: String) -> Dictionary:   # también las secundarias
	for m in Misiones.todas():
		if m["id"] == id:
			return m
	return {}

func cuantos(id: String) -> int:
	return M.cuenta(id) if id in ["galapago_varado", "camalote", "pieza_museo"] else Partida.cuantos(id)

func igual(v: Variant, clave: String) -> bool:
	return _textos_de(v) == _textos_de(VER[clave])

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	Datos._noche_forzada = 0
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 30
		Alimana.curar(ind)
	for b in ["riada_empieza", "camalote_en_el_puente", "vicente_en_el_puente", "riada_palmas"]:
		Partida.datos["banderas"].erase(b)
	print("       (la prueba sube el equipo a nivel 30 y anda con los encuentros de la hierba apagados)")
	ok(Partida.bandera("inicial_elegido"), "la partida de humo ya lleva su alimaña (inicial_elegido)")

	# ---- 1. El mapa: forma, monumentos y casas
	M.cargar_mapa("badajoz", 3, 16, "abajo")
	await cuadros(3)
	await captura("01_tu_casa")
	var mb: Dictionary = Datos.mapa("badajoz")
	ok((mb["filas"] as Array).size() == 30 and str(mb["filas"][0]).length() == 40, "Badajoz mide 40 x 30")
	ok(M.letra(10, 5) == "!" and M.letra(9, 3) == "!" and M.letra(11, 7) == "!" and M.letra(8, 5) == "~" and M.letra(12, 5) == "~", "el Puente de Palmas cruza el Guadiana en vertical (columnas 9 a 11, filas 3 a 7), con agua a los lados")
	ok(M.letra(8, 11) == "@" and M.letra(12, 11) == "@" and M.casilla(8, 11).get("solido", false) and M.letra(10, 11) == ",", "la Puerta de Palmas: dos torreones redondos que no se pisan y el camino en medio")
	ok(M.letra(25, 16) == "Q" and M.letra(31, 16) == "," and M.letra(26, 19) == "F" and M.letra(9, 18) == "N", "la torre de Espantaperros, la Puerta del Capitel, la fuente de la Plaza Alta y la torre con nido de la Catedral están en su sitio")
	var puertas: Array = casillas_con("P")
	var con_salida := 0
	for p in puertas:
		if M._en_salida.has(p):
			con_salida += 1
	ok(puertas.size() == 6 and con_salida == 6, "las seis puertas que se ven (tu casa, la espartería, el laboratorio, la Catedral, el museo y el Ayuntamiento) se abren (%d de %d)" % [con_salida, puertas.size()])
	var etiquetas := 0
	for o in mb["objetos"]:
		if str(o.get("tipo", "")) == "npc" and str(o.get("rotulo", "")) != "":
			etiquetas += 1
	ok(etiquetas == 0, "ninguna persona lleva letrero flotante")

	# ---- 2. Andando: laboratorio, espartería, museo, las Vegas y la dehesa
	var sin_vista: Array = zona(2, 8, 5, 8) + zona(20, 20, 23, 20)
	var r: String = await ir_a(4, 25, sin_vista)
	ok(r == "mapa" and aqui("laboratorio", 5, 7), "de tu casa se llega andando al laboratorio (%s, %s)" % [r, donde()])
	r = await ir_a(5, 8)
	ok(r == "mapa" and aqui("badajoz", 4, 26), "y se sale delante de su puerta (%s, %s)" % [r, donde()])
	r = await ir_a(17, 15, sin_vista)
	ok(r == "mapa" and aqui("tienda", 4, 6), "se entra andando en la espartería (%s, %s)" % [r, donde()])
	r = await ir_a(4, 7)
	ok(r == "mapa" and aqui("badajoz", 17, 16), "y se sale delante de su puerta (%s, %s)" % [r, donde()])
	r = await ir_a(31, 17, sin_vista)
	await captura("02_plaza_alta_capitel")
	r = await ir_a(31, 12, sin_vista)
	ok(r == "mapa" and aqui("museo", 4, 6), "por la Puerta del Capitel se entra en la Alcazaba y, andando, en el museo (%s, %s)" % [r, donde()])
	await captura("03_museo")
	r = await ir_a(4, 7)
	ok(r == "mapa" and aqui("badajoz", 31, 13), "y se sale delante de su puerta (%s, %s)" % [r, donde()])
	await captura("04_alcazaba_dentro")
	r = await ir_a(39, 24, sin_vista)
	ok(r == "mapa" and aqui("vegas", 1, 8), "por la salida ancha del este se llega andando a las Vegas (%s, %s)" % [r, donde()])
	r = await ir_a(0, 8)
	ok(r == "mapa" and aqui("badajoz", 38, 24), "y de las Vegas se vuelve a Badajoz (%s, %s)" % [r, donde()])
	Partida.datos["banderas"].erase("cancela_norte")
	M.cargar_mapa("vivero", 50, 12, "arriba")
	await cuadros(2)
	ok(visible_en(44, 1, "casillas/cancela") and visible_en(45, 1, "casillas/cancela") and visible_en(46, 1, "casillas/cancela") and camino(45, 0) == null, "sin la misión 20, la cancela cierra el camino del norte al final de la calle Luis Chamizo, en la otra orilla")
	M.cargar_mapa("badajoz", 10, 12, "arriba")
	await cuadros(2)
	r = await ir_a(10, 5, sin_vista)
	ok(r == "llega", "se cruza andando el Puente de Palmas (%s, %s)" % [r, donde()])
	await captura("05_puente_de_palmas")
	Partida.poner_bandera("cancela_norte")
	M.cargar_mapa("badajoz", 10, 5, "arriba")
	await cuadros(2)
	r = await ir_a(10, 0)
	ok(r == "mapa" and aqui("vivero", 50, 16), "por el puente se sale andando a El Vivero, en la otra orilla (%s, %s)" % [r, donde()])
	r = await ir_a(45, 0)
	ok(r == "mapa" and aqui("dehesa_norte", 22, 30), "con la cancela abierta, por la calle Luis Chamizo se sale andando a la dehesa (%s, %s)" % [r, donde()])
	r = await ir_a(22, 31)
	ok(r == "mapa" and aqui("vivero", 45, 1), "y de la dehesa se vuelve a la calle Luis Chamizo (%s, %s)" % [r, donde()])
	r = await ir_a(50, 17)
	ok(r == "mapa" and aqui("badajoz", 10, 1), "y avenida de Elvas abajo, al hornabeque del Puente de Palmas (%s, %s)" % [r, donde()])

	# ---- 3. Los nueve Hablar · Ver del diseño, letra por letra
	ok(igual(M.texto_mirar(10, 5), "puente") and igual(M.texto_mirar(9, 3), "puente"), "Hablar · Ver: Puente de Palmas")
	ok(igual(M.texto_mirar(8, 11), "puerta") and igual(M.texto_mirar(12, 11), "puerta"), "Hablar · Ver: Puerta de Palmas (los dos torreones)")
	ok(igual(M.texto_mirar(8, 1), "hornabeque") and igual(M.texto_mirar(15, 2), "hornabeque"), "Hablar · Ver: Hornabeque")
	ok(igual(M.texto_mirar(28, 16), "alcazaba") and igual(M.texto_mirar(25, 12), "alcazaba") and igual(M.texto_mirar(38, 16), "alcazaba"), "Hablar · Ver: Alcazaba (sus murallas y torres)")
	ok(igual(M.texto_mirar(25, 16), "espantaperros"), "Hablar · Ver: Torre de Espantaperros")
	ok(igual(M.texto_mirar(31, 16), "capitel"), "Hablar · Ver: Puerta del Capitel")
	ok(igual(M.texto_mirar(20, 17), "plaza") and igual(M.texto_mirar(34, 18), "plaza"), "Hablar · Ver: Plaza Alta (casas coloradas y soportales)")
	ok(igual(M.texto_mirar(11, 22), "catedral") and igual(M.texto_mirar(9, 18), "catedral"), "Hablar · Ver: Catedral")
	var cartel = M.objeto_en(4, 9)
	ok(cartel != null and igual(cartel.get("texto", ""), "cartel"), "el cartel del paseo del río")
	r = await ir_a(12, 23, sin_vista)
	var marca := vistos.size()
	await hablar("arriba")
	ok(r == "llega" and vistos.size() - marca == 2 and str(vistos[marca]).begins_with("Catedral de San Juan Bautista"), "delante de la Catedral, pulsando Hablar · Ver, salen sus dos pantallas (%d)" % (vistos.size() - marca))
	await captura("06_catedral")
	ung0 = cuantos("unguento")
	r = await ir_a(12, 22)
	ok(r == "mapa" and aqui("catedral", 4, 7), "la Catedral también se entra (%s, %s)" % [r, donde()])
	marca = vistos.size()
	await ir_y_hablar(6, 2, "arriba")
	await ir_y_hablar(8, 2, "arriba")
	await captura("06b_catedral_dentro")
	ok(dicho("Sacristán: Habla bajito", marca) and cuantos("unguento") == ung0 + 1, "dentro, el sacristán cuenta lo de las cigüeñas de la torre y detrás de una columna hay un ungüento (+%d)" % (cuantos("unguento") - ung0))
	r = await ir_a(4, 8)
	ok(r == "mapa" and aqui("badajoz", 12, 23), "y se sale delante de su puerta (%s, %s)" % [r, donde()])

	# ---- 4. En la ciudad no se pelea: los dos entrenadores que te veían están ahora en las Vegas (zona salvaje)
	ok(persona("pescador_paseo").is_empty() and persona("chica_plaza_alta").is_empty(), "en Badajoz ya no están el pescador del paseo ni la chica de la Plaza Alta")
	r = await ir_a(3, 9)
	r = await ir_a(21, 21)
	ok(r == "llega" and el_combate() == null, "se pasea por el río y se cruza la Plaza Alta sin que nadie rete (%s)" % r)
	await captura("07_plaza_alta_sin_retos")
	var perras: int = cuantos("perras")
	M.cargar_mapa("vegas", 22, 5, "izquierda")
	await cuadros(2)
	r = await ir_a(21, 4)
	await tocar("izquierda")
	ok(r == "llega" and el_combate() != null and equipo_rival() == ["barbillo:3", "galapozo:4"], "en las Vegas, al acercarte a la orilla, el pescador te ve y te reta: Barbillo 3 y Galapozo 4 (%s, %s)" % [r, str(equipo_rival())])
	var res: String = await combatir()
	ok(Partida.bandera("vencido_pescador_paseo") or cuantos("perras") == perras + 20, "se le gana (%s) y da sus 20 perras (+%d)" % [res, cuantos("perras") - perras])
	perras = cuantos("perras")
	r = await ir_a(16, 7)  # el camino pasa por delante de ella: lo normal es que te vea antes de llegar
	if el_combate() == null:
		await tocar("derecha")
		await tocar("derecha")
	ok(el_combate() != null and equipo_rival() == ["crotora:4", "charquera:5"], "en el camino de Mérida, la chica de la Plaza Alta te ve pasar y te reta: Crotora 4 y Charquera 5 (%s, %s)" % [r, str(equipo_rival())])
	await captura("08_chica_vegas")
	res = await combatir()
	ok(cuantos("perras") == perras + 20, "se le gana (%s) y da sus 20 perras (+%d)" % [res, cuantos("perras") - perras])
	r = await ir_a(20, 7)
	r = await ir_a(17, 7)
	ok(r == "llega" and el_combate() == null, "vencida, ya no reta al pasar por delante (%s)" % r)
	M.cargar_mapa("badajoz", 21, 21, "arriba")
	await cuadros(2)

	# ---- 5. S6 «Crece el Guadiana»
	ok(not visible_en(4, 8, "casillas/charco") and not visible_en(5, 9, "alimanas/galapozo") and not visible_en(8, 4, "casillas/camalote") and persona("vicente_tortugas").is_empty(), "antes de la riada no hay charcos, galápagos varados, camalote ni Vicente")
	var rem: Dictionary = persona("remigio")
	ok(not rem.is_empty() and int(rem["x"]) == 9 and int(rem["y"]) == 10, "Remigio, el barquero, está junto a la Puerta de Palmas")
	marca = vistos.size()
	perras = cuantos("perras")
	r = await ir_y_hablar(9, 11, "arriba")
	ok(r == "llega" and Misiones.estado("crece_el_guadiana") == "activa" and Partida.bandera("riada_empieza") and dichas("crece_el_guadiana", "texto_inicio", marca), "Remigio da «Crece el Guadiana» con su texto entero (%s, %s)" % [r, Misiones.estado("crece_el_guadiana")])
	ok(str(mision("crece_el_guadiana").get("fundido", "")) == "Tres días lloviendo" and bool(mision("crece_el_guadiana").get("secundaria", false)), "es secundaria y empieza con el fundido «Tres días lloviendo»")
	var charcos := 0
	for c in [Vector2i(4, 8), Vector2i(5, 8), Vector2i(12, 9), Vector2i(13, 9), Vector2i(17, 9), Vector2i(18, 9)]:
		if visible_en(c.x, c.y, "casillas/charco") and M.objeto_en(c.x, c.y) != null and M.destino_paso(c.x - 1, c.y, "derecha").x < 0:
			charcos += 1
	ok(charcos == 6, "con la riada, seis charcos tapan trozos del camino del paseo y no se pisan (%d)" % charcos)
	await ir_a(11, 9)
	await captura("09_riada_charcos")
	await hablar("abajo")   # Remigio no está aquí: nada
	marca = vistos.size()
	await ir_y_hablar(9, 11, "arriba")
	ok(dichas("crece_el_guadiana", "texto_pendiente", marca) and Misiones.estado("crece_el_guadiana") == "activa", "sin galápagos, Remigio dice lo de «Faltan galápagos»")
	r = await ir_y_hablar(6, 9, "izquierda")
	var r2: String = await ir_y_hablar(13, 10, "derecha")
	var r3: String = await ir_y_hablar(22, 9, "derecha")
	ok(r == "llega" and r2 == "llega" and r3 == "llega" and cuantos("galapago_varado") == 3 and not visible_en(5, 9, "alimanas/galapozo") and not visible_en(23, 9, "alimanas/galapozo"), "se recogen andando los tres galápagos varados y desaparecen del paseo (%d; %s %s %s)" % [cuantos("galapago_varado"), r, r2, r3])
	marca = vistos.size()
	await ir_y_hablar(9, 11, "arriba")
	ok(Misiones.estado("crece_el_guadiana") == "hecha" and dichas("crece_el_guadiana", "texto_fin", marca) and cuantos("perras") == perras + 50, "al volver con los tres, Remigio cuenta lo del galápago de Florida y da 50 perras (%s, +%d)" % [Misiones.estado("crece_el_guadiana"), cuantos("perras") - perras])
	ok(Misiones.apuntes().has("Galápago leproso, el del Guadiana. El de Florida, con orejas rojas, es invasor: nunca sueltes una mascota en el campo."), "y queda su apunte en el Cuaderno de campo")

	# ---- 6. S7 «Los ojos del puente»
	var ung: int = cuantos("unguento")
	# Desde el 14-12 (D-POKEHISPANIA-TIEMPO-POR-PASOS) la siguiente no sale al momento: Remigio dice «vuelve en un rato»
	# hasta que se andan 150 pasos. Aquí el tiempo se hace pasar con el reloj, sin andar.
	var marca_e: int = vistos.size()
	await hablar("arriba")
	ok(Misiones.estado("los_ojos_del_puente") == "" and dicho("Déjame que suelte estos galápagos", marca_e), "recién cumplida S6, Remigio no da la siguiente: dice que vuelvas en un rato")
	Tiempo.pasar(150)
	await hablar("arriba")
	ok(Misiones.estado("los_ojos_del_puente") == "activa" and Partida.bandera("camalote_en_el_puente") and dichas("los_ojos_del_puente", "texto_inicio", marca), "Remigio da después «Los ojos del puente»")
	ok(visible_en(8, 4, "casillas/camalote") and visible_en(8, 6, "casillas/camalote") and visible_en(12, 4, "casillas/camalote") and visible_en(12, 6, "casillas/camalote"), "aparecen cuatro matas de camalote en el agua, pegadas al puente")
	r = await ir_a(9, 4)
	await captura("10_camalote")
	await hablar("izquierda")
	await ir_y_hablar(9, 6, "izquierda")
	await ir_y_hablar(11, 4, "derecha")
	await ir_y_hablar(11, 6, "derecha")
	ok(cuantos("camalote") == 4 and not visible_en(8, 4, "casillas/camalote") and not visible_en(12, 6, "casillas/camalote"), "las cuatro se quitan desde el puente, mirando al agua (%d)" % cuantos("camalote"))
	marca = vistos.size()
	await ir_y_hablar(9, 11, "arriba")
	ok(Misiones.estado("los_ojos_del_puente") == "hecha" and dichas("los_ojos_del_puente", "texto_fin", marca) and cuantos("unguento") == ung + 2, "Remigio cuenta las riadas de 1603 y 1876 y da 2 ungüentos (%s, +%d)" % [Misiones.estado("los_ojos_del_puente"), cuantos("unguento") - ung])

	# ---- 7. S8 «El que suelta tortugas»
	marca_e = vistos.size()
	await hablar("arriba")
	ok(Misiones.estado("el_que_suelta_tortugas") == "" and dicho("estoy molío", marca_e), "recién cumplida S7, lo mismo: «Uf, estoy molío. Ve a dar un paseo…»")
	Tiempo.pasar(150)
	await hablar("arriba")
	var vic: Dictionary = persona("vicente_tortugas")
	ok(Misiones.estado("el_que_suelta_tortugas") == "activa" and dichas("el_que_suelta_tortugas", "texto_inicio", marca) and not vic.is_empty() and int(vic["x"]) == 10 and int(vic["y"]) == 5, "Remigio da «El que suelta tortugas» y Vicente aparece en mitad del puente")
	perras = cuantos("perras")
	var finas: int = cuantos("red_fina")
	marca = vistos.size()
	r = await ir_a(10, 6)
	await captura("11_vicente")
	await hablar("arriba")
	ok(r == "llega" and el_combate() != null and equipo_rival() == ["orejarroja:5", "orejarroja:6"] and dicho("Vicente: ¿Qué pasa? Han crecido mucho y en la pecera no caben.", marca), "Vicente dice lo suyo y saca dos Orejarrojas, niveles 5 y 6 (%s)" % str(equipo_rival()))
	res = await combatir()
	await pasar_textos()
	ok(Misiones.estado("el_que_suelta_tortugas") == "hecha" and Partida.bandera("riada_palmas") and dicho("Vicente: Vale, vale. Los llevo al centro de recuperación y no suelto ni uno más.", marca) and dichas("el_que_suelta_tortugas", "texto_fin", marca), "al ganarle (%s) Vicente promete llevarlos al centro, Remigio sube al puente a decir lo suyo y la misión se cumple sola (%s)" % [res, Misiones.estado("el_que_suelta_tortugas")])
	ok(cuantos("red_fina") == finas + 2 and cuantos("perras") == perras + 150 + 30, "premio: 2 redes finas y 150 perras, más las 30 de Vicente (+%d, +%d)" % [cuantos("red_fina") - finas, cuantos("perras") - perras])
	await cuadros(30)
	charcos = 0
	for c in [Vector2i(4, 8), Vector2i(5, 8), Vector2i(12, 9), Vector2i(13, 9), Vector2i(17, 9), Vector2i(18, 9)]:
		if visible_en(c.x, c.y, "casillas/charco"):
			charcos += 1
	rem = persona("remigio")
	var temporales := 0
	for o in M.mapa.get("objetos", []):
		if bool(o.get("_temporal", false)) or o.has("_ex"):
			temporales += 1
	ok(charcos == 0 and persona("vicente_tortugas").is_empty() and not rem.is_empty() and int(rem["x"]) == 17 and int(rem["y"]) == 8 and visible_en(18, 8, "casillas/barca") and temporales == 0, "el río baja: se van los charcos y Vicente, y Remigio se queda en el paseo con su barca (charcos %d, Remigio %s, de paso %d)" % [charcos, str(rem.get("x", "?")), temporales])
	ok(not M.bloqueado and P.pila.is_empty(), "al acabar se puede andar")
	r = await ir_y_hablar(17, 9, "arriba")
	await captura("12_remigio_y_su_barca")
	ok(r == "llega" and dicho("Remigio: El río ya va por su sitio.", marca), "Remigio, ya en el paseo, dice que el río va por su sitio")

	# ---- 8. S9 «La campana de Espantaperros»
	r = await ir_a(31, 12)
	ung = cuantos("unguento")
	marca = vistos.size()
	var rg: String = await ir_y_hablar(6, 6, "arriba")
	ok(r == "mapa" and rg == "llega" and Misiones.estado("la_campana_de_espantaperros") == "activa" and dichas("la_campana_de_espantaperros", "texto_inicio", marca), "en el museo, la guía da «La campana de Espantaperros» (%s %s)" % [r, rg])
	marca = vistos.size()
	await ir_y_hablar(2, 1, "arriba")
	await captura("13_campana")
	await ir_y_hablar(5, 1, "arriba")
	await ir_y_hablar(8, 1, "arriba")
	ok(cuantos("pieza_museo") == 3 and dicho("La campana de Espantaperros: estuvo en la torre desde el siglo XVI hasta el XIX; arriba hay una nueva desde 2021.", marca) and dicho("Grabado de la riada de 1876, de una revista de la época.", marca) and dicho("Maqueta del Puente de Palmas con sus 32 ojos.", marca), "se miran las tres piezas, con sus textos (%d)" % cuantos("pieza_museo"))
	ok(visible_en(2, 0, "casillas/campana") and visible_en(5, 0, "casillas/grabado_riada") and visible_en(8, 0, "casillas/maqueta_puente"), "las piezas no se van: siguen en la pared")
	marca = vistos.size()
	await ir_y_hablar(6, 6, "arriba")
	ok(Misiones.estado("la_campana_de_espantaperros") == "hecha" and dichas("la_campana_de_espantaperros", "texto_fin", marca) and cuantos("unguento") == ung + 2, "la guía cuenta el secreto de la campana y da 2 ungüentos (%s, +%d)" % [Misiones.estado("la_campana_de_espantaperros"), cuantos("unguento") - ung])
	marca = vistos.size()
	await ir_y_hablar(2, 4, "arriba")
	ok(dicho("Una vitrina con monedas", marca), "las vitrinas del museo también se miran")

	# ---- 9. Las partidas guardadas en casillas del Badajoz de antes
	for caso in [[14, 10, false], [8, 9, false], [22, 9, false], [3, 1, true], [20, 5, true], [10, 15, false], [13, 16, false], [28, 10, false], [24, 1, true], [16, 2, true]]:
		M.cargar_mapa("badajoz", int(caso[0]), int(caso[1]), "abajo")
		var movido: bool = M.desatascar()
		var sale: bool = camino(10, 13) != null or aqui("badajoz", 10, 13)
		ok(sale and not M.casilla(M.jx, M.jy).get("solido", false) and M.objeto_en(M.jx, M.jy) == null, "quien guardó en %d,%d del Badajoz viejo aparece en %d,%d (%s) y desde ahí llega andando al centro" % [caso[0], caso[1], M.jx, M.jy, "recolocado" if movido else "donde estaba"])
		if bool(caso[2]):
			ok(movido, "  … y esa casilla (agua, muro o un rincón cerrado) le recoloca")

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)
