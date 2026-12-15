extends Node
## Prueba de lo que quedaba de «Badajoz grande» sobre el plano A11 (D-POKEHISPANIA-BADAJOZ-GRANDE, 15-12):
##  1. los textos de Hablar·Ver aprobados (Ibn Marwán, Morales, Capitel, Alcazaba, puentes Real y de la Universidad);
##  2. el tío Ceferino, en su banco: la primera vez cuenta lo de la estatua; después, lo de tomárselo con calma;
##  3. S10 «De espaldas al Ayuntamiento»: la conserje, las tres manchas de paloma y 30 perras;
##  4. S13 «Lo que guarda la tierra»: la arqueóloga y los tres hallazgos de la Alcazaba;
##  5. S12 «La murga sin bombo»: el Chano, tres instrumentos en tres casas y la copla.
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/badajoz_recados.gd --guardado=<copia de la partida de humo>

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

func cuenta(clase: String) -> int:
	return int(M.cuenta(clase))

## Se pone al lado de la cosa de x,y (en la primera casilla libre a la que se llegue andando) y le habla.
func junto_y_habla(x: int, y: int) -> bool:
	for d in [["arriba", 0, 1], ["abajo", 0, -1], ["izquierda", 1, 0], ["derecha", -1, 0]]:
		var px: int = x + d[1]
		var py: int = y + d[2]
		if not M.transitable(px, py):
			continue
		if not (M.jx == px and M.jy == py):
			var r: String = await ir_a(px, py)
			if r != "llega":
				continue
		await hablar(d[0])
		return true
	return false

func recado(id: String, mapa_da: String, x_da: int, y_da: int, clase: String, cosas: Array, premio: Dictionary, que: String) -> void:
	var marca := vistos.size()
	M.cargar_mapa(mapa_da, x_da, y_da + 2, "arriba")
	await cuadros(3)
	await pasar_textos()
	var antes := {}
	for k in premio:
		antes[k] = Partida.cuantos(k)
	var h := await junto_y_habla(x_da, y_da)
	ok(h and Misiones.estado(id) == "activa" and dichas(id, "texto_inicio", marca), "%s: quien lo da lo ofrece con su texto entero y queda en marcha" % que)
	marca = vistos.size()
	await junto_y_habla(x_da, y_da)
	ok(dichas(id, "texto_pendiente", marca) and Misiones.estado(id) == "activa", "%s: sin las cosas, dice lo que falta" % que)
	var cogidas := 0
	for c in cosas:
		M.cargar_mapa(str(c[0]), int(c[3]), int(c[4]), "abajo")
		await cuadros(3)
		await pasar_textos()
		var esta: bool = M.objeto_en(int(c[1]), int(c[2])) != null
		var hh := await junto_y_habla(int(c[1]), int(c[2]))
		await pasar_textos()
		if esta and hh and M.objeto_en(int(c[1]), int(c[2])) == null:
			cogidas += 1
	ok(cogidas == cosas.size() and cuenta(clase) == cosas.size(), "%s: las %d cosas están, se llega a ellas andando y se recogen (%d; cuenta %d)" % [que, cosas.size(), cogidas, cuenta(clase)])
	marca = vistos.size()
	M.cargar_mapa(mapa_da, x_da, y_da + 2, "arriba")
	await cuadros(3)
	await pasar_textos()
	await junto_y_habla(x_da, y_da)
	await pasar_textos()
	var cobrado := true
	for k in premio:
		if Partida.cuantos(k) != int(antes[k]) + int(premio[k]):
			cobrado = false
	ok(Misiones.estado(id) == "hecha" and dichas(id, "texto_fin", marca) and cobrado, "%s: al volver se cumple, con su texto del final y su premio (%s)" % [que, Misiones.estado(id)])

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	await pasar_textos()
	await cuadros(4)
	Nube.creador = false
	Partida.datos["corriendo"] = true
	M.sin_encuentros = 99999
	ok(P.pila.is_empty() and M.visible, "partida cargada, en el mundo")

	# 1. Textos de Hablar·Ver.
	var mb: Dictionary = Datos.mapa("badajoz")
	var mirar := str(mb.get("mirar", []))
	var cosas_t := ""
	for o in mb["objetos"]:
		cosas_t += str(o.get("texto", "")) + "\n"
	ok(cosas_t.contains("«el hijo del Gallego». Fundó Badajoz en el año 875") and mirar.contains("murió en 1586") and mirar.contains("Pregúntale al tío Ceferino") and mirar.contains("capitel romano") and mirar.contains("unas 8 hectáreas y unos 1.300 metros de muralla") and mirar.contains("Parque de Castelar, de 1903"), "están los textos aprobados de Ibn Marwán, Morales, la Puerta del Capitel, la Alcazaba y Castelar")
	ok(cosas_t.contains("Puente Real, de 1994. Es atirantado") and cosas_t.contains("Puente de la Universidad, de arcos de hormigón, de 1960."), "y los de los puentes Real y de la Universidad, en sus vallas")
	ok(Misiones.estado("de_espaldas_al_ayuntamiento") in ["", "sin_empezar", "disponible", "pendiente"] and M.objeto_en(31, 44) == null, "antes del recado no hay manchas en la estatua")

	# 2. El tío Ceferino.
	M.cargar_mapa("badajoz", 32, 49, "arriba")
	await cuadros(3)
	await pasar_textos()
	var marca := vistos.size()
	var ceferino: Dictionary = persona("tio_ceferino")
	ok(not ceferino.is_empty() and int(ceferino["x"]) == 32 and int(ceferino["y"]) == 47 and M.letra(32, 47) == "ķ", "el tío Ceferino está sentado en el banco de la Plaza de España, frente a Morales")
	await junto_y_habla(32, 47)
	ok(dicho("Ese está enfadado desde 1925, criatura.", marca) and dicho("eso no lo ha demostrado nadie", marca) and not dicho("¿Otra vez tú?", marca), "la primera vez cuenta lo de la estatua, como cosa que se cuenta")
	marca = vistos.size()
	await junto_y_habla(32, 47)
	ok(dicho("¿Otra vez tú?", marca) and dicho("Desabróchate esas zapatillas", marca) and not dicho("enfadado desde 1925", marca), "la segunda, lo de tomárselo con calma")
	ok(M.transitable(31, 46) and camino(31, 46) != null, "y no estorba la entrada del Ayuntamiento")

	# 3 a 5. Los tres recados.
	await recado("de_espaldas_al_ayuntamiento", "ayuntamiento", 8, 5, "cagada_paloma", [["badajoz", 31, 44, 33, 46], ["badajoz", 32, 45, 33, 46], ["badajoz", 33, 44, 33, 46]], {"perras": 30}, "S10")
	await recado("lo_que_guarda_la_tierra", "alcazaba", 10, 22, "hallazgo_alcazaba", [["alcazaba", 7, 25, 7, 27], ["alcazaba", 13, 24, 13, 27], ["alcazaba", 27, 18, 27, 23]], {"red_fina": 1, "perras": 30}, "S13")
	ok(Misiones.apuntes().has("En la Alcazaba de Badajoz hay restos de mil años de ciudad. Lo que se encuentra se lleva al museo, no a casa."), "S13: queda su apunte en el Cuaderno")
	await recado("la_murga_sin_bombo", "badajoz", 40, 48, "instrumento_murga", [["v6_c44", 9, 7, 5, 6], ["v6_c45", 8, 7, 5, 6], ["v6_c46", 2, 7, 5, 6]], {"perras": 40, "unguento": 1}, "S12")
	ok(dicho("Badajoz tiene un río que no cabe en un puente"), "S12: la murga canta su copla")
	var retan := 0
	for o in mb["objetos"]:
		if (str(o.get("guion", "")) == "combate" or o.has("vista")) and not str(o.get("id", "")) in ["vicente_tortugas", "vecina_zapatillas"]:
			retan += 1
	ok(retan == 0, "y sigue sin haber quien rete en la ciudad (%d)" % retan)

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
