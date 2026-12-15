extends Control
## EL ARCA DE LA DRA. BLANCO, A PANTALLA COMPLETA (15-12-2026, D-POKEHISPANIA-ARCA-PANTALLA-COMPLETA; maqueta en
## Drive, POKEHISPANIA/arca_pantalla_completa_2026-12-14). Sustituye al menú de texto de mundo.gd.
##  · «Tu equipo» (6 huecos) y un prado verde donde las alimañas del arca (Partida.datos.caja) pasean solas:
##    andan un poco, se paran, se giran, alguna se echa a dormir. Si no caben, «Prado 1 de N».
##  · Tocar una (del prado o del equipo) abre su ficha: dibujo, nombres, tipo, nivel, vida, barras, sus ataques,
##    «Cómo crece», dato y hábitat; y los botones «Llevar al equipo», «Cambiar por…», «Dejar en el arca», «Volver».
##  · Partida de creador (Nube.creador): el arca trae una de cada especie de datos/alimanas.csv (las nuevas entran
##    solas al abrirla) y el botón «Ordenadas / Sueltas»: por familias, con sus evoluciones en fila.
## Va en su propia capa, por encima del mapa y del panel táctil: se toca en toda la pantalla. Con teclado o cruceta:
## flechas para moverse, aceptar para abrir la ficha, cancelar para volver.
## Medidas en «puntos» (la pantalla mide al menos 360 × 520 puntos); S pasa de puntos a píxeles.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")

const INICIALES := ["raposin", "chapotin", "ocelin"]  ## las tres que da la Profesora: van primero en «Ordenadas»
const POR_PRADO := 16
const HIERBA := Color("86b84f")
const HIERBA_OSC := Color("6f9f40")
const HIERBA_CLARA := Color("a3cf70")
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const CEN := HORIZONTAL_ALIGNMENT_CENTER

var P
var capa: CanvasLayer
var S := 1.0
var W := 360.0
var H := 520.0
var apaisado := false
var manual := false          ## las pruebas pasan el tiempo a mano (avanzar)
var azar := RandomNumberGenerator.new()
var creador := false
var bichos: Array = []       ## uno por alimaña del arca: {ind, x, y (0..1 dentro del prado), tx, ty, estado, t, mira, fase}
var prado := 0
var hoja := 0  ## hoja de la vista ordenada que se está viendo
var ordenadas := false
var ficha: Dictionary = {}   ## {de: "arca" | "equipo", ind}; vacío = cerrada
var boton := 0
var eligiendo: Dictionary = {}  ## la del arca que espera a que se elija con quién se cambia
var cursor := 0
var con_teclas := false
var aviso := ""
var t_aviso := 0.0
var reloj := 0.0
var _baja = null

# ---------------------------------------------------------------- abrir y cerrar

static func abrir(P_, semilla: int = -1) -> Control:
	var a: Control = (load("res://codigo/arca.gd") as GDScript).new()
	a.P = P_
	if semilla >= 0:
		a.azar.seed = semilla
	else:
		a.azar.randomize()
	a.capa = CanvasLayer.new()
	a.capa.layer = 20  # por encima del mapa, de las pantallas y del panel táctil
	P_.add_child(a.capa)
	a.capa.add_child(a)
	P_.pila.append(a)  # mientras está abierta, el mapa no recibe nada
	P_.mundo.queue_redraw()
	return a

## Abre el arca y espera a que se cierre (lo que llama el mapa).
static func usar(P_) -> void:
	var a: Control = abrir(P_)
	await a.cerrado

## La línea de una especie, de la cría al adulto: ["rayon", "hozon", "navajero"].
static func cadena(especie: String) -> Array:
	var primera := especie
	for vuelta in 6:
		var antes := ""
		for id in Datos.orden_alimanas:
			if str(Datos.alimanas[id].get("evoluciona_a", "")) == primera:
				antes = str(id)
				break
		if antes == "":
			break
		primera = antes
	var c: Array = [primera]
	for vuelta in 6:
		var sig := str(Datos.alimanas[c.back()].get("evoluciona_a", ""))
		if sig == "" or not Datos.alimanas.has(sig) or c.has(sig):
			break
		c.append(sig)
	return c

## Todas las familias, en el orden de «Ordenadas»: las tres iniciales, luego las que evolucionan (las de tres
## antes que las de dos) y al final las que no cambian.
static func familias() -> Array:
	var vistas := {}
	var ini: Array = []
	var tres: Array = []
	var dos: Array = []
	var una: Array = []
	for id in INICIALES:
		if Datos.alimanas.has(id) and not vistas.has(id):
			var c: Array = cadena(id)
			for e in c:
				vistas[e] = true
			ini.append(c)
	for id in Datos.orden_alimanas:
		if vistas.has(id):
			continue
		var c: Array = cadena(str(id))
		for e in c:
			vistas[e] = true
		if c.size() >= 3:
			tres.append(c)
		elif c.size() == 2:
			dos.append(c)
		else:
			una.append(c)
	return ini + tres + dos + una

## Nivel con el que entra la copia de una especie en el arca del creador: el de su evolución, o el inicial.
static func nivel_copia(especie: String) -> int:
	var c: Array = cadena(especie)
	var k := c.find(especie)
	if k <= 0:
		return int(Datos.config.get("nivel_inicial", 5))
	return maxi(5, int(Datos.alimanas[c[k - 1]].get("nivel_evolucion", 5)))

## Partida de creador: mete en el arca una copia de cada especie que falte (ni en el arca ni, como copia, en el
## equipo). No se apuntan en el Cuaderno. Devuelve cuántas ha metido.
static func poner_copias_creador() -> int:
	var caja: Array = Partida.datos["caja"]
	var hay := {}
	for ind in caja:
		hay[str(ind["especie"])] = true
	for ind in Partida.datos["equipo"]:
		if bool(ind.get("copia_creador", false)):
			hay[str(ind["especie"])] = true
	var n := 0
	for id in Datos.orden_alimanas:
		if hay.has(id):
			continue
		var ind: Dictionary = Alimana.crear(str(id), nivel_copia(str(id)))
		ind["copia_creador"] = true
		caja.append(ind)
		n += 1
	return n

func salir() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	P.pila.erase(self)
	P.mundo.queue_redraw()
	cerrado.emit(0)
	capa.queue_free()

# ---------------------------------------------------------------- vida de la pantalla

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_medir()
	creador = Nube.creador
	if creador:
		var n := poner_copias_creador()
		if n > 0:
			print("ARCA copias de creador: ", n)
		ordenadas = true
	_sincroniza()

func _medir() -> void:
	var v: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = v  # en su capa no hay padre que la estire: se mide con la pantalla
	S = minf(v.x / 360.0, v.y / 520.0)
	W = v.x / S
	H = v.y / S
	apaisado = W >= 600.0

func _process(dt: float) -> void:
	if size != get_viewport_rect().size:
		_medir()
	if not manual:
		avanzar(minf(dt, 0.05))
	queue_redraw()

## Un bicho por alimaña del arca, en el mismo orden; las que ya paseaban siguen donde estaban.
func _sincroniza() -> void:
	var caja: Array = Partida.datos["caja"]
	var nuevos: Array = []
	for ind in caja:
		var b = null
		for v in bichos:
			if is_same(v["ind"], ind):
				b = v
				break
		if b == null:
			b = {"ind": ind, "x": azar.randf_range(0.08, 0.92), "y": azar.randf_range(0.12, 0.9), "tx": 0.5, "ty": 0.5, "estado": "para", "t": azar.randf_range(0.2, 2.5), "mira": azar.randi() % 2 == 0, "fase": azar.randf() * 6.0, "v": azar.randf_range(0.05, 0.085)}
		nuevos.append(b)
	bichos = nuevos
	prado = clampi(prado, 0, prados() - 1)

func prados() -> int:
	return maxi(1, ceili(float((Partida.datos["caja"] as Array).size()) / POR_PRADO))

## Los bichos que pasean en el prado que se está viendo.
func del_prado() -> Array:
	return bichos.slice(prado * POR_PRADO, (prado + 1) * POR_PRADO)

func avanzar(dt: float) -> void:
	reloj += dt
	if t_aviso > 0.0:
		t_aviso -= dt
		if t_aviso <= 0.0:
			aviso = ""
	for b in bichos:
		b["fase"] = float(b["fase"]) + dt
		match str(b["estado"]):
			"anda":
				var d := Vector2(float(b["tx"]) - float(b["x"]), float(b["ty"]) - float(b["y"]))
				var paso := float(b["v"]) * dt
				if d.length() <= paso:
					b["x"] = b["tx"]
					b["y"] = b["ty"]
					_otra_cosa(b)
				else:
					d = d.normalized() * paso
					b["x"] = float(b["x"]) + d.x
					b["y"] = float(b["y"]) + d.y
			_:
				b["t"] = float(b["t"]) - dt
				if str(b["estado"]) == "para" and b.has("gira") and float(b["t"]) < float(b["gira"]):
					b["mira"] = not bool(b["mira"])  # se gira a mirar a otro lado
					b.erase("gira")
				if float(b["t"]) <= 0.0:
					_otra_cosa(b)

## Lo siguiente que hace una alimaña del prado: andar un poco, pararse (y a veces girarse) o echarse a dormir.
func _otra_cosa(b: Dictionary) -> void:
	var r := azar.randf()
	b.erase("gira")
	if r < 0.55 and str(b["estado"]) != "anda":
		var a := azar.randf() * TAU
		var lejos := azar.randf_range(0.1, 0.32)
		b["tx"] = clampf(float(b["x"]) + cos(a) * lejos, 0.07, 0.93)
		b["ty"] = clampf(float(b["y"]) + sin(a) * lejos * 0.8, 0.12, 0.9)
		b["mira"] = float(b["tx"]) > float(b["x"])
		b["estado"] = "anda"
	elif r < 0.88:
		b["estado"] = "para"
		b["t"] = azar.randf_range(1.0, 3.5)
		if azar.randf() < 0.4:
			b["gira"] = float(b["t"]) * 0.5
	else:
		b["estado"] = "duerme"
		b["t"] = azar.randf_range(5.0, 10.0)

func avisar(s: String) -> void:
	aviso = s
	t_aviso = 2.6
	print("ARCA ", s)

# ---------------------------------------------------------------- dónde está cada cosa (en puntos)

func plan() -> Dictionary:
	var d := {}
	var eq: Array = []
	if apaisado:
		var x0 := 176.0
		var alto := minf(66.0, (H - 40.0 - 12.0 - 5.0 * 6.0) / 6.0)
		for i in 6:
			eq.append(Rect2(12.0, 40.0 + i * (alto + 6.0), 152.0, alto))
		d["t_equipo"] = Vector2(14.0, 14.0)
		d["titulo"] = Vector2(x0, 8.0)
		d["fila"] = Rect2(x0, 50.0, W - x0 - 10.0, 24.0)
		d["prado"] = Rect2(x0, 80.0, W - x0 - 10.0, H - 90.0)
	else:
		var an := (W - 24.0 - 12.0) / 3.0
		for i in 6:
			eq.append(Rect2(12.0 + (i % 3) * (an + 6.0), 66.0 + floorf(i / 3.0) * 46.0, an, 40.0))
		d["t_equipo"] = Vector2(14.0, 48.0)
		d["titulo"] = Vector2(12.0, 8.0)
		d["fila"] = Rect2(10.0, 160.0, W - 20.0, 24.0)
		d["prado"] = Rect2(8.0, 190.0, W - 16.0, H - 200.0)
	d["equipo"] = eq
	d["cerrar"] = Rect2(W - 86.0, 8.0, 74.0, 28.0)
	var f: Rect2 = d["fila"]
	d["ant"] = Rect2(f.position.x, f.position.y, 26.0, f.size.y)
	d["pag"] = Rect2(f.position.x + 29.0, f.position.y, 96.0, f.size.y)
	d["sig"] = Rect2(f.position.x + 128.0, f.position.y, 26.0, f.size.y)
	d["sue"] = Rect2(f.end.x - 62.0, f.position.y, 62.0, f.size.y)
	d["ord"] = Rect2(f.end.x - 62.0 - 6.0 - 80.0, f.position.y, 80.0, f.size.y)
	return d

## Dónde está un bicho, en puntos de pantalla (sus pies).
func sitio(b: Dictionary) -> Vector2:
	var r: Rect2 = plan()["prado"]
	return Vector2(r.position.x + float(b["x"]) * r.size.x, r.position.y + float(b["y"]) * r.size.y)

## La alimaña del arca de una especie (la primera que haya), o {} si no hay ninguna.
func de_especie(especie: String) -> Dictionary:
	for ind in Partida.datos["caja"]:
		if str(ind["especie"]) == especie:
			return ind
	return {}

## Las casillas de «Ordenadas»: [{esp, r, flecha (lleva flecha delante), fam (caja de su familia, solo la primera)}].
func celdas() -> Array:
	var todas: Array = celdas_todas()
	var n := 1
	for c in todas:
		n = maxi(n, int(c["hoja"]) + 1)
	hoja = clampi(hoja, 0, n - 1)
	return todas.filter(func(c): return int(c["hoja"]) == hoja)

## Cuántas hojas ocupa la vista ordenada (una si todo cabe a buen tamaño).
func hojas() -> int:
	var n := 1
	for c in celdas_todas():
		n = maxi(n, int(c["hoja"]) + 1)
	return n

func cambia_hoja(paso: int) -> void:
	var n := hojas()
	hoja = (hoja + paso + n) % n
	cursor = clampi(cursor, 0, maxi(0, lista().size() - 1))

## Todas las casillas de la vista ordenada, cada una con su «hoja». La casilla encoge de 52 hasta 30 para que quepa todo
## en una hoja; si ni así cabe (desde las 64 alimañas del 15-12), se queda en 30 y lo que no cabe pasa a la hoja siguiente.
func celdas_todas() -> Array:
	var pr: Rect2 = plan()["prado"]
	var dentro := pr.grow(-7.0)
	dentro.size.y -= 14.0  # el renglón de abajo
	var fams: Array = familias()
	var res: Array = []
	var c := 52.0
	while true:
		res = []
		var fl := c * 0.24
		var alto := c + 13.0 + 6.0
		var x := dentro.position.x
		var y := dentro.position.y
		var h := 0
		for fam in fams:
			var n: int = (fam as Array).size()
			var an := n * c + (n - 1) * fl + 6.0
			if x > dentro.position.x and x + an > dentro.end.x + 0.5:
				x = dentro.position.x
				y += alto + 5.0
				if y + alto > dentro.end.y + 0.5:
					h += 1
					y = dentro.position.y
			for k in n:
				var r := Rect2(x + 3.0 + k * (c + fl), y + 3.0, c, c)
				var celda := {"esp": str(fam[k]), "r": r, "flecha": k > 0, "hoja": h}
				if k == 0:
					celda["fam"] = Rect2(x, y, an, alto)
				res.append(celda)
			x += an + 5.0
		if h == 0 or c <= 30.0:
			break
		c -= 2.0
	return res

## Lo que se puede elegir con las flechas: primero el equipo, luego lo que se ve del arca.
func lista() -> Array:
	var l: Array = []
	for ind in Partida.datos["equipo"]:
		l.append({"de": "equipo", "ind": ind})
	if ordenadas:
		for c in celdas():
			var ind: Dictionary = de_especie(str(c["esp"]))
			if not ind.is_empty():
				l.append({"de": "arca", "ind": ind})
	else:
		for b in del_prado():
			l.append({"de": "arca", "ind": b["ind"]})
	return l

func rect_ficha() -> Rect2:
	return Rect2((W - 336.0) / 2.0, (H - 496.0) / 2.0, 336.0, 496.0)

## Las cuatro tarjetas de ataque de la ficha abierta.
func celdas_ataque() -> Array:
	var rf := rect_ficha()
	var an_a := (rf.size.x - 24.0 - 6.0) / 2.0
	var l: Array = []
	for i in 4:
		l.append(Rect2(rf.position.x + 12.0 + (i % 2) * (an_a + 6.0), rf.position.y + 177.0 + floorf(i / 2.0) * 36.0, an_a, 31.0))
	return l

## Los botones de la ficha abierta: [{id, txt, r, color, activo}].
func botones() -> Array:
	if ficha.is_empty():
		return []
	var equipo: Array = Partida.datos["equipo"]
	var l: Array = []
	if str(ficha["de"]) == "arca":
		if equipo.size() < 6:
			l.append({"id": "llevar", "txt": "Llevar al equipo", "color": UI.OLIVA, "activo": true, "peso": 1.35})
		if not equipo.is_empty():
			l.append({"id": "cambiar", "txt": "Cambiar por…", "color": UI.MIEL, "activo": true, "peso": 1.2})
	else:
		l.append({"id": "dejar", "txt": "Dejar en el arca", "color": UI.TEJA_SUAVE, "activo": equipo.size() > 1, "peso": 1.4})
	l.append({"id": "volver", "txt": "Volver", "color": UI.TARJETA, "activo": true, "peso": 0.9})
	var rf := rect_ficha()
	var total := 0.0
	for b in l:
		total += float(b["peso"])
	var ancho := rf.size.x - 24.0 - 6.0 * (l.size() - 1)
	var x := rf.position.x + 12.0
	for b in l:
		var an := ancho * float(b["peso"]) / total
		b["r"] = Rect2(x, rf.end.y - 46.0, an, 34.0)
		x += an + 6.0
	return l

# ---------------------------------------------------------------- lo que se hace

func abrir_ficha(de: String, ind: Dictionary) -> void:
	ficha = {"de": de, "ind": ind}
	boton = botones().size() - 1  # «Volver»: un aceptar de más no mueve a nadie

func cerrar_ficha() -> void:
	ficha = {}

func llevar(ind: Dictionary) -> bool:
	var caja: Array = Partida.datos["caja"]
	var equipo: Array = Partida.datos["equipo"]
	var k := _indice(caja, ind)
	if k < 0 or equipo.size() >= 6:
		return false
	caja.remove_at(k)
	equipo.append(ind)
	_sincroniza()
	avisar("%s vuelve a tu equipo." % Alimana.nombre(ind))
	return true

func cambiar(ind: Dictionary, i: int) -> bool:
	var caja: Array = Partida.datos["caja"]
	var equipo: Array = Partida.datos["equipo"]
	var k := _indice(caja, ind)
	if k < 0 or i < 0 or i >= equipo.size():
		return false
	var otra: Dictionary = equipo[i]
	caja[k] = otra
	equipo[i] = ind
	Alimana.curar(otra)
	_sincroniza()
	avisar("%s se queda en el arca y %s vuelve contigo." % [Alimana.nombre(otra), Alimana.nombre(ind)])
	return true

func dejar(ind: Dictionary) -> bool:
	var caja: Array = Partida.datos["caja"]
	var equipo: Array = Partida.datos["equipo"]
	var i := _indice(equipo, ind)
	if i < 0:
		return false
	if equipo.size() <= 1:
		avisar("No puedes quedarte sin equipo.")
		return false
	equipo.remove_at(i)
	Alimana.curar(ind)
	caja.append(ind)
	_sincroniza()
	prado = prados() - 1  # se ve llegar al prado
	avisar("%s se queda en el arca." % Alimana.nombre(ind))
	return true

func _indice(l: Array, ind: Dictionary) -> int:
	for i in l.size():
		if is_same(l[i], ind):
			return i
	return -1

func pulsa_boton(id: String) -> void:
	var ind: Dictionary = ficha.get("ind", {})
	match id:
		"llevar":
			if llevar(ind):
				cerrar_ficha()
		"cambiar":
			eligiendo = ind
			cerrar_ficha()
			cursor = 0
		"dejar":
			if dejar(ind):
				cerrar_ficha()
		_:
			cerrar_ficha()
	cursor = clampi(cursor, 0, maxi(0, lista().size() - 1))

func cambia_prado(paso: int) -> void:
	var n := prados()
	prado = (prado + paso + n) % n

func pon_ordenadas(si: bool) -> void:
	ordenadas = si
	cursor = clampi(cursor, 0, maxi(0, lista().size() - 1))

# ---------------------------------------------------------------- dedo, ratón y teclas

func _input(ev: InputEvent) -> void:
	var baja := false
	if ev is InputEventScreenTouch:
		baja = ev.pressed
	elif ev is InputEventMouseButton and ev.device != InputEvent.DEVICE_ID_EMULATION:
		if ev.button_index != MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			return
		baja = ev.pressed
	elif ev is InputEventScreenDrag or ev is InputEventMouseMotion or ev is InputEventMouseButton:
		get_viewport().set_input_as_handled()  # nada de lo de debajo (mapa, panel táctil) se entera
		return
	else:
		return
	get_viewport().set_input_as_handled()
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	p /= S
	if baja:
		dedo_baja(p)
	else:
		dedo_sube(p)

func dedo_baja(p: Vector2) -> void:
	_baja = p

func dedo_sube(p: Vector2) -> void:
	if _baja == null:
		return
	var de: Vector2 = _baja
	_baja = null
	con_teclas = false
	var pr: Rect2 = plan()["prado"]
	if ficha.is_empty() and eligiendo.is_empty() and not ordenadas and pr.has_point(de) and absf(p.x - de.x) > 50.0 and absf(p.x - de.x) > absf(p.y - de.y) * 1.5:
		cambia_prado(-1 if p.x > de.x else 1)  # deslizar el prado pasa al siguiente
		return
	if p.distance_to(de) > 16.0:
		return
	toque(p)

func toque(p: Vector2) -> void:
	var pl := plan()
	if not ficha.is_empty():
		for b in botones():
			if (b["r"] as Rect2).grow(3.0).has_point(p):
				if bool(b["activo"]):
					pulsa_boton(str(b["id"]))
				else:
					avisar("No puedes quedarte sin equipo.")
				return
		var cas: Array = celdas_ataque()
		var sabe: Array = ficha["ind"].get("ataques", [])
		for i in cas.size():
			if i < sabe.size() and Datos.ataques.has(sabe[i]) and (cas[i] as Rect2).has_point(p):
				# el detalle del ataque (codigo/ficha_alimana.gd), encima del arca; al volver se sigue en la ficha
				load("res://codigo/ficha_alimana.gd").abrir(P, ficha["ind"], {"ataque": str(sabe[i])})
				return
		if not rect_ficha().has_point(p):
			cerrar_ficha()
		return
	var equipo: Array = Partida.datos["equipo"]
	if not eligiendo.is_empty():
		for i in equipo.size():
			if (pl["equipo"][i] as Rect2).grow(2.0).has_point(p):
				cambiar(eligiendo, i)
				eligiendo = {}
				return
		eligiendo = {}
		avisar("No se cambia a nadie.")
		return
	if (pl["cerrar"] as Rect2).grow(4.0).has_point(p):
		salir()
		return
	for i in equipo.size():
		if (pl["equipo"][i] as Rect2).has_point(p):
			abrir_ficha("equipo", equipo[i])
			return
	if creador:
		if (pl["ord"] as Rect2).grow(2.0).has_point(p):
			pon_ordenadas(true)
			return
		if (pl["sue"] as Rect2).grow(2.0).has_point(p):
			pon_ordenadas(false)
			return
	if not ordenadas and prados() > 1:
		if (pl["ant"] as Rect2).grow(5.0).has_point(p):
			cambia_prado(-1)
			return
		if (pl["sig"] as Rect2).grow(5.0).has_point(p):
			cambia_prado(1)
			return
	if ordenadas and hojas() > 1:
		if (pl["ant"] as Rect2).grow(5.0).has_point(p):
			cambia_hoja(-1)
			return
		if (pl["sig"] as Rect2).grow(5.0).has_point(p):
			cambia_hoja(1)
			return
	if not (pl["prado"] as Rect2).has_point(p):
		return
	if ordenadas:
		for c in celdas():
			if (c["r"] as Rect2).grow(3.0).has_point(p):
				var ind: Dictionary = de_especie(str(c["esp"]))
				if not ind.is_empty():
					abrir_ficha("arca", ind)
				return
		return
	var mejor = null
	var cerca := 26.0
	for b in del_prado():
		var d: float = (sitio(b) - Vector2(0, 15.0)).distance_to(p)
		if d < cerca:
			cerca = d
			mejor = b
	if mejor != null:
		abrir_ficha("arca", mejor["ind"])

func entrada(a: String) -> void:
	con_teclas = true
	if not ficha.is_empty():
		var bs := botones()
		match a:
			"izquierda", "arriba":
				boton = (boton - 1 + bs.size()) % bs.size()
			"derecha", "abajo":
				boton = (boton + 1) % bs.size()
			"aceptar":
				var b: Dictionary = bs[clampi(boton, 0, bs.size() - 1)]
				if bool(b["activo"]):
					pulsa_boton(str(b["id"]))
				else:
					avisar("No puedes quedarte sin equipo.")
			"cancelar", "menu":
				cerrar_ficha()
		return
	var equipo: Array = Partida.datos["equipo"]
	if not eligiendo.is_empty():
		match a:
			"izquierda", "arriba":
				cursor = (cursor - 1 + equipo.size()) % equipo.size()
			"derecha", "abajo":
				cursor = (cursor + 1) % equipo.size()
			"aceptar":
				cambiar(eligiendo, clampi(cursor, 0, equipo.size() - 1))
				eligiendo = {}
			"cancelar", "menu":
				eligiendo = {}
				avisar("No se cambia a nadie.")
		return
	var l := lista()
	match a:
		"izquierda", "arriba":
			if not l.is_empty():
				cursor = (cursor - 1 + l.size()) % l.size()
		"derecha", "abajo":
			if l.is_empty():
				return
			if cursor >= l.size() - 1 and not ordenadas and prados() > 1:
				cambia_prado(1)  # al pasar del último, el prado siguiente
				cursor = mini(equipo.size(), lista().size() - 1)
			else:
				cursor = (cursor + 1) % l.size()
		"aceptar":
			if not l.is_empty():
				var e: Dictionary = l[clampi(cursor, 0, l.size() - 1)]
				abrir_ficha(str(e["de"]), e["ind"])
		"cancelar", "menu":
			salir()

# ---------------------------------------------------------------- pintar

func px(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)

func tx(s: String, x: float, y: float, tam: float, col: Color = UI.T_TINTA, ancho: float = -1.0, alin: int = IZQ, peso: int = 800) -> void:
	UI.texto_t(self, Vector2(x, y) * S, s, maxi(8, roundi(tam * S)), col, ancho * S if ancho > 0.0 else -1.0, alin, peso)

func corta(s: String, tam: float, ancho: float, peso: int = 800) -> String:
	return UI.recorta_t(s, maxi(8, roundi(tam * S)), ancho * S, peso)

func cj(r: Rect2, fondo: Color = UI.TARJETA, radio: float = 8.0, sombra: float = 2.0, grosor: float = 1.6, borde: Color = UI.T_TINTA) -> void:
	UI.caja(self, px(r), fondo, radio * S, sombra * S, grosor * S, borde)

func pildora(r: Rect2, s: String, tam: float, fondo: Color, letra: Color, grosor: float = 1.4) -> void:
	UI.caja(self, px(r), fondo, r.size.y * S / 2.0, 0.0, grosor * S, UI.T_TINTA)
	tx(s, r.position.x, r.get_center().y - tam * 0.68, tam, letra, r.size.x, CEN, 800)

## El dibujo de una alimaña con los pies en (cx, pie), de «lado» puntos.
func bicho(especie: String, cx: float, pie: float, lado: float, volteada: bool = false, tinte: Color = Color.WHITE, aplastado: float = 1.0) -> void:
	var tex: Texture2D = Arte.alimana(especie)
	if tex == null:
		return
	var w := roundf(lado * S)
	var h := roundf(lado * aplastado * S)
	var pos := Vector2(roundf(cx * S - w / 2.0), roundf(pie * S - h))
	draw_texture_rect(tex, Rect2(pos, Vector2(-w, h) if volteada else Vector2(w, h)), false, tinte)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.FONDO)
	var pl := plan()
	var equipo: Array = Partida.datos["equipo"]
	var caja: Array = Partida.datos["caja"]
	var t: Vector2 = pl["titulo"]
	var an_t := W - t.x - 96.0
	tx(corta("Arca · todas las alimañas" if creador else "Arca de la Dra. Blanco", 17.0, an_t, 900), t.x, t.y, 17.0, UI.T_TINTA, -1.0, IZQ, 900)
	var sub := "Toca una alimaña para ver su ficha"
	if creador:
		sub = "Solo en tu partida de creador: una de cada. Las nuevas entran solas." if apaisado else "Partida de creador: una de cada, las nuevas entran solas"
	if not eligiendo.is_empty():
		sub = "¿Quién se queda en el arca en lugar de %s? Toca a una de tu equipo." % Alimana.nombre(eligiendo)
	tx(corta(sub, 9.0, an_t, 700), t.x, t.y + 23.0, 9.0, UI.TEJA if not eligiendo.is_empty() else UI.LETRA_SUAVE, -1.0, IZQ, 700)
	pildora(pl["cerrar"], "Cerrar", 11.0, UI.TARJETA, UI.T_TINTA, 1.8)
	var te: Vector2 = pl["t_equipo"]
	tx("Tu equipo", te.x, te.y, 12.0 if not apaisado else 14.0, UI.T_TINTA, -1.0, IZQ, 900)
	for i in 6:
		_pinta_carta(pl["equipo"][i], i, equipo)
	# --- la fila de mandos: prados y, en la partida de creador, Ordenadas / Sueltas
	if not ordenadas and prados() > 1:
		pildora(pl["ant"], "◀", 10.0, UI.TARJETA, UI.T_TINTA)
		pildora(pl["pag"], "Prado %d de %d" % [prado + 1, prados()], 10.0, UI.TARJETA, UI.T_TINTA)
		pildora(pl["sig"], "▶", 10.0, UI.TARJETA, UI.T_TINTA)
	elif ordenadas and hojas() > 1:
		pildora(pl["ant"], "◀", 10.0, UI.TARJETA, UI.T_TINTA)
		pildora(pl["pag"], "Hoja %d de %d" % [hoja + 1, hojas()], 10.0, UI.TARJETA, UI.T_TINTA)
		pildora(pl["sig"], "▶", 10.0, UI.TARJETA, UI.T_TINTA)
	elif not ordenadas:
		var f: Rect2 = pl["fila"]
		tx("%d en el arca" % caja.size() if not caja.is_empty() else "", f.position.x + 2.0, f.position.y + 5.0, 10.0, UI.LETRA_SUAVE, -1.0, IZQ, 700)
	if creador:
		pildora(pl["ord"], "Ordenadas", 10.0, UI.MIEL if ordenadas else UI.TARJETA, UI.T_TINTA)
		pildora(pl["sue"], "Sueltas", 10.0, UI.MIEL if not ordenadas else UI.TARJETA, UI.T_TINTA)
	# --- el prado
	var pr: Rect2 = pl["prado"]
	cj(pr, HIERBA, 12.0, 3.0, 2.2)
	if ordenadas:
		_pinta_ordenadas(pr)
	else:
		_pinta_prado(pr, caja)
	if aviso != "":
		var an := minf(W - 24.0, UI.ancho_t(aviso, maxi(8, roundi(10.5 * S)), 800) / S + 24.0)
		var ra := Rect2((W - an) / 2.0, H - 44.0, an, 26.0)
		UI.caja(self, px(ra), UI.T_TINTA, 13.0 * S, 0.0, 0.0, UI.T_TINTA)
		tx(corta(aviso, 10.5, an - 14.0), ra.position.x, ra.position.y + 5.5, 10.5, UI.TARJETA, an, CEN, 800)
	if not ficha.is_empty():
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.08, 0.1, 0.08, 0.5))
		_pinta_ficha()

func _pinta_carta(r: Rect2, i: int, equipo: Array) -> void:
	if i >= equipo.size():
		cj(r, UI.FONDO.darkened(0.04), 8.0, 0.0, 1.2, Color("d0d0c8"))
		return
	var ind: Dictionary = equipo[i]
	var elegible := not eligiendo.is_empty()
	var marcada := con_teclas and ficha.is_empty() and cursor == i
	cj(r, UI.MIEL if (elegible and (not con_teclas or marcada)) else (UI.ELEGIDA if marcada or elegible else UI.TARJETA), 8.0, 2.0, 2.6 if marcada else 1.6)
	var lado := minf(r.size.y - 6.0, 36.0)
	var cy := r.get_center().y
	bicho(str(ind["especie"]), r.position.x + 5.0 + lado / 2.0, cy + lado / 2.0, lado)
	var xt := r.position.x + lado + 9.0
	var an := r.end.x - xt - 4.0
	tx(corta(Alimana.nombre(ind), 10.5, an, 900), xt, cy - 15.0, 10.5, UI.T_TINTA, -1.0, IZQ, 900)
	pildora(Rect2(xt, cy + 1.0, 30.0, 13.0), "Nv %d" % int(ind["nivel"]), 7.5, UI.T_TINTA, UI.TARJETA, 0.0)
	var c := Vector2(xt + 30.0 + 10.0, cy + 7.5) * S
	draw_circle(c, 5.6 * S, UI.T_TINTA)
	draw_circle(c, 4.2 * S, Datos.color_tipo(str(Alimana.ficha(ind)["tipo"])))

func _matas(pr: Rect2) -> void:
	var n := int(pr.size.x * pr.size.y / 2600.0)
	for i in n:
		var x := pr.position.x + 10.0 + fmod(i * 97.3 + 13.0, pr.size.x - 20.0)
		var y := pr.position.y + 12.0 + fmod(i * 57.7 + (i % 5) * 31.0, pr.size.y - 24.0)
		var p := Vector2(x, y) * S
		var col := HIERBA_OSC if i % 3 != 0 else HIERBA_CLARA
		draw_line(p, p + Vector2(-2.0, -4.0) * S, col, maxf(1.0, S))
		draw_line(p + Vector2(3.0, 0.0) * S, p + Vector2(4.5, -4.5) * S, col, maxf(1.0, S))

func _pinta_prado(pr: Rect2, caja: Array) -> void:
	_matas(pr)
	if caja.is_empty():
		tx("El arca está vacía.", pr.position.x, pr.get_center().y - 22.0, 13.0, UI.T_TINTA, pr.size.x, CEN, 900)
		UI.parrafo_t(self, Vector2(pr.position.x + 24.0, pr.get_center().y) * S, "Las alimañas que no te quepan en el equipo vendrán aquí, y aquí estarán bien cuidadas.", (pr.size.x - 48.0) * S, maxi(8, roundi(10.0 * S)), UI.T_TINTA, 700)
		return
	var vis: Array = del_prado()
	var orden: Array = vis.duplicate()
	orden.sort_custom(func(a, b): return float(a["y"]) < float(b["y"]))
	var l := lista()
	var marcada = l[cursor]["ind"] if con_teclas and ficha.is_empty() and eligiendo.is_empty() and cursor < l.size() and str(l[cursor]["de"]) == "arca" else null
	for b in orden:
		var p := sitio(b)
		var duerme := str(b["estado"]) == "duerme"
		var anda := str(b["estado"]) == "anda"
		UI._elipse(self, (p + Vector2(0, -1.0)) * S, Vector2(12.0, 3.6) * S, Color(0.16, 0.3, 0.1, 0.32))
		if marcada != null and is_same(marcada, b["ind"]):
			draw_arc((p + Vector2(0, -15.0)) * S, 22.0 * S, 0.0, TAU, 40, UI.T_TINTA, 2.2 * S)
			draw_arc((p + Vector2(0, -15.0)) * S, 22.0 * S, 0.0, TAU, 40, UI.MIEL, 1.1 * S)
		var salto := absf(sin(float(b["fase"]) * 9.0)) * 2.2 if anda else 0.0
		bicho(str(b["ind"]["especie"]), p.x, p.y - salto, 34.0, bool(b["mira"]), Color.WHITE, 0.84 if duerme else 1.0)
		if duerme:
			var k := fmod(float(b["fase"]), 2.0) / 2.0
			tx("z", p.x + 9.0 + k * 5.0, p.y - 34.0 - k * 9.0, 8.0 + k * 3.0, Color(1, 1, 1, 1.0 - k * 0.7), -1.0, IZQ, 900)
	tx("Pasean solas: andan, se paran, se giran, alguna se echa a dormir.", pr.position.x + 8.0, pr.end.y - 15.0, 7.5, Color(0.1, 0.22, 0.06, 0.75), pr.size.x - 16.0, IZQ, 700)

func _pinta_ordenadas(pr: Rect2) -> void:
	var cs: Array = celdas()
	var l := lista()
	var marcada = l[cursor]["ind"] if con_teclas and ficha.is_empty() and eligiendo.is_empty() and cursor < l.size() and str(l[cursor]["de"]) == "arca" else null
	var n_fam := 0
	var n_hay := 0
	for c in cs:
		if c.has("fam"):
			n_fam += 1
			UI.caja(self, px(c["fam"]), HIERBA_CLARA, 7.0 * S, 0.0, 1.3 * S, UI.T_TINTA)
	for c in cs:
		var r: Rect2 = c["r"]
		var ind: Dictionary = de_especie(str(c["esp"]))
		var hay := not ind.is_empty()
		if hay:
			n_hay += 1
		if bool(c["flecha"]):
			var m := Vector2(r.position.x - r.size.x * 0.12, r.get_center().y) * S
			var q := r.size.x * 0.07 * S
			draw_line(m - Vector2(q * 1.3, 0), m + Vector2(q, 0), UI.T_TINTA, maxf(1.0, S * 1.2))
			draw_colored_polygon(PackedVector2Array([m + Vector2(q * 1.5, 0), m + Vector2(0, -q), m + Vector2(0, q)]), UI.T_TINTA)
		if hay and marcada != null and is_same(marcada, ind):
			UI.caja(self, px(r.grow(1.0)), UI.MIEL, 6.0 * S, 0.0, 1.6 * S, UI.T_TINTA)
		bicho(str(c["esp"]), r.get_center().x, r.end.y - 2.0, r.size.x - 6.0, false, Color.WHITE if hay else Color(0.1, 0.2, 0.08, 0.28))
		var tam := clampf(r.size.x * 0.18, 6.0, 8.5)
		var nombre := str(Datos.alimanas[c["esp"]]["nombre"])
		tx(corta(nombre, tam, r.size.x + r.size.x * 0.2, 800), r.position.x - r.size.x * 0.1, r.end.y + 0.5, tam, UI.T_TINTA, r.size.x * 1.2, CEN, 800)
	tx("%d alimañas en %d familias · las iniciales, las que evolucionan y las sueltas" % [n_hay, n_fam], pr.position.x + 8.0, pr.end.y - 15.0, 7.5, Color(0.1, 0.22, 0.06, 0.8), pr.size.x - 16.0, IZQ, 700)

func _pinta_ficha() -> void:
	var rf := rect_ficha()
	var ind: Dictionary = ficha["ind"]
	var f: Dictionary = Alimana.ficha(ind)
	var x := rf.position.x
	var y := rf.position.y
	cj(rf, UI.TARJETA, 14.0, 4.0, 2.4)
	# --- cabecera: dibujo, nombres, tipo, nivel y vida
	cj(Rect2(x + 12.0, y + 12.0, 92.0, 92.0), Color("e3ecd2"), 10.0, 0.0, 2.0)
	bicho(str(ind["especie"]), x + 58.0, y + 98.0, 80.0)
	var xd := x + 114.0
	var and_ := rf.end.x - 12.0 - xd
	tx(corta(Alimana.nombre(ind), 20.0, and_, 900), xd, y + 10.0, 20.0, UI.T_TINTA, -1.0, IZQ, 900)
	tx(corta(str(f.get("nombre_comun", "")), 9.5, and_, 700), xd, y + 38.0, 9.5, UI.LETRA_SUAVE, -1.0, IZQ, 700)
	tx(corta(str(f.get("nombre_latin", "")), 9.0, and_, 600), xd, y + 51.0, 9.0, UI.T_GRIS, -1.0, IZQ, 600)
	var tipo := str(f["tipo"])
	pildora(Rect2(xd, y + 68.0, 58.0, 18.0), Datos.nombre_tipo(tipo), 9.5, Datos.color_tipo(tipo), UI.T_TINTA)
	pildora(Rect2(xd + 63.0, y + 68.0, 44.0, 18.0), "Nv %d" % int(ind["nivel"]), 9.5, UI.T_TINTA, UI.TARJETA, 0.0)
	tx("Vida %d / %d" % [int(ind["vida"]), Alimana.vida_max(ind)], xd, y + 90.0, 9.5, UI.T_TINTA, -1.0, IZQ, 700)
	var fila_y := y + 112.0
	for par in [["Ataque", "ataque"], ["Defensa", "defensa"], ["Velocidad", "velocidad"]]:
		tx(str(par[0]), x + 12.0, fila_y - 1.0, 8.5, UI.LETRA_SUAVE, -1.0, IZQ, 700)
		var rb := Rect2(x + 64.0, fila_y + 1.5, 190.0, 8.0)
		UI.caja(self, px(rb), Color("deded6"), 4.0 * S, 0.0, 1.2 * S, UI.T_TINTA)
		var lleno := rb.grow(-1.2)
		lleno.size.x = maxf(lleno.size.y, lleno.size.x * clampf(float(f[par[1]]) / 110.0, 0.0, 1.0))
		UI.caja(self, px(lleno), UI.OLIVA, lleno.size.y * S / 2.0, 0.0, 0.0, UI.OLIVA)
		tx(str(Alimana.valor(ind, str(par[1]))), x + 260.0, fila_y - 1.0, 8.5, UI.T_TINTA, -1.0, IZQ, 800)
		fila_y += 14.0
	# --- sus ataques
	tx("Ataques", x + 12.0, y + 158.0, 12.0, UI.T_TINTA, -1.0, IZQ, 900)
	tx("toca uno para ver qué hace", x + 66.0, y + 161.0, 8.5, UI.T_GRIS, -1.0, IZQ, 700)
	var ataques: Array = ind.get("ataques", [])
	var an_a := (rf.size.x - 24.0 - 6.0) / 2.0
	for i in 4:
		var ra: Rect2 = celdas_ataque()[i]
		if i >= ataques.size() or not Datos.ataques.has(ataques[i]):
			cj(ra, UI.FONDO.darkened(0.03), 7.0, 0.0, 1.0, Color("d0d0c8"))
			continue
		var at: Dictionary = Datos.ataques[ataques[i]]
		cj(ra, Datos.color_tipo(str(at.get("tipo", "neutro"))).lightened(0.35), 7.0, 1.5, 1.5)
		tx(corta(str(at.get("nombre", ataques[i])), 10.0, an_a - 8.0, 900), ra.position.x, ra.position.y + 2.5, 10.0, UI.T_TINTA, an_a, CEN, 900)
		var pot := int(at.get("potencia", 0))
		tx(("fuerza %d" % pot) if pot > 0 else "sin golpe: efecto", ra.position.x, ra.position.y + 16.5, 8.0, UI.T_TINTA, an_a, CEN, 600)
	# --- cómo crece
	tx("Cómo crece", x + 12.0, y + 252.0, 12.0, UI.T_TINTA, -1.0, IZQ, 900)
	var c: Array = cadena(str(ind["especie"]))
	var lado := 50.0
	var hueco := 24.0
	for k in c.size():
		var rc := Rect2(x + 12.0 + k * (lado + hueco), y + 271.0, lado, lado)
		var suya := str(c[k]) == str(ind["especie"])
		cj(rc, UI.ELEGIDA if suya else Color("eeeee6"), 8.0, 1.5 if suya else 0.0, 2.2 if suya else 1.3)
		bicho(str(c[k]), rc.get_center().x, rc.end.y - 4.0, lado - 10.0)
		tx(corta(str(Datos.alimanas[c[k]]["nombre"]), 8.5, lado + hueco - 2.0, 800), rc.position.x - hueco / 2.0, rc.end.y + 2.0, 8.5, UI.T_TINTA, lado + hueco, CEN, 900 if suya else 700)
		if k > 0:
			var m := Vector2(rc.position.x - hueco / 2.0, rc.get_center().y) * S
			draw_line(m - Vector2(6.0, 0) * S, m + Vector2(3.0, 0) * S, UI.T_TINTA, maxf(1.0, 1.4 * S))
			draw_colored_polygon(PackedVector2Array([m + Vector2(7.0, 0) * S, m + Vector2(2.0, -4.0) * S, m + Vector2(2.0, 4.0) * S]), UI.T_TINTA)
			tx("nivel %d" % int(Datos.alimanas[c[k - 1]].get("nivel_evolucion", 0)), rc.position.x - hueco - 8.0, rc.end.y + 14.0, 7.5, UI.T_GRIS, hueco + 16.0, CEN, 700)
	if c.size() == 1:
		tx("No cambia: es así toda la vida.", x + 12.0 + lado + 10.0, y + 271.0 + 18.0, 9.0, UI.LETRA_SUAVE, -1.0, IZQ, 700)
	# --- dato y dónde vive
	tx("Dato", x + 12.0, y + 348.0, 12.0, UI.T_TINTA, -1.0, IZQ, 900)
	var an_p := (rf.size.x - 24.0) * S
	var tam_p := maxi(8, roundi(9.0 * S))
	var dato := str(f.get("dato", ""))
	UI.parrafo_t(self, Vector2(x + 12.0, y + 365.0) * S, dato, an_p, tam_p, UI.T_TINTA, 700, 4)
	var alto_d := minf(UI.alto_parrafo_t(dato, an_p, tam_p, 700) / S, 4.0 * 12.6)
	var tam_h := maxi(8, roundi(8.5 * S))
	UI.parrafo_t(self, Vector2(x + 12.0, y + 367.0 + alto_d + 2.0) * S, "Vive en: " + str(f.get("habitat", "")), an_p, tam_h, UI.LETRA_SUAVE, 600, 2)
	# --- botones
	var bs := botones()
	for i in bs.size():
		var b: Dictionary = bs[i]
		var activo := bool(b["activo"])
		var rb: Rect2 = b["r"]
		var marcado := con_teclas and i == boton
		cj(rb, (b["color"] as Color) if activo else Color("deded6"), 9.0, 2.5, 2.8 if marcado else 1.8)
		var tam := 10.5
		tx(corta(str(b["txt"]), tam, rb.size.x - 6.0, 900), rb.position.x, rb.get_center().y - tam * 0.68, tam, UI.T_TINTA if activo else UI.T_GRIS, rb.size.x, CEN, 900)
		if marcado:
			draw_line(Vector2(rb.position.x + 10.0, rb.end.y - 5.0) * S, Vector2(rb.end.x - 10.0, rb.end.y - 5.0) * S, UI.T_TINTA, 1.6 * S)
