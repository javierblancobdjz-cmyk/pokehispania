extends Control
## Caja de texto por páginas y, si se le dan, lista de opciones. Emite cerrado(n): opción elegida o -1.

signal cerrado(valor)

const UI = preload("res://codigo/ui.gd")
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")  ## chapa «Cambiar frase» del creador (codigo/cambiar_frase.gd)

var paginas: Array = []
var opciones: Array = []
var cancelable := false
var i := 0
var sel := 0
var extra := {}            ## pistas para el panel táctil: estilo, ids de ataques
var auto := false         ## true: texto que pasa solo (no espera a que se toque nada)
var evita := Rect2()      ## zona que la lista no debe tapar (la ficha en combate): si la taparía, la lista va dentro de la caja, en columnas
const FILAS_REJILLA := 3
var lista_fuera := false  ## true: las opciones las pinta el panel táctil, no la caja
var escena = null         ## Escena (codigo/escena.gd): quien habla sin estar entra andando antes de su página; null = sin escena
var en_escena := false    ## alguien está entrando o saliendo: la caja se esconde y no se atiende a nada
var origen := {}          ## de dónde sale el texto (opcional; lo usa la chapa «Cambiar frase», codigo/cambiar_frase.gd)

# ---- Texto que se escribe poco a poco (D-POKEHISPANIA-TEXTO-POCO-A-POCO, Javier 15-12: «que se vaya escribiendo poco
# a poco según se lee y no te aparezca el cartel de golpe»). La caja entra con un fundido corto desde abajo; luego las
# letras salen una a una, con un respiro en las comas, más en los puntos y más aún en los «...». Tocar mientras se
# escribe pone la página entera (no pasa de página). Con respuestas, la lista sale enseguida y se puede elegir ya.
# Velocidad en Menú → Ajustes → «Velocidad del texto» (lenta, normal, rápida), guardada con la partida.
# En las pruebas sale de golpe, como antes, salvo con --letras=1.
const VELOCIDADES := {"lenta": [18.0, 1.3], "normal": [30.0, 1.0], "rapida": [60.0, 0.5]}  ## letras/s, multiplica las pausas
const NOMBRE_VEL := {"lenta": "lenta", "normal": "normal", "rapida": "rápida"}
const APARECE_SEG := 0.16     ## lo que tarda la caja en entrar
const RESPIRO := 0.06         ## antes de la primera letra de cada página
var de_golpe := false     ## true: esta caja no se escribe poco a poco
var _letras := 0.0        ## letras ya a la vista de la página i
var _espera := 0.0        ## segundos hasta la siguiente letra
var _llena := true        ## la página i ya se ve entera
var _aparece := 1.0       ## 0 → 1: la caja entrando

# Tema común (ui.gd, D-POKEHISPANIA-TEMA-PANELES). La caja y el texto no se mueven de sitio: la chapa
# «Cambiar frase» (codigo/cambiar_frase.gd) copia estas medidas en sus constantes.
const CAJA := Rect2(20, 548, 920, 152)
const TEXTO_POS := Vector2(48, 562)
const TEXTO_ANCHO := 864.0
const TEXTO_TAM := 30
const PESO_TEXTO := 700
const TRIANGULO := Vector2(906, 684)   ## punta del triángulo azul de «seguir»
const FILA := 44.0                      ## alto de cada respuesta en la lista (ordenador)
## extra que cambian el aspecto (no el manejo):
##   titulo, dato   cabecera de la lista cuando no hay pregunta (el menú: «Menú» y «Sitio · hora»)
##   iconos         true: cada opción con su icono redondo (UI.icono_de)
##   hoja           {titulo, dato, filas: [...], fila_de_pagina: [...], pestanas: [...], pestana_de_pagina: [...]}:
##                  las páginas se enseñan como una hoja de filas (mochila, misiones); la página que toca, marcada

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	CambiarFrase.enganchar(self)  # solo con la marca de creador; si no, no hace nada
	_aparece = 0.0 if not paginas.is_empty() and _anima() else 1.0
	modulate.a = _aparece
	_pagina_nueva()

## Antes de enseñar la página i: si quien habla no está, entra en escena (la caja se esconde mientras anda).
func _pagina_nueva() -> void:
	_empezar_pagina()
	if escena == null or opciones.size() > 0 or not escena.necesita(i):
		return
	en_escena = true
	visible = false
	await escena.antes(i)
	visible = true
	en_escena = false
	_aparece = 0.0 if _anima() else 1.0
	modulate.a = _aparece  # la caja vuelve a entrar y la página se escribe desde el principio
	_empezar_pagina()
	queue_redraw()

# ---------------------------------------------------------------- letras poco a poco

## Velocidad elegida en Ajustes: "lenta", "normal" o "rapida".
static func velocidad() -> String:
	var v := str(Partida.datos.get("texto_vel", "normal")) if Partida.datos is Dictionary else "normal"
	return v if VELOCIDADES.has(v) else "normal"

## La siguiente velocidad (para el botón de Ajustes) y cómo se dice.
static func siguiente_velocidad() -> String:
	return {"lenta": "normal", "normal": "rapida", "rapida": "lenta"}[velocidad()]

static func texto_ajuste() -> String:
	return "Velocidad del texto: " + str(NOMBRE_VEL[velocidad()])

## ¿Se escribe y entra con fundido? No en las hojas (mochila, misiones), ni en el modo creador, ni en las pruebas.
func _anima() -> bool:
	if de_golpe or extra.has("hoja") or extra.has("creador"):
		return false
	return not Partida.args.has("prueba") or Partida.args.has("letras")

func _empezar_pagina() -> void:
	_letras = 0.0
	_espera = RESPIRO
	_llena = paginas.is_empty() or not _anima()
	if _llena:
		_letras = float(cuerpo().length())

## Cuántas letras de cuerpo() se ven ya.
func mostradas() -> int:
	return cuerpo().length() if _llena else int(_letras)

## ¿Se ve ya entera la página?
func llena() -> bool:
	return _llena

## Pone la página entera de una vez (al tocar mientras se escribe).
func completar() -> void:
	_llena = true
	_letras = float(cuerpo().length())
	queue_redraw()

## Respiro después de la letra k de t, en segundos a velocidad normal. Al final de la página, ninguno.
static func pausa_tras(t: String, k: int) -> float:
	if k + 1 >= t.length():
		return 0.0
	var c := t[k]
	var sig := t[k + 1]
	var corte := sig in [" ", "\n", "»", ")", "\"", "”", "|"]
	match c:
		"…":
			return 0.55
		".":
			if k >= 2 and t[k - 1] == "." and t[k - 2] == ".":
				return 0.5    # el último de «...»
			if sig == ".":
				return 0.2    # los puntos suspensivos van saliendo despacio
			if not corte:
				return 0.0    # 3.5, www.algo
			var w := k - 1
			while w >= 0 and t[w] != " " and t[w] != "\n":
				w -= 1
			var palabra := t.substr(w + 1, k - w - 1)
			if palabra.length() <= 3 and palabra != "" and palabra[0] == palabra[0].to_upper() and palabra[0] != palabra[0].to_lower():
				return 0.05   # Dra., Sr., Sta.
			return 0.38
		"!", "?":
			return 0.36 if corte else 0.0
		",":
			return 0.14 if corte else 0.0
		";", ":":
			return 0.22 if corte else 0.0
		"—":
			return 0.18
	return 0.0

func _process(dt: float) -> void:
	if not visible or en_escena:
		return
	var redibuja := false
	if _aparece < 1.0:
		_aparece = minf(1.0, _aparece + dt / APARECE_SEG)
		modulate.a = _aparece
		redibuja = true
	elif modulate.a != 1.0:
		modulate.a = 1.0
	if not _llena and _aparece >= 1.0:
		var t := cuerpo()
		var v: Array = VELOCIDADES[velocidad()]
		var lps: float = v[0] * (2.0 if auto else 1.0)
		var mult: float = v[1] * (0.3 if auto else 1.0)
		_espera -= dt
		while _espera <= 0.0 and not _llena:
			var k := int(_letras)
			if k >= t.length():
				_llena = true
				break
			_letras += 1.0
			if t[k] != " " and t[k] != "\n":
				_espera += 1.0 / lps
			_espera += pausa_tras(t, k) * mult
		if int(_letras) >= t.length():
			_llena = true
		redibuja = true
	if redibuja or (_llena and not auto and _anima() and not paginas.is_empty()):
		queue_redraw()  # también el saltito del triángulo de «seguir»

## Párrafo con solo las n primeras letras a la vista, cada una ya en su sitio (las palabras no saltan de línea al
## completarse). Mismo corte de líneas y misma altura que draw_multiline_string (UI.parrafo_t). n < 0: entero.
static func pinta_parcial(ci: CanvasItem, f: Font, pos: Vector2, s: String, ancho: float, tam: int, color: Color, n: int = -1) -> void:
	if n < 0 or n >= s.length():
		ci.draw_multiline_string(f, pos + Vector2(0, tam), s, HORIZONTAL_ALIGNMENT_LEFT, ancho, tam, -1, color)
		return
	var p := TextParagraph.new()
	p.add_string(s, f, tam)
	p.width = ancho
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
	var y := pos.y + tam - p.get_line_ascent(0) if p.get_line_count() > 0 else pos.y
	for l in p.get_line_count():
		var r := p.get_line_range(l)
		if r.x >= n:
			break
		var trozo := s.substr(r.x, mini(r.y, n) - r.x)
		ci.draw_string(f, Vector2(pos.x, y + p.get_line_ascent(l)), trozo.replace("\n", ""), HORIZONTAL_ALIGNMENT_LEFT, -1, tam, color)
		y += p.get_line_size(l).y

## Última página leída: los que entraron se van por donde vinieron y entonces se cierra.
func _cerrar_con_escena() -> void:
	en_escena = true
	visible = false
	await escena.final()
	en_escena = false
	cerrado.emit(-1)

func _ultima() -> bool:
	return i >= paginas.size() - 1

func entrada(a: String) -> void:
	if auto or en_escena:
		return
	if not _llena and (a == "aceptar" or a == "cancelar") and not (not opciones.is_empty() and _ultima()):
		completar()  # tocar mientras se escribe: la página entera, sin pasar
		return
	if not opciones.is_empty() and _ultima():
		var n := opciones.size()
		if str(extra.get("estilo", "")) == "ataques" and a == "menu":
			# «?» con teclado (D-POKEHISPANIA-MENU-ATAQUES): cuenta el ataque marcado, sin elegirlo ni gastar el turno
			if extra.has("_ayuda_txt"):
				extra.erase("_ayuda_txt")
			else:
				_pon_ayuda_ataque()
			queue_redraw()
			return
		match a:
			"arriba":
				sel = (sel - 1 + n) % n
			"abajo":
				sel = (sel + 1) % n
			"derecha":
				if _en_rejilla() and sel + FILAS_REJILLA < n:
					sel += FILAS_REJILLA
			"izquierda":
				if _en_rejilla() and sel - FILAS_REJILLA >= 0:
					sel -= FILAS_REJILLA
			"aceptar":
				cerrado.emit(sel)
			"cancelar":
				if cancelable:
					cerrado.emit(-1)
		if extra.has("_ayuda_txt"):
			_pon_ayuda_ataque()  # al mover la marca, cuenta el nuevo
	elif a == "aceptar" or a == "cancelar":
		if _ultima():
			if escena != null and opciones.is_empty() and escena.hay_final():
				_cerrar_con_escena()
			else:
				cerrado.emit(-1)
		else:
			i += 1
			_pagina_nueva()
	queue_redraw()

func _pon_ayuda_ataque() -> void:
	var ids: Array = extra.get("ids", [])
	if sel >= 0 and sel < ids.size():
		extra["_ayuda_txt"] = load("res://codigo/alimana.gd").frase_ataque(str(ids[sel]))
	else:
		extra.erase("_ayuda_txt")

func _rect_lista() -> Rect2:
	if _viejo():
		var w := 0.0
		for o in opciones:
			w = max(w, UI.ancho_texto(str(o), 28))
		w += 84
		var h := opciones.size() * 42.0 + 30
		return Rect2(940 - w, (548 - h - 8) if not paginas.is_empty() else 20.0, w, h)
	return _rect_lista_t()

## Lista de respuestas del tema: tarjeta a la derecha, encima de la caja de texto (o arriba si no hay pregunta).
func _rect_lista_t() -> Rect2:
	var k := UI.u()
	var w := 0.0
	for o in opciones:
		w = maxf(w, UI.ancho_t(str(o), 28))
	w += 88.0 + (44.0 if extra.get("iconos", false) else 0.0)
	var cab := 0.0
	if str(extra.get("titulo", "")) != "":
		cab = 56.0
		w = maxf(w, UI.ancho_t(str(extra["titulo"]), 34, 900) + UI.ancho_t(str(extra.get("dato", "")), 20) + 60.0)
	var h := opciones.size() * FILA + 16.0 * k + cab
	var y := (CAJA.position.y - h - 14.0 - UI.SOMBRA * k) if not paginas.is_empty() else 20.0
	return Rect2(940 - w, y, w, h)

## Aspecto de antes: en combate (la pantalla de combate queda fuera del tema) y en la rejilla de la ficha.
func _viejo() -> bool:
	var P = get_tree().current_scene if is_inside_tree() else null
	if P == null or P.get("pila") == null:
		return false
	for n in P.pila:
		if n.has_method("saltar_entrada"):
			return true  # Combate o CombateRed
	return false

## Quien habla: «Dra. Blanco» si la página empieza por «Dra. Blanco: …», como en CambiarFrase._quien, pero
## dejando el punto de «Dra.» y quitando lo que es una frase y no un nombre («Parque del Príncipe. Horario: …»,
## «Una foto de boda: …»): hasta tres palabras, sin «. », sin ¡ ¿ ( «, y que no empiece por Un/Una/No. "" si no.
static func quien(t: String) -> String:
	var dos := t.find(": ")
	if t.begins_with("Una voz ") and dos > 0 and dos <= 34:
		return t.substr(0, dos)  # «Una voz desde lo alto del árbol: …»: de quien habla y no se ve, sí es un nombre
	if dos <= 0 or dos > 28:
		return ""
	var n := t.substr(0, dos)
	for malo in ["¡", "¿", "(", "«", ","]:
		if n.contains(malo):
			return ""
	var palabras := n.split(" ")
	for j in palabras.size() - 1:
		if palabras[j].ends_with(".") and palabras[j].length() > 4:
			return ""  # «Parque del Príncipe. Horario»: frase, no nombre (vale «Dra.», «Sr.»)
	if n.ends_with(".") or palabras.size() > 3 or palabras[0] in ["Un", "Una", "No", "Atajo"]:
		return ""
	return n

## Lo que dice la página que se ve, sin el nombre si va en la pestaña.
func cuerpo() -> String:
	if paginas.is_empty():
		return ""
	var t := str(paginas[i])
	if _viejo():
		return t
	var n := quien(t)
	return t.substr(n.length() + 2) if n != "" else t

## La letra con que se pinta el texto (la chapa «Cambiar frase» la usa para medir).
func letra() -> Font:
	return UI.fuente() if _viejo() else UI.letra(PESO_TEXTO)

## ¿Pinta el panel táctil esta hoja (móvil en vertical)?
func _hoja_en_panel() -> bool:
	return UI.movil() and not _viejo()

## La lista taparía la zona a evitar y cabe en la caja de texto: se pinta ahí dentro, en columnas.
func _en_rejilla() -> bool:
	return evita.has_area() and not lista_fuera and opciones.size() <= FILAS_REJILLA * 2 and _rect_lista().intersects(evita)

## Saltito del triángulo de «seguir» cuando la página ya se ve entera.
func _bote() -> float:
	return -3.0 * absf(sin(Time.get_ticks_msec() / 1000.0 * 3.2))

func _draw() -> void:
	if _aparece < 1.0:
		draw_set_transform(Vector2(0, (1.0 - _aparece) * 18.0))  # la caja sube un poco al entrar
	if _viejo() and UI.movil():
		return  # combate en el móvil en vertical: el texto y las opciones los pinta el panel táctil (maqueta v4)
	if _viejo() or _en_rejilla():
		_draw_viejo()
		return
	var hay_texto := not paginas.is_empty()
	var con_lista := not opciones.is_empty() and _ultima() and not lista_fuera
	if extra.has("hoja") and not (opciones.size() > 0 and _ultima()):
		if not _hoja_en_panel():
			_pinta_hoja()
		return
	if extra.has("creador") and not opciones.is_empty() and _ultima():
		if not lista_fuera:
			_pinta_creador()
		return
	if con_lista and not hay_texto:
		UI.velo(self, Rect2(0, -900, 960, 2520))  # un menú sin pregunta: el mapa se oscurece detrás
	if hay_texto:
		var k := UI.u()
		UI.caja(self, CAJA)
		var t := str(paginas[i])
		var n := quien(t)
		pinta_parcial(self, UI.letra(PESO_TEXTO), TEXTO_POS, cuerpo(), TEXTO_ANCHO, TEXTO_TAM, UI.T_TINTA, mostradas())
		if n != "":
			var voz: bool = escena != null and escena.es_voz(i)   # una llamada: el nombre lleva un teléfono delante
			var rn := UI.pestana_nombre(self, CAJA.position.x + 22.0 * k, CAJA.position.y, ("      " + n) if voz else n, 28 if UI.movil() else 24)
			if voz:
				UI.telefono(self, Vector2(rn.position.x + rn.size.y * 0.62, rn.get_center().y), rn.size.y * 0.3)
		if (not _ultima() or opciones.is_empty()) and not auto and _llena:
			UI.seguir(self, TRIANGULO + Vector2(0, _bote()))
	if con_lista:
		_pinta_lista()

## Respuestas en una tarjeta: la elegida en miel con «▸» (maqueta «Diálogo con respuesta»).
func _pinta_lista() -> void:
	var k := UI.u()
	var r := _rect_lista_t()
	UI.caja(self, r)
	var y := r.position.y + 8.0 * k
	var titulo := str(extra.get("titulo", ""))
	if titulo != "":
		UI.texto_t(self, Vector2(r.position.x + 24, y + 4), titulo, 34, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		UI.texto_t(self, Vector2(r.position.x, y + 16), str(extra.get("dato", "")), 20, UI.T_GRIS, r.size.x - 24, HORIZONTAL_ALIGNMENT_RIGHT)
		if extra.has("hoja_campo"):  # la reputación ambiental: hojita y número, junto al título
			var Rep = load("res://codigo/reputacion.gd")
			var xh := r.position.x + 24 + UI.ancho_t(titulo, 34, 900) + 26.0
			Rep.hoja(self, Vector2(xh, y + 26), 28.0, Rep.color())
			UI.texto_t(self, Vector2(xh + 18, y + 10), str(int(extra["hoja_campo"])), 24, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
		y += 56.0
	for o in opciones.size():
		var fr := Rect2(r.position.x + 8.0 * k, y + o * FILA, r.size.x - 16.0 * k, FILA)
		if o == sel:
			UI.fila(self, fr.grow(-1), UI.MIEL)
			UI.marca(self, Vector2(fr.position.x + 18, fr.get_center().y), 28)
		var x := fr.position.x + 36
		if extra.get("iconos", false):
			var ic := UI.icono_de(str(opciones[o]))
			if not ic.is_empty():
				UI.icono(self, Vector2(x + 15, fr.get_center().y), 15, ic[0], ic[1])
			x += 44
		UI.texto_t(self, Vector2(x, fr.get_center().y - 28 * 0.68), str(opciones[o]), 28)

## Hoja del modo creador en el ordenador (en el móvil la pinta el panel táctil): centrada; si no caben todas
## las filas, se corre lo justo para que se vea la elegida. «Cerrar» (la última opción), fijo abajo.
func _pinta_creador() -> void:
	UI.velo(self, Rect2(0, -900, 960, 2520))
	var h: Dictionary = extra["creador"]
	var k := 1.3
	var r := Rect2(190, 14, 580, 720 - 14)
	var dentro := UI.hoja(self, r)
	var plan := UI.creador_plan(h, dentro.size.x, k)
	var alto_cerrar := 34.0 * k
	var y_max := 720.0 - 12.0 - alto_cerrar - UI.SOMBRA * k - 8.0 * k
	var corre := 0.0
	for p in plan["piezas"]:
		if str(p["que"]) == "fila" and int(p["i"]) == sel:
			corre = clampf((p["r"] as Rect2).end.y + UI.SOMBRA * k + dentro.position.y - y_max, 0.0, maxf(0.0, float(plan["alto"]) + dentro.position.y - y_max))
	UI.creador_pinta(self, plan, h, dentro.position - Vector2(0, corre), k, sel, [], dentro.position.y, y_max)
	var rc := Rect2(dentro.position.x, 720.0 - 12.0 - alto_cerrar - UI.SOMBRA * k, dentro.size.x, alto_cerrar)
	var en_cerrar := sel == opciones.size() - 1
	UI.caja(self, rc, UI.MIEL if en_cerrar else UI.TARJETA, -1.0, UI.SOMBRA * k, UI.BORDE * k)
	UI.texto_t(self, Vector2(rc.position.x, rc.get_center().y - 22 * 0.68), str(opciones.back()) if not opciones.is_empty() else "Cerrar", 22, UI.T_TINTA, rc.size.x, HORIZONTAL_ALIGNMENT_CENTER, 900)

## Hoja de filas en el ordenador (en el móvil la pinta el panel táctil): sube desde abajo, centrada.
func _pinta_hoja() -> void:
	UI.velo(self, Rect2(0, -900, 960, 2520))
	var h := UI.alto_hoja(extra["hoja"], 700.0, 30.0)
	var arriba := maxf(30.0, 720.0 - h)
	var r := Rect2(130, arriba, 700, 720.0 - arriba)
	UI.pinta_hoja(self, r, extra["hoja"], i, 30.0)
	if not auto:
		UI.seguir(self, Vector2(r.end.x - 40, r.end.y - 14))

func _draw_viejo() -> void:
	var hay_texto := not paginas.is_empty()
	if not opciones.is_empty() and _ultima() and _en_rejilla():
		UI.panel(self, Rect2(20, 548, 920, 152))
		for k in opciones.size():
			var p := Vector2(48 + (k / FILAS_REJILLA) * 448, 562 + (k % FILAS_REJILLA) * 42)
			if k == sel:
				UI.cursor(self, p + Vector2(0, 7))
			UI.texto(self, p + Vector2(30, 0), str(opciones[k]), 28)
		if str(extra.get("_ayuda_txt", "")) != "":
			UI.panel(self, Rect2(20, 392, 920, 150))  # lo que hace el ataque marcado (tecla del menú)
			UI.parrafo(self, Vector2(44, 404), str(extra["_ayuda_txt"]), 872, 24)
		return
	if hay_texto:
		UI.panel(self, Rect2(20, 548, 920, 152))
		pinta_parcial(self, UI.fuente(), Vector2(48, 562), str(paginas[i]), 864, 30, UI.TINTA, mostradas())
		if (not _ultima() or opciones.is_empty()) and not auto and _llena:
			draw_colored_polygon(PackedVector2Array([Vector2(894, 668), Vector2(918, 668), Vector2(906, 684)]), UI.TINTA)
	if not opciones.is_empty() and _ultima() and not lista_fuera:
		var w := 0.0
		for o in opciones:
			w = max(w, UI.ancho_texto(str(o), 28))
		w += 84
		var h := opciones.size() * 42.0 + 30
		var y := (548 - h - 8) if hay_texto else 20.0
		var x := 940 - w
		UI.panel(self, Rect2(x, y, w, h))
		for k in opciones.size():
			var py := y + 14 + k * 42
			if k == sel:
				UI.cursor(self, Vector2(x + 22, py + 7))
			UI.texto(self, Vector2(x + 52, py), str(opciones[k]), 28)
