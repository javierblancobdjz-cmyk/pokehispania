extends Node
## Prueba del arreglo urgente D-POKEHISPANIA-CORREO-HERMINIA (15-12): la carta de Herminia a Lucio y la valla a Plasencia.
##  A. Partida que YA había ganado a Herminia (y a Lucio) antes del arreglo: al volver a hablarle da la carta; Lucio, aunque
##     vencido, la recibe; al volver, Herminia abre el camino: las tres vallas se quitan y se sale a la Vía de la Plata.
##  B. Partida nueva: se gana a Herminia y la carta la da en el acto, sin tener que hablarle otra vez.
## Parte de una partida con equipo (la que deja humo.gd).
## Uso: godot --headless --path . -- --prueba=res://pruebas/correo_herminia.gd --guardado=<copia de la partida de humo>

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

func vallas() -> int:
	var n := 0
	for y in [4, 5, 6]:
		if M.objeto_en(1, y) != null:
			n += 1
	return n

func a_herminia() -> void:
	M.cargar_mapa("salto_gitano", 33, 16, "arriba")
	await cuadros(3)
	await pasar_textos()
	M.sin_encuentros = 99999

func _correr() -> void:
	await cuadros(5)
	P.pulsar("aceptar")  # Continuar
	await cuadros(5)
	M = P.mundo
	await pasar_textos()
	await cuadros(4)
	Nube.creador = false
	M.sin_encuentros = 99999
	for ind in Partida.datos["equipo"]:
		ind["nivel"] = 60
		Alimana.curar(ind)
	var mis: Dictionary = mision("correo_herminia")
	ok(not mis.is_empty() and str(mis["tipo"]) == "llevar" and str(mis["bandera"]) == "hecha_correo_herminia" and not bool(mis.get("secundaria", false)), "existe la misión «El correo de Herminia», de la historia, y pone la marca que esperan las vallas")

	# ---------------- A. Ya había ganado a Herminia y a Lucio antes del arreglo
	Partida.poner_bandera("vencido_herminia_buitrera")
	Partida.poner_bandera("vencido_barquero_lucio")
	Partida.poner_bandera("vencido_ayudante_herminia")  # quien llegó hasta Herminia ya ganó a su ayudante, que tapa el paso
	await a_herminia()
	ok(Misiones.estado("correo_herminia") == "" and vallas() == 3, "A: partida que ya le ganó, sin carta: las tres vallas del camino a Plasencia están puestas")
	var marca := vistos.size()
	var h: Dictionary = persona("herminia_buitrera")
	await junto_y_habla(int(h["x"]), int(h["y"]))
	ok(Misiones.estado("correo_herminia") == "activa" and dicho("Y llévale a Lucio esta carta, que yo del correo no me fío.", marca) and el_combate() == null, "A: al volver a hablarle da la carta y empieza la misión, sin combate")
	marca = vistos.size()
	await junto_y_habla(int(h["x"]), int(h["y"]))
	ok(dicho("¿Le has llevado la carta a mi hermano? Hasta entonces, a Plasencia no pasas.", marca) and vallas() == 3, "A: mientras no se lleve, lo recuerda y la valla sigue")
	M.cargar_mapa("riberos_tajo", 4, 19, "abajo")  # 15-12: Lucio ya no está en Alcántara sino al otro lado del puente
	await cuadros(3)
	await pasar_textos()
	marca = vistos.size()
	var l: Dictionary = persona("barquero_lucio")
	ok(not l.is_empty(), "A: Lucio está al otro lado del puente, en los Riberos (en %s,%s)" % [str(l.get("x")), str(l.get("y"))])
	await junto_y_habla(int(l["x"]), int(l["y"]))
	ok(Misiones.estado("correo_herminia") == "vuelta" and dicho("¿Que las perrunillas, bien, pero que no me crea nada? Esta es mi hermana.", marca) and dicho("que le guardo la barca para cuando baje.", marca) and not dicho("Río arriba, siguiendo el Tajo", marca) and el_combate() == null, "A: Lucio, ya vencido como barquero, recibe la carta y da su respuesta (no su frase de después del combate)")
	marca = vistos.size()
	await junto_y_habla(int(l["x"]), int(l["y"]))
	ok(dicho("Río arriba, siguiendo el Tajo", marca), "A: después, Lucio vuelve a su frase de siempre")
	await a_herminia()
	marca = vistos.size()
	h = persona("herminia_buitrera")
	await junto_y_habla(int(h["x"]), int(h["y"]))
	ok(Misiones.estado("correo_herminia") == "hecha" and Partida.bandera("hecha_correo_herminia") and dicho("Anda, tira para Plasencia, que el camino ya es tuyo.", marca), "A: al volver con la respuesta, Herminia abre el camino y la misión queda cumplida")
	ok(vallas() == 0, "A: las tres vallas se han quitado (%d quedan)" % vallas())
	marca = vistos.size()
	h = persona("herminia_buitrera")
	await junto_y_habla(int(h["x"]), int(h["y"]))
	ok(not h.is_empty() and (dicho("El camino a Plasencia es tuyo.", marca) or dicho("Remigio está en Badajoz", marca)) and not dicho("Hasta entonces, a Plasencia no pasas", marca) and el_combate() == null, "A: Herminia ya no pide la carta (dice lo suyo o recuerda el recado de los tres hermanos, la secundaria S24 que da después)")
	Partida.datos["misiones"].erase("los_tres_hermanos_del_agua")  # lo que sigue no va de ese recado
	M.cargar_mapa("salto_gitano", 6, 5, "izquierda")   # el tramo de la valla (por el camino hay hierba y gente que reta: no es lo que se prueba)
	await cuadros(3)
	await pasar_textos()
	M.sin_encuentros = 99999
	var r: String = await ir_a(1, 5)
	M.dir = "izquierda"
	for i in 6:
		if str(M.mapa_id) != "salto_gitano":
			break
		Input.action_press("izquierda")
		await cuadros(12)
		Input.action_release("izquierda")
		await cuadros(4)
	ok(r == "llega" and str(M.mapa_id) == "via_plata", "A: se llega andando a la valla y se sale hacia Plasencia por la Vía de la Plata (%s, %s)" % [r, donde()])

	# ---------------- B. Partida nueva: ganarle y que dé la carta en el acto
	for b in ["vencido_herminia_buitrera", "hecha_correo_herminia"]:
		Partida.datos["banderas"].erase(b)
	Partida.datos["misiones"].erase("correo_herminia")
	Partida.datos["misiones"].erase("herminia_la_buitrera")  # la 38 (15-12): lo que dice antes y al perder está en su misión
	for ind in Partida.datos["equipo"]:
		Alimana.curar(ind)
	await a_herminia()
	ok(vallas() == 3 and Misiones.estado("correo_herminia") == "", "B: partida que aún no le ha ganado: vallas puestas y sin misión")
	marca = vistos.size()
	h = persona("herminia_buitrera")
	M.dir = "arriba"
	var puesto := false
	for d in [["arriba", 0, 1], ["izquierda", 1, 0], ["derecha", -1, 0], ["abajo", 0, -1]]:
		if M.transitable(int(h["x"]) + d[1], int(h["y"]) + d[2]):
			if await ir_a(int(h["x"]) + d[1], int(h["y"]) + d[2]) == "llega":
				M.dir = d[0]
				puesto = true
				break
	await cuadros(1)
	P.pulsar("aceptar")
	for i in 200:
		await cuadros(2)
		_apuntar()
		if el_combate() != null:
			break
		if not P.pila.is_empty():
			P.pulsar("aceptar")
	var res: String = await combatir()
	await pasar_textos()
	ok(puesto and res == "victoria" and Partida.bandera("vencido_herminia_buitrera"), "B: se combate con Herminia y se le gana (%s)" % res)
	ok(Misiones.estado("correo_herminia") == "activa" and dicho("Ganas como mi hermano rema: sin parar.", marca) and dicho("Y llévale a Lucio esta carta, que yo del correo no me fío.", marca) and dicho("Misión nueva: «El correo de Herminia».", marca), "B: nada más ganarle da la carta y empieza la misión, sin hablarle otra vez")
	ok(vallas() == 3 and not Partida.bandera("hecha_correo_herminia"), "B: y la valla no se abre hasta volver con la respuesta")

	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(1 if fallos > 0 else 0)
