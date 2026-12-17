extends Control
## Mapa de la región (Menú > Mapa): dónde está el jugador y a qué sitios ya visitados puede viajar.
## Es un mapa ESQUEMÁTICO sobre una rejilla gruesa (una celda = 8 puntos de dibujo): los sitios son bloques
## de color, las rutas son tuberías crema que solo van en horizontal y en vertical, los ríos son bandas azules
## y los nombres no van sobre el mapa: salen en la banda de arriba, con el sitio que señala el cursor.
## Todo sale de datos/region.json (rejilla, fondo, sitios con su «celda», caminos, salidas).
## Un sitio nuevo sin «celda» se coloca solo a partir de su x, y (0 a 1) y su camino se traza solo, en L.
## Emite cerrado(id del sitio al que se viaja), o cerrado("") si solo se cierra.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")

const ARTE := 8            ## puntos de dibujo por celda de la rejilla
const SEPARACION := 3      ## celdas que se dejan como poco entre dos sitios (para que se vea su tubería)
const DIRS := {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}
## Colores de la paleta del juego (arte/paleta.txt)
const TIERRA := Color("74c365")
const TIERRA_TRAMA := Color("8ad276")
const TUBO := Color("f7efd9")
const TUBO_CERRADO := Color("a8b5b2")
const FONDOS := {
	"rio": {"grupo": "agua", "color": "3f8fc0", "borde": "2a5d8a", "trama": "8fc7e8", "tinta": "c0d8e0"},
	"embalse": {"grupo": "agua", "color": "3f8fc0", "borde": "2a5d8a", "trama": "8fc7e8", "tinta": "c0d8e0"},
	"sierra": {"grupo": "sierra", "color": "9a6a3c", "borde": "5e3d20", "trama": "c9a26b", "tinta": "e6cfa3"},
	"monte": {"grupo": "monte", "color": "2f7d3d", "borde": "1f4a2c", "trama": "58ad4e", "tinta": "8ad276"},
	"fuera": {"grupo": "fuera", "color": "a8b5b2", "borde": "6f7d7c", "trama": "c0d8e0", "tinta": "3d4a4c"},
}
const ORDEN_FONDOS := ["fuera", "monte", "sierra", "agua"]  ## lo de después se pinta encima

var orden: Array = []
var sitios := {}
var sel := 0
var aviso := ""
var fondo: Texture2D
var columnas := 22
var filas := 24
var celdas := {}          ## id del sitio -> Vector2i (columna, fila)
var rutas: Array = []     ## [{"a", "b" ("" en una salida), "puntos": [Vector2i, …], "abierta": bool}]
var vecinos := {}         ## id -> {"arriba": id, …}: a qué sitio lleva la ruta que sale por ese lado
var recorrido: Array = [] ## los sitios en el orden en que se recorren siguiendo las rutas
var zona_forzada := Rect2()  ## para las pruebas: pinta como si la pantalla midiera esto
var con_plano := false     ## Menú > Mapa (no el vuelo): elegir un sitio visitado abre su plano (codigo/plano.gd)
var marcado := ""          ## desde la charla («Ver dónde está»): sitio señalado; con él, el mapa solo se mira, no se viaja
var marcado_linea := ""    ## lo que dice la banda en ese sitio
var marca_pintada := ""   ## sitio sobre el que se pintó la marca «!» la última vez
var _reloj := 0.0
var _fase := true

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sitios = Datos.region.get("sitios", {})
	for id in Datos.region.get("orden", sitios.keys()):
		if sitios.has(id) and not orden.has(id):
			orden.append(id)
	for id in sitios:
		if not orden.has(id):
			orden.append(id)  # un sitio que no esté en «orden» sale igual, al final
	var rej: Dictionary = Datos.region.get("rejilla", {})
	columnas = maxi(8, int(rej.get("columnas", 22)))
	filas = maxi(8, int(rej.get("filas", 24)))
	_colocar()
	_trazar()
	var aqui := sitio_actual()
	sel = max(0, orden.find(marcado if marcado != "" else aqui))
	fondo = _pintar_fondo()

func _process(d: float) -> void:
	_reloj += d
	if _reloj >= 0.4:
		_reloj = 0.0
		_fase = not _fase
		queue_redraw()

# ---------------------------------------------------------------- reglas (las de siempre)

## El sitio de la región al que pertenece el mapa donde está el jugador ("" si ninguno).
func sitio_actual() -> String:
	var mapa := str(Partida.datos.get("mapa", ""))
	if mapa.begins_with("cerezal_"):
		mapa = "laberinto_cerezos"
	for id in sitios:
		if (sitios[id].get("mapas", []) as Array).has(mapa):
			return id
	return ""

## Un sitio está descubierto cuando se ha pisado alguno de sus mapas.
func visitado(id: String) -> bool:
	var v = Partida.datos.get("visitados", {})
	if typeof(v) != TYPE_DICTIONARY:
		return false
	for m in sitios[id].get("mapas", []):
		if v.has(m):
			return true
	return false

## Se viaja a los sitios ya pisados; también al propio, si se está en otro de sus mapas (dentro del jaral, en una casa):
## deja en su entrada.
func se_puede_viajar(id: String) -> bool:
	return str(sitios[id].get("mapa", "")) != "" and visitado(id) and (id != sitio_actual() or not en_la_entrada(id))

## ¿Está ya el jugador en el mapa principal de ese sitio? (entonces viajar a él no llevaría a ninguna parte)
func en_la_entrada(id: String) -> bool:
	return str(Partida.datos.get("mapa", "")) == str(sitios[id].get("mapa", ""))

## El sitio donde está el siguiente paso de la misión ("" si no hay o no cae en ningún sitio del mapa).
func sitio_de_mision() -> String:
	var paso: Dictionary = Misiones.paso_siguiente()
	if paso.is_empty():
		return ""
	for id in sitios:
		if (sitios[id].get("mapas", []) as Array).has(str(paso["mapa"])):
			return id
	return ""

func tiene_mapa(id: String) -> bool:
	return str(sitios[id].get("mapa", "")) != ""

# ---------------------------------------------------------------- manejo

func entrada(a: String) -> void:
	var n := orden.size()
	if n == 0:
		cerrado.emit("")
		return
	match a:
		"arriba", "abajo", "izquierda", "derecha":
			var id := ""
			if Partida.manejo == "panel" and (a == "arriba" or a == "abajo"):
				# El panel del móvil solo trae dos flechas: sitio anterior y siguiente, siguiendo las rutas.
				var k := recorrido.find(orden[sel])
				id = recorrido[(k + (1 if a == "abajo" else -1) + recorrido.size()) % recorrido.size()]
			else:
				id = destino(orden[sel], a)
			if id != "":
				sel = orden.find(id)
			aviso = ""
		"aceptar":
			if marcado != "":
				cerrado.emit("")
				return
			var id: String = orden[sel]
			if con_plano:
				if visitado(id) and tiene_mapa(id):
					cerrado.emit("plano:" + id)  # su plano; desde allí se viaja
					return
				aviso = "Ese sitio todavía no está dibujado." if not tiene_mapa(id) else "Todavía no has llegado andando: su plano se abre cuando lo conozcas."
				queue_redraw()
				return
			if se_puede_viajar(id):
				cerrado.emit(id)
				return
			if id == sitio_actual():
				aviso = "Ya estás aquí."  # solo en el mapa principal del sitio; desde dentro (el jaral, una casa) sí se viaja a su entrada
			elif not tiene_mapa(id):
				aviso = "Ese sitio todavía no está dibujado."
			else:
				aviso = "Todavía no has llegado andando. Solo se viaja a sitios que ya conoces."
		"cancelar", "menu":
			cerrado.emit("")
			return
	queue_redraw()

## A qué sitio salta el cursor desde ese sitio al pulsar esa dirección ("" si a ninguno).
## Primero, por la ruta que sale del sitio por ese lado; si no sale ninguna, al sitio más cercano hacia allí.
func destino(id: String, d: String) -> String:
	if vecinos.get(id, {}).has(d):
		return str(vecinos[id][d])
	var v: Vector2i = DIRS[d]
	var mejor := ""
	var coste := 1 << 30
	for o in orden:
		if o == id:
			continue
		var dif: Vector2i = celdas[o] - celdas[id]
		var a_favor: int = dif.x * v.x + dif.y * v.y
		var de_lado: int = absi(dif.x * v.y) + absi(dif.y * v.x)
		if a_favor <= 0 or de_lado > 2 * a_favor:
			continue
		var c := a_favor + 2 * de_lado
		if c < coste:
			coste = c
			mejor = o
	return mejor

## Tocar un sitio lo elige; tocar el que ya está elegido es como «aceptar».
func _input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton) or not ev.pressed or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var padre := get_parent()
	if padre == null or padre.get_child(padre.get_child_count() - 1) != self or is_queued_for_deletion():
		return  # hay otra cosa abierta encima
	var id := sitio_en(make_input_local(ev).position)
	if id == "":
		return
	get_viewport().set_input_as_handled()
	tocar(id)

func tocar(id: String) -> void:
	if not orden.has(id):
		return
	if orden[sel] == id:
		entrada("aceptar")
	else:
		sel = orden.find(id)
		aviso = ""
		queue_redraw()

## El sitio que hay en ese punto de la pantalla ("" si ninguno): el más cercano a menos de celda y media.
func sitio_en(p: Vector2) -> String:
	var pl := plan()
	var mejor := ""
	var dist: float = 1.6 * float(pl["celda"])
	for id in orden:
		var d := centro(pl, id).distance_to(p)
		if d < dist:
			dist = d
			mejor = id
	return mejor

# ---------------------------------------------------------------- rejilla: sitios y rutas

func _libre(c: Vector2i, puestos: Dictionary) -> bool:
	if c.x < 1 or c.y < 1 or c.x > columnas - 2 or c.y > filas - 2:
		return false
	for o in puestos:
		var dif: Vector2i = puestos[o] - c
		if absi(dif.x) < SEPARACION and absi(dif.y) < SEPARACION:
			return false
	return true

## Da a cada sitio su celda: la de «celda» si la trae; si no, la que le toque por su x, y.
## Si cae encima o pegada a otro sitio, se corre a la celda libre más cercana.
func _colocar() -> void:
	celdas.clear()
	var tanda: Array = []
	for con_celda in [true, false]:
		for id in orden:
			var c = sitios[id].get("celda")
			if (typeof(c) == TYPE_ARRAY and c.size() >= 2) == con_celda:
				tanda.append(id)
	for id in tanda:
		var n: Dictionary = sitios[id]
		var c := Vector2i(int(float(n.get("x", 0.5)) * columnas), int(float(n.get("y", 0.5)) * filas))
		if typeof(n.get("celda")) == TYPE_ARRAY and n["celda"].size() >= 2:
			c = Vector2i(int(n["celda"][0]), int(n["celda"][1]))
		c = Vector2i(clampi(c.x, 1, columnas - 2), clampi(c.y, 1, filas - 2))
		if not _libre(c, celdas):
			var mejor := c
			var dist := 1 << 30
			for y in range(1, filas - 1):
				for x in range(1, columnas - 1):
					var q := Vector2i(x, y)
					var dd: int = (q - c).length_squared()
					if dd < dist and _libre(q, celdas):
						dist = dd
						mejor = q
			c = mejor
		celdas[id] = c

func _celda_de(dato: Dictionary) -> Vector2i:
	var c = dato.get("celda")
	if typeof(c) == TYPE_ARRAY and c.size() >= 2:
		return Vector2i(clampi(int(c[0]), 0, columnas - 1), clampi(int(c[1]), 0, filas - 1))
	return Vector2i(clampi(int(float(dato.get("x", 0.5)) * columnas), 0, columnas - 1), clampi(int(float(dato.get("y", 0.5)) * filas), 0, filas - 1))

## Las celdas por las que pasa una línea quebrada de tramos rectos.
func _celdas_de(puntos: Array) -> Array:
	var res: Array = [puntos[0]]
	for i in range(1, puntos.size()):
		var a: Vector2i = puntos[i - 1]
		var b: Vector2i = puntos[i]
		var paso := Vector2i(signi(b.x - a.x), signi(b.y - a.y))
		var c := a
		while c != b:
			c += paso
			res.append(c)
	return res

## Lo mal que queda una ruta: pasar por encima de otro sitio pesa mucho; ir por donde ya hay otra tubería, poco.
func _coste(puntos: Array, a: String, b: String, usadas: Dictionary) -> int:
	var coste := 0
	for c in _celdas_de(puntos):
		for o in celdas:
			if o == a or o == b:
				continue
			var dif: Vector2i = celdas[o] - c
			if absi(dif.x) <= 1 and absi(dif.y) <= 1:
				coste += 100
		if usadas.has(c):
			coste += 1
	return coste + puntos.size()

## Une dos celdas con tramos horizontales y verticales pasando por los codos que se le den.
## Sin codos y sin estar alineadas, hace una L (la que menos estorbe).
func _ruta(desde: Vector2i, hasta: Vector2i, codos: Array, a: String, b: String, usadas: Dictionary) -> Array:
	var paradas: Array = [desde]
	for c in codos:
		if typeof(c) == TYPE_ARRAY and c.size() >= 2:
			paradas.append(Vector2i(clampi(int(c[0]), 0, columnas - 1), clampi(int(c[1]), 0, filas - 1)))
	paradas.append(hasta)
	var puntos: Array = [desde]
	for i in range(1, paradas.size()):
		var p: Vector2i = puntos.back()
		var q: Vector2i = paradas[i]
		if p == q:
			continue
		if p.x != q.x and p.y != q.y:
			var por_h := Vector2i(q.x, p.y)   # primero en horizontal
			var por_v := Vector2i(p.x, q.y)   # primero en vertical
			var codo := por_h
			if paradas.size() == 2 and _coste([p, por_v, q], a, b, usadas) < _coste([p, por_h, q], a, b, usadas):
				codo = por_v
			puntos.append(codo)
		puntos.append(q)
	return puntos

func _lado(v: Vector2i) -> String:
	for d in DIRS:
		if DIRS[d] == Vector2i(signi(v.x), signi(v.y)):
			return d
	return ""

func _trazar() -> void:
	rutas.clear()
	vecinos.clear()
	for id in orden:
		vecinos[id] = {}
	var usadas := {}
	var largo := {}
	for c in Datos.region.get("caminos", []):
		if typeof(c) != TYPE_ARRAY or c.size() < 2 or not celdas.has(c[0]) or not celdas.has(c[1]) or c[0] == c[1]:
			continue
		var a := str(c[0])
		var b := str(c[1])
		var puntos := _ruta(celdas[a], celdas[b], c[2] if c.size() > 2 and typeof(c[2]) == TYPE_ARRAY else [], a, b, usadas)
		if puntos.size() < 2:
			continue
		var por: Array = _celdas_de(puntos)
		for q in por:
			usadas[q] = true
		rutas.append({"a": a, "b": b, "puntos": puntos, "abierta": tiene_mapa(a) and tiene_mapa(b)})
		# Por qué lado sale de cada extremo: por ahí salta el cursor (si salen dos por el mismo lado, la más corta).
		for extremo in [[a, b, _lado(puntos[1] - puntos[0])], [b, a, _lado(puntos[puntos.size() - 2] - puntos[puntos.size() - 1])]]:
			var clave := "%s>%s" % [extremo[0], extremo[2]]
			if extremo[2] != "" and (not largo.has(clave) or por.size() < int(largo[clave])):
				largo[clave] = por.size()
				vecinos[extremo[0]][extremo[2]] = extremo[1]
	for s in Datos.region.get("salidas", []):
		var a := str(s.get("desde", ""))
		if not celdas.has(a):
			continue
		var puntos := _ruta(celdas[a], _celda_de(s), s.get("codos", []), a, a, usadas)
		if puntos.size() >= 2:
			rutas.append({"a": a, "b": "", "puntos": puntos, "abierta": false})
	# Recorrido siguiendo las rutas (para el panel de dos flechas): en profundidad desde el primer sitio.
	recorrido.clear()
	var enlaces := {}
	for id in orden:
		enlaces[id] = []
	for r in rutas:
		if r["b"] != "":
			enlaces[r["a"]].append(r["b"])
			enlaces[r["b"]].append(r["a"])
	for raiz in orden:
		var pila: Array = [raiz]
		while not pila.is_empty():
			var id: String = pila.pop_back()
			if recorrido.has(id):
				continue
			recorrido.append(id)
			var sig: Array = enlaces[id].duplicate()
			sig.sort_custom(func(x, y): return orden.find(x) > orden.find(y))
			pila.append_array(sig)

# ---------------------------------------------------------------- dibujo fijo (a puntos gordos)

func _rect_fondo(b: Dictionary) -> Rect2i:
	var c = b.get("celdas")
	if typeof(c) != TYPE_ARRAY or c.size() < 4:
		return Rect2i()
	return Rect2i(int(c[0]) * ARTE, int(c[1]) * ARTE, int(c[2]) * ARTE, int(c[3]) * ARTE).intersection(Rect2i(0, 0, columnas * ARTE, filas * ARTE))

## Tramo de tubería entre dos celdas, con ese medio grosor.
func _tramo(img: Image, a: Vector2i, b: Vector2i, medio: int, color: Color) -> void:
	var ca := a * ARTE + Vector2i(ARTE / 2, ARTE / 2)
	var cb := b * ARTE + Vector2i(ARTE / 2, ARTE / 2)
	var r := Rect2i(mini(ca.x, cb.x) - medio, mini(ca.y, cb.y) - medio, absi(ca.x - cb.x) + 2 * medio, absi(ca.y - cb.y) + 2 * medio)
	img.fill_rect(r.intersection(Rect2i(0, 0, img.get_width(), img.get_height())), color)

## Dibuja lo que no cambia: tierra, fondo (Portugal, sierras, ríos y embalses) y tuberías.
func _pintar_fondo() -> Texture2D:
	var ancho := columnas * ARTE
	var alto := filas * ARTE
	var img := Image.create(ancho, alto, false, Image.FORMAT_RGBA8)
	img.fill(TIERRA)
	# Trama muy suave: dos puntos claros por celda.
	for y in alto:
		for x in ancho:
			if (x % ARTE == 2 and y % ARTE == 5) or (x % ARTE == 6 and y % ARTE == 1):
				img.set_pixel(x, y, TIERRA_TRAMA)
	# Bloques del fondo, por grupos: los que se tocan dentro de un grupo se funden y comparten borde.
	for grupo in ORDEN_FONDOS:
		var mascara := {}
		var estilo := {}
		for b in Datos.region.get("fondo", []):
			var e: Dictionary = FONDOS.get(str(b.get("tipo", "")), {})
			if e.is_empty() or str(e["grupo"]) != grupo:
				continue
			estilo = e
			var r := _rect_fondo(b)
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					mascara[Vector2i(x, y)] = true
		for p in mascara:
			var borde := false
			for v in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q: Vector2i = p + v
				if q.x >= 0 and q.y >= 0 and q.x < ancho and q.y < alto and not mascara.has(q):
					borde = true
			var c := Color(str(estilo["color"]))
			if borde:
				c = Color(str(estilo["borde"]))
			elif grupo == "agua" and p.y % ARTE == 3 and (p.x + (p.y / ARTE) * 4) % 16 in [2, 3, 4]:
				c = Color(str(estilo["trama"]))  # rayitas de agua
			elif (grupo == "sierra" or grupo == "monte") and ((p.x % ARTE == 3 and p.y % ARTE == 2) or (p.x % ARTE in [2, 4] and p.y % ARTE == 3) or (p.x % ARTE in [1, 5] and p.y % ARTE == 4)):
				c = Color(str(estilo["trama"]))  # un pico por celda
			elif grupo == "fuera" and p.x % ARTE == 4 and p.y % ARTE == 4:
				c = Color(str(estilo["trama"]))
			img.set_pixel(p.x, p.y, c)
	# Tuberías: primero el borde oscuro de todas, luego el relleno (gris las que llevan a un sitio sin mapa, crema las abiertas).
	for pasada in ["borde", "cerrada", "abierta"]:
		for r in rutas:
			if pasada != "borde" and (pasada == "abierta") != bool(r["abierta"]):
				continue
			var pts: Array = r["puntos"]
			for i in range(1, pts.size()):
				_tramo(img, pts[i - 1], pts[i], ARTE / 2 if pasada == "borde" else ARTE / 2 - 1, UI.TINTA if pasada == "borde" else (TUBO if pasada == "abierta" else TUBO_CERRADO))
	return ImageTexture.create_from_image(img)

# ---------------------------------------------------------------- reparto de la pantalla

## El trozo de pantalla que se ve, en las unidades de esta pantalla: 960 × 720 en ordenador;
## en el móvil en vertical, lo mismo de ancho y bastante más de alto (sobra por arriba y por abajo).
func zona() -> Rect2:
	if zona_forzada.size != Vector2.ZERO:
		return zona_forzada
	var sobra := 0.0
	var capa := get_parent()
	if capa is Control and capa.get_parent() is Control:
		sobra = maxf(0.0, (capa.get_parent() as Control).size.y - 720.0)
	return Rect2(0, -floorf(sobra / 2.0), 960, 720 + sobra)

func _a_pixel(p: Vector2) -> Vector2:
	if UI.factor < 0.25:
		return p  # sin ventana de verdad (pruebas sin pantalla) no hay píxeles a los que ajustarse
	var g := global_position if is_inside_tree() else Vector2.ZERO
	return ((g + p) * UI.factor).round() / UI.factor - g

## Dónde va cada cosa: {"alta", "banda", "mapa" (la rejilla), "celda", "leyenda", "tam_titulo", "tam_linea", "tam_leyenda"}.
func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0   # móvil en vertical: banda, mapa y leyenda, uno debajo de otro
	var f := UI.factor if UI.factor > 0.0 else 1.0
	var p := {"alta": alta, "tam_titulo": 40 if alta else 28, "tam_linea": 30 if alta else 22, "tam_leyenda": 28 if alta else 20}
	var alto_banda := 176.0 if alta else 104.0
	var hueco := Vector2(940.0, z.size.y - alto_banda - 12.0 - 10.0 - 12.0 - 10.0 - 330.0 - 12.0) if alta else Vector2(960.0 - 32.0 - 12.0 - 12.0 - 300.0, z.size.y - alto_banda - 10.0 - 10.0 - 12.0 - 6.0)
	var k := floorf(minf(hueco.x * f / (columnas * ARTE), hueco.y * f / (filas * ARTE)))
	var celda: float = ARTE * k / f if k >= 1.0 else minf(hueco.x / columnas, hueco.y / filas)
	var tam := Vector2(columnas, filas) * celda
	p["celda"] = celda
	if alta:
		var alto_leyenda := 330.0
		var total := alto_banda + 10.0 + tam.y + 12.0 + 10.0 + alto_leyenda
		var y := z.position.y + maxf(12.0, floorf((z.size.y - total) / 2.0))
		p["banda"] = Rect2(10, y, 940, alto_banda)
		p["mapa"] = Rect2(_a_pixel(Vector2((960.0 - tam.x) / 2.0, y + alto_banda + 10.0 + 6.0)), tam)
		p["leyenda"] = Rect2(10, p["mapa"].end.y + 6.0 + 10.0, 940, alto_leyenda)
	else:
		p["banda"] = Rect2(16, z.position.y + 10.0, 928, alto_banda)
		p["mapa"] = Rect2(_a_pixel(Vector2(22.0, z.position.y + 10.0 + alto_banda + 10.0 + 6.0)), tam)
		var x := float(p["mapa"].end.x) + 6.0 + 12.0
		p["leyenda"] = Rect2(x, p["mapa"].position.y - 6.0, 944.0 - x, tam.y + 12.0)
	return p

## El centro del bloque de un sitio, en la pantalla.
func centro(p: Dictionary, id: String) -> Vector2:
	var m: Rect2 = p["mapa"]
	return m.position + (Vector2(celdas[id]) + Vector2(0.5, 0.5)) * float(p["celda"])

## Lo que dice la banda de ese sitio: {"titulo", "linea", "color"}.
func textos(id: String) -> Dictionary:
	var ns: Dictionary = sitios[id]
	var aqui := sitio_actual()
	var titulo := "%s  ·  %s" % [str(Datos.region.get("nombre", "")), str(ns["nombre"]) if visitado(id) or not tiene_mapa(id) else "¿?"]
	var linea := aviso
	if marcado != "":
		return {"titulo": titulo, "linea": marcado_linea if id == marcado else str(ns.get("nota", "")) if visitado(id) else "Sin descubrir.", "color": UI.GRIS}
	if linea == "" and con_plano and visitado(id) and tiene_mapa(id):
		# Menú > Mapa: lo que hay en el sitio y que se puede abrir su plano (desde el plano se viaja)
		linea = ("Aquí sigue tu misión. " if id == sitio_de_mision() and id != aqui else "") + ("Estás aquí. " if id == aqui else "")
		var nota := str(ns.get("nota", ""))
		linea += (nota + " " if nota != "" else "") + "Toca otra vez para ver su plano."
	elif linea == "" and id == sitio_de_mision() and id != aqui:
		linea = "Aquí sigue tu misión. " + ("Aceptar: viajar.  " if se_puede_viajar(id) else ("Hay que llegar andando.  " if tiene_mapa(id) else ""))
		if not tiene_mapa(id) or visitado(id):
			linea += str(ns.get("nota", ""))
	elif linea == "":
		if id == aqui and se_puede_viajar(id):
			linea = "Estás en esta zona. Aceptar: volver a su entrada."
		elif id == aqui:
			linea = "Estás aquí. " + str(ns.get("nota", ""))
		elif se_puede_viajar(id):
			linea = "Aceptar: viajar.  " + str(ns.get("nota", ""))
		elif not tiene_mapa(id):
			linea = "Próximamente. " + str(ns.get("nota", "Todavía sin dibujar."))
		else:
			linea = "Sin descubrir. Hay que llegar andando."
	return {"titulo": titulo, "linea": linea, "color": UI.ROJO if aviso != "" else UI.GRIS}

## Tamaños de letra con los que el nombre y la línea de ese sitio caben en la banda. «cabe» dice si lo consigue.
func ajuste_banda(p: Dictionary, id: String) -> Dictionary:
	var t := textos(id)
	var b: Rect2 = p["banda"]
	var ancho := b.size.x - 44.0
	var tam_t: int = p["tam_titulo"]
	while tam_t > 16 and UI.ancho_texto(str(t["titulo"]), tam_t) > ancho:
		tam_t -= 2
	var hueco := b.size.y - 20.0 - tam_t * 1.4
	var tam_l: int = p["tam_linea"]
	while tam_l > 14 and UI.alto_parrafo(str(t["linea"]), ancho, tam_l) > hueco:
		tam_l -= 2
	t["tam_titulo"] = tam_t
	t["tam_linea"] = tam_l
	t["ancho"] = ancho
	t["cabe"] = UI.ancho_texto(str(t["titulo"]), tam_t) <= ancho and UI.alto_parrafo(str(t["linea"]), ancho, tam_l) <= hueco
	return t

## El dibujo del bloque de un sitio: gris si falta por descubrir o no tiene mapa; si no, el de su tipo.
func bloque(id: String) -> Texture2D:
	var tex: Texture2D = null
	if not tiene_mapa(id):
		tex = Arte.textura("iconos/bloque_proximo")
	elif not visitado(id) and id != sitio_actual():
		tex = Arte.textura("iconos/bloque_incognita")
	else:
		tex = Arte.textura("iconos/bloque_" + str(sitios[id].get("tipo", "")))
		if tex == null:
			tex = Arte.textura("iconos/bloque_campo")  # un tipo nuevo sin dibujo propio
	return tex

# ---------------------------------------------------------------- pintar

## Marco de ese medio lado y ese grosor alrededor de un punto.
func _marco(c: Vector2, medio: float, grosor: float, color: Color) -> void:
	draw_rect(Rect2(c + Vector2(-medio, -medio), Vector2(2 * medio, grosor)), color)
	draw_rect(Rect2(c + Vector2(-medio, medio - grosor), Vector2(2 * medio, grosor)), color)
	draw_rect(Rect2(c + Vector2(-medio, -medio), Vector2(grosor, 2 * medio)), color)
	draw_rect(Rect2(c + Vector2(medio - grosor, -medio), Vector2(grosor, 2 * medio)), color)

## Cursor: cuatro esquinas alrededor del bloque, con su filo oscuro.
func _esquinas(c: Vector2, u: float, color: Color) -> void:
	var fuera := 13.0 * u
	var brazo := 6.0 * u
	var grosor := 2.0 * u
	for pasada in [true, false]:
		var mas := u if pasada else 0.0
		var col := UI.TINTA if pasada else color
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				var h := Rect2(c + Vector2(sx * fuera, sy * fuera), Vector2(-sx * brazo, -sy * grosor)).abs().grow(mas)
				var v := Rect2(c + Vector2(sx * fuera, sy * fuera), Vector2(-sx * grosor, -sy * brazo)).abs().grow(mas)
				draw_rect(h, col)
				draw_rect(v, col)

func _draw() -> void:
	var p := plan()
	var z := zona()
	var m: Rect2 = p["mapa"]
	var celda: float = p["celda"]
	var u := celda / ARTE   # un punto de dibujo
	draw_rect(Rect2(0, z.position.y - 900.0, 960, z.size.y + 1800.0), UI.VERDE)
	# ---- mapa
	UI.panel(self, m.grow(6))
	if fondo != null:
		draw_texture_rect(fondo, m, false)
	# Rótulos del fondo (Portugal, los ríos): van dentro de su propio bloque, no sobre los sitios.
	for b in Datos.region.get("fondo", []):
		var e: Dictionary = FONDOS.get(str(b.get("tipo", "")), {})
		var donde = b.get("rotulo")
		var nombre := str(b.get("nombre", "")).to_upper()
		var r := _rect_fondo(b)
		if e.is_empty() or nombre == "" or typeof(donde) != TYPE_ARRAY or donde.size() < 2 or r.size == Vector2i.ZERO:
			continue
		var tinta := Color(str(e["tinta"]))
		var pos := m.position + Vector2(float(donde[0]), float(donde[1])) * celda
		if r.size.y > r.size.x:
			# Bloque alto y estrecho: una letra por celda, hacia abajo.
			var tam := int(celda * 0.72)
			for i in nombre.length():
				UI.texto(self, pos + Vector2(0, i * celda + (celda - tam * 1.3) / 2.0), nombre[i], tam, tinta, celda, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			# Bloque tendido (un río): el nombre, en la fila de celdas que diga el rótulo.
			var tam := int(celda * 0.62)
			UI.texto(self, pos + Vector2(0, (celda - tam * 1.3) / 2.0), nombre, tam, tinta)
	# ---- sitios
	var aqui := sitio_actual()
	var mision := sitio_de_mision()
	marca_pintada = ""
	var aviso_tex := Arte.textura("iconos/sitio_mision")
	for id in orden:
		var c := centro(p, id)
		var tex := bloque(id)
		var r := Rect2(c - Vector2(8, 8) * u, Vector2(16, 16) * u)
		if tex != null:
			draw_texture_rect(tex, r, false)
		else:
			UI.panel(self, r, UI.PAPEL, UI.TINTA, u)
		if id == aqui:
			# Donde estás: un marco que parpadea (claro y oscuro, para que se vea siempre).
			_marco(c, 11.0 * u, u, UI.TINTA)
			_marco(c, 10.0 * u, 2.0 * u, UI.PAPEL if _fase else UI.TINTA)
	if not orden.is_empty():
		var ids: String = orden[sel]
		# Cursor de viaje (ocre) solo donde se puede viajar; en los demás, uno gris que solo señala.
		_esquinas(centro(p, ids), u, UI.OCRE if se_puede_viajar(ids) else Color("d6dcde"))
	if mision != "" and aviso_tex != null and celdas.has(mision):
		# Aquí está el siguiente paso de la misión: aviso amarillo, como el de las personas.
		var c := centro(p, mision)
		draw_texture_rect(aviso_tex, Rect2(c + Vector2(3, -12) * u, Vector2(7, 9) * u), false)
		marca_pintada = mision
	if marcado != "" and celdas.has(marcado):
		# La persona de la charla: una chincheta sobre su sitio.
		var cm := centro(p, marcado) + Vector2(0, -7) * u
		draw_colored_polygon(PackedVector2Array([cm + Vector2(-4, -5) * u, cm + Vector2(4, -5) * u, cm + Vector2(0, 5) * u]), UI.TINTA)
		draw_circle(cm + Vector2(0, -6) * u, 5.5 * u, UI.TINTA)
		draw_circle(cm + Vector2(0, -6) * u, 4.2 * u, UI.ROJO)
		draw_circle(cm + Vector2(0, -6) * u, 1.6 * u, UI.PAPEL)
	# ---- banda con el nombre y la línea del sitio señalado
	var banda: Rect2 = p["banda"]
	UI.panel(self, banda)
	if not orden.is_empty():
		var t := ajuste_banda(p, orden[sel])
		UI.texto(self, banda.position + Vector2(22, 8), str(t["titulo"]), int(t["tam_titulo"]))
		UI.parrafo(self, banda.position + Vector2(22, 10 + int(t["tam_titulo"]) * 1.4), str(t["linea"]), float(t["ancho"]), int(t["tam_linea"]), t["color"])
	_pintar_leyenda(p, mision)

## Leyenda: qué es cada bloque, por dónde sigue la misión y cómo se maneja.
func _pintar_leyenda(p: Dictionary, mision: String) -> void:
	var caja: Rect2 = p["leyenda"]
	if caja.size.x < 120.0 or caja.size.y < 80.0:
		return
	UI.panel(self, caja)
	var tam: int = p["tam_leyenda"]
	var alta: bool = p["alta"]
	var lado := UI.lado_entero(16.0, 40.0 if alta else 28.0)
	var u := lado / 16.0
	var filas_ley: Array = [["bloque_ciudad", "Ciudad"], ["bloque_campo", "Campo"], ["bloque_jaral", "Jaral, sierra o cueva"], ["bloque_incognita", "Sin descubrir"], ["bloque_proximo", "Próximamente"], ["aqui", "Estás aquí"], ["mision", "Tu misión"]]
	var cols := 2 if alta else 1
	var por_col := int(ceil(filas_ley.size() / float(cols)))
	var paso := lado + (14.0 if alta else 10.0)
	var ancho_col := (caja.size.x - 40.0) / cols
	for i in filas_ley.size():
		var pos := _a_pixel(caja.position + Vector2(20.0 + (i / por_col) * ancho_col + 4.0 * u, 18.0 + (i % por_col) * paso))
		var c := pos + Vector2(lado, lado) / 2.0
		match str(filas_ley[i][0]):
			"aqui":
				draw_rect(Rect2(pos, Vector2(lado, lado)).grow(-3.0 * u), TIERRA)
				_marco(c, 8.0 * u, u, UI.TINTA)
				_marco(c, 7.0 * u, 2.0 * u, UI.PAPEL if _fase else UI.TINTA)
			"mision":
				var tex := Arte.textura("iconos/sitio_mision")
				if tex != null:
					draw_texture_rect(tex, Rect2(pos + Vector2(4, 3) * u, Vector2(7, 9) * u), false)
			_:
				var tex := Arte.textura("iconos/" + str(filas_ley[i][0]))
				if tex != null:
					draw_texture_rect(tex, Rect2(pos, Vector2(lado, lado)), false)
		var rot := str(filas_ley[i][1])
		var tam_r := tam
		while tam_r > 14 and UI.ancho_texto(rot, tam_r) > ancho_col - lado - 8.0 * u - 14.0:
			tam_r -= 2
		UI.texto(self, pos + Vector2(lado + 4.0 * u + 10.0, (lado - tam_r * 1.35) / 2.0), rot, tam_r)
	var y := caja.position.y + 18.0 + por_col * paso + 6.0
	var ancho := caja.size.x - 40.0
	draw_rect(Rect2(caja.position.x + 20.0, y, ancho, 3), UI.GRIS)
	y += 12.0
	var texto_m := "Sin misión en marcha."
	if mision != "":
		var paso_m: Dictionary = Misiones.paso_siguiente()
		texto_m = "Misión: «%s». Sigue en %s." % [str(paso_m["mision"]["titulo"]), str(sitios[mision].get("corto", sitios[mision]["nombre"]))]
	UI.parrafo(self, Vector2(caja.position.x + 20.0, y), texto_m, ancho, tam)
	y += UI.alto_parrafo(texto_m, ancho, tam) + 8.0
	var ayuda := "Toca un sitio para señalarlo; tócalo otra vez para viajar." if Partida.manejo == "panel" else "Flechas: saltar de sitio en sitio por las rutas. Aceptar: viajar. Atrás: cerrar. Más allá de Extremadura: próximamente."
	if marcado != "":
		ayuda = "Solo para mirar: la chincheta es su sitio."
	var tam_a := tam - 2
	while tam_a > 12 and y + UI.alto_parrafo(ayuda, ancho, tam_a) > caja.end.y - 12.0:
		tam_a -= 2
	if y + UI.alto_parrafo(ayuda, ancho, tam_a) <= caja.end.y - 8.0:
		UI.parrafo(self, Vector2(caja.position.x + 20.0, y), ayuda, ancho, tam_a, UI.GRIS)
