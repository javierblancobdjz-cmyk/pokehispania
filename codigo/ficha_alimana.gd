extends Control
## FICHA DE UNA ALIMAÑA Y DETALLE DE SUS ATAQUES (15-12-2026, D-POKEHISPANIA-MENU-ATAQUES; maqueta en Drive,
## POKEHISPANIA/progresion_alimanas_2026-12-13/menu_ataques). Se abre desde el Equipo (tocar o aceptar una alimaña)
## y, solo el detalle, desde la ficha del arca.
##  · Ficha: nombre, especie y tipo, dibujo, nivel y vida; «Sus ataques» en cuatro tarjetas del color de su tipo
##    (nombre, «Tipo · fuerza N» o «sin daño», y la marca del efecto); «Próximo ataque: X, al nivel N»; lo que se
##    puede hacer con ella (lo que antes era un menú: ponerla la primera, ungüento, volar) y «Volver».
##  · Detalle de un ataque: cabecera del color del tipo, «La sabe: …», Fuerza, Puntería, Además, «Qué es» y la nota
##    de cuánto dura lo que sube o baja.
## Nada de esto cambia ataques, números ni efectos: solo los enseña (datos/ataques.csv y ataques_descripciones.csv).
## Va en su propia capa, a pantalla completa y con el dedo; con teclado: flechas, aceptar y cancelar.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const IZQ := HORIZONTAL_ALIGNMENT_LEFT
const CEN := HORIZONTAL_ALIGNMENT_CENTER
const DER := HORIZONTAL_ALIGNMENT_RIGHT
const MARCAS := {"baja_ataque": "▼ ataque", "baja_defensa": "▼ defensa", "baja_precision": "▼ puntería", "sube_ataque": "▲ ataque",
	"sube_defensa": "▲ defensa", "primero": "» primero", "cura_mitad": "+ cura", "aturde": "✶ aturde"}

var P
var capa: CanvasLayer
var ind: Dictionary = {}
var acciones: Array = []     ## [{id, txt}]: botones de más encima de «Volver»; al pulsarlos se cierra con ese id
var ataque := ""             ## el ataque cuyo detalle se ve ("" = la ficha)
var solo_ataque := false     ## se abrió directamente en el detalle: «Volver» cierra del todo
var cursor := 0
var con_teclas := false
var S := 1.0
var W := 360.0
var H := 520.0
var ox := 0.0
var _baja = null

# ---------------------------------------------------------------- abrir y cerrar

## opciones: acciones ([{id, txt}]), ataque (abre ya su detalle), capa (número de capa; 21 por defecto).
static func abrir(P_, ind_: Dictionary, opciones: Dictionary = {}) -> Control:
	var f: Control = (load("res://codigo/ficha_alimana.gd") as GDScript).new()
	f.P = P_
	f.ind = ind_
	f.acciones = opciones.get("acciones", [])
	f.ataque = str(opciones.get("ataque", ""))
	f.solo_ataque = f.ataque != ""
	f.capa = CanvasLayer.new()
	f.capa.layer = int(opciones.get("capa", 21))  # por encima del mapa, de las pantallas, del panel táctil y del arca
	P_.add_child(f.capa)
	f.capa.add_child(f)
	P_.pila.append(f)
	P_.mundo.queue_redraw()
	return f

## Abre la ficha y espera: devuelve "volver" o el id de la acción pulsada.
static func usar(P_, ind_: Dictionary, opciones: Dictionary = {}) -> String:
	var f: Control = abrir(P_, ind_, opciones)
	var r = await f.cerrado
	return str(r)

func salir(valor: String = "volver") -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	P.pila.erase(self)
	P.mundo.queue_redraw()
	cerrado.emit(valor)
	capa.queue_free()

# ---------------------------------------------------------------- lo que se enseña (sin pintar)

## Los ataques que sabe (hasta cuatro, los que existan en datos).
func sabe() -> Array:
	var l: Array = []
	for id in ind.get("ataques", []):
		if Datos.ataques.has(id) and l.size() < 4:
			l.append(str(id))
	return l

## «Planta · fuerza 40» o «Neutro · sin daño».
static func linea_ataque(id: String) -> String:
	var a: Dictionary = Datos.ataques.get(id, {})
	var pot := int(a.get("potencia", 0))
	return "%s · %s" % [Datos.nombre_tipo(str(a.get("tipo", "neutro"))), ("fuerza %d" % pot) if pot > 0 else "sin daño"]

static func marca(id: String) -> String:
	return str(MARCAS.get(Alimana.efecto_de(id), ""))

## El siguiente ataque que aprenderá: {id, nivel}, o {} si ya no aprende más.
static func proximo(ind_: Dictionary) -> Dictionary:
	var mejor := {}
	for a in Datos.alimanas[ind_["especie"]].get("aprende", []):
		var n := int(a["nivel"])
		if n > int(ind_["nivel"]) and not (ind_.get("ataques", []) as Array).has(a["id"]) and (mejor.is_empty() or n < int(mejor["nivel"])):
			mejor = {"id": str(a["id"]), "nivel": n}
	return mejor

## Nivel al que su especie aprende un ataque (0 si no está en su lista).
static func desde_nivel(ind_: Dictionary, id: String) -> int:
	for a in Datos.alimanas[ind_["especie"]].get("aprende", []):
		if str(a["id"]) == id:
			return int(a["nivel"])
	return 0

## La nota del detalle cuando el efecto sube o baja algo ("" si no).
static func nota(id: String) -> String:
	var e := Alimana.efecto_de(id)
	var veces := {1: "una vez", 2: "dos veces", 3: "tres veces", 4: "cuatro veces"}
	var tope := str(veces.get(Alimana.tope_etapas(), "%d veces" % Alimana.tope_etapas()))
	if e.begins_with("baja_"):
		return "Lo que se baja dura hasta el final del combate, con tope: %s como mucho." % tope
	if e.begins_with("sube_"):
		return "Lo que se sube dura hasta el final del combate, con tope: %s como mucho." % tope
	return ""

static func mayus(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1) if s != "" else ""

## Lo que se puede elegir: en la ficha, los ataques, las acciones y «Volver»; en el detalle, solo «Volver».
func botones() -> Array:
	var l: Array = []
	var x := ox + 14.0
	var an := 360.0 - 28.0
	if ataque != "":
		l.append({"id": "volver", "txt": "←  Volver", "r": Rect2(x, H - 50.0, an, 36.0), "clase": "volver"})
		return l
	var s := sabe()
	var an_a := (an - 8.0) / 2.0
	for i in s.size():
		l.append({"id": "ataque:" + str(s[i]), "ataque": str(s[i]), "r": Rect2(x + (i % 2) * (an_a + 8.0), 196.0 + floorf(i / 2.0) * 66.0, an_a, 58.0), "clase": "ataque"})
	var n := acciones.size()
	if n > 0:
		var an_b := (an - 6.0 * (n - 1)) / n
		for i in n:
			l.append({"id": str(acciones[i]["id"]), "txt": str(acciones[i]["txt"]), "r": Rect2(x + i * (an_b + 6.0), H - 50.0 - 42.0, an_b, 34.0), "clase": "accion"})
	l.append({"id": "volver", "txt": "←  Volver", "r": Rect2(x, H - 50.0, an, 36.0), "clase": "volver"})
	return l

func pulsa(b: Dictionary) -> void:
	var id := str(b["id"])
	if b.has("ataque"):
		ataque = str(b["ataque"])
		cursor = 0
	elif id == "volver":
		if ataque != "" and not solo_ataque:
			var a := ataque
			ataque = ""
			var bs := botones()
			cursor = bs.size() - 1
			for i in bs.size():
				if str(bs[i].get("ataque", "")) == a:
					cursor = i  # vuelve a la tarjeta de la que venía
		else:
			salir("volver")
	else:
		salir(id)

# ---------------------------------------------------------------- vida, dedo y teclas

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_medir()
	cursor = botones().size() - 1  # «Volver»: un aceptar de más no hace nada raro

func _medir() -> void:
	var v: Vector2 = get_viewport_rect().size
	position = Vector2.ZERO
	size = v
	S = minf(v.x / 360.0, v.y / 520.0)
	W = v.x / S
	H = v.y / S
	ox = (W - 360.0) / 2.0  # en pantallas anchas, una columna de 360 en el centro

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
			pulsa(b)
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
			pulsa(bs[cursor])
		"cancelar", "menu":
			pulsa({"id": "volver"})

# ---------------------------------------------------------------- pintar

func px(r: Rect2) -> Rect2:
	return Rect2(r.position * S, r.size * S)

func tx(s: String, x: float, y: float, tam: float, col: Color = UI.T_TINTA, ancho: float = -1.0, alin: int = IZQ, peso: int = 800) -> void:
	UI.texto_t(self, Vector2(x, y) * S, s, maxi(8, roundi(tam * S)), col, ancho * S if ancho > 0.0 else -1.0, alin, peso)

func corta(s: String, tam: float, ancho: float, peso: int = 800) -> String:
	return UI.recorta_t(s, maxi(8, roundi(tam * S)), ancho * S, peso)

func cj(r: Rect2, fondo: Color = UI.TARJETA, radio: float = 10.0, sombra: float = 2.5, grosor: float = 1.8, borde: Color = UI.T_TINTA) -> void:
	UI.caja(self, px(r), fondo, radio * S, sombra * S, grosor * S, borde)

## Letra que se lee sobre un color de tipo: blanca sobre los oscuros, tinta sobre los claros.
static func letra_sobre(c: Color) -> Color:
	return UI.BLANCO if c.get_luminance() < 0.42 else UI.T_TINTA

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), UI.FONDO)
	if ataque != "":
		_pinta_detalle()
	else:
		_pinta_ficha()
	var bs := botones()
	for i in bs.size():
		var b: Dictionary = bs[i]
		if str(b["clase"]) == "ataque":
			continue
		var r: Rect2 = b["r"]
		var marcado := con_teclas and i == cursor
		cj(r, UI.TARJETA if str(b["clase"]) == "volver" else UI.MIEL, r.size.y / 2.0, 2.5, 2.8 if marcado else 1.8)
		var tam := 13.0 if str(b["clase"]) == "volver" else 10.5
		tx(corta(str(b["txt"]), tam, r.size.x - 8.0, 900), r.position.x, r.get_center().y - tam * 0.68, tam, UI.T_TINTA, r.size.x, CEN, 900)

func _pinta_ficha() -> void:
	var f: Dictionary = Alimana.ficha(ind)
	var x := ox + 14.0
	var an := 360.0 - 28.0
	tx(corta(Alimana.nombre(ind), 23.0, an - 84.0, 900), x, 12.0, 23.0, UI.T_TINTA, -1.0, IZQ, 900)
	tx(corta("%s · %s" % [str(f.get("nombre_comun", "")), Datos.nombre_tipo(str(f["tipo"]))], 10.5, an - 84.0, 700), x, 44.0, 10.5, UI.LETRA_SUAVE, -1.0, IZQ, 700)
	var tex: Texture2D = Arte.alimana(str(ind["especie"]))
	if tex != null:
		var lado := roundf(72.0 * S)
		draw_texture_rect(tex, Rect2(Vector2(roundf((x + an - 76.0) * S), roundf(22.0 * S)), Vector2(lado, lado)), false)
	# nivel y vida
	var rv := Rect2(x, 104.0, an, 44.0)
	cj(rv, UI.TARJETA, 12.0, 0.0, 1.8)
	UI.caja(self, px(Rect2(x + 10.0, 112.0, 46.0, 16.0)), UI.T_TINTA, 8.0 * S, 0.0, 0.0, UI.T_TINTA)
	tx("Nv %d" % int(ind["nivel"]), x + 10.0, 113.5, 9.5, UI.TARJETA, 46.0, CEN, 800)
	var vm := Alimana.vida_max(ind)
	UI.barra_t(self, px(Rect2(x + 68.0, 114.0, an - 80.0, 11.0)), float(ind["vida"]) / maxf(1.0, vm))
	tx("Vida %d / %d" % [int(ind["vida"]), vm], x + 68.0, 129.0, 9.5, UI.T_TINTA, -1.0, IZQ, 700)
	# sus ataques
	tx("Sus ataques", x, 156.0, 15.0, UI.T_TINTA, -1.0, IZQ, 900)
	tx("Toca uno para ver qué hace", x, 177.0, 9.5, UI.T_GRIS, -1.0, IZQ, 700)
	var bs := botones()
	var n_atq := 0
	for i in bs.size():
		var b: Dictionary = bs[i]
		if str(b["clase"]) != "ataque":
			continue
		n_atq += 1
		var id := str(b["ataque"])
		var r: Rect2 = b["r"]
		var color := Datos.color_tipo(str(Datos.ataques[id].get("tipo", "neutro")))
		var letra := letra_sobre(color)
		var marcado := con_teclas and i == cursor
		cj(r, color, 11.0, 3.0, 3.0 if marcado else 1.8)
		var m := marca(id)
		var y0 := r.position.y + (6.0 if m != "" else 11.0)
		var nombre := str(Datos.ataques[id].get("nombre", id))
		var tam := 13.0 if UI.ancho_t(nombre, maxi(8, roundi(13.0 * S)), 900) <= (r.size.x - 10.0) * S else 11.0
		tx(corta(nombre, tam, r.size.x - 8.0, 900), r.position.x, y0 + (13.0 - tam) * 0.6, tam, letra, r.size.x, CEN, 900)
		tx(linea_ataque(id), r.position.x, y0 + 19.0, 9.0, letra, r.size.x, CEN, 700)
		if m != "":
			tx(m, r.position.x, y0 + 32.0, 9.0, letra, r.size.x, CEN, 900)
	if n_atq == 0:
		tx("Todavía no sabe ningún ataque.", x, 200.0, 10.5, UI.LETRA_SUAVE, -1.0, IZQ, 700)
	# próximo ataque
	var pr := proximo(ind)
	if not pr.is_empty():
		var rp := Rect2(x, 196.0 + ceilf(maxi(n_atq, 1) / 2.0) * 66.0 + 6.0, an, 42.0)
		cj(rp, UI.ELEGIDA, 11.0, 0.0, 1.8)
		tx("Próximo ataque", rp.position.x + 10.0, rp.position.y + 5.0, 10.5, UI.T_TINTA, -1.0, IZQ, 900)
		tx("%s, al nivel %d" % [str(Datos.ataques[pr["id"]].get("nombre", pr["id"])), int(pr["nivel"])], rp.position.x + 10.0, rp.position.y + 21.0, 10.5, UI.LETRA_SUAVE, an - 20.0, IZQ, 700)

func _pinta_detalle() -> void:
	var a: Dictionary = Datos.ataques.get(ataque, {})
	var x := ox + 14.0
	var an := 360.0 - 28.0
	var color := Datos.color_tipo(str(a.get("tipo", "neutro")))
	var letra := letra_sobre(color)
	draw_rect(Rect2(0, 0, size.x, 118.0 * S), color)
	draw_rect(Rect2(0, 118.0 * S, size.x, maxf(1.0, 1.8 * S)), UI.T_TINTA)
	tx(corta(str(a.get("nombre", ataque)), 24.0, an, 900), x, 16.0, 24.0, letra, -1.0, IZQ, 900)
	var tipo := Datos.nombre_tipo(str(a.get("tipo", "neutro")))
	var an_t := UI.ancho_t(tipo, maxi(8, roundi(10.5 * S)), 900) / S + 22.0
	UI.caja(self, px(Rect2(x, 52.0, an_t, 19.0)), UI.BLANCO, 9.5 * S, 0.0, 0.0, UI.BLANCO)
	tx(tipo, x, 54.0, 10.5, color.darkened(0.25), an_t, CEN, 900)
	var n := desde_nivel(ind, ataque) if not ind.is_empty() else 0
	if not ind.is_empty():
		tx(corta("La sabe: %s%s" % [Alimana.nombre(ind), (" (desde el nivel %d)" % n) if n > 0 else ""], 10.0, an, 700), x, 86.0, 10.0, letra, -1.0, IZQ, 700)
	var filas: Array = []
	var pot := int(a.get("potencia", 0))
	filas.append(["Fuerza", str(pot) if pot > 0 else "Sin daño"])
	filas.append(["Puntería", "%d de 100" % int(a.get("precision", 100))])
	var ef := Alimana.texto_efecto(ataque)
	if ef != "":
		filas.append(["Además", mayus(ef)])
	var y := 132.0
	for fl in filas:
		var r := Rect2(x, y, an, 32.0)
		cj(r, UI.TARJETA, 10.0, 0.0, 1.8)
		tx(str(fl[0]), x + 12.0, y + 8.5, 11.0, UI.T_GRIS, -1.0, IZQ, 700)
		var tam := 13.0 if str(fl[1]).length() <= 18 else 10.5
		tx(corta(str(fl[1]), tam, an - 90.0, 900), x + 78.0, y + 16.0 - tam * 0.68, tam, UI.T_TINTA, an - 90.0, DER, 900)
		y += 38.0
	y += 6.0
	tx("Qué es", x, y, 13.0, UI.T_TINTA, -1.0, IZQ, 900)
	y += 22.0
	var que := str(a.get("descripcion", ""))
	if que == "":
		que = "Sin descripción todavía."
	var tam_q := maxi(8, roundi(12.0 * S))
	UI.parrafo_t(self, Vector2(x, y) * S, que, an * S, tam_q, UI.T_TINTA, 700)
	y += UI.alto_parrafo_t(que, an * S, tam_q, 700) / S + 14.0
	var nt := nota(ataque)
	if nt != "":
		var tam_n := maxi(8, roundi(9.5 * S))
		var alto := UI.alto_parrafo_t(nt, (an - 20.0) * S, tam_n, 700) / S + 16.0
		if y + alto < H - 58.0:
			cj(Rect2(x, y, an, alto), UI.ELEGIDA, 10.0, 0.0, 1.8)
			UI.parrafo_t(self, Vector2(x + 10.0, y + 8.0) * S, nt, (an - 20.0) * S, tam_n, Color("7a6a2a"), 700)
