extends RefCounted
## Reputación ambiental (15-12, solo beta; D-POKEHISPANIA-REPUTACION): un número de 0 a 100 guardado en la partida.
## Una partida nueva o de antes empieza con 40. Nunca bloquea nada. La cambia reputacion(cambio, motivo), que deja un
## aviso pequeño arriba («+10 · Has avisado al agente»). Con 60 o más, quien lleve «pista_campo:» en el mapa dice una
## línea más; con 80 o más, las tiendas descuentan un 10 %. Se recupera con tres tareas, una al día como mucho (+5).

const INICIO := 40
const PISTA := 60
const AMIGO := 80
const TONOS := ["a8a37a", "9aa860", "86aa52", "63a047", "3f8f3c"]  ## la hojita: de pajiza a verde, cinco tonos
const TAREAS := {
	"basura": ["Entre la arena hay latas, un plástico y una zapatilla sin dueño.", "¿Recoges la basura de la orilla?", "Llenas media bolsa y la dejas en el contenedor. La orilla respira.", "Has recogido basura en la orilla"],
	"caja_nido": ["Una caja nido de madera. Tiene la tapa suelta y un tornillo a medio salir.", "¿La arreglas?", "Aprietas el tornillo y encajas la tapa. Ulpiano: Así da gusto. La primavera que viene, inquilinos.", "Has reparado una caja nido"],
	"aves": ["Un puesto de observación: cuatro tablas, una rendija y un cuaderno colgado de una cuerda.", "¿Te sientas un rato a contar aves?", "Cuentas en silencio y lo apuntas en el cuaderno del puesto, con fecha y hora. Otro dato para el censo.", "Has contado aves desde el puesto"],
}

static var _avisos: Array = []     ## [texto, hasta_ms]: lo que se enseña arriba, de uno en uno
static var _presentar := false     ## la primera vez que cambia, la Profesora Encina la presenta

static func valor() -> int:
	return clampi(int(Partida.datos.get("reputacion", INICIO)), 0, 100)

## De 0 a 4: qué tono le toca a la hojita.
static func tono() -> int:
	return clampi(int(valor() / 20.0), 0, 4)

static func color() -> Color:
	return Color(TONOS[tono()])

## La función común: suma o resta, con su motivo. Las misiones llaman a esta.
static func reputacion(cambio: int, motivo: String) -> void:
	var antes := valor()
	Partida.datos["reputacion"] = clampi(antes + cambio, 0, 100)
	_avisos.append(["%s%d · %s" % ["+" if cambio >= 0 else "−", absi(cambio), motivo], 0])
	if not Partida.bandera("reputacion_presentada"):
		_presentar = true
	print("REPUTACION %+d %s -> %d" % [cambio, motivo, valor()])

## Después de una charla o de un combate: la primera vez que cambia, lo cuenta la Profesora Encina (una nota suya).
static func presentar(P) -> void:
	if not _presentar or Partida.bandera("reputacion_presentada"):
		return
	_presentar = false
	Partida.poner_bandera("reputacion_presentada")
	await P.decir(["En tu Cuaderno hay una nota de la Profesora Encina:", "«Desde hoy llevas una hojita en el Menú. Es lo que el campo opina de ti: sube si lo cuidas y baja si lo estropeas. | No te cierra ninguna puerta. Pero hay quien solo se fía de quien tiene la hoja bien verde»."])
	Partida.guardar_solo()

## Con 60 o más, quien lleve «pista_campo:» dice esa línea después de lo suyo.
static func pista(M, o: Dictionary) -> void:
	var t := str(o.get("pista_campo", ""))
	if t != "" and valor() >= PISTA:
		await M.principal.decir(t)

## El precio en la tienda: con 80 o más, un 10 % menos («amigo del campo»).
static func precio(p: int) -> int:
	return int(ceil(p * 0.9)) if valor() >= AMIGO else p

## Las tres tareas que la recuperan: una al día como mucho (día del calendario), +5.
static func guion_tarea(M, o: Dictionary) -> void:
	var P = M.principal
	var t: Array = TAREAS.get(str(o.get("tarea", "")), [])
	if t.is_empty():
		return
	await P.decir(str(t[0]))
	var hoy := Time.get_date_string_from_system()
	if str(Partida.datos.get("reputacion_dia", "")) == hoy:
		await P.decir("Hoy ya has hecho tu parte por el campo. Mañana, más.")
		return
	if await P.elegir(str(t[1]), ["Sí", "Ahora no"], true, 0) != 0:
		return
	Partida.datos["reputacion_dia"] = hoy
	await P.decir(str(t[2]))
	reputacion(5, str(t[3]))
	await presentar(P)
	Partida.guardar_solo()

## El aviso pequeño, arriba y centrado, unos segundos. Se pinta desde el mapa, en puntos de pantalla.
static func pintar(M) -> void:
	if _avisos.is_empty():
		return
	var UI = load("res://codigo/ui.gd")
	var ahora := Time.get_ticks_msec()
	if int(_avisos[0][1]) == 0:
		_avisos[0][1] = ahora + (2000 if _avisos.size() > 1 else 3500)  # con varios en cola, más deprisa
	if ahora > int(_avisos[0][1]):
		_avisos.pop_front()
		return
	var v: Vector2 = M.get_viewport_rect().size
	var k: float = v.y / 720.0
	var s := str(_avisos[0][0])
	var tam := int(round(22 * k))
	var w: float = UI.ancho_t(s, tam, 900) + 78.0 * k
	var toca: Rect2 = M.rect_ahora_toca()  # debajo de «Ahora toca», si está puesta
	var r := Rect2((v.x - w) / 2.0, maxf(104.0 * k, toca.end.y + 10.0), w, 44.0 * k)
	UI.caja(M, r, UI.TARJETA, 22.0 * k)
	var con_hoja: bool = (_avisos[0] as Array).size() < 3  # los avisos de los poderes van sin hojita
	if con_hoja:
		hoja(M, r.position + Vector2(28.0, 22.0) * k, 26.0 * k, color())
	UI.texto_t(M, Vector2(r.position.x + (50.0 if con_hoja else 39.0) * k, r.position.y + 7.0 * k), s, tam, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)

## La hojita: centro c, alto a, de su color, con su nervio.
static func hoja(ci: CanvasItem, c: Vector2, a: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 24:
		var t := TAU * i / 24.0
		var p := Vector2(sin(t) * 0.34 * (1.0 - 0.35 * cos(t)), -cos(t) * 0.5)
		pts.append(c + p.rotated(0.6) * a)
	ci.draw_colored_polygon(pts, col)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color("2a2a2a"), maxf(1.5, a * 0.08), true)
	ci.draw_line(c + Vector2(0, 0.46).rotated(0.6) * a, c + Vector2(0, -0.3).rotated(0.6) * a, Color("2a2a2a"), maxf(1.0, a * 0.06), true)
