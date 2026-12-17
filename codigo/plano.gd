extends Control
## PLANO DE UN SITIO (15-12-2026, D-POKEHISPANIA-PLANO-CIUDADES; maqueta en Drive, POKEHISPANIA/
## maqueta_plano_badajoz_2026-12-14.png). Se abre desde Menú > Mapa al tocar otra vez un sitio ya visitado.
## El plano se genera solo desde el mapa del sitio (datos/mapas/<id>.json): cada casilla, con su color plano de
## datos/casillas.json. Encima: rótulos (río, puente y los de datos/planos.json), un punto numerado en la puerta de
## cada interior con su lista debajo, «Estás aquí», las salidas a otros sitios en pastilla miel con flecha, y la
## misión en marcha si toca ahí. Abajo, «Viajar aquí» (lo que antes hacía el mapa al elegir un sitio) y volver.
## Va en su propia capa, a pantalla completa y con el dedo; con teclado: flechas, aceptar y cancelar.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const CEN := HORIZONTAL_ALIGNMENT_CENTER
const COLORES := ["b4583a", "8a9a45", "c08a2e", "4a6f8c", "7a5aa8", "3f5f8f", "a04a6a", "4a8a7a"]

var P
var capa: CanvasLayer
var sitio := ""
var d: Dictionary = {}       ## lo que se enseña (datos_plano)
var tex: Texture2D
var cursor := 0
var con_teclas := false
var S := 1.0
var W := 360.0
var H := 520.0
var ox := 0.0
var _baja = null

# ---------------------------------------------------------------- abrir y cerrar

static func abrir(P_, sitio_: String) -> Control:
	var f: Control = (load("res://codigo/plano.gd") as GDScript).new()
	f.P = P_
	f.sitio = sitio_
	f.capa = CanvasLayer.new()
	f.capa.layer = 20
	P_.add_child(f.capa)
	f.capa.add_child(f)
	P_.pila.append(f)
	P_.mundo.queue_redraw()
	return f

## Abre el plano y espera: devuelve "volver" o "viajar".
static func usar(P_, sitio_: String) -> String:
	var f: Control = abrir(P_, sitio_)
	var r = await f.cerrado
	return str(r)

func salir(valor: String = "volver") -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	P.pila.erase(self)
	P.mundo.queue_redraw()
	cerrado.emit(valor)
	capa.queue_free()

# ---------------------------------------------------------------- qué hay en el plano (sin pintar)

static func planos() -> Dictionary:
	var j = Datos.leer_json("planos.json")
	return j if typeof(j) == TYPE_DICTIONARY else {}

## El sitio de la región al que pertenece un mapa ("" si a ninguno).
static func sitio_de(mapa: String) -> String:
	if mapa.begins_with("cerezal_"):
		mapa = "laberinto_cerezos"
	var sitios: Dictionary = Datos.region.get("sitios", {})
	for id in sitios:
		if str(sitios[id].get("mapa", "")) == mapa:
			return str(id)
	for id in sitios:
		if (sitios[id].get("mapas", []) as Array).has(mapa):
			return str(id)
	return ""

## El plano como dibujo: un punto por casilla, con el color plano de cada una.
static func textura(mapa: String) -> Texture2D:
	var filas: Array = Datos.mapa(mapa).get("filas", [])
	if filas.is_empty():
		return null
	var an := str(filas[0]).length()
	var img := Image.create(an, filas.size(), false, Image.FORMAT_RGB8)
	for y in filas.size():
		var f := str(filas[y])
		for x in mini(an, f.length()):
			var c: Dictionary = Datos.casillas.get(f[x], {})
			img.set_pixel(x, y, Color(str(c.get("color", "86b84f"))))
	return ImageTexture.create_from_image(img)

## El centro del trozo más grande de casillas con esa propiedad («agua», «puente»), o (-1, -1).
static func _centro_de(mapa: String, propiedad: String) -> Vector2:
	var filas: Array = Datos.mapa(mapa).get("filas", [])
	var mejor := Vector2(-1, -1)
	var largo := 0
	for y in filas.size():
		var f := str(filas[y])
		var x := 0
		while x < f.length():
			var x0 := x
			while x < f.length() and bool(Datos.casillas.get(f[x], {}).get(propiedad, false)):
				x += 1
			if x - x0 > largo:
				largo = x - x0
				mejor = Vector2((x0 + x) / 2.0, y + 0.5)
			x += 1
	return mejor

static func datos_plano(sitio_: String, mapa_jugador: String, jx: int, jy: int) -> Dictionary:
	var sitios: Dictionary = Datos.region.get("sitios", {})
	var s: Dictionary = sitios.get(sitio_, {})
	var mapa := str(s.get("mapa", ""))
	var m: Dictionary = Datos.mapa(mapa)
	var filas: Array = m.get("filas", [])
	var cfg: Dictionary = planos().get(mapa, {}) if typeof(planos().get(mapa, {})) == TYPE_DICTIONARY else {}
	var res := {"sitio": sitio_, "nombre": str(s.get("nombre", sitio_)), "mapa": mapa, "ancho": str(filas[0]).length() if not filas.is_empty() else 0, "alto": filas.size(),
		"puntos": [], "salidas": [], "etiquetas": [], "mision": "", "aqui": null, "mas": 0}
	var suyos: Array = s.get("mapas", [])
	# --- puertas a sus interiores (un punto por interior) y salidas a otros sitios (una pastilla por sitio)
	var vistos := {}
	var fuera := {}
	var puntos: Array = []
	for sal in m.get("salidas", []):
		var a := str(sal.get("a", ""))
		if a == "" or a == mapa:
			continue
		var p := Vector2(float(sal["x"]) + 0.5, float(sal["y"]) + 0.5)
		if suyos.has(a):
			if not vistos.has(a):
				var nombre := str((cfg.get("nombres", {}) as Dictionary).get(a, Datos.mapa(a).get("nombre", "")))
				if nombre != "":
					vistos[a] = true
					puntos.append({"mapa": a, "x": p.x, "y": p.y, "nombre": nombre})
		else:
			var otro := sitio_de(a)
			if otro != "" and otro != sitio_:
				if not fuera.has(otro):
					fuera[otro] = []
				(fuera[otro] as Array).append(p)
	var primero: Array = cfg.get("primero", [])
	var repetidos := {}
	for q in puntos:
		repetidos[q["nombre"]] = int(repetidos.get(q["nombre"], 0)) + 1
	puntos.sort_custom(func(a, b):
		var ka := primero.find(a["mapa"]) if primero.has(a["mapa"]) else 1000 + (500 if int(repetidos[a["nombre"]]) > 1 or str(a["nombre"]).begins_with("Casa") else 0)
		var kb := primero.find(b["mapa"]) if primero.has(b["mapa"]) else 1000 + (500 if int(repetidos[b["nombre"]]) > 1 or str(b["nombre"]).begins_with("Casa") else 0)
		if ka != kb:
			return ka < kb
		return a["y"] < b["y"] if a["y"] != b["y"] else a["x"] < b["x"])
	res["puntos"] = puntos
	for otro in fuera:
		var c := Vector2.ZERO
		for p in fuera[otro]:
			c += p
		c /= float((fuera[otro] as Array).size())
		var an: float = float(res["ancho"])
		var al: float = float(res["alto"])
		var dist := {"↑": c.y, "↓": al - c.y, "←": c.x, "→": an - c.x}
		var fl := "↑"
		for k in dist:
			if float(dist[k]) < float(dist[fl]):
				fl = str(k)
		(res["salidas"] as Array).append({"sitio": str(otro), "nombre": str(sitios[otro].get("nombre", otro)), "x": c.x, "y": c.y, "flecha": fl})
	# --- rótulos
	for par in [["agua", "agua"], ["puente", "puente"]]:
		var nombre := str(cfg.get(par[0], ""))
		if nombre != "":
			var c := _centro_de(mapa, str(par[1]))
			if c.x >= 0.0:
				(res["etiquetas"] as Array).append({"x": c.x, "y": c.y, "nombre": nombre})
	for e in cfg.get("etiquetas", []):
		(res["etiquetas"] as Array).append({"x": float(e["x"]) + 0.5, "y": float(e["y"]) + 0.5, "nombre": str(e["nombre"])})
	# --- estás aquí: en el mapa, o en la puerta del interior donde se está
	if mapa_jugador == mapa:
		res["aqui"] = Vector2(jx + 0.5, jy + 0.5)
	elif suyos.has(mapa_jugador):
		for sal in m.get("salidas", []):
			if str(sal.get("a", "")) == mapa_jugador:
				res["aqui"] = Vector2(float(sal["x"]) + 0.5, float(sal["y"]) + 0.5)
				break
	# --- la misión, si su siguiente paso cae en este sitio
	var paso: Dictionary = Misiones.paso_siguiente()
	if not paso.is_empty() and (suyos.has(str(paso.get("mapa", ""))) or str(paso.get("mapa", "")) == mapa):
		var mis: Dictionary = paso.get("mision", {})
		res["mision"] = "Misión: «%s». %s" % [str(mis.get("titulo", "")), str(mis.get("resumen", ""))]
		if str(paso.get("mapa", "")) == mapa and paso.has("x") and paso.has("y"):
			res["mision_en"] = Vector2(float(paso["x"]) + 0.5, float(paso["y"]) + 0.5)
	return res

## ¿Se puede viajar a este sitio desde donde se está? (lo mismo que decide el mapa de la región)
## Solo en la partida de creador (decisión de Javier, 14-12: el teletransporte es poco real; los demás van andando,
## en bici o volando con una alimaña que sepa Vuelo).
func viajable() -> bool:
	return Nube.creador and str(d.get("mapa", "")) != "" and str(P.mundo.mapa_id) != str(d["mapa"])

# ---------------------------------------------------------------- dónde va cada cosa (en puntos)

func rect_mapa() -> Rect2:
	var an: float = maxf(1.0, float(d["ancho"]))
	var al: float = maxf(1.0, float(d["alto"]))
	var e := minf(332.0 / an, (H * 0.42) / al)
	return Rect2(ox + 14.0 + (332.0 - an * e) / 2.0, 78.0, an * e, al * e)

## De casilla del mapa a punto de la pantalla.
func en_plano(c: Vector2) -> Vector2:
	var r := rect_mapa()
	return r.position + Vector2(c.x / maxf(1.0, float(d["ancho"])), c.y / maxf(1.0, float(d["alto"]))) * r.size

## Cuántos puntos numerados caben en la lista (dos columnas).
func caben() -> int:
	var y := rect_mapa().end.y + 10.0
	var libre := H - 54.0 - y - (50.0 if str(d["mision"]) != "" else 0.0)
	return clampi(int(floorf(libre / 27.0)) * 2, 0, 12)

func puntos_vistos() -> Array:
	return (d["puntos"] as Array).slice(0, caben())

func botones() -> Array:
	var x := ox + 14.0
	var l: Array = [{"id": "region", "txt": "Región", "r": Rect2(x, 44.0, 162.0, 26.0)}]
	if viajable():
		l.append({"id": "viajar", "txt": "Viajar aquí", "r": Rect2(x, H - 48.0, 162.0, 36.0)})
		l.append({"id": "volver", "txt": "Volver al mapa", "r": Rect2(x + 170.0, H - 48.0, 162.0, 36.0)})
	else:
		l.append({"id": "volver", "txt": "Volver al mapa", "r": Rect2(x, H - 48.0, 332.0, 36.0)})
	return l

func pulsa(id: String) -> void:
	if id == "viajar" and not viajable():
		return
	salir("viajar" if id == "viajar" else "volver")

# ---------------------------------------------------------------- vida, dedo y teclas

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_medir()
	d = datos_plano(sitio, str(P.mundo.mapa_id), int(P.mundo.jx), int(P.mundo.jy))
	tex = textura(str(d["mapa"]))
	cursor = botones().size() - 1

func _medir() -> void:
	var v: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = v
	S = minf(v.x / 360.0, v.y / 520.0)
	W = v.x / S
	H = v.y / S
	ox = (W - 360.0) / 2.0

func _process(_dt: float) -> void:
	if size != get_viewport_rect().size:
		_medir()
	queue_redraw()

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
		get_viewport().set_input_as_handled()
		return
	else:
		return
	get_viewport().set_input_as_handled()
	var p: Vector2 = get_global_transform_with_canvas().affine_inverse() * ev.position
	p /= S
	if baja:
		_baja = p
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
	if p.distance_to(de) > 16.0:
		return
	for b in botones():
		if (b["r"] as Rect2).grow(3.0).has_point(p):
			pulsa(str(b["id"]))
			return

func entrada(a: String) -> void:
	con_teclas = true
	var bs := botones()
	var n := bs.size()
	cursor = clampi(cursor, 0, n - 1)
	match a:
		"izquierda", "arriba":
			cursor = (cursor - 1 + n) % n
		"derecha", "abajo":
			cursor = (cursor + 1) % n
		"aceptar":
			pulsa(str(bs[cursor]["id"]))
		"cancelar", "menu":
			pulsa("volver")

# ---------------------------------------------------------------- pintar

func px(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)

func tx(s: String, x: float, y: float, tam: float, col: Color = UI.T_TINTA, ancho: float = -1.0, alin: int = IZQ, peso: int = 800) -> void:
	UI.texto_t(self, Vector2(x, y) * S, s, maxi(8, roundi(tam * S)), col, ancho * S if ancho > 0.0 else -1.0, alin, peso)

func corta(s: String, tam: float, ancho: float, peso: int = 800) -> String:
	return UI.recorta_t(s, maxi(8, roundi(tam * S)), ancho * S, peso)

func ancho_de(s: String, tam: float, peso: int = 800) -> float:
	return UI.ancho_t(s, maxi(8, roundi(tam * S)), peso) / S

var _puestas: Array = []  ## pastillas ya pintadas en esta pasada, para que no se pisen

## Pastilla con texto centrada en c, sin salirse del plano ni pisar a otra (si pisa, baja un renglón).
func pastilla(s: String, c: Vector2, fondo: Color, letra: Color, tam: float = 8.5) -> Rect2:
	var rm := rect_mapa()
	var an := ancho_de(s, tam) + 12.0
	var r := Rect2(c.x - an / 2.0, c.y - 7.5, an, 15.0)
	r.position.x = clampf(r.position.x, rm.position.x + 2.0, maxf(rm.position.x + 2.0, rm.end.x - an - 2.0))
	r.position.y = clampf(r.position.y, rm.position.y + 2.0, rm.end.y - 17.0)
	for intento in 5:
		var pisa := false
		for o in _puestas:
			if (o as Rect2).grow(1.0).intersects(r):
				pisa = true
		if not pisa:
			break
		r.position.y = r.position.y + 17.0 if r.position.y + 34.0 < rm.end.y else r.position.y - 17.0 * (intento + 1)
	_puestas.append(r)
	UI.caja(self, px(r), fondo, 7.5 * S, 0.0, 1.4 * S, UI.T_TINTA)
	tx(s, r.position.x, r.position.y + 1.6, tam, letra, an, CEN, 800)
	return r

func numero(n: int, c: Vector2, radio: float) -> void:
	draw_circle(c * S, (radio + 1.4) * S, UI.T_TINTA)
	draw_circle(c * S, radio * S, Color(str(COLORES[(n - 1) % COLORES.size()])))
	var tam := radio * 1.25
	tx(str(n), c.x - radio, c.y - tam * 0.68, tam, UI.BLANCO, radio * 2.0, CEN, 900)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.FONDO)
	var x := ox + 14.0
	tx(corta(str(d["nombre"]), 22.0, 332.0, 900), x, 8.0, 22.0, UI.T_TINTA, -1.0, IZQ, 900)
	# pestañas: «Región» vuelve al mapa; la del sitio es esta
	var bs := botones()
	var rt := Rect2(x + 170.0, 44.0, 162.0, 26.0)
	UI.caja(self, px(rt), UI.T_TINTA, 13.0 * S, 0.0, 0.0, UI.T_TINTA)
	tx(corta(str(d["nombre"]), 11.0, 150.0), rt.position.x, rt.position.y + 5.5, 11.0, UI.TARJETA, rt.size.x, CEN, 800)
	# el plano
	var rm := rect_mapa()
	UI.caja(self, px(rm.grow(2.5)), UI.T_TINTA, 6.0 * S, 3.0 * S, 0.0, UI.T_TINTA)
	if tex != null:
		draw_texture_rect(tex, px(rm), false)
	_puestas = []
	for s in d["salidas"]:
		var fl := str(s["flecha"])
		pastilla(("%s %s" % [fl, str(s["nombre"])]) if fl in ["↑", "←"] else ("%s %s" % [str(s["nombre"]), fl]), en_plano(Vector2(float(s["x"]), float(s["y"]))), UI.MIEL, UI.T_TINTA)
	for e in d["etiquetas"]:
		pastilla(str(e["nombre"]), en_plano(Vector2(float(e["x"]), float(e["y"]))), UI.TARJETA, UI.T_TINTA)
	var vistos: Array = puntos_vistos()
	for i in vistos.size():
		numero(i + 1, en_plano(Vector2(float(vistos[i]["x"]), float(vistos[i]["y"]))), 6.0)
	if d.has("mision_en"):
		var c: Vector2 = en_plano(d["mision_en"])
		draw_circle(c * S, 6.5 * S, UI.T_TINTA)
		draw_circle(c * S, 5.0 * S, UI.MIEL)
		tx("!", c.x - 5.0, c.y - 6.5, 9.5, UI.T_TINTA, 10.0, CEN, 900)
	if d["aqui"] != null:
		var c: Vector2 = en_plano(d["aqui"])
		draw_circle(c * S, 4.2 * S, UI.T_TINTA)
		draw_circle(c * S, 2.8 * S, UI.BLANCO)
		pastilla("Estás aquí", c + Vector2(0, 13.0 if c.y < rm.get_center().y else -13.0), UI.TEJA, UI.BLANCO)
	# la lista numerada
	var y := rm.end.y + 10.0
	for i in vistos.size():
		var r := Rect2(x + (i % 2) * 170.0, y + floorf(i / 2.0) * 27.0, 162.0, 23.0)
		UI.caja(self, px(r), UI.TARJETA, 9.0 * S, 1.5 * S, 1.5 * S, UI.T_TINTA)
		numero(i + 1, Vector2(r.position.x + 13.0, r.get_center().y), 6.5)
		tx(corta(str(vistos[i]["nombre"]), 10.0, r.size.x - 30.0), r.position.x + 25.0, r.position.y + 4.5, 10.0, UI.T_TINTA, -1.0, IZQ, 800)
	y += ceilf(vistos.size() / 2.0) * 27.0
	var resto: int = (d["puntos"] as Array).size() - vistos.size()
	if resto > 0:
		tx("y %d sitios más con puerta" % resto, x + 2.0, y, 8.5, UI.T_GRIS, -1.0, IZQ, 700)
		y += 14.0
	if vistos.is_empty() and (d["puntos"] as Array).is_empty():
		tx("Aquí no hay casas ni cuevas en las que entrar.", x + 2.0, y, 9.5, UI.LETRA_SUAVE, -1.0, IZQ, 700)
		y += 16.0
	if str(d["mision"]) != "":
		var rmi := Rect2(x, y + 2.0, 332.0, 44.0)
		if rmi.end.y < H - 52.0:
			UI.caja(self, px(rmi), UI.TARJETA, 10.0 * S, 0.0, 1.6 * S, UI.T_TINTA)
			UI.parrafo_t(self, Vector2(x + 10.0, rmi.position.y + 6.0) * S, str(d["mision"]), 312.0 * S, maxi(8, roundi(9.5 * S)), UI.T_TINTA, 700, 2)
	# botones
	for i in bs.size():
		var b: Dictionary = bs[i]
		var r: Rect2 = b["r"]
		var marcado := con_teclas and i == cursor
		UI.caja(self, px(r), UI.MIEL if str(b["id"]) != "region" else UI.TARJETA, r.size.y * S / 2.0, (2.5 if str(b["id"]) != "region" else 0.0) * S, (2.8 if marcado else 1.8) * S, UI.T_TINTA)
		var tam := 11.0 if str(b["id"]) == "region" else 12.0
		tx(str(b["txt"]), r.position.x, r.get_center().y - tam * 0.68, tam, UI.T_TINTA, r.size.x, CEN, 900)
