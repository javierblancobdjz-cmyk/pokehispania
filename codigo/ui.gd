extends RefCounted
## Piezas comunes para pintar cajas y textos.

const TINTA := Color("14201b")
const PAPEL := Color("f0f3e6")
const VERDE := Color("5a9a52")
const VERDE_OSC := Color("2f6b3a")
const ROJO := Color("b8432f")
const OCRE := Color("e0a030")
const GRIS := Color("6f7d7c")

static func fuente() -> Font:
	return ThemeDB.fallback_font

static func panel(ci: CanvasItem, r: Rect2, fondo: Color = PAPEL, borde: Color = TINTA, grosor: float = 6.0) -> void:
	ci.draw_rect(r, borde)
	ci.draw_rect(r.grow(-grosor), fondo)

static func texto(ci: CanvasItem, pos: Vector2, s: String, tam: int = 30, color: Color = TINTA, ancho: float = -1.0, alin: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	ci.draw_string(fuente(), pos + Vector2(0, tam), s, alin, ancho, tam, color)

static func parrafo(ci: CanvasItem, pos: Vector2, s: String, ancho: float, tam: int = 30, color: Color = TINTA) -> void:
	ci.draw_multiline_string(fuente(), pos + Vector2(0, tam), s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, -1, color)

static func alto_parrafo(s: String, ancho: float, tam: int = 30) -> float:
	return fuente().get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam).y

static func ancho_texto(s: String, tam: int = 30) -> float:
	return fuente().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x

static func barra(ci: CanvasItem, r: Rect2, frac: float) -> void:
	ci.draw_rect(r, TINTA)
	var dentro := r.grow(-3)
	ci.draw_rect(dentro, Color("3d4a4c"))
	frac = clampf(frac, 0.0, 1.0)
	var color := VERDE
	if frac < 0.5:
		color = OCRE
	if frac < 0.2:
		color = ROJO
	ci.draw_rect(Rect2(dentro.position, Vector2(dentro.size.x * frac, dentro.size.y)), color)

static func cursor(ci: CanvasItem, pos: Vector2, color: Color = TINTA) -> void:
	ci.draw_colored_polygon(PackedVector2Array([pos, pos + Vector2(0, 24), pos + Vector2(18, 12)]), color)

## Dibuja una textura ampliada a píxel gordo. volteada: mirando al otro lado.
## Dibujo de una alimaña: siempre ocupa un cuadro de 32 x 32 puntos por la escala, mida lo que mida el dibujo.
## Píxeles de pantalla por cada unidad del juego (lo pone Principal al colocar la ventana).
static var factor := 1.0

## Lado más cercano al pedido con el que cada punto del dibujo ocupa un número entero de píxeles de pantalla.
static func lado_entero(puntos: float, lado: float) -> float:
	var k := lado * factor / puntos
	if k < 1.0:
		return lado  # más pequeño que el dibujo: no hay múltiplo que valga
	return puntos * roundf(k) / factor

## Dibuja una alimaña en un cuadro de 32 × escala, con los pies abajo y centrada, a píxeles enteros.
static func alimana(ci: CanvasItem, tex: Texture2D, pos: Vector2, escala: float, volteada: bool = false, tinte: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var pedido := 32.0 * escala
	var lado := lado_entero(float(tex.get_width()), pedido)
	var p := pos + Vector2((pedido - lado) / 2.0, pedido - lado)
	p = (p * factor).round() / factor  # empieza en un píxel entero: sin columnas más anchas que otras
	ci.draw_texture_rect(tex, Rect2(p, Vector2(-lado, lado) if volteada else Vector2(lado, lado)), false, tinte)

static func sprite(ci: CanvasItem, tex: Texture2D, pos: Vector2, escala: float, volteada: bool = false, tinte: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var tam := tex.get_size() * escala
	if volteada:
		ci.draw_texture_rect(tex, Rect2(pos, Vector2(-tam.x, tam.y)), false, tinte)  # ancho negativo = volteada, sin desplazar
	else:
		ci.draw_texture_rect(tex, Rect2(pos, tam), false, tinte)
