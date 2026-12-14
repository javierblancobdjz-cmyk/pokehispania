extends RefCounted
## Banda de sitio (D-POKEHISPANIA-CARTELES-DE-SITIO; el 14-12 por la tarde Javier quitó el cartel grande con datos:
## «deja solamente la banda»). Al cruzar una salida entre zonas de fuera hay un fundido corto y sale, sobre el mapa,
## una banda con el NOMBRE del sitio y su subtítulo un par de segundos. No para el juego. La pinta el mapa
## (pinta_banda). Textos en datos/carteles.json.

const UI = preload("res://codigo/ui.gd")
const BANDA_SEG := 1.8        ## lo que dura la banda con el nombre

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

## Con el mapa nuevo ya cargado y fundido a negro: deja la banda puesta y aclara.
static func presentar(M, id: String) -> void:
	if not visto(id):
		if not (Partida.datos.get("carteles") is Dictionary):
			Partida.datos["carteles"] = {}
		Partida.datos["carteles"][id] = true
	M.banda = Datos.carteles[id]
	M.banda_t = BANDA_SEG
	await M.funde(0.0, 0.25)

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
