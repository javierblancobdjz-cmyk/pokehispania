extends Control
## EL MENÚ DE PAUSA (D-POKEHISPANIA-MENU-NUEVO, 15-12-2026; maqueta en Drive, POKEHISPANIA/maqueta_menu_nuevo_2026-12-15.png).
## Tres pantallas sobre el mapa oscurecido:
##  · «menu»: cabecera con hojas, perras y hora; cuatro botones grandes (Equipo, Mochila, Mapa, Cuaderno); tres pequeños
##    (Misiones, Palabras de aquí, Guardar); dos más (Ajustes, Mi cuenta); «Volver al juego»; y al pie, la versión, el
##    nombre de la partida y «Creador» (solo si lo es).
##  · «ajustes»: interruptores de verdad (verde = sí), cada uno con su línea.
##  · «cuenta»: la partida y su copia en internet, Conexión, Novedades y Salir al título.
## No hace nada por su cuenta: dice qué se ha elegido y lo hace principal.gd (abrir_menu), que lo vuelve a abrir donde
## estaba. «opciones» lleva todo lo que se puede elegir en las tres pantallas, con los nombres de siempre («Equipo»,
## «Sonido: sí»…); «sel», lo marcado, y «cerrado» dice cuál ha sido (-1 = volver al juego).
## Con el dedo o con teclado: flechas, Z o Intro para entrar y X o Esc para volver atrás.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const CEN := HORIZONTAL_ALIGNMENT_CENTER
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const CREMA := Color("f3f0e4")
const CARA := Color("fdf9f0")
const ROJO := Color("de4f36")
const VERDE_SI := Color("55ad79")
const VERDE_SUAVE := Color("e3eeda")
const ROJO_SUAVE := Color("f6e1da")
const AMARILLO := Color("f5dd83")
const GRIS := Color("7d7768")

# Un solo tamaño de letra para cada cosa: ningún texto se encoge por ser largo.
const T_TITULO := 24.0
const T_GRANDE := 17.0
const T_SUB := 12.5
const T_CHICO := 13.5
const T_FILA := 15.5

var sobre_el_mapa := true    ## el mapa se sigue viendo detrás (lo mira principal.gd)
var P
var capa: CanvasLayer
var opciones: Array = []
var sel := 0
var pagina := "menu"         ## "menu", "ajustes" o "cuenta"
var info := {}               ## lo que se enseña: ver datos_de() en principal.gd
var paginas: Array = []      ## como los diálogos (aquí no hay textos que pasar)
var extra := {}
var cancelable := true       ## como los diálogos: siempre se puede cerrar
var con_teclas := false
var foco := ""               ## lo marcado con las flechas, por su clave
var S := 1.0
var W := 372.0
var H := 720.0
var hoja_r := Rect2()
var _baja = null
var _botones: Array = []
var _hecho := false

static func abrir(P_, ops: Array, info_: Dictionary, pagina_: String, foco_: String, teclas: bool) -> Control:
	var m: Control = (load("res://codigo/menu.gd") as GDScript).new()
	m.P = P_
	m.opciones = ops
	m.info = info_
	m.pagina = pagina_
	m.foco = foco_
	m.con_teclas = teclas
	m.capa = CanvasLayer.new()
	m.capa.layer = 19
	P_.add_child(m.capa)
	m.capa.add_child(m)
	P_.pila.append(m)
	P_.mundo.queue_redraw()
	return m

func quitar() -> void:
	P.pila.erase(self)
	P.mundo.queue_redraw()
	capa.queue_free()

## Para lo que espera una lista lista para elegir (las pruebas): este menú siempre lo está.
func _ultima() -> bool:
	return true

func _acabar(k: int) -> void:
	if _hecho:
		return
	_hecho = true
	cerrado.emit(k)

# ---------------------------------------------------------------- qué hay

func op_de(empieza: String) -> int:
	for k in opciones.size():
		if str(opciones[k]).begins_with(empieza):
			return k
	return -1

## El botón de una opción, si está en la lista. {} si no.
func _b(clave: String, op: String, mas: Dictionary = {}) -> Dictionary:
	var k := op_de(op)
	if k < 0:
		return {}
	var b := {"clave": clave, "op": k, "txt": clave}
	b.merge(mas, true)
	return b

func _si(b: Dictionary) -> bool:
	return not b.is_empty()

func _encendido(b: Dictionary) -> bool:
	return str(opciones[int(b["op"])]).ends_with(": sí")

func grandes() -> Array:
	var n := int(info.get("alimanas", 0))
	return [
		_b("Equipo", "Equipo", {"sub": "%d alimaña%s" % [n, "" if n == 1 else "s"], "icono": ["c4573a", "huella"]}),
		_b("Mochila", "Mochila", {"sub": "plantas y objetos", "icono": ["b98a35", "bolsa"]}),
		_b("Mapa", "Mapa", {"sub": "y volar", "icono": ["3f5f8f", "mapa"], "globo": _globo_misiones()}),
		_b("Cuaderno", "Cuaderno", {"sub": "alimañas vistas", "icono": ["7f9040", "libro"]}),
	].filter(_si)

func _globo_misiones() -> String:
	var n := int(info.get("misiones_nuevas", 0))
	return str(n) if n > 0 else ""

func pequenos() -> Array:
	return [
		_b("Misiones", "Misiones", {"icono": ["4a6f8c", "escudo"], "globo": _globo_misiones()}),
		_b("Palabras de aquí", "Palabras", {"icono": ["8a9a45", "bocadillo"]}),
		_b("Guardar", "Guardar", {"icono": ["6f7f8c", "disco"], "fondo": VERDE_SUAVE}),
	].filter(_si)

func dos() -> Array:
	return [
		{"clave": "Ajustes", "txt": "Ajustes", "va": "ajustes", "icono": ["8b8b84", "engranaje"]},
		{"clave": "Mi cuenta", "txt": "Mi cuenta", "va": "cuenta", "icono": ["4a6f8c", "persona"], "globo": "!" if aviso_cuenta() else ""},
	]

## Hay algo que mirar en «Mi cuenta»: se juega sin nombre y PIN, o hay novedades sin leer.
func aviso_cuenta() -> bool:
	return bool(info.get("sin_cuenta", false)) or bool(info.get("novedades_nuevas", false))

func ajustes_sonido() -> Array:
	return [
		_b("Música y sonido", "Sonido", {"inter": true, "icono": ["3f8f7f", "nota"], "sub": "la música y los ruidos del juego"}),
		_b("Silenciar charla", "Silenciar charla", {"inter": true, "icono": ["b98a35", "bocadillo"], "sub": "sin pitido al hablar la gente"}),
		_b("Vibración", "Vibración", {"inter": true, "icono": ["6d5aa0", "movil"], "sub": "tiembla al tocar los botones"}),
		_b("Aviso de misión", "Aviso de misión", {"inter": true, "icono": ["c4573a", "aviso"], "sub": "la señal que te dice a dónde ir"}),
	].filter(_si)

func ajustes_juego() -> Array:
	return [
		_b("Ahora toca", "Ahora toca", {"inter": true, "icono": ["4a6f8c", "escudo"], "sub": "tu misión, arriba del mapa"}),
		_b("Alimaña detrás", "Alimaña detrás", {"inter": true, "icono": ["c4573a", "huella"], "sub": "tu primera alimaña te sigue"}),
		_b("Colocar mandos", "Colocar mandos", {"icono": ["4a6f8c", "mando"], "sub": "mover la cruceta a tu gusto"}),
		_b("Velocidad del texto", "Velocidad del texto", {"icono": ["b98a35", "bocadillo"], "sub": "ahora: " + _vel_texto() + " · toca para cambiar"}),
	].filter(_si)

func _vel_texto() -> String:
	var k := op_de("Velocidad del texto")
	return str(opciones[k]).get_slice(": ", 1) if k >= 0 else ""

func filas_cuenta() -> Array:
	return [
		_b("Cuenta y copia", "Cuenta y copia", {"icono": ["4a6f8c", "persona"], "sub": "nombre, PIN y pasar la partida"}),
		_b("Conexión", "Conexión", {"icono": ["3f8f7f", "enlace"], "sub": "combatir o cambiar con amigos"}),
		_b("Novedades", "Novedades", {"icono": ["d9a63a", "estrella"], "sub": "qué ha cambiado en esta versión", "nuevo": bool(info.get("novedades_nuevas", false))}),
	].filter(_si)

func salir_al_titulo() -> Dictionary:
	return _b("Salir al título", "Salir al título", {"icono": ["b4583a", "salir"], "sub": "lo no guardado se pierde", "fondo": ROJO_SUAVE})

# ---------------------------------------------------------------- dónde va cada cosa

## ¿Pantalla más ancha que alta (ordenador o móvil tumbado)? Va en dos columnas, en un cuadro en el centro.
func ancha() -> bool:
	return size.x > size.y * 1.1

const M := 16.0      ## margen de la hoja
const HUECO := 11.0  ## aire entre botones
const A_FILA := 52.0

func _medir() -> void:
	size = get_viewport_rect().size
	position = Vector2.ZERO
	_colocar()

## Coloca los botones de la pantalla que toca. Las medidas, en puntos de la maqueta (372 de ancho en vertical).
func _colocar() -> void:
	var doble := ancha()
	var an := 690.0 if doble else 372.0
	# Primero se mide el alto que hace falta; después, la escala para que quepa entero.
	var alto := _repartir(Vector2.ZERO, an, doble)
	S = minf(size.x / (an + (30.0 if doble else 0.0)), size.y / (alto + (16.0 if doble else 8.0)))
	if doble:
		S = minf(S, 1.75)
	W = size.x / S
	H = size.y / S
	if doble:
		hoja_r = Rect2((W - an) / 2.0, (H - alto) / 2.0, an, alto)
		_repartir(hoja_r.position, an, true)
	else:
		# Pegada abajo, y como poco tan alta como el panel de los mandos, para taparlo.
		var y := minf(H - alto, H * 0.56)
		hoja_r = Rect2((W - an) / 2.0, y, an, H - y)
		_repartir(hoja_r.position, an, false)

var _cajas: Array = []    ## tarjetas que llevan filas dentro: [Rect2]
var _letreros: Array = [] ## títulos de apartado: [texto, x, y]
var _tarjeta := Rect2()   ## la tarjeta con el nombre de la partida (Mi cuenta)
var _pie_y := 0.0

func _repartir(o: Vector2, an: float, doble: bool) -> float:
	_botones = []
	_cajas = []
	_letreros = []
	_tarjeta = Rect2()
	var x := o.x + M
	var w := an - 2.0 * M
	var y := o.y + (16.0 if doble else 26.0)
	if pagina != "menu":
		_botones.append({"clave": "atras", "va": "menu", "r": Rect2(x, y, 44.0, 34.0), "clase": "atras"})
	y += 34.0 + 14.0
	var col := (w - 18.0) / 2.0 if doble else w
	var x2 := x + col + 18.0 if doble else x
	var y1 := y
	var y2 := y
	match pagina:
		"menu":
			y1 = _rejilla(grandes(), x, y1, col, 2, 112.0, "grande")
			if not doble:
				y2 = y1
			y2 = _rejilla(pequenos(), x2, y2, col, 3, 72.0, "chico")
			y2 = _rejilla(dos(), x2, y2, col, 2, 62.0, "chico")
		"ajustes":
			y1 = _apartado("SONIDO Y AVISO", ajustes_sonido(), x, y1, col)
			if not doble:
				y2 = y1
			y2 = _apartado("JUEGO", ajustes_juego(), x2, y2, col)
		"cuenta":
			_tarjeta = Rect2(x, y1, col, 58.0)
			y1 += 58.0 + HUECO + 4.0
			if doble:
				y1 = _caja_filas([salir_al_titulo()].filter(_si), x, y1, col, true)
				y2 = _caja_filas(filas_cuenta(), x2, y2, col)
			else:
				y1 = _caja_filas(filas_cuenta(), x, y1, col)
				y2 = _caja_filas([salir_al_titulo()].filter(_si), x, y1, col, true)
	if doble:
		y2 = maxf(y2, y1 - 50.0 - HUECO)  # «Volver al juego», a la altura de lo último de la izquierda
	_botones.append({"clave": "Volver al juego", "txt": "Volver al juego", "op": -1, "r": Rect2(x2, y2, col, 50.0), "clase": "volver"})
	y = maxf(y1, y2 + 50.0 + HUECO)
	if pagina == "menu":
		_pie_y = y
		var c := _b("Creador", "Creador")
		if not c.is_empty():
			c["r"] = Rect2(x + w - 92.0, y - 4.0, 92.0, 28.0)
			c["clase"] = "creador"
			_botones.append(c)
		y += 24.0
	return y + (6.0 if doble else 8.0) - o.y

func _rejilla(l: Array, x: float, y: float, w: float, cols: int, alto: float, clase: String) -> float:
	if l.is_empty():
		return y
	var n := mini(cols, l.size())
	var an := (w - HUECO * (n - 1)) / n
	for i in l.size():
		l[i]["r"] = Rect2(x + (i % n) * (an + HUECO), y + floorf(i / float(n)) * (alto + HUECO + 2.0), an, alto)
		l[i]["clase"] = clase
		_botones.append(l[i])
	return y + ceilf(l.size() / float(n)) * (alto + HUECO + 2.0)

func _apartado(titulo: String, l: Array, x: float, y: float, w: float) -> float:
	if l.is_empty():
		return y
	_letreros.append([titulo, x + 4.0, y])
	return _caja_filas(l, x, y + 21.0, w) + 3.0

func _caja_filas(l: Array, x: float, y: float, w: float, sola: bool = false) -> float:
	if l.is_empty():
		return y
	_cajas.append([Rect2(x, y, w, A_FILA * l.size()), l[0].get("fondo", CARA) if sola else CARA])
	for i in l.size():
		l[i]["r"] = Rect2(x, y + i * A_FILA, w, A_FILA)
		l[i]["clase"] = "fila"
		l[i]["raya"] = i > 0
		_botones.append(l[i])
	return y + A_FILA * l.size() + HUECO + 3.0

func botones() -> Array:
	return _botones

## El botón con esa clave en la pantalla que se ve ({} si no está).
func boton(clave: String) -> Dictionary:
	for b in _botones:
		if str(b["clave"]) == clave:
			return b
	return {}

# ---------------------------------------------------------------- vida, dedo y teclas

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_medir()
	if boton(foco).is_empty():
		foco = str(_botones[0]["clave"]) if pagina == "menu" else str(_botones[1]["clave"])
	sel = int(boton(foco).get("op", 0))

func _process(_dt: float) -> void:
	if size != get_viewport_rect().size:
		_medir()
	# Quien cambia «sel» desde fuera (las pruebas) marca esa opción, esté en la pantalla que esté.
	queue_redraw()

func ir_a(pag: String, marcar: String = "") -> void:
	var de := pagina
	pagina = pag
	_colocar()
	foco = marcar
	if foco == "":
		foco = {"ajustes": "Ajustes", "cuenta": "Mi cuenta"}.get(de, "") if pag == "menu" else str(_botones[1]["clave"])
	sel = maxi(0, int(boton(foco).get("op", 0)))
	queue_redraw()

func pulsa(b: Dictionary) -> void:
	if b.has("va"):
		ir_a(str(b["va"]))
		return
	foco = str(b["clave"])
	_acabar(int(b["op"]))

func _input(ev: InputEvent) -> void:
	var baja := false
	if not P.pila.is_empty() and P.pila.back() != self:
		return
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
	for b in _botones:
		var r := (b["r"] as Rect2).grow(3.0)
		if r.has_point(p) and r.has_point(de):
			Sonido.efecto("menu")
			pulsa(b)
			return
	if not hoja_r.has_point(p) and not hoja_r.has_point(de):
		_acabar(-1)  # tocar el mapa: volver al juego

func entrada(a: String) -> void:
	var b := boton(foco)
	if b.is_empty() or int(b.get("op", sel)) != sel and not b.has("va") and sel >= 0 and int(b.get("op", 0)) >= 0:
		b = {}
	match a:
		"izquierda", "derecha", "arriba", "abajo":
			con_teclas = true
			_mover({"izquierda": Vector2.LEFT, "derecha": Vector2.RIGHT, "arriba": Vector2.UP, "abajo": Vector2.DOWN}[a])
		"aceptar":
			con_teclas = true
			if b.is_empty():
				_acabar(sel)  # «sel» puesto desde fuera
			else:
				pulsa(b)
		"cancelar", "menu":
			con_teclas = true
			if pagina == "menu" or a == "menu":
				_acabar(-1)
			else:
				ir_a("menu")

## Pasa la marca al botón más cercano en esa dirección; si no hay, se queda.
func _mover(v: Vector2) -> void:
	var de := boton(foco)
	if de.is_empty():
		de = _botones[0]
	var r: Rect2 = de["r"]
	var c := r.get_center()
	var mejor := INF
	var cual := {}
	for b in _botones:
		if str(b["clave"]) == str(de["clave"]):
			continue
		var q: Rect2 = b["r"]
		var d := q.get_center() - c
		var avanza := d.dot(v)
		# Tiene que estar de verdad a ese lado (no solo con el centro un poco corrido).
		var fuera: bool = (q.position.x >= r.end.x - 2.0 if v.x > 0 else q.end.x <= r.position.x + 2.0) if v.x != 0 else (q.position.y >= r.end.y - 2.0 if v.y > 0 else q.end.y <= r.position.y + 2.0)
		if not fuera:
			continue
		var lado := 0.0
		if v.x != 0:
			lado = maxf(0.0, maxf(q.position.y - r.end.y, r.position.y - q.end.y)) + absf(d.y) * 0.2
		else:
			lado = maxf(0.0, maxf(q.position.x - r.end.x, r.position.x - q.end.x)) + absf(d.x) * 0.2
		var coste := avanza + lado * 3.0
		if coste < mejor:
			mejor = coste
			cual = b
	if not cual.is_empty():
		foco = str(cual["clave"])
		sel = maxi(0, int(cual.get("op", 0)))

# ---------------------------------------------------------------- pintar

func px(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)

func _t(tam: float) -> int:
	return maxi(8, roundi(tam * S))

func tx(s: String, x: float, cy: float, tam: float, col: Color = UI.T_TINTA, ancho: float = -1.0, alin: int = IZQ, peso: int = 800) -> void:
	UI.texto_t(self, Vector2(x * S, cy * S - _t(tam) * 0.68), s, _t(tam), col, ancho * S if ancho > 0.0 else -1.0, alin, peso)

func ancho_de(s: String, tam: float, peso: int = 800) -> float:
	return UI.ancho_t(s, _t(tam), peso) / S

func cj(r: Rect2, fondo: Color, radio: float, sombra: float = 3.5, grosor: float = 2.4) -> void:
	UI.caja(self, px(r), fondo, radio * S, sombra * S, grosor * S, UI.T_TINTA)

## El mismo círculo de siempre, en claro para los cuatro grandes.
func icono(c: Vector2, radio: float, i: Array) -> void:
	UI.icono(self, c * S, radio * S, Color(str(i[0])), str(i[1]))

func globito(c: Vector2, s: String) -> void:
	var w := maxf(22.0, ancho_de(s, 12.5, 900) + 14.0)
	var r := Rect2(c.x - w / 2.0, c.y - 10.0, w, 20.0)
	UI.caja(self, px(r), ROJO, 10.0 * S, 0.0, 2.0 * S, UI.T_TINTA)
	tx(s, r.position.x, c.y, 12.5, UI.BLANCO, w, CEN, 900)

func _draw() -> void:
	if size.x <= 0.0 or _botones.is_empty():
		return
	UI.velo(self, Rect2(Vector2.ZERO, size))
	UI.velo(self, Rect2(Vector2.ZERO, size))
	var g := 2.4
	if ancha():
		UI.caja(self, px(hoja_r), CREMA, 22.0 * S, 0.0, g * S, UI.T_TINTA)
	else:
		var sale := Rect2(hoja_r.position - Vector2(1.0, 0.0), hoja_r.size + Vector2(2.0, 40.0))
		UI.caja(self, px(sale), CREMA, 24.0 * S, 0.0, g * S, UI.T_TINTA)
		UI.fila(self, px(Rect2(hoja_r.get_center().x - 22.0, hoja_r.position.y + 10.0, 44.0, 5.0)), UI.ASA, 2.5 * S)
	_pinta_cabecera()
	for c in _cajas:
		cj(c[0], c[1], 13.0)
	for l in _letreros:
		tx(str(l[0]), float(l[1]), float(l[2]) + 8.0, T_SUB, GRIS, -1.0, IZQ, 900)
	if _tarjeta.size.x > 0.0:
		_pinta_tarjeta()
	for b in _botones:
		_pinta_boton(b)
	if pagina == "menu":
		tx(UI.recorta_t(str(info.get("pie", "")), _t(T_SUB), (hoja_r.size.x - 2.0 * M - (100.0 if not boton("Creador").is_empty() else 0.0)) * S, 700), hoja_r.position.x + M + 2.0, _pie_y + 10.0, T_SUB, GRIS, -1.0, IZQ, 700)

func _pinta_cabecera() -> void:
	var cy := hoja_r.position.y + (16.0 if ancha() else 26.0) + 17.0
	var x := hoja_r.position.x + M
	if pagina != "menu":
		tx("Ajustes" if pagina == "ajustes" else "Mi cuenta", x + 56.0, cy, 21.0, UI.T_TINTA, -1.0, IZQ, 900)
		return
	tx("Menú", x, cy, T_TITULO, UI.T_TINTA, -1.0, IZQ, 900)
	# Las chapitas, de derecha a izquierda: la hora, las perras y las hojas (la reputación ambiental).
	var der := hoja_r.end.x - M
	for c in [["reloj", str(info.get("hora", ""))], ["perra", str(info.get("perras", 0))], ["hoja", str(info.get("hojas", 0))]]:
		var w := ancho_de(str(c[1]), T_CHICO, 900) + 37.0
		var r := Rect2(der - w, cy - 13.0, w, 26.0)
		UI.caja(self, px(r), UI.BLANCO, 13.0 * S, 0.0, 2.0 * S, UI.T_TINTA)
		_dibujo(str(c[0]), Vector2(r.position.x + 16.0, cy))
		tx(str(c[1]), r.position.x + 27.0, cy, T_CHICO, UI.T_TINTA, -1.0, IZQ, 900)
		der -= w + 6.0

func _dibujo(cual: String, c: Vector2) -> void:
	var p := c * S
	match cual:
		"hoja":
			var Rep = load("res://codigo/reputacion.gd")
			Rep.hoja(self, p, 15.0 * S, Rep.color())
		"perra":
			draw_circle(p, 7.0 * S, Color("8a6118"), true, -1.0, true)
			draw_circle(p, 5.6 * S, Color("e9b949"), true, -1.0, true)
			draw_arc(p, 3.2 * S, 0, TAU, 16, Color("a97a22"), 1.2 * S, true)
		"reloj":
			draw_circle(p, 7.0 * S, UI.T_TINTA, true, -1.0, true)
			draw_circle(p, 5.4 * S, UI.BLANCO, true, -1.0, true)
			draw_line(p, p + Vector2(0, -3.8) * S, UI.T_TINTA, 1.5 * S, true)
			draw_line(p, p + Vector2(2.8, 1.2) * S, UI.T_TINTA, 1.5 * S, true)

func _pinta_tarjeta() -> void:
	var mal: bool = info.get("sin_cuenta", false)
	cj(_tarjeta, ROJO_SUAVE if mal else Color("fdf1d6"), 13.0)
	var cy := _tarjeta.get_center().y
	icono(Vector2(_tarjeta.position.x + 27.0, cy), 14.0, ["de4f36", "aviso"] if mal else ["4a6f8c", "persona"])
	var x := _tarjeta.position.x + 50.0
	var libre := (_tarjeta.end.x - x - 10.0) * S
	tx(UI.recorta_t(str(info.get("nombre", "")), _t(T_FILA), libre, 900), x, cy - 9.5, T_FILA, UI.T_TINTA, -1.0, IZQ, 900)
	tx(UI.recorta_t(str(info.get("copia", "")), _t(T_SUB), libre, 700), x, cy + 10.5, T_SUB, Color("b03a22") if mal else GRIS, -1.0, IZQ, 700)

func _pinta_boton(b: Dictionary) -> void:
	var r: Rect2 = b["r"]
	var bajo: bool = _baja != null and r.has_point(_baja)
	var marcado: bool = con_teclas and str(b["clave"]) == foco
	var fondo: Color = b.get("fondo", CARA)
	if marcado or bajo:
		fondo = UI.ELEGIDA
	var g := 4.0 if marcado else 2.4
	match str(b["clase"]):
		"grande":
			cj(r, fondo, 13.0, 4.0, g)
			icono(Vector2(r.get_center().x, r.position.y + 36.0), 22.0, b["icono"])
			tx(str(b["txt"]), r.position.x, r.position.y + 73.0, T_GRANDE, UI.T_TINTA, r.size.x, CEN, 900)
			tx(str(b["sub"]), r.position.x, r.position.y + 93.0, T_SUB, GRIS, r.size.x, CEN, 700)
		"chico":
			cj(r, fondo, 12.0, 3.5, g)
			icono(Vector2(r.get_center().x, r.position.y + 21.0), 12.5, b["icono"])
			var lineas := [str(b["txt"])]
			if ancho_de(str(b["txt"]), T_CHICO, 900) > r.size.x - 8.0:
				var corte := str(b["txt"]).rfind(" ")
				lineas = [str(b["txt"]).substr(0, corte), str(b["txt"]).substr(corte + 1)]
			var cy := r.position.y + (45.0 if lineas.size() > 1 else lerpf(34.0, r.size.y, 0.42))
			for l in lineas:
				tx(str(l), r.position.x, cy, T_CHICO, UI.T_TINTA, r.size.x, CEN, 900)
				cy += 15.5
		"volver":
			cj(r, AMARILLO if not (marcado or bajo) else Color("ffeeb0"), 13.0, 4.5, g)
			var w := ancho_de(str(b["txt"]), T_GRANDE, 900)
			_flecha(Vector2(r.get_center().x - w / 2.0 - 13.0, r.get_center().y), 7.0)
			tx(str(b["txt"]), r.position.x + 9.0, r.get_center().y, T_GRANDE, UI.T_TINTA, r.size.x, CEN, 900)
		"atras":
			cj(r, fondo if marcado or bajo else UI.BLANCO, 12.0, 0.0, g)
			_flecha(r.get_center(), 7.0)
		"creador":
			if marcado or bajo:
				UI.fila(self, px(r), UI.ELEGIDA, 10.0 * S)
			icono(Vector2(r.position.x + 13.0, r.get_center().y), 9.0, ["b4583a", "lapiz"])
			tx("Creador", r.position.x + 27.0, r.get_center().y, T_CHICO, Color("b03a22"), -1.0, IZQ, 900)
		"fila":
			_pinta_fila(b, r, marcado or bajo)
	if str(b.get("globo", "")) != "":
		globito(Vector2(r.end.x - 7.0, r.position.y + 3.0), str(b["globo"]))

func _pinta_fila(b: Dictionary, r: Rect2, marcado: bool) -> void:
	if marcado:
		UI.fila(self, px(r.grow_individual(-3.5, -3.5, -3.5, -3.5)), Color("ffe9a0"), 9.0 * S)
	elif bool(b.get("raya", false)):
		draw_rect(px(Rect2(r.position.x + 2.0, r.position.y - 0.8, r.size.x - 4.0, 1.6)), Color("ddd5c4"))
	var cy := r.get_center().y
	icono(Vector2(r.position.x + 27.0, cy), 13.0, b["icono"])
	var x := r.position.x + 50.0
	tx(str(b["txt"]), x, cy - 8.5, T_FILA, UI.T_TINTA, -1.0, IZQ, 900)
	tx(str(b.get("sub", "")), x, cy + 11.0, T_SUB, GRIS, -1.0, IZQ, 700)
	if bool(b.get("nuevo", false)):
		var xn := x + ancho_de(str(b["txt"]), T_FILA, 900) + 7.0
		var wn := ancho_de("nuevo", T_SUB, 900) + 14.0
		UI.fila(self, px(Rect2(xn, cy - 17.5, wn, 17.0)), ROJO, 8.5 * S)
		tx("nuevo", xn, cy - 9.0, T_SUB, UI.BLANCO, wn, CEN, 900)
	if bool(b.get("inter", false)):
		_interruptor(Rect2(r.end.x - 58.0, cy - 12.5, 45.0, 25.0), _encendido(b))
	else:
		var q := Vector2(r.end.x - 19.0, cy) * S
		draw_polyline(PackedVector2Array([q + Vector2(-3.0, -5.5) * S, q + Vector2(3.0, 0) * S, q + Vector2(-3.0, 5.5) * S]), GRIS, 2.4 * S, true)

func _interruptor(r: Rect2, si: bool) -> void:
	UI.caja(self, px(r), VERDE_SI if si else Color("d6cfbf"), r.size.y / 2.0 * S, 0.0, 2.0 * S, UI.T_TINTA)
	var c := Vector2(r.end.x - r.size.y / 2.0 if si else r.position.x + r.size.y / 2.0, r.get_center().y) * S
	draw_circle(c, 11.0 * S, UI.T_TINTA, true, -1.0, true)
	draw_circle(c, 9.2 * S, UI.BLANCO, true, -1.0, true)

func _flecha(c: Vector2, q: float) -> void:
	var p := c * S
	draw_line(p + Vector2(q, 0) * S, p + Vector2(-q * 0.6, 0) * S, UI.T_TINTA, 2.6 * S, true)
	draw_polyline(PackedVector2Array([p + Vector2(-q * 0.1, -q * 0.75) * S, p + Vector2(-q, 0) * S, p + Vector2(-q * 0.1, q * 0.75) * S]), UI.T_TINTA, 2.6 * S, true)
