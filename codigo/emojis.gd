extends RefCounted
## Emojis de la charla (D-POKEHISPANIA-TECLADO-CHARLA, 15-12-2026). La letra del juego no los trae y el navegador no
## presta los del teléfono, así que saldrían cuadrados: aquí cada uno es un dibujo propio de 16 × 16 (arte/emojis/).
## En el texto viajan como el emoji de verdad. Para medir y partir líneas se añade a la letra del juego una letra
## pequeña con huecos de su ancho (instalar); el dibujo se pinta encima con pintar_en().

const LISTA := {
	"🦊": "zorro", "🐗": "jabali", "🦅": "aguila", "🐢": "tortuga", "🐟": "pez", "🍒": "cerezas", "🌳": "arbol", "🏰": "castillo",
	"😀": "sonrisa", "😂": "risa", "😮": "sorpresa", "😢": "pena", "😡": "enfado", "👍": "pulgar_si", "👎": "pulgar_no", "❤": "corazon",
	"📍": "sitio",
}
const LADO := 16

static var _letra: FontFile

static func instalar() -> void:
	if _letra != null:
		return
	var f := FontFile.new()
	f.fixed_size = LADO
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	var s := Vector2i(LADO, 0)
	f.set_cache_ascent(0, LADO, 14.0)
	f.set_cache_descent(0, LADO, 3.0)
	f.set_texture_image(0, s, 0, Image.create(LADO, LADO, false, Image.FORMAT_RGBA8))
	for e in LISTA:
		_hueco(f, str(e).unicode_at(0), 19.0)
	_hueco(f, 0xFE0F, 0.0)   # el signo invisible que algunos teléfonos ponen detrás del corazón
	_letra = f
	var base := ThemeDB.fallback_font
	base.allow_system_fallback = false   # en el Mac, lo mismo que en el navegador: sin emojis prestados del sistema
	var otras := base.fallbacks
	otras.append(f)
	base.fallbacks = otras

static func _hueco(f: FontFile, letra: int, ancho: float) -> void:
	var s := Vector2i(LADO, 0)
	f.set_glyph_advance(0, LADO, letra, Vector2(ancho, 0))
	f.set_glyph_size(0, s, letra, Vector2(LADO, LADO))
	f.set_glyph_uv_rect(0, s, letra, Rect2(0, 0, LADO, LADO))
	f.set_glyph_texture_idx(0, s, letra, 0)

static func tiene(s: String) -> bool:
	for e in LISTA:
		if s.contains(e):
			return true
	return false

static func textura(emoji: String) -> Texture2D:
	return Arte.textura("emojis/" + str(LISTA[emoji])) if LISTA.has(emoji) else null

## Quita lo que la letra del juego no sabe pintar (un emoji que no es de los nuestros): mejor nada que un cuadrado.
static func sin_cuadrados(s: String) -> String:
	instalar()
	var r := ""
	for c in s:
		if ThemeDB.fallback_font.has_char(c.unicode_at(0)):
			r += c
	r = r.strip_edges()
	return r if r != "" or s.strip_edges() == "" else "(emoji)"

## El dibujo, centrado en c y a tamaño de punto entero.
static func pintar(ci: CanvasItem, c: Vector2, emoji: String, lado: float) -> void:
	var tex := textura(emoji)
	if tex == null:
		return
	var l := maxf(1.0, roundf(lado / LADO)) * LADO
	ci.draw_texture_rect(tex, Rect2((c - Vector2(l, l) / 2.0).round(), Vector2(l, l)), false)

## Pinta los emojis de un párrafo ya pintado con draw_multiline_string (misma esquina, ancho, tamaño y corte).
static func pintar_en(ci: CanvasItem, pos: Vector2, s: String, ancho: float, tam: int, alin: int, corte: int) -> void:
	if _letra == null or not tiene(s):
		return
	var p := TextParagraph.new()
	p.alignment = alin as HorizontalAlignment
	p.break_flags = corte
	p.width = ancho
	p.add_string(s, ThemeDB.fallback_font, tam)
	var ts := TextServerManager.get_primary_interface()
	var mias := _letra.get_rids()
	var y := pos.y
	for i in p.get_line_count():
		var x := pos.x
		if ancho > 0.0 and alin == HORIZONTAL_ALIGNMENT_CENTER:
			x += (ancho - p.get_line_width(i)) / 2.0
		elif ancho > 0.0 and alin == HORIZONTAL_ALIGNMENT_RIGHT:
			x += ancho - p.get_line_width(i)
		for g in ts.shaped_text_get_glyphs(p.get_line_rid(i)):
			var av: float = float(g["advance"]) * int(g["repeat"])
			if av > 0.0 and g["font_rid"] in mias:
				pintar(ci, Vector2(x + av / 2.0, y + p.get_line_ascent(i) - tam * 0.36), String.chr(int(g["index"])), tam * 1.06)
			x += av
		y += p.get_line_size(i).y
