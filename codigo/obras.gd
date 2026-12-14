extends Control
## «QUÉ HAY Y QUÉ FALTA» (Modo creador > Decidir y corregir): todo lo que el creador ha pedido para el juego y en
## qué punto está. Arriba, cuatro recuadros con cuántas cosas hay PARA TODOS / EN TU BETA / EN MARCHA / PEDIDO
## (tocar uno filtra; tocarlo otra vez quita el filtro); debajo, la lista por bloques: PARADO (si hay), EN TU BETA,
## EN MARCHA, PEDIDO y PARA TODOS. Solo se lee: la lista la mantiene el Mac en la tabla pkh_obras.
##
## SEGURIDAD. Como el panel de la beta: sin la marca de creador que da el servidor no hay opción ni se llama a nada
## (PanelBeta.permiso()), y el servidor vuelve a comprobar nombre, PIN y creador (pkh_panel_obras). Aquí no hay claves.
## El aspecto sale de PanelBeta.TEMA.

signal cerrado(valor)
signal asentado         ## ha terminado de cargar (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")

const ESTADOS := ["parado", "en_beta", "en_marcha", "pedido", "para_todos"]   ## en el orden de la lista
const RECUADROS := ["para_todos", "en_beta", "en_marcha", "pedido"]
const TEXTOS := {
	"titulo": "Qué hay y qué falta",
	"al_dia": "Puesto al día por el Mac · %s",
	"sin_fecha": "Todavía sin poner al día",
	"volver": "Volver",
	"cargando": "Mirando la lista…",
	"vacio": "El Mac todavía no ha apuntado nada en la lista.",
	"vacio_filtro": "No hay nada en este estado.",
	"error_titulo": "La lista no se ha podido traer",
	"reintentar": "Reintentar",
	"desde": "desde %s",
	"pedido": "pedido %s",
	"para_todos_desde": "Para todos desde %s",
}
const RECUADRO := {"para_todos": "PARA TODOS", "en_beta": "EN TU BETA", "en_marcha": "EN MARCHA", "pedido": "PEDIDO"}
const BLOQUE := {"parado": "PARADO · EL MAC NECESITA ALGO DE TI", "en_beta": "EN TU BETA · FALTA TU «VALE»", "en_marcha": "EN MARCHA",
	"pedido": "PEDIDO · SIN EMPEZAR", "para_todos": "PARA TODOS"}
const CHAPA := {"parado": "PARADO", "en_beta": "EN TU BETA", "en_marcha": "EN MARCHA", "pedido": "PEDIDO", "para_todos": "PARA TODOS"}

var P
var obras: Array = []
var puesto_al_dia := ""
var fase := "cargando"        ## cargando | lista | error
var error_estado := ""
var ocupado := false
var filtro := ""              ## "" = todo; si no, uno de RECUADROS
var desplazo := 0.0
var sel_modal := 0
var zona_forzada := Rect2()

var _lienzo: Control
var _toque := {"activo": false}

static func color_estado(estado: String) -> Color:
	match estado:
		"para_todos": return PanelBeta.TEMA["oliva"]
		"en_beta": return PanelBeta.TEMA["amarillo"]
		"en_marcha": return PanelBeta.TEMA["pizarra"]
		"parado": return PanelBeta.TEMA["teja"]
	return PanelBeta.TEMA["chapa_por_mirar"]

static func tinta_estado(estado: String) -> Color:
	return PanelBeta.TEMA["texto_boton"] if estado in ["para_todos", "en_marcha", "parado"] else PanelBeta.TEMA["tinta"]

## La lista, limpia: {"estado", "puesto_al_dia", "obras": [{"id","titulo","resumen","estado","motivo","pedido_en","estado_desde"}]}.
static func pedir() -> Dictionary:
	var r: Dictionary = await PanelBeta.llamar("obras")
	var res := {"estado": str(r.get("estado", "sin_conexion")), "puesto_al_dia": "", "obras": []}
	if res["estado"] != "ok":
		return res
	res["puesto_al_dia"] = str(r["puesto_al_dia"]) if typeof(r.get("puesto_al_dia")) == TYPE_STRING else ""
	var filas = r.get("obras", [])
	if typeof(filas) != TYPE_ARRAY:
		return res
	for o in filas:
		if typeof(o) != TYPE_DICTIONARY or not (str(o.get("estado", "")) in ESTADOS) or str(o.get("titulo", "")).strip_edges() == "":
			continue
		res["obras"].append({
			"id": str(o.get("id", "")),
			"titulo": PanelBeta._linea(o.get("titulo", "")).substr(0, 60),
			"resumen": PanelBeta._linea(o.get("resumen", "")).substr(0, 200),
			"estado": str(o["estado"]),
			"motivo": PanelBeta._linea(o.get("motivo", "")).substr(0, 300),
			"pedido_en": str(o["pedido_en"]) if typeof(o.get("pedido_en")) == TYPE_STRING else "",
			"estado_desde": str(o["estado_desde"]) if typeof(o.get("estado_desde")) == TYPE_STRING else "",
		})
	return res

static func abrir(P_) -> void:
	if not PanelBeta.permiso():
		return
	var p: Control = (load("res://codigo/obras.gd") as GDScript).new()
	p.P = P_
	P_.abrir(p)
	await p.cerrado
	P_.cerrar(p)

## Cuántas hay en cada estado.
static func cuenta(lista: Array) -> Dictionary:
	var r := {}
	for e in ESTADOS:
		r[e] = 0
	for o in lista:
		r[str(o["estado"])] += 1
	return r

## Lo que se ve con el filtro puesto, ya en el orden de los bloques: [{"estado", "filas": [...]}], sin bloques vacíos.
func bloques() -> Array:
	var res: Array = []
	for e in ESTADOS:
		if filtro != "" and e != filtro:
			continue
		var filas: Array = obras.filter(func(o): return o["estado"] == e)
		if not filas.is_empty():
			res.append({"estado": e, "filas": filas})
	return res

## La línea de debajo del título de cada fila.
static func linea(o: Dictionary) -> String:
	var trozos: Array = []
	match str(o["estado"]):
		"parado":
			trozos.append(str(o["motivo"]) if str(o["motivo"]) != "" else str(o["resumen"]))
		"para_todos":
			if str(o["resumen"]) != "":
				trozos.append(str(o["resumen"]))
			var f := PanelBeta.fecha(str(o["estado_desde"])).substr(0, 5)
			if f != "":
				trozos.append(TEXTOS["para_todos_desde"] % f if trozos.is_empty() else TEXTOS["desde"] % f)
		"en_beta":
			if str(o["resumen"]) != "":
				trozos.append(str(o["resumen"]))
			var f2 := PanelBeta.fecha(str(o["estado_desde"])).substr(0, 5)
			if f2 != "":
				trozos.append(TEXTOS["desde"] % f2)
		_:
			if str(o["resumen"]) != "":
				trozos.append(str(o["resumen"]))
			var f3 := PanelBeta.fecha(str(o["pedido_en"]))
			if f3 != "":
				trozos.append(TEXTOS["pedido"] % f3)
	return " · ".join(trozos)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo = Control.new()
	_lienzo.clip_contents = true
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_pintar_lista)
	add_child(_lienzo)
	cargar.call_deferred()

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

func _repintar() -> void:
	queue_redraw()
	_lienzo.queue_redraw()

func cargar() -> void:
	fase = "cargando"
	ocupado = true
	_repintar()
	var r: Dictionary = await pedir()
	ocupado = false
	if str(r["estado"]) != "ok":
		fase = "error"
		error_estado = str(r["estado"])
		sel_modal = 0
	else:
		obras = r["obras"]
		puesto_al_dia = str(r["puesto_al_dia"])
		fase = "lista"
	_repintar()
	asentado.emit()

func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	match p[0]:
		"volver":
			cerrado.emit(0)
		"filtro":
			if fase == "lista" and p.size() > 1 and p[1] in RECUADROS:
				filtro = "" if filtro == p[1] else p[1]
				desplazo = 0.0
		"reintentar":
			await cargar()
	_acotar()
	_repintar()

func entrada(a: String) -> void:
	if ocupado:
		return
	if fase == "error":
		match a:
			"izquierda": sel_modal = 0
			"derecha": sel_modal = 1
			"aceptar": _accion("reintentar" if sel_modal == 0 else "volver")
			"cancelar", "menu": _accion("volver")
		_repintar()
		return
	var paso := float(plan()["k"]) * 90.0
	match a:
		"arriba": desplazo -= paso
		"abajo": desplazo += paso
		"izquierda", "derecha":
			var i := RECUADROS.find(filtro)
			i = (i + (1 if a == "derecha" else -1) + RECUADROS.size() + 1) % (RECUADROS.size() + 1) if i >= 0 else (0 if a == "derecha" else RECUADROS.size() - 1)
			filtro = RECUADROS[i] if i < RECUADROS.size() else ""
			desplazo = 0.0
		"cancelar", "menu", "aceptar": _accion("volver")
	_acotar()
	_repintar()

func _acotar() -> void:
	var pl := plan()
	desplazo = clampf(desplazo, 0.0, maxf(0.0, float(pl["alto_contenido"]) - (pl["vista"] as Rect2).size.y))

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba():
		return
	if ev is InputEventMouseButton:
		var pos: Vector2 = make_input_local(ev).position
		if ev.button_index == MOUSE_BUTTON_WHEEL_UP or ev.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if ev.pressed and fase == "lista":
				desplazo += (60.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else -60.0) * float(plan()["k"])
				_acotar()
				_repintar()
				get_viewport().set_input_as_handled()
			return
		if ev.button_index != MOUSE_BUTTON_LEFT:
			return
		if ev.pressed:
			_toque = {"activo": true, "pos": pos, "zona": zona_en(pos), "arrastra": false, "desplazo": desplazo,
				"en_lista": fase == "lista" and (plan()["vista"] as Rect2).has_point(pos)}
			get_viewport().set_input_as_handled()
		elif _toque["activo"]:
			_toque["activo"] = false
			var z := str(_toque["zona"])
			get_viewport().set_input_as_handled()
			if not _toque["arrastra"] and z != "" and zona_en(pos) == z:
				_accion(z)
	elif ev is InputEventMouseMotion and _toque["activo"] and _toque["en_lista"] and fase == "lista":
		var dy: float = make_input_local(ev).position.y - (_toque["pos"] as Vector2).y
		if absf(dy) > 14.0:
			_toque["arrastra"] = true
		if _toque["arrastra"]:
			desplazo = float(_toque["desplazo"]) - dy
			_acotar()
			_repintar()

func zonas() -> Array:
	var pl := plan()
	var res: Array = []
	if fase == "error":
		var c := _cuadro_error(pl)
		return [{"id": "reintentar", "r": c["reintentar"]}, {"id": "volver", "r": c["volver"]}]
	res.append({"id": "volver", "r": pl["volver"]})
	if fase == "lista":
		for e in RECUADROS:
			res.append({"id": "filtro:" + e, "r": pl["rec_" + e]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
	return ""

func pulsar_zona(id: String) -> bool:
	if ocupado:
		return false
	for z in zonas():
		if str(z["id"]) == id:
			_accion(id)
			return true
	return false

# ---------------------------------------------------------------- reparto

func zona() -> Rect2:
	if zona_forzada.size != Vector2.ZERO:
		return zona_forzada
	var sobra := 0.0
	var capa := get_parent()
	if capa is Control and capa.get_parent() is Control:
		sobra = maxf(0.0, (capa.get_parent() as Control).size.y - 720.0)
	return Rect2(0, -floorf(sobra / 2.0), 960, 720 + sobra)

func texto_al_dia() -> String:
	var f := PanelBeta.fecha(puesto_al_dia)
	return TEXTOS["al_dia"] % f if f != "" else TEXTOS["sin_fecha"]

func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	var k := 960.0 / 540.0 if alta else 1.2
	var mg := roundf(14 * k)
	var p := {"z": z, "alta": alta, "k": k}
	var ancho := 960.0 - 2 * mg
	var tam_t := PanelBeta._l("titulo", k)
	var w_volver := UI.ancho_texto(TEXTOS["volver"], PanelBeta._l("texto", k)) + 28 * k
	var px := 6 + roundf(18 * k)
	var y := 6 + roundf(8 * k) + tam_t * 1.3 + PanelBeta._l("boton", k) * 1.35 + roundf(8 * k)
	var alto_rec := roundf(62 * k)
	var titulo := Rect2(mg, z.position.y + mg, ancho, y + alto_rec + 6 + roundf(14 * k))
	p["titulo"] = titulo
	p["volver"] = Rect2(titulo.end.x - 6 - roundf(10 * k) - w_volver, titulo.position.y + 6 + roundf(8 * k), w_volver, roundf(40 * k))
	var hueco := roundf(8 * k)
	var w_rec := floorf((titulo.size.x - 2 * px - 3 * hueco) / 4.0)
	for i in RECUADROS.size():
		p["rec_" + RECUADROS[i]] = Rect2(titulo.position.x + px + i * (w_rec + hueco), titulo.position.y + y, w_rec, alto_rec)
	var lista_r := Rect2(mg, titulo.end.y + roundf(10 * k), ancho, maxf(60.0, z.end.y - mg - titulo.end.y - roundf(10 * k)))
	p["lista"] = lista_r
	var dentro := 6 + roundf(3 * k)
	var vista := Rect2(lista_r.position.x + 6 + roundf(12 * k), lista_r.position.y + dentro, lista_r.size.x - 12 - 2 * roundf(12 * k), lista_r.size.y - 2 * dentro)
	p["vista"] = vista
	# Las piezas de la lista: cabeceras de bloque y filas.
	var piezas: Array = []
	var yy := roundf(10 * k)
	var b := PanelBeta._m("borde", k)
	var pxf := b + roundf(12 * k)
	var t_nom := PanelBeta._l("campo", k)
	var t_lin := PanelBeta._l("menudo", k)
	var t_chapa := PanelBeta._l("menudo", k) - 1
	for bl in (bloques() if fase == "lista" else []):
		var e := str(bl["estado"])
		piezas.append({"que": "cabecera", "r": Rect2(roundf(4 * k), yy, vista.size.x, t_lin * 1.4), "texto": str(BLOQUE[e])})
		yy += roundf(t_lin * 1.4 + 6 * k)
		for o in bl["filas"]:
			var chapa_w := UI.ancho_texto(str(CHAPA[e]), t_chapa) + 2 * roundf(10 * k)
			var w_txt := vista.size.x - 2 * pxf - chapa_w - roundf(8 * k)
			var h_nom := PanelBeta._alto(str(o["titulo"]), w_txt, t_nom)
			var lin := linea(o)
			var h_lin := PanelBeta._alto(lin, w_txt, t_lin)
			var alto := b + roundf(9 * k) + h_nom + (roundf(2 * k) + h_lin if lin != "" else 0.0) + roundf(11 * k) + b
			piezas.append({"que": "fila", "r": Rect2(0, yy, vista.size.x, alto), "obra": o, "linea": lin, "w_txt": w_txt, "h_nom": h_nom, "chapa_w": chapa_w})
			yy += alto + roundf(10 * k)
		yy += roundf(4 * k)
	p["piezas"] = piezas
	p["alto_contenido"] = yy if not piezas.is_empty() else 0.0
	return p

func _cuadro_error(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(30 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var texto := PanelBeta.mensaje(error_estado)
	var h := 6 + roundf(18 * k) + PanelBeta._l("cuadro", k) * 1.4 + PanelBeta._alto(texto, wi, PanelBeta._l("cuerpo", k)) + roundf(14 * k) + roundf(46 * k) + roundf(18 * k) + 6
	var caja := Rect2(x, z.position.y + floorf((z.size.y - h) / 2.0), w, h)
	var yb := caja.end.y - 6 - roundf(18 * k) - roundf(46 * k)
	var wb := (wi - roundf(10 * k)) / 2.0
	return {"caja": caja, "xi": x + px, "wi": wi, "texto": texto,
		"reintentar": Rect2(x + px, yb, wb, roundf(46 * k)), "volver": Rect2(x + px + wb + roundf(10 * k), yb, wb, roundf(46 * k))}

# ---------------------------------------------------------------- pintar

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	draw_rect(Rect2(0, z.position.y - 900.0, 960, z.size.y + 1800.0), T["fondo"])
	var t: Rect2 = pl["titulo"]
	PanelBeta._caja(self, t, T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi := t.position.x + 6 + roundf(18 * k)
	PanelBeta._parrafo(self, Vector2(xi, t.position.y + 6 + roundf(8 * k)), TEXTOS["titulo"], -1, PanelBeta._l("titulo", k), T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, t.position.y + 6 + roundf(8 * k) + PanelBeta._l("titulo", k) * 1.3), TEXTOS["cargando"] if fase == "cargando" else texto_al_dia(), t.size.x - 12 - 36 * k, PanelBeta._l("boton", k), T["gris"])
	PanelBeta._boton(self, pl["volver"], T["boton_neutro"], TEXTOS["volver"], k, false, false, T["tinta"])
	var n := cuenta(obras)
	for e in RECUADROS:
		var r: Rect2 = pl["rec_" + e]
		var puesto: bool = filtro == e
		var sombra := PanelBeta._m("sombra_boton", k)
		PanelBeta._caja(self, Rect2(r.position, r.size - Vector2(0, sombra)), T["amarillo"] if puesto else T["carta"], PanelBeta._m("radio_campo", k), k, sombra)
		var t_num := PanelBeta._l("cuadro", k)
		var t_rot := PanelBeta._l("menudo", k) - 2
		while t_rot > 9 and UI.ancho_texto(str(RECUADRO[e]), t_rot) > r.size.x - roundf(8 * k):
			t_rot -= 1
		PanelBeta._parrafo(self, Vector2(r.position.x, r.position.y + roundf(3 * k)), str(n[e]) if fase == "lista" else "·", r.size.x, t_num, T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
		PanelBeta._parrafo(self, Vector2(r.position.x, r.position.y + roundf(3 * k) + t_num * 1.18), str(RECUADRO[e]), r.size.x, t_rot, T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
	var l: Rect2 = pl["lista"]
	PanelBeta._caja(self, l, T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var vista: Rect2 = pl["vista"]
	_lienzo.position = vista.position
	_lienzo.size = vista.size
	if fase == "lista" and (pl["piezas"] as Array).is_empty():
		PanelBeta._parrafo(self, Vector2(vista.position.x, vista.position.y + roundf(16 * k)), TEXTOS["vacio"] if obras.is_empty() else TEXTOS["vacio_filtro"], vista.size.x, PanelBeta._l("cuerpo", k), T["gris"])
	var contenido: float = pl["alto_contenido"]
	if contenido > vista.size.y + 1.0:
		var carril := Rect2(l.end.x - roundf(9 * k), vista.position.y + roundf(14 * k), roundf(4 * k), vista.size.y - 2 * roundf(14 * k))
		PanelBeta._redonda(self, carril, T["punteado"], PanelBeta.PILDORA)
		var largo := maxf(roundf(20 * k), carril.size.y * vista.size.y / contenido)
		var pos := (carril.size.y - largo) * desplazo / (contenido - vista.size.y)
		PanelBeta._redonda(self, Rect2(carril.position.x, carril.position.y + pos, carril.size.x, largo), T["tinta"], PanelBeta.PILDORA)
	if fase == "error":
		var c := _cuadro_error(pl)
		draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
		PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
		var caja: Rect2 = c["caja"]
		PanelBeta._parrafo(self, Vector2(c["xi"], caja.position.y + 6 + roundf(18 * k)), TEXTOS["error_titulo"], c["wi"], PanelBeta._l("cuadro", k), T["tinta"], true)
		PanelBeta._parrafo(self, Vector2(c["xi"], caja.position.y + 6 + roundf(18 * k) + PanelBeta._l("cuadro", k) * 1.4), str(c["texto"]), c["wi"], PanelBeta._l("cuerpo", k), T["tinta"])
		PanelBeta._boton(self, c["reintentar"], T["boton_principal"], TEXTOS["reintentar"], k, sel_modal == 0, false, T["tinta"])
		PanelBeta._boton(self, c["volver"], T["boton_neutro"], TEXTOS["volver"], k, sel_modal == 1, false, T["tinta"])

func _pintar_lista() -> void:
	if fase != "lista":
		return
	var pl := plan()
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var vista: Rect2 = pl["vista"]
	var b := PanelBeta._m("borde", k)
	var pxf := b + roundf(12 * k)
	var t_nom := PanelBeta._l("campo", k)
	var t_lin := PanelBeta._l("menudo", k)
	var t_chapa := PanelBeta._l("menudo", k) - 1
	for pz in pl["piezas"]:
		var r: Rect2 = pz["r"]
		var o := Vector2(0, -desplazo)
		if r.end.y + o.y < -12.0 or r.position.y + o.y > vista.size.y + 12.0:
			continue
		if str(pz["que"]) == "cabecera":
			PanelBeta._parrafo(_lienzo, r.position + o, str(pz["texto"]), r.size.x, t_lin, T["gris"], true)
			continue
		var obra: Dictionary = pz["obra"]
		var e := str(obra["estado"])
		PanelBeta._caja(_lienzo, Rect2(r.position + o, r.size - Vector2(0, PanelBeta._m("sombra_tarjeta", k))), T["carta"], PanelBeta._m("radio_tarjeta", k), k, PanelBeta._m("sombra_tarjeta", k))
		var pos := r.position + o + Vector2(pxf, b + roundf(9 * k))
		PanelBeta._parrafo(_lienzo, pos, str(obra["titulo"]), float(pz["w_txt"]), t_nom, T["tinta"], true)
		PanelBeta._parrafo(_lienzo, pos + Vector2(0, float(pz["h_nom"]) + roundf(2 * k)), str(pz["linea"]), float(pz["w_txt"]), t_lin, T["aviso"] if e == "parado" else T["gris"])
		var chapa_h := roundf(t_chapa * 1.3 + 6 * k)
		var rc := Rect2(r.end.x - pxf - float(pz["chapa_w"]), r.position.y + o.y + (r.size.y - PanelBeta._m("sombra_tarjeta", k) - chapa_h) / 2.0, float(pz["chapa_w"]), chapa_h)
		PanelBeta._caja(_lienzo, rc, color_estado(e), PanelBeta.PILDORA, k, 0.0, false)
		PanelBeta._parrafo(_lienzo, Vector2(rc.position.x, rc.position.y + (rc.size.y - UI.fuente().get_height(t_chapa)) / 2.0), str(CHAPA[e]), rc.size.x, t_chapa, tinta_estado(e), true, HORIZONTAL_ALIGNMENT_CENTER)
