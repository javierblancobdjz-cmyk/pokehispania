extends Control
## TECLADO DEL JUEGO (D-POKEHISPANIA-TECLADO-CHARLA, 15-12-2026), con el tema de siempre, para escribir en el móvil sin
## la ventana del navegador. Maqueta: Drive POKEHISPANIA/maqueta_teclado_charla_2026-12-15.png.
## Pieza suelta: no sabe de la charla. Quien la usa la coloca (position y size), le pone «frases» y «rotulo_enviar»
## y escucha sus señales. Hoy solo la usa codigo/charla.gd.
##  · ⇧ una vez, una mayúscula; dos toques seguidos, la deja fija. Mantener ⌫ borra seguido.
##  · Dejando pulsada una vocal salen sus tildes; se desliza el dedo hasta la buena y se suelta.
##  · La fila de arriba son frases rápidas: se arrastra de lado y al tocarlas se escriben (se pueden cambiar después).
## Cada dedo se sigue por su índice, para poder teclear con los dos pulgares.

signal escribe(s: String)      ## añadir esto donde está el cursor
signal cambia(s: String)       ## cambiar la última letra por esta (la vocal, por su tilde)
signal borra
signal envia

const UI = preload("res://codigo/ui.gd")
const Emojis = preload("res://codigo/emojis.gd")

const TILDES := {"a": "áàä", "e": "éèë", "i": "íïì", "o": "óòö", "u": "úüù"}
const PAGINAS := {
	"abc": ["q w e r t y u i o p", "a s d f g h j k l ñ", "MAY z x c v b n m BORRAR", "NUM EMO ESPACIO . ENVIAR"],
	"123": ["1 2 3 4 5 6 7 8 9 0", "¿ ? ¡ ! , ; : ( )", "MAS - ' \" / @ % BORRAR", "ABC EMO ESPACIO . ENVIAR"],
	"mas": ["# + = * _ & € º ª", "« » [ ] < > · …", "NUM - ' \" / @ % BORRAR", "ABC EMO ESPACIO . ENVIAR"],
	"emo": ["🦊 🐗 🦅 🐢 🐟 🍒 🌳 🏰", "😀 😂 😮 😢 😡 👍 👎 ❤", "📍 , ! ? BORRAR", "ABC NUM ESPACIO . ENVIAR"],
}
const ANCHOS := {"MAY": 1.55, "BORRAR": 1.55, "NUM": 1.55, "ABC": 1.55, "MAS": 1.55, "EMO": 1.0, "ESPACIO": 4.7, "ENVIAR": 1.6}
const ROTULOS := {"NUM": "123", "ABC": "abc", "MAS": "#+=", "ESPACIO": "espacio"}
const FONDO := Color("e4e4dd")
const T_TILDES := 0.38         ## segundos con la vocal apretada para que salgan las tildes
const T_BORRAR := 0.42         ## segundos con ⌫ apretado para empezar a borrar seguido
const CADA_BORRAR := 0.07
const DOBLE := 0.4             ## segundos entre los dos toques que dejan fija la mayúscula
const RATON := 100

var P                          ## quien lleva el panel táctil (para el clic y la vibración)
var frases: Array = []         ## [{"rotulo", "texto"}]
var rotulo_enviar := "Enviar"
var apagado := false           ## enviando: «Enviar» en gris
var pagina := "abc"
var mayus := 0                 ## 0 no · 1 la siguiente · 2 fija
var burbuja := {}              ## tildes abiertas: {"letras", "sel", "r" (cada letra), "dedo"}

var _dedos := {}               ## índice -> {"id", "t", "x0", "corre0", "arrastra", "veces"}
var _corre := 0.0              ## cuánto se ha corrido la fila de frases
var _ultima_may := -10.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	Emojis.instalar()
	visibility_changed.connect(func():
		_dedos.clear()
		burbuja = {})

# ---------------------------------------------------------------- reparto

func _k() -> float:
	return size.x / 540.0

## Todas las teclas: [{"id", "r"}]. Las frases llevan id «frase:n».
func teclas() -> Array:
	var k := _k()
	var mg := roundf(10 * k)
	var hueco := roundf(7 * k)
	var alto_f := minf(roundf(36 * k), roundf(size.y * 0.13))
	var entre := minf(roundf(10 * k), size.y * 0.025)
	var alto := minf(roundf(70 * k), floorf((size.y - alto_f - entre * 6.0) / 4.0))
	var sobra := maxf(0.0, size.y - alto_f - 4.0 * alto - entre * 6.0)
	var y := entre + sobra * 0.35
	var res: Array = []
	var x := mg - _corre
	var tam_f := _tam_frase(alto_f)
	for i in frases.size():
		var w := roundf(_ancho_frase(i, tam_f) + 26 * k)
		res.append({"id": "frase:%d" % i, "r": Rect2(x, y, w, alto_f)})
		x += w + hueco
	y += alto_f + entre
	var una := (size.x - 2 * mg - 9 * hueco) / 10.0
	for linea in PAGINAS[pagina]:
		var ids: PackedStringArray = str(linea).split(" ")
		var total := hueco * (ids.size() - 1)
		for id in ids:
			total += una * float(ANCHOS.get(id, 1.0))
		x = (size.x - total) / 2.0
		for id in ids:
			var w2: float = una * float(ANCHOS.get(id, 1.0))
			res.append({"id": id, "r": Rect2(x, y, w2, alto)})
			x += w2 + hueco
		y += alto + entre
	return res

func _tam_frase(alto: float) -> int:
	return int(minf(15.5 * _k(), alto * 0.46))

func _ancho_frase(i: int, tam: int) -> float:
	var s := str(frases[i]["rotulo"])
	return UI.ancho_t(s.trim_prefix("📍 "), tam) + (tam * 1.6 if s.begins_with("📍") else 0.0)

func _corre_max() -> float:
	var fin := 0.0
	for t in teclas():
		if str(t["id"]).begins_with("frase:"):
			fin = (t["r"] as Rect2).end.x + _corre
	return maxf(0.0, fin + 10 * _k() - size.x)

## Qué tecla hay en ese punto. Los huecos entre teclas son de la más cercana.
func tecla_en(p: Vector2) -> String:
	if not Rect2(Vector2.ZERO, size).has_point(p):
		return ""
	var mejor := ""
	var d_mejor := 16.0 * _k()
	for t in teclas():
		var r: Rect2 = t["r"]
		var d := p.distance_to(p.clamp(r.position, r.end))
		if d < d_mejor:
			d_mejor = d
			mejor = str(t["id"])
	return mejor

func rect_de(id: String) -> Rect2:
	for t in teclas():
		if str(t["id"]) == id:
			return t["r"]
	return Rect2()

# ---------------------------------------------------------------- dedos

## Está después que el juego y el panel en el árbol: lo que toca aquí no les llega.
func _input(ev: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var dedo := -1
	var fase := ""
	if ev is InputEventScreenTouch:
		dedo = ev.index
		fase = "baja" if ev.pressed and not ev.canceled else "sube"
	elif ev is InputEventScreenDrag:
		dedo = ev.index
		fase = "mueve"
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		dedo = RATON
		fase = "baja" if ev.pressed else "sube"
	elif ev is InputEventMouseMotion:
		dedo = RATON
		fase = "mueve"
	else:
		return
	var p: Vector2 = make_input_local(ev).position
	var dentro := Rect2(Vector2.ZERO, size).has_point(p)
	if ev is InputEventMouse and ev.device == InputEvent.DEVICE_ID_EMULATION:
		if dentro:
			get_viewport().set_input_as_handled()  # el ratón que imita al dedo: ese toque ya ha llegado como dedo
		return
	if not dentro and not _dedos.has(dedo):
		return
	get_viewport().set_input_as_handled()
	match fase:
		"baja": baja(dedo, p)
		"mueve": mueve(dedo, p)
		"sube": sube(dedo, p)

func baja(dedo: int, p: Vector2) -> void:
	var id := tecla_en(p)
	if id == "":
		return
	if not burbuja.is_empty():
		_cerrar_burbuja()
	_dedos[dedo] = {"id": id, "t": 0.0, "x0": p.x, "corre0": _corre, "arrastra": false, "veces": 0}
	if P != null and P.get("panel") != null:
		P.panel.pulsacion()
	if id == "BORRAR":
		borra.emit()
	elif id == "MAY":
		var ahora := Time.get_ticks_msec() / 1000.0
		if mayus == 2:
			mayus = 0
		elif ahora - _ultima_may < DOBLE:
			mayus = 2
		else:
			mayus = 0 if mayus == 1 else 1
		_ultima_may = ahora
	elif id == "ESPACIO":
		escribe.emit(" ")
	elif not ANCHOS.has(id) and not id.begins_with("frase:"):
		var s := letra(id)
		_dedos[dedo]["letra"] = s
		escribe.emit(s)
		if mayus == 1:
			mayus = 0
	queue_redraw()

func mueve(dedo: int, p: Vector2) -> void:
	if not _dedos.has(dedo):
		return
	var d: Dictionary = _dedos[dedo]
	if str(d["id"]).begins_with("frase:"):
		if absf(p.x - float(d["x0"])) > 10.0 * _k():
			d["arrastra"] = true
		if d["arrastra"]:
			_corre = clampf(float(d["corre0"]) - (p.x - float(d["x0"])), 0.0, _corre_max())
			queue_redraw()
	elif not burbuja.is_empty() and int(burbuja["dedo"]) == dedo and absf(p.x - float(d["x0"])) > 5.0 * _k():
		var mejor := 0
		for i in (burbuja["r"] as Array).size():
			if absf(p.x - (burbuja["r"][i] as Rect2).get_center().x) < absf(p.x - (burbuja["r"][mejor] as Rect2).get_center().x):
				mejor = i
		burbuja["sel"] = mejor
		queue_redraw()

func sube(dedo: int, p: Vector2) -> void:
	if not _dedos.has(dedo):
		return
	var d: Dictionary = _dedos[dedo]
	_dedos.erase(dedo)
	queue_redraw()
	var id := str(d["id"])
	if not burbuja.is_empty() and int(burbuja["dedo"]) == dedo:
		_cerrar_burbuja()
		return
	if tecla_en(p) != id or d["arrastra"]:
		return
	if id.begins_with("frase:"):
		escribe.emit(str(frases[int(id.substr(6))]["texto"]))
		return
	match id:
		"ENVIAR":
			if not apagado:
				envia.emit()
		"NUM": pagina = "123"
		"ABC": pagina = "abc"
		"MAS": pagina = "mas"
		"EMO": pagina = "emo"

func letra(id: String) -> String:
	return id.to_upper() if mayus > 0 and pagina == "abc" else id

func _process(dt: float) -> void:
	if not visible:
		return
	for dedo in _dedos:
		var d: Dictionary = _dedos[dedo]
		d["t"] = float(d["t"]) + dt
		if str(d["id"]) == "BORRAR":
			while float(d["t"]) >= T_BORRAR + int(d["veces"]) * CADA_BORRAR:
				d["veces"] = int(d["veces"]) + 1
				borra.emit()
		elif burbuja.is_empty() and pagina == "abc" and TILDES.has(d["id"]) and d.has("letra") and not d.has("vista") and float(d["t"]) >= T_TILDES:
			d["vista"] = true
			_abrir_burbuja(dedo, d)

func _abrir_burbuja(dedo: int, d: Dictionary) -> void:
	var k := _k()
	var r := rect_de(str(d["id"]))
	var letras := str(TILDES[d["id"]])
	if str(d["letra"]) != str(d["id"]):
		letras = letras.to_upper()
	var w := maxf(r.size.x, 46 * k)
	var x := clampf(r.get_center().x - w * 0.5, 8 * k, size.x - 8 * k - w * letras.length())
	var rs: Array = []
	for i in letras.length():
		rs.append(Rect2(x + i * w, maxf(6 * k, r.position.y - r.size.y * 0.95), w, r.size.y * 0.85))
	burbuja = {"letras": letras, "sel": 0, "r": rs, "dedo": dedo}
	if P != null and P.get("panel") != null:
		P.panel.vibrar()
	queue_redraw()

## Al soltar se queda la tilde señalada en lugar de la vocal que ya se había escrito.
func _cerrar_burbuja() -> void:
	var s: String = str(burbuja["letras"])[int(burbuja["sel"])]
	burbuja = {}
	cambia.emit(s)
	queue_redraw()

# ---------------------------------------------------------------- pintado

func _draw() -> void:
	var k := _k()
	draw_rect(Rect2(Vector2.ZERO, size), FONDO)
	draw_rect(Rect2(0, 0, size.x, roundf(UI.BORDE * k)), UI.T_TINTA)
	var hundidas := {}
	for dedo in _dedos:
		hundidas[str(_dedos[dedo]["id"])] = true
	for t in teclas():
		_tecla(str(t["id"]), t["r"], hundidas.has(str(t["id"])), k)
	if not burbuja.is_empty():
		var rs: Array = burbuja["r"]
		var todo := (rs[0] as Rect2).merge(rs[-1])
		UI.caja(self, todo, UI.TARJETA, 12 * k, 4 * k, 3 * k)
		for i in rs.size():
			var r: Rect2 = rs[i]
			if i == int(burbuja["sel"]):
				UI.caja(self, r.grow(-6 * k), UI.MIEL, 8 * k, 0.0, 0.0)
			_rotulo(str(burbuja["letras"])[i], r, int(minf(24 * k, r.size.y * 0.5)), UI.T_TINTA)

func _tecla(id: String, r: Rect2, hundida: bool, k: float) -> void:
	if r.end.x < 0.0 or r.position.x > size.x:
		return
	var sombra := roundf(4 * k)
	var cara := Rect2(r.position, r.size - Vector2(0, sombra))
	var fondo := UI.TARJETA
	if id == "ENVIAR":
		fondo = Color("d9d9d2") if apagado else UI.MIEL
	elif id == "MAY" and mayus > 0:
		fondo = UI.MIEL
	if hundida:
		cara.position.y += sombra
		fondo = UI.MIEL if id != "ENVIAR" else UI.MIEL.darkened(0.12)
	UI.caja(self, cara, fondo, cara.size.y / 2.0 if id.begins_with("frase:") else 11 * k, 0.0 if hundida else sombra, 3 * k)
	var c := cara.get_center()
	if id.begins_with("frase:"):
		var s := str(frases[int(id.substr(6))]["rotulo"])
		var tam := _tam_frase(r.size.y)
		if s.begins_with("📍"):
			Emojis.pintar(self, Vector2(cara.position.x + 13 * k + tam * 0.6, c.y), "📍", tam * 1.2)
			_rotulo(s.trim_prefix("📍 "), Rect2(cara.position + Vector2(tam * 1.6, 0), cara.size - Vector2(tam * 1.6, 0)), tam, UI.T_TINTA)
		else:
			_rotulo(s, cara, tam, UI.T_TINTA)
		return
	var q := minf(cara.size.y * 0.2, 11 * k)
	match id:
		"MAY":
			var f := PackedVector2Array([Vector2(0, -1), Vector2(1, 0.05), Vector2(0.45, 0.05), Vector2(0.45, 0.8), Vector2(-0.45, 0.8), Vector2(-0.45, 0.05), Vector2(-1, 0.05), Vector2(0, -1)])
			for i in f.size():
				f[i] = c + f[i] * q
			if mayus > 0:
				draw_colored_polygon(f.slice(0, 7), UI.T_TINTA)
			draw_polyline(f, UI.T_TINTA, 2.2 * k, true)
			if mayus == 2:
				draw_line(c + Vector2(-0.8, 1.25) * q, c + Vector2(0.8, 1.25) * q, UI.T_TINTA, 2.6 * k)
		"BORRAR":
			var b := PackedVector2Array([Vector2(-1.4, 0), Vector2(-0.6, -0.85), Vector2(1.3, -0.85), Vector2(1.3, 0.85), Vector2(-0.6, 0.85), Vector2(-1.4, 0)])
			for i in b.size():
				b[i] = c + b[i] * q
			draw_polyline(b, UI.T_TINTA, 2.2 * k, true)
			draw_line(c + Vector2(0, -0.35) * q, c + Vector2(0.7, 0.35) * q, UI.T_TINTA, 2.2 * k, true)
			draw_line(c + Vector2(0.7, -0.35) * q, c + Vector2(0, 0.35) * q, UI.T_TINTA, 2.2 * k, true)
		"EMO":
			Emojis.pintar(self, c, "😀", minf(cara.size.y * 0.62, cara.size.x * 0.62))
		"ENVIAR": _rotulo(rotulo_enviar, cara, int(minf(18 * k, cara.size.y * 0.36)), UI.T_GRIS if apagado else UI.T_TINTA)
		"ESPACIO": _rotulo(ROTULOS[id], cara, int(minf(15 * k, cara.size.y * 0.32)), UI.T_GRIS)
		"NUM", "ABC", "MAS": _rotulo(ROTULOS[id], cara, int(minf(18 * k, cara.size.y * 0.36)), UI.T_TINTA)
		_:
			if Emojis.LISTA.has(id):
				Emojis.pintar(self, c, id, minf(cara.size.y * 0.66, cara.size.x * 0.75))
			else:
				_rotulo(letra(id), cara, int(minf(24 * k, cara.size.y * 0.5)), UI.T_TINTA)

## Un rótulo centrado en su tecla, más pequeño si no cabe.
func _rotulo(s: String, r: Rect2, tam: int, color: Color) -> void:
	tam = UI.cabe_t(s, tam, r.size.x - 6 * _k(), 10)
	var f := UI.letra(800)
	var y := r.position.y + (r.size.y - f.get_height(tam)) / 2.0 + f.get_ascent(tam)
	draw_string(f, Vector2(r.position.x, y), s, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, tam, color)
