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

# =====================================================================================================
# TEMA COMÚN DE LOS PANELES (D-POKEHISPANIA-TEMA-PANELES, maqueta maqueta/tema_paneles_2026-12-14)
# Menú, mochila, equipo, Cuaderno, diálogos, respuestas, tienda, misiones, creador, panel de la beta y
# pantallas de cuenta se pintan con estas piezas. Lo de arriba (TINTA, PAPEL, panel(), barra()…) se queda
# como estaba porque lo usa la pantalla de combate, que no entra en este tema.
# Medidas en «puntos de maqueta» (un móvil de 372 de ancho): se pasan a unidades del juego con u().
# =====================================================================================================

const FONDO := Color("efefea")        ## fondo de las hojas y pantallas
const TARJETA := Color("f8f7ef")      ## cara de tarjetas y botones claros
const T_TINTA := Color("2a2a2a")      ## bordes, sombra plana y letra (la TINTA de arriba es la vieja, del combate)
const OLIVA := Color("8a9a45")
const PIZARRA := Color("4a6f8c")
const MIEL := Color("f2e08a")
const TEJA := Color("b4583a")
const TEJA_SUAVE := Color("d98a62")   ## la teja clara de los botones del panel de la beta (su CSS)
const AZUL := Color("3f5f8f")
const T_GRIS := Color("8b8b84")       ## letra secundaria
const LETRA_SUAVE := Color("6b6b64")  ## letra de las líneas de debajo (sub) de una fila
const ELEGIDA := Color("fff8d6")      ## fondo de la fila elegida
const ASA := Color("c9c9c0")          ## asa gris de las hojas
const VELO := Color(0.078, 0.098, 0.078, 0.45)   ## mapa oscurecido detrás de una hoja
const BLANCO := Color("ffffff")

const COMBATE_ESCENA := 0.555  ## combate en el móvil (maqueta v4): la escena llega hasta aquí del alto; debajo, el panel
const BORDE := 3.0          ## borde de tinta
const SOMBRA := 4.0         ## sombra plana debajo (tarjetas y botones)
const RADIO := 16.0         ## esquinas
const RADIO_HOJA := 22.0    ## esquinas de arriba de las hojas

## Unidades del juego por punto de maqueta: en el móvil en vertical el juego mide 960 de ancho para una
## pantalla de 372 de maqueta; en el ordenador (960 × 720 píxeles) se queda en algo más de uno.
static func u() -> float:
	return 960.0 / 372.0 if Partida.manejo == "panel" else 1.5

## ¿Pinta el panel táctil las listas (móvil en vertical)?
static func movil() -> bool:
	return Partida.manejo == "panel"

# ---------------------------------------------------------------- letra
# El proyecto no trae Nunito ni otra letra redonda: se usa la del juego (la de Godot, Open Sans) engordada
# con FontVariation para los pesos 700-900 de la maqueta. Sin descargas.
static var _letras := {}

static func letra(peso: int = 800) -> Font:
	if not _letras.has(peso):
		var f := FontVariation.new()
		f.base_font = ThemeDB.fallback_font
		f.variation_embolden = {700: 0.15, 800: 0.45, 900: 0.75}.get(peso, 0.45)
		_letras[peso] = f
	return _letras[peso]

static func texto_t(ci: CanvasItem, pos: Vector2, s: String, tam: int = 30, color: Color = T_TINTA, ancho: float = -1.0, alin: int = HORIZONTAL_ALIGNMENT_LEFT, peso: int = 800) -> void:
	ci.draw_string(letra(peso), pos + Vector2(0, tam), s, alin, ancho, tam, color)

static func parrafo_t(ci: CanvasItem, pos: Vector2, s: String, ancho: float, tam: int = 30, color: Color = T_TINTA, peso: int = 700, lineas: int = -1) -> void:
	ci.draw_multiline_string(letra(peso), pos + Vector2(0, tam), s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, lineas, color)

static func ancho_t(s: String, tam: int = 30, peso: int = 800) -> float:
	return letra(peso).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x

static func alto_parrafo_t(s: String, ancho: float, tam: int = 30, peso: int = 700) -> float:
	return letra(peso).get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam).y

## Tamaño de letra que hace caber s en «ancho» (bajando de 2 en 2 hasta «minimo»).
static func cabe_t(s: String, tam: int, ancho: float, minimo: int = 16, peso: int = 800) -> int:
	while tam > minimo and ancho_t(s, tam, peso) > ancho:
		tam -= 2
	return tam

## Recorta s con «…» para que quepa en una línea de «ancho».
static func recorta_t(s: String, tam: int, ancho: float, peso: int = 700) -> String:
	if ancho_t(s, tam, peso) <= ancho:
		return s
	var n := s.length()
	while n > 1 and ancho_t(s.substr(0, n).strip_edges() + "…", tam, peso) > ancho:
		n -= 1
	return s.substr(0, n).strip_edges() + "…"

# ---------------------------------------------------------------- cajas
static func _estilo(fondo: Color, radio: float, grosor: float, borde: Color) -> StyleBoxFlat:
	var c := StyleBoxFlat.new()
	c.bg_color = fondo
	c.border_color = borde
	c.set_border_width_all(int(round(grosor)))
	c.set_corner_radius_all(int(round(radio)))
	c.corner_detail = 12
	c.anti_aliasing = true
	return c

## Caja redondeada con borde de tinta y sombra plana debajo (fuera de r). r es la cara.
## radio < 0: pastilla (esquinas de medio alto). sombra = 0: sin sombra.
static func caja(ci: CanvasItem, r: Rect2, fondo: Color = TARJETA, radio: float = -2.0, sombra: float = -1.0, grosor: float = -1.0, borde: Color = T_TINTA) -> void:
	var k := u()
	var rad := r.size.y / 2.0 if radio == -1.0 else (RADIO * k if radio == -2.0 else radio)
	var s := SOMBRA * k if sombra < 0.0 else sombra
	var g := BORDE * k if grosor < 0.0 else grosor
	if s > 0.0:
		ci.draw_style_box(_estilo(borde, rad, 0, borde), Rect2(r.position + Vector2(0, s), r.size))
	ci.draw_style_box(_estilo(fondo, rad, g, borde), r)

## Caja para las pantallas que ocupan el juego entero (equipo, Cuaderno, título, cuadros): allí el juego mide
## siempre 960 de ancho, también en el móvil, así que van con medidas fijas (las de u() = 1,5) para que
## las filas bajas no queden hechas una pastilla gorda en el móvil.
static func caja_p(ci: CanvasItem, r: Rect2, fondo: Color = TARJETA, sombra: bool = true) -> void:
	caja(ci, r, fondo, RADIO * 1.5, SOMBRA * 1.5 if sombra else 0.0, BORDE * 1.5)

## Tarjeta: la caja clara de siempre; elegida = con el fondo de fila elegida.
static func tarjeta(ci: CanvasItem, r: Rect2, elegida: bool = false) -> void:
	caja(ci, r, ELEGIDA if elegida else TARJETA)

## Fondo redondeado sin borde (la fila elegida de una lista, la respuesta marcada en miel).
static func fila(ci: CanvasItem, r: Rect2, color: Color = ELEGIDA, radio: float = -2.0) -> void:
	var rad := RADIO * u() * 0.75 if radio == -2.0 else radio
	ci.draw_style_box(_estilo(color, rad, 0, color), r)

## Pastilla con texto centrado (pestañas, chapas). activa: tinta con letra crema.
static func pastilla(ci: CanvasItem, r: Rect2, s: String, tam: int, activa: bool = false, fondo: Color = TARJETA, letra_color: Color = T_TINTA, con_borde: bool = true) -> void:
	var f := T_TINTA if activa else fondo
	var lc := TARJETA if activa else letra_color
	ci.draw_style_box(_estilo(f, r.size.y / 2.0, BORDE * u() * 0.85 if con_borde else 0.0, T_TINTA), r)
	texto_t(ci, Vector2(r.position.x, r.get_center().y - tam * 0.68), s, tam, lc, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, 800)

static func ancho_contador(n: String, tam: int) -> float:
	return maxf(ancho_t(n, tam, 900) + tam * 1.1, tam * 2.0)

## Contador en pastilla negra, pegado a la derecha de x_der y centrado en y. Devuelve su ancho.
static func contador(ci: CanvasItem, x_der: float, cy: float, n: String, tam: int = 26) -> float:
	var w := ancho_contador(n, tam)
	var h := tam * 1.45
	var r := Rect2(x_der - w, cy - h / 2.0, w, h)
	ci.draw_style_box(_estilo(T_TINTA, h / 2.0, 0, T_TINTA), r)
	texto_t(ci, Vector2(r.position.x, cy - tam * 0.68), n, tam, TARJETA, w, HORIZONTAL_ALIGNMENT_CENTER, 900)
	return w

## Hoja que sube desde abajo: fondo claro, borde de tinta arriba, esquinas de arriba redondeadas y asa gris.
## r: la hoja entera (puede salirse por abajo). Devuelve el sitio libre de dentro (bajo el asa, con márgenes).
static func hoja(ci: CanvasItem, r: Rect2) -> Rect2:
	var k := u()
	var rad := RADIO_HOJA * k
	var g := BORDE * k
	var borde := _estilo(T_TINTA, rad, 0, T_TINTA)
	borde.corner_radius_bottom_left = 0
	borde.corner_radius_bottom_right = 0
	ci.draw_style_box(borde, r)
	var cara := _estilo(FONDO, maxf(0.0, rad - g), 0, FONDO)
	cara.corner_radius_bottom_left = 0
	cara.corner_radius_bottom_right = 0
	ci.draw_style_box(cara, Rect2(r.position + Vector2(g, g), r.size - Vector2(2 * g, g)))
	var asa := Rect2(r.get_center().x - 22 * k, r.position.y + 12 * k, 44 * k, 5 * k)
	fila(ci, asa, ASA, asa.size.y / 2.0)
	var m := 18.0 * k
	return Rect2(r.position.x + m, asa.end.y + 10 * k, r.size.x - 2 * m, r.end.y - asa.end.y - 10 * k - m)

## Mapa oscurecido detrás de una hoja o un cuadro.
static func velo(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r, VELO)

## Cabecera de una hoja: título grande a la izquierda y un dato gris a la derecha. Devuelve el alto usado.
static func cabecera(ci: CanvasItem, r: Rect2, titulo: String, dato: String = "") -> float:
	var k := u()
	var tam := int(round(22 * k))
	texto_t(ci, r.position, titulo, tam, T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	if dato != "":
		var td := int(round(13 * k))
		var libre := r.size.x - ancho_t(titulo, tam, 900) - 16 * k
		td = cabe_t(dato, td, libre, 12, 800)
		texto_t(ci, Vector2(r.position.x, r.position.y + (tam - td) * 0.7), dato, td, T_GRIS, r.size.x, HORIZONTAL_ALIGNMENT_RIGHT, 800)
	return tam * 1.35 + 12 * k

## Triángulo azul de «seguir» (apunta abajo), con su punta en p.
static func seguir(ci: CanvasItem, p: Vector2, lado: float = 24.0) -> void:
	ci.draw_colored_polygon(PackedVector2Array([p, p + Vector2(lado / 2.0, -lado * 0.67), p + Vector2(-lado / 2.0, -lado * 0.67)]), AZUL)

## Marca «▸» de la opción elegida (pintada a mano: la letra del navegador no la trae siempre).
static func marca(ci: CanvasItem, c: Vector2, tam: float, color: Color = T_TINTA) -> void:
	var q := tam * 0.22
	ci.draw_colored_polygon(PackedVector2Array([c + Vector2(q, 0), c + Vector2(-q * 0.8, q * 1.1), c + Vector2(-q * 0.8, -q * 1.1)]), color)

## Pestaña con el nombre de quien habla, montada sobre el borde de arriba de la caja (esquina izquierda en x).
static func pestana_nombre(ci: CanvasItem, x: float, y_borde: float, nombre: String, tam: int) -> Rect2:
	var k := u()
	var h := tam * 1.45
	var r := Rect2(x, y_borde - h * 0.72, ancho_t(nombre, tam, 900) + 28 * k, h)
	caja(ci, r, OLIVA, 14 * k, 0.0)
	texto_t(ci, Vector2(r.position.x, r.get_center().y - tam * 0.7), nombre, tam, BLANCO, r.size.x, HORIZONTAL_ALIGNMENT_CENTER, 900)
	return r

## Teléfono pequeño en blanco (auricular): marca en la pestaña del nombre que quien habla lo hace por una llamada.
static func telefono(ci: CanvasItem, c: Vector2, q: float) -> void:
	ci.draw_arc(c + Vector2(0, q * 0.55), q * 1.05, PI * 1.18, PI * 1.82, 12, BLANCO, q * 0.42, true)
	ci.draw_circle(c + Vector2(-q * 0.82, -q * 0.05), q * 0.34, BLANCO, true, -1.0, true)
	ci.draw_circle(c + Vector2(q * 0.82, -q * 0.05), q * 0.34, BLANCO, true, -1.0, true)
	for dx in [-1.0, 0.0, 1.0]:
		ci.draw_circle(c + Vector2(q * 0.42 * dx, q * 0.62), q * 0.13, BLANCO, true, -1.0, true)

## Color de un tipo para una tarjeta o pastilla con letra blanca: los tipos claros (aire, neutro) se oscurecen.
static func color_carta(c: Color) -> Color:
	var l := c.get_luminance()
	return c.darkened(clampf((l - 0.3) * 0.9, 0.0, 0.45)) if l > 0.3 else c

## Barra de vida redondeada del tema (la de combate, barra(), no cambia).
static func barra_t(ci: CanvasItem, r: Rect2, frac: float) -> void:
	frac = clampf(frac, 0.0, 1.0)
	var g := minf(maxf(2.0, u() * 2.0), r.size.y * 0.3)
	ci.draw_style_box(_estilo(Color("deded6"), r.size.y / 2.0, g, T_TINTA), r)
	if frac > 0.0:
		var color := OLIVA if frac >= 0.5 else (Color("d9a63a") if frac >= 0.2 else TEJA)
		var dentro := r.grow(-g)
		ci.draw_style_box(_estilo(color, dentro.size.y / 2.0, 0, color), Rect2(dentro.position, Vector2(maxf(dentro.size.y, dentro.size.x * frac), dentro.size.y)))

# ---------------------------------------------------------------- iconos redondos del menú
## Color y dibujo de cada opción del menú, por cómo empieza su rótulo. Lo que no está, sin icono.
const ICONOS := [
	["Equipo", "c4573a", "huella"], ["Cuaderno", "8a9a45", "libro"], ["Mochila", "b98a35", "bolsa"],
	["Guardar", "8b8b84", "disco"], ["Cuenta", "6d5aa0", "persona"], ["Conexión", "3f8f7f", "enlace"],
	["Misiones", "4a6f8c", "escudo"], ["Mapa", "3f5f8f", "mapa"], ["Aviso de misión", "d9a63a", "aviso"],
	["Vibración", "3f8f7f", "sol"], ["Colocar mandos", "4a6f8c", "sol"], ["Novedades", "d9a63a", "aviso"], ["Sonido", "3f8f7f", "nota"], ["Creador", "b4583a", "lapiz"], ["Silenciar charla", "3f8f7f", "nota"], ["Palabras", "8a9a45", "libro"],
	["Salir al título", "8b8b84", "salir"],
]

static func icono_de(rotulo: String) -> Array:
	for i in ICONOS:
		if rotulo.begins_with(i[0]):
			return [Color(i[1]), i[2]]
	return []

## Círculo de color con borde de tinta y un dibujo blanco sencillo dentro.
static func icono(ci: CanvasItem, c: Vector2, radio: float, color: Color, cual: String) -> void:
	ci.draw_circle(c, radio, T_TINTA, true, -1.0, true)
	ci.draw_circle(c, radio - maxf(2.0, radio * 0.14), color, true, -1.0, true)
	var q := radio * 0.5
	var b := BLANCO if color.get_luminance() < 0.75 else T_TINTA  # sobre un color claro (miel), el dibujo va en tinta
	match cual:
		"flecha":
			ci.draw_line(c + Vector2(-q * 0.8, 0), c + Vector2(q * 0.5, 0), b, q * 0.3, true)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(q * 0.9, 0), c + Vector2(q * 0.15, -q * 0.62), c + Vector2(q * 0.15, q * 0.62)]), b)
		"doble":
			for dx in [-0.45, 0.25]:
				ci.draw_polyline(PackedVector2Array([c + Vector2(q * (dx - 0.2), -q * 0.55), c + Vector2(q * (dx + 0.35), 0), c + Vector2(q * (dx - 0.2), q * 0.55)]), b, q * 0.26, true)
		"aro":
			for i in 8:
				var a0 := TAU * i / 8.0
				ci.draw_arc(c, q * 0.7, a0, a0 + TAU / 16.0, 4, b, q * 0.22, true)
		"flor":
			for i in 5:
				var a1 := -PI / 2.0 + TAU * i / 5.0
				ci.draw_circle(c + Vector2(cos(a1), sin(a1)) * q * 0.52, q * 0.36, b, true, -1.0, true)
			ci.draw_circle(c, q * 0.22, color, true, -1.0, true)
		"espadas":
			ci.draw_line(c + Vector2(-q * 0.7, -q * 0.7), c + Vector2(q * 0.7, q * 0.7), b, q * 0.24, true)
			ci.draw_line(c + Vector2(q * 0.7, -q * 0.7), c + Vector2(-q * 0.7, q * 0.7), b, q * 0.24, true)
			ci.draw_line(c + Vector2(-q * 0.75, q * 0.25), c + Vector2(-q * 0.25, q * 0.75), b, q * 0.2, true)
			ci.draw_line(c + Vector2(q * 0.75, q * 0.25), c + Vector2(q * 0.25, q * 0.75), b, q * 0.2, true)
		"cara":
			ci.draw_arc(c, q * 0.85, 0, TAU, 20, b, q * 0.2, true)
			ci.draw_circle(c + Vector2(-q * 0.3, -q * 0.2), q * 0.13, b, true, -1.0, true)
			ci.draw_circle(c + Vector2(q * 0.3, -q * 0.2), q * 0.13, b, true, -1.0, true)
			ci.draw_arc(c + Vector2(0, q * 0.05), q * 0.42, PI * 0.15, PI * 0.85, 8, b, q * 0.16, true)
		"visto":
			ci.draw_polyline(PackedVector2Array([c + Vector2(-q * 0.7, 0), c + Vector2(-q * 0.2, q * 0.5), c + Vector2(q * 0.75, -q * 0.5)]), b, q * 0.3, true)
		"rejilla":
			ci.draw_rect(Rect2(c - Vector2(q * 0.75, q * 0.75), Vector2(q * 1.5, q * 1.5)), b)
			for g in [-0.25, 0.25]:
				ci.draw_line(c + Vector2(q * g, -q * 0.75), c + Vector2(q * g, q * 0.75), color, q * 0.12)
				ci.draw_line(c + Vector2(-q * 0.75, q * g), c + Vector2(q * 0.75, q * g), color, q * 0.12)
		"huella":
			ci.draw_circle(c + Vector2(-q * 0.6, -q * 0.35), q * 0.3, b, true, -1.0, true)
			ci.draw_circle(c + Vector2(q * 0.6, -q * 0.35), q * 0.3, b, true, -1.0, true)
			_elipse(ci, c + Vector2(0, q * 0.45), Vector2(q * 0.62, q * 0.5), b)
		"libro":
			fila(ci, Rect2(c - Vector2(q * 0.65, q * 0.85), Vector2(q * 1.3, q * 1.7)), b, q * 0.15)
			for f in [-0.4, 0.0, 0.4]:
				ci.draw_rect(Rect2(c + Vector2(-q * 0.4, q * f - q * 0.07), Vector2(q * 0.8, q * 0.14)), T_TINTA)
		"bolsa":
			fila(ci, Rect2(c + Vector2(-q * 0.75, -q * 0.3), Vector2(q * 1.5, q * 1.1)), b, q * 0.25)
			ci.draw_arc(c + Vector2(0, -q * 0.3), q * 0.4, PI, TAU, 10, b, q * 0.22, true)
		"disco":
			fila(ci, Rect2(c - Vector2(q * 0.75, q * 0.8), Vector2(q * 1.5, q * 1.6)), b, q * 0.12)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.35, q * 0.1), Vector2(q * 0.7, q * 0.5)), T_TINTA)
		"persona":
			ci.draw_circle(c + Vector2(0, -q * 0.35), q * 0.42, b, true, -1.0, true)
			_elipse(ci, c + Vector2(0, q * 0.75), Vector2(q * 0.8, q * 0.5), b)
		"enlace":
			ci.draw_arc(c + Vector2(-q * 0.35, 0), q * 0.45, 0, TAU, 16, b, q * 0.22, true)
			ci.draw_arc(c + Vector2(q * 0.35, 0), q * 0.45, 0, TAU, 16, b, q * 0.22, true)
		"escudo":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -q * 0.9), c + Vector2(q * 0.8, -q * 0.5), c + Vector2(q * 0.7, q * 0.2), c + Vector2(0, q * 0.9), c + Vector2(-q * 0.7, q * 0.2), c + Vector2(-q * 0.8, -q * 0.5)]), b)
		"mapa":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-q * 0.8, -q * 0.5), c + Vector2(-q * 0.25, -q * 0.75), c + Vector2(q * 0.25, -q * 0.5), c + Vector2(q * 0.8, -q * 0.75), c + Vector2(q * 0.8, q * 0.55), c + Vector2(q * 0.25, q * 0.8), c + Vector2(-q * 0.25, q * 0.55), c + Vector2(-q * 0.8, q * 0.8)]), b)
		"aviso":
			ci.draw_rect(Rect2(c + Vector2(-q * 0.14, -q * 0.75), Vector2(q * 0.28, q * 0.95)), b)
			ci.draw_circle(c + Vector2(0, q * 0.6), q * 0.17, b, true, -1.0, true)
		"sol":
			ci.draw_circle(c, q * 0.32, b, true, -1.0, true)
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * q * 0.55, c + Vector2(cos(a), sin(a)) * q * 0.9, b, q * 0.16, true)
		"engranaje":
			for i in 8:
				var ag := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(ag), sin(ag)) * q * 0.5, c + Vector2(cos(ag), sin(ag)) * q * 0.95, b, q * 0.3, true)
			ci.draw_circle(c, q * 0.68, b, true, -1.0, true)
			ci.draw_circle(c, q * 0.28, color, true, -1.0, true)
		"bocadillo":
			fila(ci, Rect2(c + Vector2(-q * 0.85, -q * 0.75), Vector2(q * 1.7, q * 1.15)), b, q * 0.35)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-q * 0.45, q * 0.3), c + Vector2(q * 0.15, q * 0.3), c + Vector2(-q * 0.5, q * 0.85)]), b)
			for g3 in [-0.4, 0.0, 0.4]:
				ci.draw_circle(c + Vector2(q * g3, -q * 0.17), q * 0.12, color, true, -1.0, true)
		"movil":
			fila(ci, Rect2(c + Vector2(-q * 0.4, -q * 0.8), Vector2(q * 0.8, q * 1.6)), b, q * 0.18)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.24, -q * 0.55), Vector2(q * 0.48, q * 0.95)), color)
			for lado in [-1.0, 1.0]:
				ci.draw_line(c + Vector2(q * 0.72 * lado, -q * 0.4), c + Vector2(q * 0.72 * lado, q * 0.4), b, q * 0.16, true)
		"mando":
			ci.draw_rect(Rect2(c + Vector2(-q * 0.25, -q * 0.8), Vector2(q * 0.5, q * 1.6)), b)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.8, -q * 0.25), Vector2(q * 1.6, q * 0.5)), b)
		"nota":
			ci.draw_circle(c + Vector2(-q * 0.25, q * 0.5), q * 0.3, b, true, -1.0, true)
			ci.draw_rect(Rect2(c + Vector2(q * 0.0, -q * 0.8), Vector2(q * 0.16, q * 1.3)), b)
			ci.draw_rect(Rect2(c + Vector2(q * 0.0, -q * 0.8), Vector2(q * 0.6, q * 0.18)), b)
		"lapiz":
			ci.draw_line(c + Vector2(-q * 0.6, q * 0.6), c + Vector2(q * 0.55, -q * 0.55), b, q * 0.4, true)
		"cruz":
			fila(ci, Rect2(c - Vector2(q * 0.55, q * 0.85), Vector2(q * 1.1, q * 1.7)), b, q * 0.3)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.1, -q * 0.4), Vector2(q * 0.2, q * 0.8)), color)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.4, -q * 0.1), Vector2(q * 0.8, q * 0.2)), color)
		"cuenco":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-q * 0.85, -q * 0.05), c + Vector2(q * 0.85, -q * 0.05), c + Vector2(q * 0.55, q * 0.75), c + Vector2(-q * 0.55, q * 0.75)]), b)
			for dx in [-0.3, 0.25]:
				ci.draw_line(c + Vector2(q * dx, -q * 0.3), c + Vector2(q * (dx + 0.1), -q * 0.85), b, q * 0.16, true)
		"estrella":
			var pts := PackedVector2Array()
			for i in 10:
				var a := -PI / 2.0 + TAU * i / 10.0
				pts.append(c + Vector2(cos(a), sin(a)) * q * (0.9 if i % 2 == 0 else 0.4))
			ci.draw_colored_polygon(pts, b)
		"salir":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-q * 0.8, 0), c + Vector2(-q * 0.1, -q * 0.6), c + Vector2(-q * 0.1, q * 0.6)]), b)
			ci.draw_rect(Rect2(c + Vector2(-q * 0.15, -q * 0.17), Vector2(q * 0.9, q * 0.34)), b)

static func _elipse(ci: CanvasItem, c: Vector2, r: Vector2, color: Color) -> void:
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 24.0
		pts.append(c + Vector2(cos(a) * r.x, sin(a) * r.y))
	ci.draw_colored_polygon(pts, color)

# ---------------------------------------------------------------- hoja de filas (mochila, misiones)
## Pinta, dentro de r, una lista de filas en tarjetas: [{titulo, sub, cnt, icono: [color, dibujo]}].
## elegida: la fila marcada (-1: ninguna). Si no caben todas, se enseñan las que rodean a la elegida.
## Devuelve el alto que ocuparían todas (para que quien llama sepa cuánto subir la hoja).
static func filas(ci: CanvasItem, r: Rect2, lista: Array, elegida: int = -1, pintar: bool = true) -> float:
	var k := u()
	var tam_t := int(round(16 * k))
	var tam_s := int(round(12.5 * k))
	var hueco := 10.0 * k
	var altos: Array = []
	var total := 0.0
	for f in lista:
		var h := tam_t * 1.4 + 20 * k
		if str(f.get("sub", "")) != "":
			var ancho_sub := r.size.x - 28 * k - (46 * k if f.has("icono") else 0.0) - ((ancho_contador(str(f["cnt"]), int(round(14 * k))) + 12 * k) if str(f.get("cnt", "")) != "" else 0.0)
			h += minf(alto_parrafo_t(str(f["sub"]), ancho_sub, tam_s, 700), tam_s * 1.4 * 3.0)
		altos.append(h)
		total += h + hueco + SOMBRA * k
	if not pintar:
		return total
	# Ventana de filas que caben, con la elegida dentro (se corre hacia abajo lo justo para verla).
	var desde := 0
	if elegida >= 0 and elegida < lista.size():
		var hasta := 0.0
		for i in elegida + 1:
			hasta += altos[i] + hueco + SOMBRA * k
		while desde < elegida and hasta > r.size.y:
			hasta -= altos[desde] + hueco + SOMBRA * k
			desde += 1
	var y := r.position.y
	for i in range(desde, lista.size()):
		var f: Dictionary = lista[i]
		var h: float = altos[i]
		if y + h > r.end.y + 1.0:
			break
		var fr := Rect2(r.position.x, y, r.size.x, h)
		tarjeta(ci, fr, i == elegida)
		var x := fr.position.x + 14 * k
		if f.has("icono") and (f["icono"] as Array).size() == 2:
			icono(ci, Vector2(x + 17 * k, fr.position.y + 10 * k + tam_t * 0.7 + 4 * k), 17 * k, f["icono"][0], f["icono"][1])
			x += 46 * k
		var x_der := fr.end.x - 14 * k
		if str(f.get("cnt", "")) != "":
			x_der -= contador(ci, x_der, fr.position.y + 10 * k + tam_t * 0.7 + 4 * k, str(f["cnt"]), int(round(14 * k))) + 12 * k
		var tt := cabe_t(str(f.get("titulo", "")), tam_t, x_der - x, 14, 900)
		texto_t(ci, Vector2(x, fr.position.y + 8 * k), str(f.get("titulo", "")), tt, T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		if str(f.get("sub", "")) != "":
			parrafo_t(ci, Vector2(x, fr.position.y + 8 * k + tam_t * 1.3), str(f["sub"]), x_der - x, tam_s, LETRA_SUAVE, 700, 3)
		y += h + hueco + SOMBRA * k
	return total

# ---------------------------------------------------------------- hoja de un texto por páginas
## hoja = {titulo, dato, filas: [...], fila_de_pagina: [...], pestanas: [...], pestana_de_pagina: [...]}
## (lo arma quien abre el texto: Principal.ver_mochila, el diario de misiones). La página que se lee marca
## su fila y su pestaña; seguir pasa de página como siempre.

## Alto que pide la hoja entera para un ancho dado (pie: sitio de más abajo, para botones).
static func alto_hoja(h: Dictionary, ancho: float, pie: float = 0.0) -> float:
	var k := u()
	var alto := 27.0 * k + 22 * k * 1.35 + 12 * k + 18 * k + pie
	if not (h.get("pestanas", []) as Array).is_empty():
		alto += 48.0 * k
	alto += filas(null, Rect2(0, 0, ancho - 36.0 * k, 0), h.get("filas", []), -1, false)
	return alto

## Pinta la hoja en r (r.end.y puede salirse por abajo) marcando la página «pagina». pie: alto libre abajo.
static func pinta_hoja(ci: CanvasItem, r: Rect2, h: Dictionary, pagina: int, pie: float = 0.0) -> void:
	var k := u()
	var dentro := hoja(ci, r)
	var y := dentro.position.y + cabecera(ci, dentro, str(h.get("titulo", "")), str(h.get("dato", "")))
	var pest: Array = h.get("pestanas", [])
	if not pest.is_empty():
		var de: Array = h.get("pestana_de_pagina", [])
		var activa: int = de[pagina] if pagina < de.size() else -1
		var hueco := 8.0 * k
		var w := (dentro.size.x - hueco * (pest.size() - 1)) / pest.size()
		for j in pest.size():
			var tam := cabe_t(str(pest[j]), int(round(14 * k)), w - 16 * k, 12)
			pastilla(ci, Rect2(dentro.position.x + j * (w + hueco), y, w, 36 * k), str(pest[j]), tam, j == activa)
		y += 48.0 * k
	var de_f: Array = h.get("fila_de_pagina", [])
	var marcada: int = de_f[pagina] if pagina < de_f.size() else -1
	var vista := Rect2(dentro.position.x, y, dentro.size.x, minf(dentro.end.y, r.end.y) - y - pie)
	filas(ci, vista, h.get("filas", []), marcada)

# ---------------------------------------------------------------- hoja del modo creador (bloques, ayuda, interruptores)
## h = {titulo, sub, filas: [{bloque, titulo, ayuda, icono: [color, dibujo], tipo: "abre" | "interruptor", on, gris}]}
## (la arma Creador.menu). Cada fila es una opción de la lista, en el mismo orden; la última opción («Cerrar») es
## el botón de abajo. La pintan Dialogo (ordenador) y el panel táctil (móvil) con estas dos funciones.

## Reparte la hoja en un ancho: devuelve {piezas: [{que: "titulo"|"sub"|"rotulo"|"fila", r, i, texto}], alto}.
## k: unidades por punto de maqueta (u() encogido si la pantalla es baja). Las y empiezan en 0.
static func creador_plan(h: Dictionary, ancho: float, k: float) -> Dictionary:
	var piezas: Array = []
	var y := 0.0
	var t_tit := int(round(22 * k))
	piezas.append({"que": "titulo", "r": Rect2(0, y, ancho, t_tit * 1.3), "texto": str(h.get("titulo", ""))})
	y += t_tit * 1.3 + 2 * k
	if str(h.get("sub", "")) != "":
		var t_sub := int(round(12.5 * k))
		var a_sub := alto_parrafo_t(str(h["sub"]), ancho, t_sub, 700)
		piezas.append({"que": "sub", "r": Rect2(0, y, ancho, a_sub), "texto": str(h["sub"])})
		y += a_sub + 4 * k
	var bloque := ""
	var filas: Array = h.get("filas", [])
	for i in filas.size():
		var f: Dictionary = filas[i]
		if str(f.get("bloque", "")) != bloque:
			bloque = str(f.get("bloque", ""))
			y += 5 * k
			piezas.append({"que": "rotulo", "r": Rect2(2 * k, y, ancho, 11 * k * 1.4), "texto": bloque})
			y += 11 * k * 1.4 + 5 * k
		var t_ay := int(round(12 * k))
		var a_ay := alto_parrafo_t(str(f.get("ayuda", "")), ancho - (12 + 30 + 10 + 12 + 46) * k, t_ay, 700)
		var alto := 8 * k + int(round(15.5 * k)) * 1.3 + minf(a_ay, t_ay * 1.45 * 2.0) + 8 * k
		piezas.append({"que": "fila", "r": Rect2(0, y, ancho, alto), "i": i})
		y += alto + SOMBRA * k + 6 * k
	return {"piezas": piezas, "alto": y}

## Pinta las piezas del plan con su origen en «origen»; solo las que caben enteras entre y_min e y_max.
## sel: fila elegida (-1 ninguna). apretadas: filas con un dedo encima (se hunden).
static func creador_pinta(ci: CanvasItem, plan: Dictionary, h: Dictionary, origen: Vector2, k: float, sel: int, apretadas: Array = [], y_min: float = -1e9, y_max: float = 1e9) -> void:
	var filas: Array = h.get("filas", [])
	for p in plan["piezas"]:
		var r: Rect2 = p["r"]
		r.position += origen
		if r.position.y < y_min - 0.5 or r.end.y > y_max + 0.5:
			continue
		match str(p["que"]):
			"titulo":
				texto_t(ci, r.position, str(p["texto"]), int(round(22 * k)), T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
			"sub":
				parrafo_t(ci, r.position, str(p["texto"]), r.size.x, int(round(12.5 * k)), T_GRIS, 700)
			"rotulo":
				# rótulo pequeño de bloque, en mayúsculas y con las letras separadas
				var x := r.position.x
				var tam := int(round(11 * k))
				for c in str(p["texto"]).to_upper():
					texto_t(ci, Vector2(x, r.position.y), c, tam, T_GRIS, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
					x += ancho_t(c, tam, 900) + 1.6 * k
			"fila":
				var i: int = p["i"]
				creador_fila(ci, r, filas[i], k, i == sel, apretadas.has(i))

## Una fila: tarjeta con icono redondo, título, línea de ayuda y, a la derecha, «›» o el interruptor.
static func creador_fila(ci: CanvasItem, r: Rect2, f: Dictionary, k: float, elegida: bool, apretada: bool) -> void:
	var gris: bool = f.get("gris", false)
	var s := SOMBRA * k
	var hund := s * 0.75 if apretada else 0.0
	var cara := Rect2(r.position + Vector2(0, hund), r.size)
	var fondo := ELEGIDA if elegida else TARJETA
	if gris:
		fondo = Color("e6e6e0")
	if apretada:
		fondo = fondo.darkened(0.08)
	if elegida:
		ci.draw_style_box(_estilo(TEJA_SUAVE.lerp(FONDO, 0.35), RADIO * k + 3 * k, 0, TEJA_SUAVE), cara.grow(3 * k))  # halo de la fila elegida
	var tinta := T_GRIS if gris else T_TINTA
	caja(ci, cara, fondo, RADIO * k * 0.8, s - hund, BORDE * k, tinta)
	var cy := cara.get_center().y
	var ic: Array = f.get("icono", [])
	if ic.size() == 2:
		icono(ci, Vector2(cara.position.x + 12 * k + 15 * k, cy), 15 * k, Color("b5b5ae") if gris else ic[0], ic[1])
	var x := cara.position.x + (12 + 30 + 10) * k
	var x_der := cara.end.x - 12 * k
	if str(f.get("tipo", "abre")) == "interruptor":
		interruptor(ci, Rect2(x_der - 42 * k, cy - 11.5 * k, 42 * k, 23 * k), bool(f.get("on", false)), k)
	else:
		# «›»
		var c := Vector2(x_der - 10 * k, cy)
		ci.draw_polyline(PackedVector2Array([c + Vector2(-3 * k, -5 * k), c + Vector2(2 * k, 0), c + Vector2(-3 * k, 5 * k)]), tinta if gris else LETRA_SUAVE, 2.4 * k, true)
	var ancho := x_der - 46 * k - x
	var t_tit := cabe_t(str(f.get("titulo", "")), int(round(15.5 * k)), ancho, 12, 900)
	texto_t(ci, Vector2(x, cara.position.y + 7 * k), str(f.get("titulo", "")), t_tit, tinta, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	parrafo_t(ci, Vector2(x, cara.position.y + 7 * k + int(round(15.5 * k)) * 1.3), str(f.get("ayuda", "")), ancho, int(round(12 * k)), T_GRIS if gris else LETRA_SUAVE, 700, 2)

## Interruptor: pastilla con borde de tinta; encendido, oliva con el botón a la derecha; apagado, gris con el botón a la izquierda.
static func interruptor(ci: CanvasItem, r: Rect2, encendido: bool, k: float) -> void:
	ci.draw_style_box(_estilo(OLIVA if encendido else Color("d9d9d2"), r.size.y / 2.0, BORDE * k * 0.9, T_TINTA), r)
	var rad := r.size.y / 2.0 - 2.5 * k
	var c := Vector2((r.end.x - r.size.y / 2.0) if encendido else (r.position.x + r.size.y / 2.0), r.get_center().y)
	ci.draw_circle(c, rad, T_TINTA, true, -1.0, true)
	ci.draw_circle(c, rad - 2.2 * k, BLANCO, true, -1.0, true)
