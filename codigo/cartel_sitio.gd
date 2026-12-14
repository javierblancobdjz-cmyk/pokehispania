extends Control
## Cartel de presentación de un sitio (D-POKEHISPANIA-CARTELES-DE-SITIO): al cruzar una salida entre zonas de fuera
## hay un fundido y, la primera vez, sale este cartel con el tema del juego: NOMBRE grande y subtítulo, «¿Sabías
## que…?» y «Aquí descubrirás…». Se salta tocando (o con aceptar). Las demás veces solo sale una banda con el
## nombre un par de segundos (la pinta el mapa, pinta_banda). Textos en datos/carteles.json.

signal cerrado

const UI = preload("res://codigo/ui.gd")
const BANDA_SEG := 1.8        ## lo que dura la banda con el nombre
const ESPERA := 0.35          ## segundos antes de que un toque lo cierre (para no saltárselo sin querer al llegar andando)

var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa (fundido a negro) queda detrás
var panel_seguir := true      ## panel táctil: un «Seguir» grande, y vale tocar en cualquier parte
var datos := {}
var t := 0.0

## El sitio con cartel al que pertenece un mapa de fuera ("" si no tiene: interiores, jarales, cuevas).
static func de_mapa(id_mapa: String) -> String:
	for id in Datos.carteles:
		if id_mapa in Datos.carteles[id].get("mapas", []):
			return str(id)
	return ""

## En las pruebas los carteles están apagados (cortarían los paseos) salvo con --carteles=1.
static func activos() -> bool:
	return not Partida.args.has("prueba") or Partida.args.has("carteles")

static func visto(id: String) -> bool:
	var v = Partida.datos.get("carteles")
	return v is Dictionary and v.has(id)

## Con el mapa nuevo ya cargado y fundido a negro: cartel entero la primera vez, banda las demás, y se aclara.
static func presentar(M, id: String) -> void:
	var c: Dictionary = Datos.carteles[id]
	if not visto(id) and str(c.get("sabias", "")) + str(c.get("descubriras", "")) != "":
		if not (Partida.datos.get("carteles") is Dictionary):
			Partida.datos["carteles"] = {}
		Partida.datos["carteles"][id] = true
		Partida.guardar_solo()
		var n = new()
		n.datos = c
		M.principal.abrir(n)
		await n.cerrado
		M.principal.cerrar(n)
	else:
		M.banda = c
		M.banda_t = BANDA_SEG
	await M.funde(0.0, 0.25)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	t += delta
	if t < 0.5:
		queue_redraw()

func entrada(a: String) -> void:
	if a in ["aceptar", "cancelar"] and (t >= ESPERA or Partida.args.has("prueba")):
		cerrado.emit()

func _input(ev: InputEvent) -> void:
	if (ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed and t >= ESPERA:
		get_viewport().set_input_as_handled()
		cerrado.emit()

## Lo que se ve del juego (en el móvil en vertical, más alto que 720: sube por encima).
func zona() -> Rect2:
	var P = get_tree().current_scene if is_inside_tree() else null
	var hueco: float = P.hueco_combate() if P != null and P.has_method("hueco_combate") else 0.0
	return Rect2(0, -hueco, 960, 720 + hueco)

## Piezas del cartel dentro de un ancho, con medidas de maqueta por k. {alto, piezas: [{que, r, ...}]}
static func plan(c: Dictionary, ancho: float, k: float) -> Dictionary:
	var m := 18.0 * k
	var w := ancho - 2.0 * m
	var piezas: Array = []
	var y := 16.0 * k
	var tam_n := UI.cabe_t(str(c.get("nombre", "")), int(round(27.0 * k)), w, int(round(15.0 * k)), 900)
	piezas.append({"que": "nombre", "y": y, "tam": tam_n})
	y += tam_n * 1.3
	var tam_s := UI.cabe_t(str(c.get("subtitulo", "")), int(round(14.0 * k)), w, int(round(10.0 * k)), 800)
	if str(c.get("subtitulo", "")) != "":
		piezas.append({"que": "subtitulo", "y": y, "tam": tam_s})
		y += tam_s * 1.45
	var tam_p := int(round(13.5 * k))
	for bloque in [["sabias", "¿Sabías que…?", UI.OLIVA], ["descubriras", "Aquí descubrirás…", UI.TEJA]]:
		var txt := str(c.get(bloque[0], ""))
		if txt == "":
			continue
		y += 10.0 * k
		piezas.append({"que": "linea", "y": y})
		y += 12.0 * k
		piezas.append({"que": "chapa", "y": y, "texto": bloque[1], "color": bloque[2]})
		y += 22.0 * k + 7.0 * k
		piezas.append({"que": "parrafo", "y": y, "texto": txt, "tam": tam_p})
		y += UI.alto_parrafo_t(txt, w, tam_p, 700) + 2.0 * k
	y += 10.0 * k
	piezas.append({"que": "pie", "y": y})
	y += 11.0 * k * 1.4 + 12.0 * k
	return {"alto": y, "piezas": piezas, "m": m, "w": w}

func _draw() -> void:
	var z := zona()
	var k := UI.u()
	var ancho := minf(z.size.x - 2.0 * 12.0 * k, 372.0 * k - 24.0 * k)
	var pl := plan(datos, ancho, k)
	for intento in 10:
		if float(pl["alto"]) <= z.size.y - 16.0 * k or k < UI.u() * 0.6:
			break
		k *= 0.95
		ancho = minf(z.size.x - 2.0 * 12.0 * k, maxf(372.0 * k - 24.0 * k, 700.0))
		pl = plan(datos, ancho, k)
	var entra := clampf(t / 0.22, 0.0, 1.0)
	var r := Rect2(z.position.x + (z.size.x - ancho) / 2.0, z.position.y + (z.size.y - float(pl["alto"])) / 2.0 + (1.0 - entra) * 26.0 * k, ancho, float(pl["alto"]))
	modulate.a = entra
	UI.caja(self, r, UI.FONDO, UI.RADIO * k, UI.SOMBRA * k * 1.5, UI.BORDE * k)
	var x := r.position.x + float(pl["m"])
	var w: float = pl["w"]
	for p in pl["piezas"]:
		var y: float = r.position.y + float(p["y"])
		match str(p["que"]):
			"nombre":
				UI.texto_t(self, Vector2(x, y), str(datos.get("nombre", "")), int(p["tam"]), UI.T_TINTA, w, HORIZONTAL_ALIGNMENT_CENTER, 900)
			"subtitulo":
				UI.texto_t(self, Vector2(x, y), str(datos.get("subtitulo", "")), int(p["tam"]), UI.TEJA, w, HORIZONTAL_ALIGNMENT_CENTER, 800)
			"linea":
				draw_rect(Rect2(x, y, w, maxf(2.0, UI.BORDE * k * 0.6)), UI.ASA)
			"chapa":
				var tam := int(round(12.0 * k))
				UI.pastilla(self, Rect2(x, y, UI.ancho_t(str(p["texto"]), tam, 800) + 22.0 * k, 22.0 * k), str(p["texto"]), tam, false, p["color"], UI.BLANCO)
			"parrafo":
				UI.parrafo_t(self, Vector2(x, y), str(p["texto"]), w, int(p["tam"]), UI.T_TINTA, 700)
			"pie":
				var tam := int(round(11.0 * k))
				var s := "Toca para seguir" if Partida.manejo != "teclado" else "Pulsa aceptar para seguir"
				UI.texto_t(self, Vector2(x, y), s, tam, UI.T_GRIS, w, HORIZONTAL_ALIGNMENT_CENTER, 800)
				UI.seguir(self, Vector2(x + w / 2.0 + UI.ancho_t(s, tam, 800) / 2.0 + tam * 0.9, y + tam * 1.05), tam * 0.8)

## La banda con el nombre (y el subtítulo) del sitio, centrada en el tercio de arriba de lo que se ve del mapa.
## «vista»: tamaño de lo que se ve, en las unidades en que pinta el mapa; «a»: opacidad (se va al final).
static func pinta_banda(ci: CanvasItem, c: Dictionary, vista: Vector2, a: float) -> void:
	var k := UI.u()
	var nombre := str(c.get("nombre", ""))
	var sub := str(c.get("subtitulo", ""))
	var tam := UI.cabe_t(nombre, int(round(22.0 * k)), vista.x - 80.0 * k, int(round(13.0 * k)), 900)
	var tam_s := UI.cabe_t(sub, int(round(12.0 * k)), vista.x - 80.0 * k, int(round(9.0 * k)), 800)
	var w := maxf(UI.ancho_t(nombre, tam, 900), UI.ancho_t(sub, tam_s, 800)) + 44.0 * k
	var h := tam * 1.35 + (tam_s * 1.5 if sub != "" else 0.0) + 18.0 * k
	var r := Rect2((vista.x - w) / 2.0, vista.y * 0.3 - h / 2.0, w, h)
	var tinta := Color(UI.T_TINTA, a)
	ci.draw_style_box(UI._estilo(tinta, UI.RADIO * k, 0, tinta), Rect2(r.position + Vector2(0, UI.SOMBRA * k), r.size))
	var st := UI._estilo(Color(UI.TARJETA, a), UI.RADIO * k, UI.BORDE * k, tinta)
	ci.draw_style_box(st, r)
	UI.texto_t(ci, Vector2(r.position.x, r.position.y + 9.0 * k), nombre, tam, tinta, w, HORIZONTAL_ALIGNMENT_CENTER, 900)
	if sub != "":
		UI.texto_t(ci, Vector2(r.position.x, r.position.y + 9.0 * k + tam * 1.3), sub, tam_s, Color(UI.TEJA, a), w, HORIZONTAL_ALIGNMENT_CENTER, 800)
