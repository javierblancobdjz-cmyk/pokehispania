extends Control
## «ESTO ESTÁ MAL»: el creador ve algo mal en la beta, toca el botón rojo de arriba a la derecha del mapa (o F8 en
## ordenador), el juego se para, saca una foto de la pantalla y abre un cuadro con la foto, una línea automática
## (mapa, casilla, hora, sello de la beta) y un campo para escribir qué pasa. Tocar la foto marca dónde con un círculo.
## «Mandar al Mac» lo apunta en el servidor (pkh_nota_enviar, tipo «mal»); el Mac lo atiende y el creador lo sigue en
## Panel de la beta → «Tus notas».
##
## Es un MODELO para copiarlo a otras apps (p. ej. SAB). Está partido en bloques, de arriba abajo:
##
##   1. LO QUE CAMBIA DE UNA APP A OTRA  rótulos, tecla, tamaño de la foto, quién puede y qué se cuenta del sitio
##                                      (contexto()). Lo que se usa de quien lo abre (aquí, Principal) va al final.
##   2. LA FOTO                         sacar_foto(): recorta la pantalla, la reduce y la pasa a JPEG en base64.
##   3. EL BOTÓN                        clase Boton: pastilla roja sobre el mapa; también atiende la tecla.
##   4. EL CUADRO                       esta pantalla: reparto, pintado, dedo, ratón y teclado.
##
## El servidor y el tema son los del Panel de la beta (codigo/panel_beta.gd): se llama con PanelBeta.enviar_nota(),
## que pasa por su único punto de llamadas (PanelBeta.servidor en las pruebas), y todos los colores y medidas salen
## de PanelBeta.TEMA. Para otra app: cambiar el bloque 1 y la función del servidor en PanelBeta.FUNCIONES.
##
## SEGURIDAD. Sin la marca de creador que da el servidor (Nube.creador) no hay botón, la tecla no hace nada y no se
## llama a nada (PanelBeta.permiso()). Aquí no hay nombres, claves ni códigos: se mandan el nombre y el PIN con que
## ya se ha entrado y el servidor lo vuelve a comprobar todo.
##
## ENGANCHES (lo único que se toca fuera de este fichero):
##   principal.gd   _ready(): NotaMal.instalar(self)    · _process(): una pantalla con «sobre_el_mapa» deja ver el mapa
##   panel_tactil.gd _draw(): una pantalla con «panel_quieto» deja el panel de botones vacío (el juego está parado)

signal cerrado(valor)   ## el cuadro pide cerrarse
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")

# =====================================================================================================
# 1. LO QUE CAMBIA DE UNA APP A OTRA
# =====================================================================================================

const TIPO := "mal"              ## tipo de nota en el servidor
const TECLA := KEY_F8            ## tecla en ordenador
const FOTO_ANCHO := 480          ## ancho de la foto, en píxeles
const CALIDADES := [0.75, 0.6, 0.45, 0.3, 0.2, 0.1]   ## calidad JPEG: se baja hasta que quepa en PanelBeta.FOTO_MAX
const CERCA := 4                 ## casillas alrededor en que se apunta quién hay
const CERCA_MAX := 6             ## y cuántos como mucho

const TEXTOS := {
	"boton": "Esto está mal",
	"titulo": "Esto está mal",
	"linea": "%s · casilla %d,%d · %s",
	"linea_beta": " · beta %s",
	"linea_version": " · versión %s",
	"sin_foto": "Sin foto: esta pantalla no se ha podido fotografiar.",
	"ayuda": "Toca la foto para marcar dónde. ¿Qué pasa?",
	"ayuda_marcado": "Marcado. Tócala otra vez para moverlo. ¿Qué pasa?",
	"pregunta": "¿Qué pasa? Cuéntalo en una o dos frases.",
	"tocar": "Toca aquí para escribir",
	"teclado": "Intro: mandar  ·  Esc: cancelar",
	"mandar": "Mandar al Mac",
	"cancelar": "Cancelar",
	"pie": "Va con la foto, el mapa, la casilla y la misión en curso. Lo sigues en Panel de la beta → «Tus notas».",
	"enviando": "Enviando al Mac…",
	"enviada": "Enviada al Mac",
	"enviada_texto": "Nota n.º %d. La sigues en Menú → Creador → Panel de la beta → «Tus notas».",
	"enviada_texto_sin_id": "La sigues en Menú → Creador → Panel de la beta → «Tus notas».",
	"vale": "Vale",
}

## ¿Se puede abrir ahora? Con la marca, sin sala de amigos, andando por el mapa sin nada abierto encima.
static func puede(P) -> bool:
	return PanelBeta.permiso() and P != null and P.mundo != null and P.mundo.visible and not P.mundo.bloqueado and P.pila.is_empty()

## Lo que se apunta del momento para que el Mac encuentre el fallo. Todo en datos sencillos (pasa por JSON).
static func contexto(P) -> Dictionary:
	var M = P.mundo
	var c := {}
	c["mapa_nombre"] = str(M.mapa.get("nombre", M.mapa_id))
	c["interior"] = bool(M.mapa.get("interior", false))
	c["dir"] = str(M.dir)
	c["letra"] = M.letra(M.jx, M.jy)
	var v: Vector2i = {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}.get(str(M.dir), Vector2i.ZERO)
	var dx: int = M.jx + v.x
	var dy: int = M.jy + v.y
	var delante := {"x": dx, "y": dy, "letra": M.letra(dx, dy)}
	var o = M.objeto_en(dx, dy)
	if o != null:
		delante["cosa"] = _cosa(o)
	c["delante"] = delante
	# Quién hay cerca (personas, carteles, cosas), del más cerca al más lejos.
	var cerca: Array = []
	for ob in M.mapa.get("objetos", []):
		var d: int = abs(int(ob["x"]) - M.jx) + abs(int(ob["y"]) - M.jy)
		if d <= CERCA and M.objeto_visible(ob) and str(ob.get("oculto", "")) != "si" and str(ob.get("tipo", "")) != "invisible":
			var e := _cosa(ob)
			e["dist"] = d
			cerca.append(e)
	cerca.sort_custom(func(a, b): return int(a["dist"]) < int(b["dist"]))
	c["cerca"] = cerca.slice(0, CERCA_MAX)
	# Misión: la que señala el aviso de misión (id y en qué paso está) y todas las que están en marcha.
	var ps: Dictionary = Misiones.paso_siguiente()
	if not ps.is_empty():
		var m: Dictionary = ps["mision"]
		var e2 := Misiones.estado(str(m["id"]))
		c["mision"] = {"id": str(m["id"]), "titulo": str(m.get("titulo", "")), "paso": e2 if e2 != "" else "por_empezar",
			"va_a": "%s %s,%s" % [ps.get("mapa", ""), ps.get("x", "?"), ps.get("y", "?")]}
	else:
		c["mision"] = null
	var en_marcha: Array = []
	for m2 in Misiones.todas():
		var e3 := Misiones.estado(str(m2["id"]))
		if e3 == "activa" or e3 == "vuelta":
			en_marcha.append("%s:%s" % [m2["id"], e3])
	c["misiones_en_marcha"] = en_marcha
	# Hora del aparato (el juego no tiene reloj propio: la noche sale de esta hora) y versión.
	var t := Time.get_datetime_dict_from_system()
	c["hora"] = "%04d-%02d-%02d %02d:%02d" % [t["year"], t["month"], t["day"], t["hour"], t["minute"]]
	c["noche"] = Datos.es_de_noche()
	c["sello_beta"] = PanelBeta.sello_propio()
	c["beta"] = PanelBeta.es_beta()
	c["manejo"] = Partida.manejo
	c["ventana"] = [int(P.get_viewport().get_visible_rect().size.x), int(P.get_viewport().get_visible_rect().size.y)]
	c["zoom"] = snappedf(float(M.scale.x), 0.01)
	c["corriendo"] = bool(Partida.datos.get("corriendo", false))
	c["fantasma"] = bool(Partida.datos.get("fantasma", false))
	var eq: Array = []
	for ind in Partida.datos.get("equipo", []):
		eq.append("%s %d" % [ind.get("especie", "?"), int(ind.get("nivel", 0))])
	c["equipo"] = eq
	return c

static func _cosa(o: Dictionary) -> Dictionary:
	var e := {"x": int(o["x"]), "y": int(o["y"]), "tipo": str(o.get("tipo", ""))}
	for k in ["id", "nombre", "rotulo"]:
		if str(o.get(k, "")) != "":
			e[k] = str(o[k])
	return e

## La línea automática de arriba del cuadro: «Badajoz · casilla 7,14 · 14-12 00:30 · beta 14-12 00:08».
static func linea_automatica(P) -> String:
	var M = P.mundo
	var t := Time.get_datetime_dict_from_system()
	var s: String = TEXTOS["linea"] % [str(M.mapa.get("nombre", M.mapa_id)), M.jx, M.jy, "%02d-%02d %02d:%02d" % [t["day"], t["month"], t["hour"], t["minute"]]]
	var sello := PanelBeta.sello_propio()
	if sello != "":
		s += (TEXTOS["linea_beta"] if PanelBeta.es_beta() else TEXTOS["linea_version"]) % sello
	return s

## Pone el botón sobre el mapa. Se llama una vez al arrancar (Principal._ready).
static func instalar(P) -> void:
	var b := Boton.new()
	b.P = P
	b.puede = func(): return puede(P)
	b.al_pulsar = func(): empezar(P)
	b.name = "BotonEstoEstaMal"
	P.marco.add_child(b)

## Lo que hace el botón (y la tecla): para el juego, saca la foto, abre el cuadro y espera a que se cierre.
static func empezar(P) -> void:
	if not puede(P):
		return
	var M = P.mundo
	# A mitad de un paso no se para: se espera a que llegue a la casilla (como mucho un segundo).
	for i in 60:
		if not M.moviendo:
			break
		await P.get_tree().process_frame
	if not puede(P) or M.moviendo:
		return
	M.bloqueado = true   # desde aquí nadie anda ni salta ningún encuentro; el botón se esconde
	await P.get_tree().process_frame
	await RenderingServer.frame_post_draw   # un cuadro ya pintado sin el botón
	var foto := sacar_foto(P)
	var c: Control = (load("res://codigo/nota_mal.gd") as GDScript).new()
	c.P = P
	c.foto = foto
	c.linea = linea_automatica(P)
	c.datos_base = {"mapa": str(M.mapa_id), "x": int(M.jx), "y": int(M.jy), "sello_beta": PanelBeta.sello_propio(), "contexto": contexto(P)}
	P.abrir(c)
	await c.cerrado
	P.cerrar(c)
	M.bloqueado = false

# =====================================================================================================
# 2. LA FOTO
# =====================================================================================================

## Foto del mapa tal como se ve (sin el panel de botones de debajo), de FOTO_ANCHO de ancho, en JPEG y base64.
## Devuelve {"b64", "ancho", "alto", "calidad", "bytes"} o {} si no se puede (sin pantalla, p. ej. en las pruebas
## sin ventana). Baja la calidad hasta que quepa en PanelBeta.FOTO_MAX letras.
static func sacar_foto(P) -> Dictionary:
	var vp: Viewport = P.get_viewport()
	var tex := vp.get_texture()
	if tex == null:
		return {}
	var img: Image = tex.get_image()
	if img == null or img.is_empty():
		return {}
	var zona := Rect2(P.marco.position, Vector2(P.marco.size.x, P.marco.size.y - P.solape))  # el mapa que se ve
	var r: Rect2 = vp.get_final_transform() * zona
	var ri := Rect2i(Vector2i(r.position.round()), Vector2i(r.size.round())).intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	if ri.size.x < 16 or ri.size.y < 16:
		return {}
	img = img.get_region(ri)
	img.convert(Image.FORMAT_RGB8)
	var alto := maxi(1, roundi(ri.size.y * float(FOTO_ANCHO) / ri.size.x))
	img.resize(FOTO_ANCHO, alto, Image.INTERPOLATE_BILINEAR)
	for q in CALIDADES:
		var bytes := img.save_jpg_to_buffer(q)
		var b64 := Marshalls.raw_to_base64(bytes)
		if b64.length() <= PanelBeta.FOTO_MAX:
			return {"b64": b64, "ancho": FOTO_ANCHO, "alto": alto, "calidad": q, "bytes": bytes.size(), "imagen": img}
	return {}

# =====================================================================================================
# 3. EL BOTÓN (pastilla roja arriba a la derecha del mapa; también atiende la tecla)
# =====================================================================================================

class Boton extends Control:
	var P
	var puede: Callable        ## ¿se enseña y se puede pulsar ahora?
	var al_pulsar: Callable
	var _apretado := false

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		focus_mode = Control.FOCUS_NONE
		visible = false

	## Medida de la maqueta: en el móvil en vertical, un móvil de 540 de ancho; en ordenador, algo más pequeño.
	func k() -> float:
		return 960.0 / 540.0 if P.panel != null and P.panel.visible else 1.2

	func _process(_d: float) -> void:
		var si: bool = puede.call()
		if si != visible:
			visible = si
			_apretado = false
		if not si:
			return
		var kk := k()
		var tam := PanelBeta._l("menudo", kk)
		var w := roundf(UI.ancho_texto(TEXTOS["boton"], tam) + tam * 1.2 + 34 * kk)
		var h := roundf(tam * 1.3 + 14 * kk) + PanelBeta._m("sombra_boton", kk)
		var y := 16.0
		if P.boton_completa != null and P.boton_completa.visible:
			y = P.boton_completa.position.y - P.marco.position.y + P.boton_completa.size.y + 12.0  # debajo de «pantalla completa»
		var pos := Vector2(P.marco.size.x - 16.0 - w, y)
		if pos != position or Vector2(w, h) != size:
			position = pos
			size = Vector2(w, h)
		queue_redraw()

	func _draw() -> void:
		var kk := k()
		var sombra := PanelBeta._m("sombra_boton", kk)
		var hundido := sombra * 0.5 if _apretado else 0.0
		var cara := Rect2(Vector2(0, hundido), size - Vector2(0, sombra))
		if not _apretado:
			PanelBeta._redonda(self, Rect2(Vector2(0, sombra), cara.size), PanelBeta.TEMA["tinta"], PanelBeta.PILDORA)
		PanelBeta._redonda(self, cara, PanelBeta.TEMA["boton_mal"], PanelBeta.PILDORA, PanelBeta._m("borde", kk), PanelBeta.TEMA["tinta"])
		var tam := PanelBeta._l("menudo", kk)
		var alto_t := UI.fuente().get_height(tam)
		var x := 17.0 * kk
		var y := cara.position.y + (cara.size.y - alto_t) / 2.0
		PanelBeta._icono_nota(self, Rect2(x, y + alto_t * 0.1, alto_t * 0.8, alto_t * 0.8), "mal", kk)
		PanelBeta._parrafo(self, Vector2(x + tam * 1.2, y), TEXTOS["boton"], -1, tam, PanelBeta.TEMA["texto_boton"], true)

	func _gui_input(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			if ev.pressed:
				_apretado = true
			elif _apretado:
				_apretado = false
				if Rect2(Vector2.ZERO, size).has_point(ev.position) and puede.call():
					al_pulsar.call()
			queue_redraw()

	## La tecla (F8). Sin permiso no hace nada.
	func _unhandled_input(ev: InputEvent) -> void:
		if ev is InputEventKey and ev.pressed and not ev.echo and (ev.keycode == TECLA or ev.physical_keycode == TECLA):
			if puede.call():
				get_viewport().set_input_as_handled()
				al_pulsar.call()

# =====================================================================================================
# 4. EL CUADRO
# =====================================================================================================

var P                         ## quien lleva las pantallas
var foto := {}                ## lo que devuelve sacar_foto()
var linea := ""               ## la línea automática
var datos_base := {}          ## mapa, x, y, sello_beta, contexto (sin el punto ni el texto)
var punto = null              ## dónde se ha tocado la foto, en píxeles de la foto: {"x", "y"} o null
var texto := ""
var nota_error := ""
var fase := "nota"            ## nota | enviada
var ocupado := false
var sel_modal := 0            ## 0 = «Mandar al Mac», 1 = «Cancelar»
var id_enviada := -1
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var zona_forzada := Rect2()
var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa (parado) se ve detrás
var panel_quieto := true      ## panel táctil: sin botones mientras está abierto

var _tex_foto: Texture2D
var _editor: TextEdit
var _toque := {"activo": false}

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if foto.has("imagen"):
		_tex_foto = ImageTexture.create_from_image(foto["imagen"])
	if not _con_cuadro_del_navegador():
		_poner_editor.call_deferred()

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

# ---------------------------------------------------------------- lo que hace

func _accion(id: String) -> void:
	if ocupado:
		return
	match id:
		"mandar":
			await mandar()
		"cancelar", "vale":
			_quitar_editor()
			cerrado.emit(0)
		"escribir":
			await _escribir()
	queue_redraw()

## Marca el sitio p (en coordenadas de esta pantalla) de la foto con un círculo y lo apunta en píxeles de la foto.
func tocar_foto(p: Vector2) -> bool:
	var c := _cuadro(plan())
	var r: Rect2 = c["foto"]
	if fase != "nota" or ocupado or not foto.has("b64") or not r.has_point(p):
		return false
	var q := (p - r.position) / r.size
	punto = {"x": clampi(int(q.x * float(foto["ancho"])), 0, int(foto["ancho"]) - 1), "y": clampi(int(q.y * float(foto["alto"])), 0, int(foto["alto"]) - 1)}
	queue_redraw()
	return true

## Manda la nota. Una nota de menos de 3 letras no se manda: se dice en el cuadro.
func mandar() -> void:
	if fase != "nota":
		return
	var t := PanelBeta.limpiar_texto_nota(_texto_escrito())
	if t.length() < PanelBeta.TEXTO_NOTA_MIN:
		nota_error = PanelBeta.mensaje("falta_texto")
		queue_redraw()
		asentado.emit()
		return
	var datos: Dictionary = datos_base.duplicate(true)
	datos["texto"] = t
	var ctx: Dictionary = datos.get("contexto", {})
	ctx["punto"] = punto
	if foto.has("b64"):
		datos["foto"] = foto["b64"]
		ctx["foto"] = {"ancho": foto["ancho"], "alto": foto["alto"], "calidad": foto["calidad"]}
	datos["contexto"] = ctx
	ultimo_envio = datos
	ocupado = true
	nota_error = ""
	queue_redraw()
	var r: Dictionary = await PanelBeta.enviar_nota(TIPO, datos)
	ocupado = false
	if str(r["estado"]) == "ok":
		fase = "enviada"
		id_enviada = int(r.get("id", -1))
		_quitar_editor()
	else:
		nota_error = PanelBeta.mensaje(str(r["estado"]))  # el cuadro sigue abierto, con lo escrito
	queue_redraw()
	asentado.emit()

# ---------------------------------------------------------------- el texto (como la nota del panel)

## En el móvil con navegador se escribe con el cuadro del navegador (Principal.pedir_texto); en lo demás, aquí mismo.
func _con_cuadro_del_navegador() -> bool:
	return OS.has_feature("web") and P != null and P.get("tactil") != null

func _escribir() -> void:
	if fase != "nota" or not _con_cuadro_del_navegador():
		return
	var t: String = await P.pedir_texto(TEXTOS["pregunta"], texto, PanelBeta.TEXTO_NOTA_MAX)
	if t != "":
		poner_texto(t)

## Deja escrito ese texto (lo usan el cuadro del navegador y las pruebas).
func poner_texto(t: String) -> void:
	texto = t.replace("\n", " ").substr(0, PanelBeta.TEXTO_NOTA_MAX)
	nota_error = ""
	if _editor != null:
		_editor.text = texto
	queue_redraw()

func _texto_escrito() -> String:
	return _editor.text if _editor != null else texto

func _poner_editor() -> void:
	if fase != "nota" or _editor != null:
		return
	_editor = TextEdit.new()
	_editor.text = texto
	_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_editor.context_menu_enabled = false
	var k: float = plan()["k"]
	var caja := StyleBoxFlat.new()
	caja.bg_color = PanelBeta.TEMA["blanco"]
	caja.border_color = PanelBeta.TEMA["tinta"]
	caja.set_border_width_all(int(PanelBeta._m("borde", k)))
	caja.set_corner_radius_all(int(PanelBeta._m("radio_campo", k)))
	caja.set_content_margin_all(roundf(10 * k))
	for estado in ["normal", "focus", "read_only"]:
		_editor.add_theme_stylebox_override(estado, caja)
	for c in ["font_color", "caret_color", "font_selected_color"]:
		_editor.add_theme_color_override(c, PanelBeta.TEMA["tinta"])
	_editor.add_theme_color_override("selection_color", PanelBeta.TEMA["halo"])
	_editor.text_changed.connect(_al_escribir)
	_editor.gui_input.connect(_tecla_editor)
	add_child(_editor)
	_colocar_editor()
	_editor.grab_focus.call_deferred()

func _quitar_editor() -> void:
	if _editor != null:
		texto = _editor.text
		_editor.queue_free()
		_editor = null

func _colocar_editor() -> void:
	if _editor == null:
		return
	var pl := plan()
	var r: Rect2 = _cuadro(pl)["campo"]
	_editor.position = r.position
	_editor.size = r.size
	_editor.add_theme_font_size_override("font_size", PanelBeta._l("campo", float(pl["k"])))

func _al_escribir() -> void:
	var t := _editor.text
	var limpio := t.replace("\n", " ").substr(0, PanelBeta.TEXTO_NOTA_MAX)
	if limpio != t:
		var col := mini(_editor.get_caret_column(), limpio.length())
		_editor.text = limpio
		_editor.set_caret_line(0)
		_editor.set_caret_column(col)
	nota_error = ""
	queue_redraw()

func _tecla_editor(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_editor.accept_event()
			_accion("mandar")
		elif ev.keycode == KEY_ESCAPE:
			_editor.accept_event()
			_accion("cancelar")

# ---------------------------------------------------------------- teclado, dedo y ratón

func entrada(a: String) -> void:
	if ocupado:
		return
	match fase:
		"nota":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("mandar" if sel_modal == 0 else "cancelar")
				"cancelar": _accion("cancelar")
		"enviada":
			if a in ["aceptar", "cancelar", "menu"]:
				_accion("vale")
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba() or not (ev is InputEventMouseButton) or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = make_input_local(ev).position
	if ev.pressed:
		_toque = {"activo": true, "zona": zona_en(pos)}
		if _toque["zona"] != "":
			get_viewport().set_input_as_handled()
	elif _toque["activo"]:
		_toque["activo"] = false
		var z := str(_toque["zona"])
		if z != "" and zona_en(pos) == z:
			get_viewport().set_input_as_handled()
			if z == "foto":
				tocar_foto(pos)
			else:
				_accion(z)

## Qué se puede tocar ahora: [{"id", "r"}] en coordenadas de esta pantalla.
func zonas() -> Array:
	var c := _cuadro(plan())
	var res: Array = []
	if fase == "nota":
		if foto.has("b64"):
			res.append({"id": "foto", "r": c["foto"]})
		if _editor == null:
			res.append({"id": "escribir", "r": c["campo"]})
		res.append({"id": "mandar", "r": c["mandar"]})
		res.append({"id": "cancelar", "r": c["cancelar"]})
	else:
		res.append({"id": "vale", "r": c["vale"]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
	return ""

## Para las pruebas: pulsa esa zona como lo haría un dedo (la foto, en su centro). false si no está a la vista.
func pulsar_zona(id: String) -> bool:
	if ocupado:
		return false
	for z in zonas():
		if str(z["id"]) == id:
			if id == "foto":
				tocar_foto((z["r"] as Rect2).get_center())
			else:
				_accion(id)
			return true
	return false

# ---------------------------------------------------------------- reparto

## El trozo de mapa que se ve, en las unidades de esta pantalla (960 de ancho; en el móvil en vertical, más alto).
func zona() -> Rect2:
	if zona_forzada.size != Vector2.ZERO:
		return zona_forzada
	var arriba := 0.0
	var capa := get_parent()
	if capa is Control:
		arriba = -(capa as Control).position.y
	var alto := 720.0
	if P != null and P.get("marco") != null:
		alto = P.marco.size.y - P.solape
	return Rect2(0, arriba, 960, alto)

func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	return {"z": z, "alta": alta, "k": 960.0 / 540.0 if alta else 1.2}

## Dónde va cada cosa del cuadro. La foto se encoge lo que haga falta para que todo quepa.
func _cuadro(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var c := {"xi": x + px, "wi": wi}
	if fase == "enviada":
		var y0 := 6 + roundf(18 * k)
		c["y_titulo"] = y0
		y0 += PanelBeta._alto(TEXTOS["enviada"], wi, PanelBeta._l("cuadro", k)) + roundf(8 * k)
		c["y_texto"] = y0
		y0 += PanelBeta._alto(_texto_enviada(), wi, PanelBeta._l("cuerpo", k)) + roundf(14 * k)
		c["y_botones"] = y0
		var alto_b0 := roundf(46 * k)
		y0 += alto_b0 + roundf(18 * k) + 6
		var arriba0 := z.position.y + maxf(10.0, floorf((z.size.y - y0) / 2.0))
		c["caja"] = Rect2(x, arriba0, w, y0)
		for clave in ["y_titulo", "y_texto", "y_botones"]:
			c[clave] = float(c[clave]) + arriba0
		c["vale"] = Rect2(x + px + wi / 4.0, float(c["y_botones"]), wi / 2.0, alto_b0)
		return c
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += PanelBeta._alto(TEXTOS["titulo"], wi, PanelBeta._l("cuadro", k)) + roundf(2 * k)
	c["y_linea"] = y
	y += PanelBeta._alto(linea, wi, PanelBeta._l("menudo", k)) + roundf(8 * k)
	var y_foto := y
	y += roundf(8 * k)
	c["y_ayuda"] = y
	y += PanelBeta._alto(TEXTOS["ayuda_marcado"], wi, PanelBeta._l("cuerpo", k)) + roundf(8 * k)
	var alto_campo := roundf((96 if pl["alta"] else 70) * k)
	if _editor == null and texto != "":
		alto_campo = clampf(PanelBeta._alto(texto, wi - 2 * (4 + roundf(10 * k)), PanelBeta._l("campo", k)) + 2 * (4 + roundf(10 * k)), alto_campo, roundf(200 * k))
	c["y_campo"] = y
	y += alto_campo + roundf(4 * k)
	c["y_cuenta"] = y
	y += PanelBeta._l("menudo", k) * 1.3 + roundf(6 * k)
	if nota_error != "":
		c["y_error"] = y
		y += PanelBeta._alto(nota_error, wi, PanelBeta._l("nota", k)) + roundf(8 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(8 * k)
	c["y_pie"] = y
	y += PanelBeta._alto(TEXTOS["pie"], wi, PanelBeta._l("menudo", k)) + roundf(18 * k) + 6
	# La foto: todo el ancho si cabe; si no, lo que quede de alto (y centrada).
	var sobra := z.size.y - 20.0 - y
	var alto_f := roundf(40 * k)
	var ancho_f := wi
	if foto.has("b64"):
		alto_f = minf(wi * float(foto["alto"]) / float(foto["ancho"]), maxf(roundf(120 * k), sobra))
		ancho_f = alto_f * float(foto["ancho"]) / float(foto["alto"])
	y += alto_f
	var arriba := z.position.y + maxf(10.0, floorf((z.size.y - y) / 2.0))
	c["caja"] = Rect2(x, arriba, w, y)
	c["foto"] = Rect2(x + px + (wi - ancho_f) / 2.0, arriba + y_foto, ancho_f, alto_f)
	for clave in ["y_titulo", "y_linea", "y_ayuda", "y_campo", "y_cuenta", "y_error", "y_botones", "y_pie"]:
		if c.has(clave):
			c[clave] = float(c[clave]) + arriba + (alto_f if clave != "y_titulo" and clave != "y_linea" else 0.0)
	c["campo"] = Rect2(x + px, float(c["y_campo"]), wi, alto_campo)
	var ancho_b := (wi - roundf(10 * k)) / 2.0
	c["mandar"] = Rect2(x + px, float(c["y_botones"]), ancho_b, alto_b)
	c["cancelar"] = Rect2(x + px + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

func _texto_enviada() -> String:
	return TEXTOS["enviada_texto"] % id_enviada if id_enviada >= 0 else TEXTOS["enviada_texto_sin_id"]

# ---------------------------------------------------------------- pintar (todo sale de PanelBeta.TEMA)

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro(pl)
	draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
	PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	if fase == "enviada":
		PanelBeta._visto(self, Vector2(xi, float(c["y_titulo"]) + PanelBeta._l("cuadro", k) * 0.15), PanelBeta._l("cuadro", k) * 0.9, T["oliva"])
		PanelBeta._parrafo(self, Vector2(xi + PanelBeta._l("cuadro", k) * 1.2, c["y_titulo"]), TEXTOS["enviada"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
		PanelBeta._parrafo(self, Vector2(xi, c["y_texto"]), _texto_enviada(), wi, PanelBeta._l("cuerpo", k), T["tinta"])
		PanelBeta._boton(self, c["vale"], T["boton_vale"], TEXTOS["vale"], k, true)
		return
	PanelBeta._parrafo(self, Vector2(xi, c["y_titulo"]), TEXTOS["titulo"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_linea"]), linea, wi, PanelBeta._l("menudo", k), T["gris"], true)
	var rf: Rect2 = c["foto"]
	if _tex_foto != null:
		draw_texture_rect(_tex_foto, rf, false)
		PanelBeta._redonda(self, rf.grow(PanelBeta._m("borde", k) / 2.0), Color(0, 0, 0, 0), roundf(8 * k), PanelBeta._m("borde", k), T["tinta"])
		if punto != null:
			var cp := rf.position + Vector2(float(punto["x"]) / float(foto["ancho"]), float(punto["y"]) / float(foto["alto"])) * rf.size
			draw_arc(cp, roundf(18 * k), 0, TAU, 48, T["marca_foto"], maxf(2.0, roundf(3 * k)), true)
	else:
		PanelBeta._caja(self, rf, T["franja_corregido"], PanelBeta._m("radio_franja", k), k, 0.0, false)
		PanelBeta._parrafo(self, rf.position + Vector2(roundf(10 * k), (rf.size.y - UI.fuente().get_height(PanelBeta._l("nota", k))) / 2.0), TEXTOS["sin_foto"], rf.size.x - 20 * k, PanelBeta._l("nota", k), T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_ayuda"]), TEXTOS["ayuda_marcado"] if punto != null else (TEXTOS["ayuda"] if foto.has("b64") else TEXTOS["pregunta"]), wi, PanelBeta._l("cuerpo", k), T["tinta"])
	var escrito := _texto_escrito()
	if _editor == null:
		var campo: Rect2 = c["campo"]
		PanelBeta._caja(self, campo, T["blanco"], PanelBeta._m("radio_campo", k), k)
		var dentro := 4 + roundf(10 * k)
		PanelBeta._parrafo(self, campo.position + Vector2(dentro, dentro), TEXTOS["tocar"] if escrito == "" else escrito, campo.size.x - 2 * dentro, PanelBeta._l("campo", k), T["texto_apagado"] if escrito == "" else T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), "%d / %d" % [PanelBeta.limpiar_texto_nota(escrito).length(), PanelBeta.TEXTO_NOTA_MAX], wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
	if _editor != null:
		PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), TEXTOS["teclado"], wi, PanelBeta._l("menudo", k), T["gris"])
	if c.has("y_error"):
		PanelBeta._parrafo(self, Vector2(xi, c["y_error"]), nota_error, wi, PanelBeta._l("nota", k), T["aviso"], true)
	PanelBeta._boton(self, c["mandar"], T["boton_mal"], TEXTOS["mandar"], k, sel_modal == 0)
	PanelBeta._boton(self, c["cancelar"], T["boton_neutro"], TEXTOS["cancelar"], k, sel_modal == 1, false, T["gris"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_pie"]), TEXTOS["enviando"] if ocupado else TEXTOS["pie"], wi, PanelBeta._l("menudo", k), T["gris"])
	_colocar_editor()
