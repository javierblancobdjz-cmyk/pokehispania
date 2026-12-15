extends Control
## CHARLA DEL ACCESO ADELANTADO (D-POKEHISPANIA-CHARLA-ADELANTADO, 15-12-2026).
## Un tablón dentro del juego SOLO para las partidas que el servidor marca con «adelantado: true» y para la de
## creador. Sirve para que Javier avise de novedades (sus avisos van fijados arriba, en amarillo) y para que los
## del acceso hablen entre ellos. No hay mensajes privados, ni fotos, ni enlaces: todo es texto llano, pintado
## letra a letra (nada de BBCode).
## Servidor (ya montado; aquí no hay claves nuevas, se entra con el nombre y el PIN de la partida):
##   pkh_charla_leer(p_nombre, p_pin, p_desde)  -> {estado, creador, ultimo_id, mensajes[], avisos[]}
##   pkh_charla_enviar(p_nombre, p_pin, p_datos {texto, mapa, sitio, aviso}) -> {estado[, hasta]}
##   pkh_charla_moderar(p_nombre, p_pin, p_id, p_accion)   (solo creador)
## Se refresca cada REFRESCO segundos y solo mientras está abierta. El botón que la abre, el globito con los
## mensajes nuevos y la tira del aviso están en codigo/acceso.gd.
## En el móvil se escribe con el teclado del juego (codigo/teclado.gd), que sale al tocar el campo y ocupa la franja
## de los botones; en ordenador, con el teclado de verdad (D-POKEHISPANIA-TECLADO-CHARLA, 15-12).

signal cerrado(valor)
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Teclado = preload("res://codigo/teclado.gd")
const Emojis = preload("res://codigo/emojis.gd")

const TEXTO_MAX := 200
const REFRESCO := 10.0        ## segundos entre lectura y lectura, con la charla abierta
const MANTENER := 0.55        ## segundos con el dedo quieto sobre un mensaje para abrir su menú (creador)
const ACCIONES := ["a_sugerencias", "borrar", "callar", "descallar", "desfijar"]

const TEXTOS := {
	"titulo": "Charla · acceso adelantado",
	"volver": "Volver",
	"modo_mensaje": "Mensaje",
	"modo_aviso": "Aviso fijado",
	"aviso_de": "%s · aviso",
	"tu": "%s (tú)",
	"normas": "Hasta 200 letras · 1 mensaje cada 3 s · 200 al día · sin teléfonos ni direcciones",
	"normas_aviso": "Aviso fijado: sale arriba, en amarillo, a todos los del acceso.",
	"hueco": "Escribe a los del acceso…",
	"hueco_aviso": "Escribe el aviso…",
	"queda": "QUEDA %d · 1 cada 3 s",
	"queda_aviso": "QUEDA %d · aviso fijado: sale arriba, en amarillo, a todos los del acceso",
	"enviar": "Enviar",
	"cargando": "Abriendo la charla…",
	"vacio": "Todavía no ha escrito nadie. Estrena tú la charla.",
	"menu_titulo": "%s · %s",
	"a_sugerencias": "Pasar a sugerencias",
	"borrar": "Borrar mensaje",
	"callar": "Callar a %s 1 día",
	"descallar": "Dejar hablar a %s",
	"desfijar": "Quitar el aviso fijado",
	"nada": "Nada",
	"menu_pie": "«Pasar a sugerencias» lo copia a Panel de la beta › Jugadores con su sitio. Lo borrado desaparece para todos.",
}

## Lo que se le dice al jugador según conteste el servidor al enviar o al abrir.
const FRASES := {
	"corto": "Escribe algo antes de enviar.",
	"largo": "Es demasiado largo: caben 200 letras.",
	"espera": "Espera tres segundos entre un mensaje y otro.",
	"cupo": "Por hoy ya has escrito bastante. Mañana más.",
	"callado": "Javier te ha quitado la palabra hasta el %s. Puedes seguir leyendo.",
	"callado_sin_fecha": "Javier te ha quitado la palabra un rato. Puedes seguir leyendo.",
	"no_adelantado": "Esta partida no tiene el acceso adelantado: la charla es solo para quien lo tiene.",
	"pin": "El servidor no reconoce el PIN de esta partida. Entra otra vez con tu nombre y tu PIN.",
	"bloqueada": "Esta partida está bloqueada por demasiados PIN fallados. Díselo a Javier.",
	"nuevo": "Esta partida no está guardada en internet. Guárdala primero con nombre y PIN.",
	"datos": "Esta partida no está guardada en internet. Guárdala primero con nombre y PIN.",
	"sin_conexion": "No hay conexión. Lo que has escrito sigue aquí: prueba otra vez.",
	"otro": "No se ha podido. Prueba otra vez dentro de un rato.",
}

## Lo que se le dice al creador después de moderar.
const FRASES_MODERAR := {
	"a_sugerencias": "Copiado a Panel de la beta › Jugadores.",
	"borrar": "Mensaje borrado para todos.",
	"callar": "No podrá escribir en un día.",
	"descallar": "Ya puede escribir otra vez.",
	"desfijar": "Aviso quitado de arriba.",
	"no_existe": "Ese mensaje ya no está.",
	"no_creador": "Eso solo lo puede hacer la cuenta de creador.",
}

var P                         ## quien lleva las pantallas
var mapa := ""                ## dónde está el jugador (id del mapa), se pone solo
var sitio := ""               ## y su nombre legible
var fase := "cargando"        ## cargando | charla | menu | cerrada (sin acceso: solo el mensaje y «Volver»)
var soy_creador := false
var mensajes: Array = []      ## [{id, autor, texto, mapa, sitio, aviso, creada}], del más viejo al más nuevo
var avisos: Array = []        ## hasta 3 avisos fijados, el más nuevo primero
var ultimo_id := 0
var texto := ""
var nota_error := ""          ## en teja, encima del campo
var nota_bien := ""           ## en gris (lo que ha hecho el creador)
var motivo := ""              ## fase «cerrada»: por qué no se puede entrar
var ocupado := false
var como_aviso := false       ## creador: lo siguiente que se envíe va como aviso fijado
var desplazo := 0.0           ## cuánto se ha subido la lista (0 = pegada abajo, a lo último)
var elegido := -1             ## menú del creador: sobre qué mensaje
var foco_menu := 0
var lecturas := 0             ## cuántas veces se ha leído (para las pruebas)
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var zona_forzada := Rect2()
var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa (parado) se ve detrás
var panel_quieto := true      ## panel táctil: sin botones mientras está abierta

var _editor: TextEdit
var teclado: Control           ## el teclado del juego (solo con pantalla táctil); visible = escribiendo
var escribiendo := false
var cursor := 0                ## detrás de qué letra va el cursor (con el teclado del juego)
var _desde := 0                ## primera letra que se ve en el campo
var _lienzo: Control          ## la lista, recortada a su hueco
var _velo: Control            ## el menú del creador, por encima de todo
var _toque := {"activo": false}
var _reloj := 0.0

## Abre la charla y espera a que se cierre.
static func abrir(P_, mapa_: String, sitio_: String) -> void:
	var p: Control = (load("res://codigo/charla.gd") as GDScript).new()
	p.P = P_
	p.mapa = mapa_
	p.sitio = sitio_
	P_.abrir(p)
	await p.cerrado
	P_.cerrar(p)

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo = Control.new()
	_lienzo.clip_contents = true
	_lienzo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lienzo.draw.connect(_pintar_lista)
	add_child(_lienzo)
	_velo = Control.new()
	_velo.set_anchors_preset(Control.PRESET_FULL_RECT)
	_velo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_velo.z_index = 1
	_velo.draw.connect(func(): _pintar_menu(_velo))
	add_child(_velo)
	Emojis.instalar()
	if _tactil():
		teclado = Teclado.new()
		teclado.P = P
		teclado.visible = false
		teclado.rotulo_enviar = TEXTOS["enviar"]
		teclado.frases = frases_rapidas()
		teclado.escribe.connect(meter)
		teclado.cambia.connect(func(s: String):
			quitar()
			meter(s))
		teclado.borra.connect(quitar)
		teclado.envia.connect(func(): _accion("enviar"))
		P.tactil.add_child(teclado)
	leer.call_deferred()

func _exit_tree() -> void:
	if teclado != null and is_instance_valid(teclado):
		teclado.queue_free()
	teclado = null

## Las frases de la fila de arriba del teclado. «Aquí estoy» pone el sitio donde se está.
func frases_rapidas() -> Array:
	return [
		{"rotulo": "📍 Aquí estoy", "texto": "📍 Estoy en %s" % sitio if sitio != "" else "📍 Aquí estoy"},
		{"rotulo": "¿Dónde está…?", "texto": "¿Dónde está "},
		{"rotulo": "¡Vamos!", "texto": "¡Vamos!"},
		{"rotulo": "Me he atascado", "texto": "Me he atascado"},
		{"rotulo": "¡Gracias!", "texto": "¡Gracias!"},
	]

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

func _process(d: float) -> void:
	_llevar_teclado()
	if fase in ["charla", "menu"] and not ocupado:
		_reloj += d
		if _reloj >= REFRESCO and fase == "charla":
			leer()
	# Dedo quieto sobre un mensaje: el menú del creador.
	if _toque["activo"] and soy_creador and fase == "charla" and not _toque.get("arrastra", false) and str(_toque.get("zona", "")).begins_with("msg:"):
		_toque["tiempo"] = float(_toque.get("tiempo", 0.0)) + d
		if float(_toque["tiempo"]) >= MANTENER:
			_toque["activo"] = false
			_accion("mantener:" + str(_toque["zona"]).substr(4))

# ---------------------------------------------------------------- servidor

static func _estado_de(r: Variant) -> String:
	var e := str(r.get("estado", "")) if typeof(r) == TYPE_DICTIONARY else ""
	return e if e != "" else "sin_conexion"

static func frase(estado: String, r: Variant = null) -> String:
	if estado == "callado":
		var hasta := PanelBeta.fecha(str(r.get("hasta", ""))) if typeof(r) == TYPE_DICTIONARY else ""
		return FRASES["callado"] % hasta.replace(" ", " a las ") if hasta != "" else str(FRASES["callado_sin_fecha"])
	return str(FRASES.get(estado, FRASES["otro"]))

## Texto llano de una línea: sin saltos, sin signos raros de control y sin corchetes de formato que nadie va a leer.
static func limpiar(s: String) -> String:
	return PanelBeta._linea(s).substr(0, TEXTO_MAX).strip_edges()

static func _mensaje_limpio(m: Variant) -> Dictionary:
	if typeof(m) != TYPE_DICTIONARY or not (typeof(m.get("id")) in [TYPE_INT, TYPE_FLOAT]):
		return {}
	return {
		"id": int(m["id"]),
		"autor": PanelBeta._linea(m.get("autor", "") if m.get("autor") != null else "").substr(0, 24),
		"texto": Emojis.sin_cuadrados(PanelBeta._linea(m.get("texto", "") if m.get("texto") != null else "").substr(0, TEXTO_MAX)),
		"mapa": PanelBeta._linea(m.get("mapa", "") if m.get("mapa") != null else "").substr(0, 60),
		"sitio": PanelBeta._linea(m.get("sitio", "") if m.get("sitio") != null else "").substr(0, 60),
		"aviso": m.get("aviso") == true,
		"hora": PanelBeta.fecha(str(m.get("creada", ""))).right(5),
	}

## Trae la charla entera (los últimos mensajes y los avisos fijados). Lo borrado deja de venir, así desaparece.
func leer() -> void:
	if ocupado:
		return
	var c := PanelBeta.credenciales()
	ocupado = true
	_reloj = 0.0
	var r = await PanelBeta._transporte("pkh_charla_leer", {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")), "p_desde": 0})
	ocupado = false
	lecturas += 1
	var e := _estado_de(r)
	if e == "ok":
		soy_creador = r.get("creador") == true
		var nuevos: Array = []
		for m in (r.get("mensajes", []) if typeof(r.get("mensajes")) == TYPE_ARRAY else []):
			var ml := _mensaje_limpio(m)
			if not ml.is_empty():
				nuevos.append(ml)
		avisos = []
		for a in (r.get("avisos", []) if typeof(r.get("avisos")) == TYPE_ARRAY else []):
			var al := _mensaje_limpio(a)
			if not al.is_empty() and avisos.size() < 3:
				avisos.append(al)
		if not soy_creador:   # lo fijado arriba no se repite en la lista (al creador sí: desde ahí lo quita)
			var fijos := avisos.map(func(x): return int(x["id"]))
			nuevos = nuevos.filter(func(x): return not fijos.has(int(x["id"])))
		mensajes = nuevos
		ultimo_id = int(r["ultimo_id"]) if typeof(r.get("ultimo_id")) in [TYPE_INT, TYPE_FLOAT] else ultimo_id
		_visto()
		if fase == "cargando":
			fase = "charla"
			if not _tactil():
				_poner_editor.call_deferred()
		if fase == "menu" and (elegido < 0 or elegido >= mensajes.size()):
			fase = "charla"
	elif fase == "cargando":
		fase = "cerrada"       # no se ha podido entrar: se dice por qué y solo queda «Volver»
		motivo = frase(e, r)
	_acotar()
	_repintar()
	asentado.emit()

## Deja apuntado en la partida hasta dónde se ha leído, para que el globito del botón no cuente lo ya visto.
func _visto() -> void:
	if ultimo_id > int(Partida.datos.get("charla_visto", 0)):
		Partida.datos["charla_visto"] = ultimo_id

func enviar() -> void:
	if fase != "charla" or ocupado:
		return
	var t := limpiar(_texto_escrito())
	nota_bien = ""
	if t.length() < 1:
		nota_error = frase("corto")
		_repintar()
		asentado.emit()
		return
	var c := PanelBeta.credenciales()
	var cuerpo := {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")),
		"p_datos": {"texto": t, "mapa": mapa, "sitio": sitio, "aviso": como_aviso and soy_creador}}
	ultimo_envio = cuerpo
	ocupado = true
	nota_error = ""
	_repintar()
	var r = await PanelBeta._transporte("pkh_charla_enviar", cuerpo)
	ocupado = false
	var e := _estado_de(r)
	if e == "ok":
		poner_texto("")
		como_aviso = false
		desplazo = 0.0
		await leer()
		return
	nota_error = frase(e, r)   # lo escrito sigue en el campo
	_repintar()
	asentado.emit()

## Creador: borrar, quitar un aviso, callar un día, dejar hablar o pasar a sugerencias el mensaje i.
func moderar(i: int, accion: String) -> void:
	if not soy_creador or ocupado or i < 0 or i >= mensajes.size() or not (accion in ACCIONES):
		return
	var c := PanelBeta.credenciales()
	ocupado = true
	_repintar()
	var r = await PanelBeta._transporte("pkh_charla_moderar", {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")), "p_id": int(mensajes[i]["id"]), "p_accion": accion})
	ocupado = false
	var e := _estado_de(r)
	fase = "charla"
	elegido = -1
	nota_error = ""
	nota_bien = ""
	if e == "ok":
		nota_bien = str(FRASES_MODERAR[accion])
	else:
		nota_error = str(FRASES_MODERAR.get(e, frase(e, r)))
	await leer()

# ---------------------------------------------------------------- lo que hace

func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	match p[0]:
		"volver":
			_quitar_editor()
			cerrado.emit("")
		"modo":
			if soy_creador and fase == "charla" and p.size() > 1:
				como_aviso = p[1] == "aviso"
		"escribir":
			_abrir_teclado(true)
		"enviar":
			await enviar()
		"mantener":
			if soy_creador and fase == "charla" and p.size() > 1 and int(p[1]) >= 0 and int(p[1]) < mensajes.size():
				elegido = int(p[1])
				foco_menu = 0
				fase = "menu"
		"hacer":
			if fase == "menu" and p.size() > 1:
				await moderar(elegido, p[1])
		"nada":
			if fase == "menu":
				fase = "charla"
				elegido = -1
	_repintar()

## Las acciones que tiene el menú del mensaje elegido, en su orden.
func acciones_menu() -> Array:
	if elegido < 0 or elegido >= mensajes.size():
		return []
	var a: Array = ["a_sugerencias", "borrar"]
	if bool(mensajes[elegido]["aviso"]):
		a.append("desfijar")
	a.append_array(["callar", "descallar"])
	return a

func rotulo_accion(a: String) -> String:
	var quien := str(mensajes[elegido]["autor"]) if elegido >= 0 and elegido < mensajes.size() else ""
	return str(TEXTOS[a]) % quien if a in ["callar", "descallar"] else str(TEXTOS[a])

func es_mio(m: Dictionary) -> bool:
	var c := PanelBeta.credenciales()
	return not c.is_empty() and str(m["autor"]).strip_edges().to_lower() == str(c["nombre"]).strip_edges().to_lower()

# ---------------------------------------------------------------- el texto

## ¿Se juega con el dedo? Entonces se escribe con el teclado del juego; si no, con el de verdad.
func _tactil() -> bool:
	return P != null and P.get("tactil") != null and P.get("panel") != null

func _abrir_teclado(si: bool) -> void:
	if teclado == null or fase != "charla":
		return
	escribiendo = si
	if si:
		desplazo = 0.0   # a la vista, el último mensaje
	_llevar_teclado()
	_repintar()

## Móvil en vertical: en la franja de los botones. En horizontal: en la parte de abajo del juego.
func _llevar_teclado() -> void:
	if teclado == null:
		return
	var ver := escribiendo and fase == "charla" and _soy_la_de_arriba()
	var r := Rect2(P.panel.position, P.panel.size) if P.panel.visible else Rect2(P.marco.position + Vector2(0, P.marco.size.y * 0.5), Vector2(P.marco.size.x, P.marco.size.y * 0.5))
	var cambia: bool = teclado.visible != ver or teclado.position != r.position or teclado.size != r.size or teclado.apagado != ocupado
	if cambia:
		teclado.position = r.position
		teclado.size = r.size
		teclado.apagado = ocupado
		teclado.visible = ver
		teclado.queue_redraw()
		_repintar()

## Mete letras donde está el cursor, hasta el tope.
func meter(s: String) -> void:
	if s.length() > 1 and cursor > 0 and texto[cursor - 1] != " ":
		s = " " + s   # una frase rápida detrás de algo ya escrito
	s = s.substr(0, TEXTO_MAX - texto.length())
	texto = texto.substr(0, cursor) + s + texto.substr(cursor)
	cursor += s.length()
	_escrito()

## Borra la letra de antes del cursor.
func quitar() -> void:
	if cursor > 0:
		texto = texto.substr(0, cursor - 1) + texto.substr(cursor)
		cursor -= 1
	_escrito()

func _escrito() -> void:
	nota_error = ""
	nota_bien = ""
	_repintar()

## Lo que se ve del campo: desde qué letra y cuántas, para que el cursor siempre quede dentro.
func _ventana(ancho: float, tam: int) -> String:
	_desde = clampi(_desde, 0, cursor)
	while _desde < cursor and UI.ancho_texto(texto.substr(_desde, cursor - _desde), tam) > ancho:
		_desde += 1
	while _desde > 0 and UI.ancho_texto(texto.substr(_desde - 1), tam) <= ancho:
		_desde -= 1
	var n := texto.length() - _desde
	while n > 0 and UI.ancho_texto(texto.substr(_desde, n), tam) > ancho:
		n -= 1
	return texto.substr(_desde, n)

## Tocar lo escrito lleva allí el cursor.
func _cursor_en(x: float) -> void:
	var pl := plan()
	var tam := PanelBeta._l("texto", float(pl["k"]))
	var x0: float = (pl["campo"] as Rect2).position.x + roundf(12 * float(pl["k"]))
	var visto := _ventana((pl["campo"] as Rect2).size.x - 24 * float(pl["k"]), tam)
	var mejor := 0
	for i in visto.length() + 1:
		if absf(x0 + UI.ancho_texto(visto.substr(0, i), tam) - x) < absf(x0 + UI.ancho_texto(visto.substr(0, mejor), tam) - x):
			mejor = i
	cursor = _desde + mejor
	_repintar()

## Deja escrito ese texto, con el cursor al final.
func poner_texto(t: String) -> void:
	texto = t.replace("\n", " ").substr(0, TEXTO_MAX)
	cursor = texto.length()
	_desde = 0
	nota_error = ""
	if _editor != null:
		_editor.text = texto
	_repintar()

func _texto_escrito() -> String:
	return _editor.text if _editor != null else texto

func _poner_editor() -> void:
	if fase != "charla" or _editor != null:
		return
	_editor = TextEdit.new()
	_editor.text = texto
	_editor.wrap_mode = TextEdit.LINE_WRAPPING_NONE
	_editor.context_menu_enabled = false
	_editor.scroll_fit_content_height = false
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
	_colocar()
	_editor.grab_focus.call_deferred()

func _quitar_editor() -> void:
	if _editor != null:
		texto = _editor.text
		_editor.queue_free()
		_editor = null

func _al_escribir() -> void:
	var t := _editor.text
	var limpio := t.replace("\n", " ").substr(0, TEXTO_MAX)
	if limpio != t:
		var col := mini(_editor.get_caret_column(), limpio.length())
		_editor.text = limpio
		_editor.set_caret_line(0)
		_editor.set_caret_column(col)
	nota_error = ""
	_repintar()

func _tecla_editor(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER:
			_editor.accept_event()
			_accion("enviar")
		elif ev.keycode == KEY_ESCAPE:
			_editor.accept_event()
			_accion("volver")

# ---------------------------------------------------------------- teclado, dedo y ratón

func entrada(a: String) -> void:
	if ocupado:
		return
	if fase == "menu":
		var n := acciones_menu().size() + 1
		match a:
			"arriba": foco_menu = maxi(0, foco_menu - 1)
			"abajo": foco_menu = mini(n - 1, foco_menu + 1)
			"aceptar": _accion("nada" if foco_menu >= n - 1 else "hacer:" + str(acciones_menu()[foco_menu]))
			"cancelar", "menu": _accion("nada")
		_repintar()
		return
	match a:
		"arriba": mover(roundf(80 * float(plan()["k"])))
		"abajo": mover(-roundf(80 * float(plan()["k"])))
		"izquierda": _accion("modo:mensaje")
		"derecha": _accion("modo:aviso")
		"aceptar":
			if fase == "charla":
				_accion("enviar")
			else:
				_accion("volver")
		"cancelar", "menu": _accion("volver")
	_repintar()

## Sube (positivo) o baja la lista.
func mover(dy: float) -> void:
	desplazo += dy
	_acotar()
	_repintar()

func _acotar() -> void:
	var pl := plan()
	desplazo = clampf(desplazo, 0.0, maxf(0.0, float(pl["alto_lista"]) - (pl["lista"] as Rect2).size.y))

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba():
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		mover(40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -40.0)
		return
	if ev is InputEventMouseMotion and _toque["activo"]:
		var pos_m: Vector2 = make_input_local(ev).position
		if _toque.get("en_lista", false) and (_toque.get("arrastra", false) or absf(pos_m.y - float(_toque["y0"])) > 10.0):
			_toque["arrastra"] = true
			mover(pos_m.y - float(_toque["y"]))
			_toque["y"] = pos_m.y
		return
	if not (ev is InputEventMouseButton) or ev.button_index != MOUSE_BUTTON_LEFT:
		return
	var pos: Vector2 = make_input_local(ev).position
	if ev.pressed:
		var pl := plan()
		_toque = {"activo": true, "zona": zona_en(pos), "y0": pos.y, "y": pos.y, "tiempo": 0.0, "arrastra": false,
			"en_lista": fase == "charla" and (pl["lista"] as Rect2).has_point(pos)}
		if _toque["zona"] != "" or _toque["en_lista"]:
			get_viewport().set_input_as_handled()
	elif _toque["activo"]:
		_toque["activo"] = false
		var z := str(_toque["zona"])
		if z != "" and not _toque["arrastra"] and not z.begins_with("msg:") and zona_en(pos) == z:
			get_viewport().set_input_as_handled()
			if z == "escribir" and escribiendo:
				_cursor_en(pos.x)
			else:
				_accion(z)
		elif escribiendo and not P.panel.visible and _toque["en_lista"] and not _toque["arrastra"]:
			_abrir_teclado(false)   # móvil en horizontal: tocar la charla recoge el teclado, que tapa media pantalla

## Qué se puede tocar ahora: [{"id", "r"}] en coordenadas de esta pantalla.
func zonas() -> Array:
	var pl := plan()
	var res: Array = []
	if fase == "menu":
		for b in pl["menu"]["botones"]:
			res.append({"id": b["id"], "r": b["r"]})
		return res
	res.append({"id": "volver", "r": pl["volver"]})
	if fase != "charla":
		return res
	if soy_creador:
		res.append({"id": "modo:mensaje", "r": pl["modo_mensaje"]})
		res.append({"id": "modo:aviso", "r": pl["modo_aviso"]})
	if _editor == null:
		res.append({"id": "escribir", "r": pl["campo"]})
	if not escribiendo:   # con el teclado del juego, «Enviar» es una de sus teclas
		res.append({"id": "enviar", "r": pl["enviar"]})
	var lista: Rect2 = pl["lista"]
	var fichas: Array = pl["fichas"]
	for i in fichas.size():
		var r: Rect2 = fichas[i]["r"]
		var en_pantalla := Rect2(lista.position + r.position + Vector2(0, float(pl["y_lista"])), r.size).intersection(lista)
		if en_pantalla.size.y >= minf(r.size.y, lista.size.y) * 0.5:
			res.append({"id": "msg:%d" % i, "r": en_pantalla})
	return res

func zona_en(p: Vector2) -> String:
	var z := zonas()
	for i in range(z.size() - 1, -1, -1):
		if not str(z[i]["id"]).begins_with("msg:") and (z[i]["r"] as Rect2).has_point(p):
			return str(z[i]["id"])
	for una in z:
		if (una["r"] as Rect2).has_point(p):
			return str(una["id"])
	return ""

## Para las pruebas: pulsa esa zona como lo haría un dedo. false si no está a la vista.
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
	var arriba := 0.0
	var capa := get_parent()
	if capa is Control:
		arriba = -(capa as Control).position.y
	var alto := 720.0
	if P != null and P.get("marco") != null:
		alto = P.marco.size.y - P.solape
		if escribiendo and fase in ["charla", "menu"] and P.get("panel") != null and not P.panel.visible:
			alto = P.marco.size.y * 0.5   # móvil en horizontal: el teclado se lleva la mitad de abajo
	return Rect2(0, arriba, 960, alto)

## Lo que mide una ficha de mensaje a ese ancho: {"r" (en la lista), "mio", piezas…}.
func _medir(m: Dictionary, y: float, ancho: float, k: float) -> Dictionary:
	var mio := es_mio(m)
	var px := roundf(12 * k)
	var w_max := roundf(ancho * 0.86)
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	var autor: String = TEXTOS["tu"] % m["autor"] if mio else str(m["autor"])
	var cab_w := UI.ancho_texto(autor + " · " + str(m["hora"]), t_cab) + maxf(1.0, t_cab * 0.04)
	var chapa := PanelBeta._linea_corta(str(m["sitio"]), w_max - 2 * px - roundf(20 * k), t_cab) if str(m["sitio"]) != "" else ""
	var chapa_w := UI.ancho_texto(chapa, t_cab) + roundf(20 * k) if chapa != "" else 0.0
	var txt_w := minf(w_max - 2 * px, UI.fuente().get_multiline_string_size(str(m["texto"]), HORIZONTAL_ALIGNMENT_LEFT, w_max - 2 * px, t_txt, -1, PanelBeta.CORTE).x)
	var w := minf(w_max, maxf(maxf(cab_w, txt_w), chapa_w) + 2 * px + 2.0)
	var alto_cab := UI.fuente().get_height(t_cab)
	var alto_txt := PanelBeta._alto(str(m["texto"]), w - 2 * px, t_txt)
	var alto_chapa := alto_cab + roundf(6 * k) if chapa != "" else 0.0
	var h := roundf(8 * k) + alto_cab + roundf(2 * k) + alto_txt + (roundf(5 * k) + alto_chapa if chapa != "" else 0.0) + roundf(9 * k)
	var sombra := PanelBeta._m("sombra_tarjeta", k)
	return {"r": Rect2(ancho - w if mio else 0.0, y, w, h + sombra), "mio": mio, "autor": autor, "px": px, "chapa": chapa, "chapa_w": chapa_w,
		"alto_cab": alto_cab, "alto_txt": alto_txt, "alto_chapa": alto_chapa, "sombra": sombra}

## Dónde va cada cosa. Las medidas son las de la maqueta (un móvil de 540 de ancho) por «k».
func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	var k := 960.0 / 540.0 if alta else 1.2
	var p := {"z": z, "alta": alta, "k": k}
	var mg := roundf(12 * k)
	var caja := Rect2(mg, z.position.y + mg, 960.0 - 2 * mg, z.size.y - 2 * mg - PanelBeta._m("sombra_caja", k))
	p["caja"] = caja
	var px := roundf(16 * k)
	var xi := caja.position.x + px
	var wi := caja.size.x - 2 * px
	p["xi"] = xi
	p["wi"] = wi
	var y := caja.position.y + roundf(12 * k)
	var alto_b := roundf(38 * k)
	var w_volver := roundf(UI.ancho_texto(TEXTOS["volver"], PanelBeta._l("boton", k)) + 30 * k)
	p["volver"] = Rect2(xi + wi - w_volver, y, w_volver, alto_b)
	p["y_titulo"] = y + (alto_b - PanelBeta._m("sombra_boton", k) - UI.fuente().get_height(PanelBeta._l("nombre", k))) / 2.0
	y += alto_b + roundf(10 * k)
	p["modo_mensaje"] = Rect2()
	p["modo_aviso"] = Rect2()
	if soy_creador and fase in ["charla", "menu"]:
		var hueco := roundf(8 * k)
		p["modo_mensaje"] = Rect2(xi, y, (wi - hueco) / 2.0, alto_b)
		p["modo_aviso"] = Rect2(xi + (wi + hueco) / 2.0, y, (wi - hueco) / 2.0, alto_b)
		y += alto_b + roundf(10 * k)
	# Los avisos fijados, arriba y en amarillo.
	var fijados: Array = []
	var t_txt := PanelBeta._l("texto", k)
	var t_cab := PanelBeta._l("menudo", k)
	if fase in ["charla", "menu"]:
		for a in avisos:
			var pa := roundf(12 * k)
			var s := PanelBeta._linea_corta(str(a["texto"]), (wi - 2 * pa) * 2.9, t_txt)   # como mucho, unas tres líneas
			var h := roundf(8 * k) + UI.fuente().get_height(t_cab) + roundf(2 * k) + PanelBeta._alto(s, wi - 2 * pa, t_txt) + roundf(9 * k)
			fijados.append({"r": Rect2(xi, y, wi, h), "texto": s, "autor": str(a["autor"]), "pa": pa})
			y += h + PanelBeta._m("sombra_tarjeta", k) + roundf(8 * k)
	p["fijados"] = fijados
	# Abajo: la nota (o el fallo), el campo y «Enviar».
	var fondo := caja.end.y - roundf(12 * k)
	var alto_campo := roundf(46 * k)
	var w_enviar := roundf(104 * k)
	p["campo"] = Rect2(xi, fondo - alto_campo, wi if escribiendo else wi - w_enviar - roundf(8 * k), alto_campo)
	p["enviar"] = Rect2(xi + wi - w_enviar, fondo - alto_campo, w_enviar, alto_campo)
	var nota := nota_texto()
	var alto_nota := PanelBeta._alto(nota, wi, t_cab)
	p["nota"] = Rect2(xi, fondo - alto_campo - roundf(6 * k) - alto_nota, wi, alto_nota)
	var lista := Rect2(xi, y, wi, maxf(40.0, (p["nota"] as Rect2).position.y - roundf(8 * k) - y))
	p["lista"] = lista
	# Las fichas, de arriba abajo; si no llenan el hueco se quedan arriba, y si sobran, se ve lo último.
	var fichas: Array = []
	var yy := 0.0
	if fase in ["charla", "menu"]:
		for m in mensajes:
			var f := _medir(m, yy, wi, k)
			fichas.append(f)
			yy += (f["r"] as Rect2).size.y + roundf(8 * k)
	p["fichas"] = fichas
	p["alto_lista"] = yy
	p["y_lista"] = -(maxf(0.0, yy - lista.size.y) - clampf(desplazo, 0.0, maxf(0.0, yy - lista.size.y)))
	# El menú del creador, centrado sobre la charla.
	p["menu"] = {"botones": []}
	if fase == "menu" and elegido >= 0 and elegido < mensajes.size():
		var acc := acciones_menu()
		var pm := roundf(16 * k)
		var wm := wi - roundf(20 * k)
		var alto_bm := roundf(46 * k)
		var cita := PanelBeta._linea_corta(str(mensajes[elegido]["texto"]), (wm - 2 * pm) * 1.9, t_txt)
		var alto_cita := PanelBeta._alto(cita, wm - 2 * pm, t_txt)
		var pie_m: String = TEXTOS["menu_pie"]
		var alto_pie := PanelBeta._alto(pie_m, wm - 2 * pm, t_cab)
		var hm := pm + UI.fuente().get_height(t_cab) + roundf(2 * k) + alto_cita + roundf(12 * k) + (acc.size() + 1) * (alto_bm + roundf(8 * k)) + roundf(4 * k) + alto_pie + pm
		var rm := Rect2(xi + roundf(10 * k), z.position.y + maxf(mg, (z.size.y - hm) / 2.0), wm, hm)
		var botones: Array = []
		var yb := rm.position.y + pm + UI.fuente().get_height(t_cab) + roundf(2 * k) + alto_cita + roundf(12 * k)
		for a in acc:
			botones.append({"id": "hacer:" + str(a), "r": Rect2(rm.position.x + pm, yb, wm - 2 * pm, alto_bm), "rotulo": rotulo_accion(str(a)), "accion": a})
			yb += alto_bm + roundf(8 * k)
		botones.append({"id": "nada", "r": Rect2(rm.position.x + pm, yb, wm - 2 * pm, alto_bm), "rotulo": TEXTOS["nada"], "accion": "nada"})
		yb += alto_bm + roundf(8 * k) + roundf(4 * k)
		p["menu"] = {"r": rm, "pm": pm, "cita": cita, "botones": botones, "y_pie": yb, "pie": pie_m}
	return p

## Lo que se lee encima del campo: el fallo, lo que acaba de hacer el creador o las normas.
func nota_texto() -> String:
	if nota_error != "":
		return nota_error
	if nota_bien != "":
		return nota_bien
	if escribiendo:
		return str(TEXTOS["queda_aviso"] if como_aviso and soy_creador else TEXTOS["queda"]) % (TEXTO_MAX - texto.length())
	return str(TEXTOS["normas_aviso"]) if como_aviso and soy_creador else str(TEXTOS["normas"])

func _colocar() -> void:
	var pl := plan()
	if _lienzo != null:
		_lienzo.position = (pl["lista"] as Rect2).position
		_lienzo.size = (pl["lista"] as Rect2).size
	if _editor != null:
		_editor.position = (pl["campo"] as Rect2).position
		_editor.size = (pl["campo"] as Rect2).size - Vector2(0, PanelBeta._m("sombra_boton", float(pl["k"])))
		_editor.add_theme_font_size_override("font_size", PanelBeta._l("texto", float(pl["k"])))
		_editor.visible = fase == "charla"

func _repintar() -> void:
	_colocar()
	queue_redraw()
	if _lienzo != null:
		_lienzo.queue_redraw()
	if _velo != null:
		_velo.queue_redraw()

# ---------------------------------------------------------------- pintado

## Un globito de diálogo pintado a mano (la letra del juego no trae ese signo).
static func pintar_globo(ci: CanvasItem, pos: Vector2, tam: float, color: Color) -> void:
	var r := Rect2(pos, Vector2(tam * 1.15, tam * 0.8))
	PanelBeta._redonda(ci, r, color, tam * 0.3)
	ci.draw_colored_polygon(PackedVector2Array([r.position + Vector2(tam * 0.22, tam * 0.7), r.position + Vector2(tam * 0.2, tam * 1.08), r.position + Vector2(tam * 0.56, tam * 0.7)]), color)

## Una chincheta pintada a mano, para los avisos fijados.
static func pintar_chincheta(ci: CanvasItem, pos: Vector2, tam: float, color: Color) -> void:
	ci.draw_circle(pos + Vector2(tam * 0.5, tam * 0.34), tam * 0.3, color)
	ci.draw_line(pos + Vector2(tam * 0.5, tam * 0.5), pos + Vector2(tam * 0.5, tam * 1.02), color, maxf(2.0, tam * 0.14), true)

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var xi: float = pl["xi"]
	var wi: float = pl["wi"]
	draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
	PanelBeta._caja(self, pl["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	PanelBeta._parrafo(self, Vector2(xi, pl["y_titulo"]), PanelBeta._linea_corta(TEXTOS["titulo"], wi - (pl["volver"] as Rect2).size.x - 10 * k, PanelBeta._l("nombre", k)), -1, PanelBeta._l("nombre", k), T["tinta"], true)
	PanelBeta._boton(self, pl["volver"], T["boton_neutro"], TEXTOS["volver"], k, false, false, T["tinta"])
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	if fase == "cargando" or fase == "cerrada":
		var aviso: String = TEXTOS["cargando"] if fase == "cargando" else motivo
		PanelBeta._parrafo(self, Vector2(xi, (pl["volver"] as Rect2).end.y + roundf(24 * k)), aviso, wi, PanelBeta._l("cuerpo", k), T["gris"] if fase == "cargando" else T["tinta"])
		return
	if soy_creador:
		PanelBeta._boton(self, pl["modo_mensaje"], T["oliva"] if not como_aviso else T["boton_neutro"], TEXTOS["modo_mensaje"], k, false, false, T["texto_boton"] if not como_aviso else T["tinta"])
		PanelBeta._boton(self, pl["modo_aviso"], T["amarillo"] if como_aviso else T["boton_neutro"], TEXTOS["modo_aviso"], k, false, false, T["tinta"])
	for f in pl["fijados"]:
		var r: Rect2 = f["r"]
		var pa: float = f["pa"]
		PanelBeta._caja(self, r, T["boton_principal"], PanelBeta._m("radio_tarjeta", k), k, PanelBeta._m("sombra_tarjeta", k))
		var alto_cab := UI.fuente().get_height(t_cab)
		pintar_chincheta(self, Vector2(r.position.x + pa, r.position.y + roundf(8 * k)), alto_cab * 0.9, T["aviso"])
		PanelBeta._parrafo(self, Vector2(r.position.x + pa + alto_cab * 1.1, r.position.y + roundf(8 * k)), TEXTOS["aviso_de"] % f["autor"], -1, t_cab, T["tinta"], true)
		PanelBeta._parrafo(self, Vector2(r.position.x + pa, r.position.y + roundf(8 * k) + alto_cab + roundf(2 * k)), str(f["texto"]), r.size.x - 2 * pa, t_txt, T["tinta"])
	var nr: Rect2 = pl["nota"]
	PanelBeta._parrafo(self, nr.position, nota_texto(), nr.size.x, t_cab, T["aviso"] if nota_error != "" else T["gris"], nota_error != "")
	if _editor == null:
		var cr: Rect2 = pl["campo"]
		var cara := Rect2(cr.position, cr.size - Vector2(0, PanelBeta._m("sombra_boton", k)))
		PanelBeta._redonda(self, cara, T["blanco"], PanelBeta._m("radio_campo", k), PanelBeta._m("borde", k), T["tinta"])
		var s := texto if texto != "" else str(TEXTOS["hueco_aviso"] if como_aviso and soy_creador else TEXTOS["hueco"])
		var y_c: float = cara.position.y + (cara.size.y - UI.fuente().get_height(t_txt)) / 2.0
		var x_c: float = cara.position.x + roundf(12 * k)
		if escribiendo:
			var visto := _ventana((pl["campo"] as Rect2).size.x - 24 * k, t_txt)
			PanelBeta._parrafo(self, Vector2(x_c, y_c), visto if texto != "" else PanelBeta._linea_corta(s, cara.size.x - 24 * k, t_txt), -1, t_txt, T["tinta"] if texto != "" else T["gris"])
			var x_cur: float = x_c + UI.ancho_texto(texto.substr(_desde, cursor - _desde), t_txt)
			draw_rect(Rect2(x_cur, y_c + 2 * k, roundf(2 * k), UI.fuente().get_height(t_txt) - 4 * k), T["tinta"])
		else:
			PanelBeta._parrafo(self, Vector2(x_c, y_c), PanelBeta._linea_corta(s, cara.size.x - 24 * k, t_txt), -1, t_txt, T["tinta"] if texto != "" else T["gris"])
	if not escribiendo:
		PanelBeta._boton(self, pl["enviar"], T["boton_apagado"] if ocupado else T["boton_principal"], TEXTOS["enviar"], k, false, false, T["tinta"])
	if mensajes.is_empty():
		PanelBeta._parrafo(self, (pl["lista"] as Rect2).position + Vector2(0, roundf(10 * k)), TEXTOS["vacio"], wi, PanelBeta._l("cuerpo", k), T["gris"])

## La lista de mensajes (se pinta en su propio lienzo, que la recorta) y, encima de todo, el menú del creador.
func _pintar_lista() -> void:
	var pl := plan()
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	var o := Vector2(0, float(pl["y_lista"]))
	var fichas: Array = pl["fichas"]
	for i in fichas.size():
		var f: Dictionary = fichas[i]
		var m: Dictionary = mensajes[i]
		var r := Rect2((f["r"] as Rect2).position + o, (f["r"] as Rect2).size - Vector2(0, float(f["sombra"])))
		if r.end.y < -10 or r.position.y > _lienzo.size.y + 10:
			continue
		var px: float = f["px"]
		var fondo: Color = T["oliva"].lerp(T["blanco"], 0.78) if f["mio"] else (T["boton_principal"] if m["aviso"] else T["boton_neutro"])
		PanelBeta._caja(_lienzo, r, fondo, PanelBeta._m("radio_tarjeta", k), k, float(f["sombra"]), true, fase == "menu" and elegido == i)
		var y := r.position.y + roundf(8 * k)
		PanelBeta._parrafo(_lienzo, Vector2(r.position.x + px, y), str(f["autor"]), -1, t_cab, T["tinta"], true)
		PanelBeta._parrafo(_lienzo, Vector2(r.position.x + px + UI.ancho_texto(str(f["autor"]), t_cab) + maxf(1.0, t_cab * 0.04), y), " · " + str(m["hora"]), -1, t_cab, T["gris"])
		y += float(f["alto_cab"]) + roundf(2 * k)
		PanelBeta._parrafo(_lienzo, Vector2(r.position.x + px, y), str(m["texto"]), r.size.x - 2 * px, t_txt, T["tinta"])
		y += float(f["alto_txt"]) + roundf(5 * k)
		if str(f["chapa"]) != "":
			var rc := Rect2(r.position.x + px, y, float(f["chapa_w"]), float(f["alto_chapa"]))
			PanelBeta._redonda(_lienzo, rc, T["fondo"], PanelBeta._m("radio_franja", k))
			_lienzo.draw_circle(Vector2(rc.position.x + roundf(8 * k), rc.position.y + rc.size.y / 2.0), roundf(3 * k), T["aviso"])
			PanelBeta._parrafo(_lienzo, Vector2(rc.position.x + roundf(15 * k), rc.position.y + roundf(3 * k)), str(f["chapa"]), -1, t_cab, T["tinta"], true)

## El menú va en un nodo aparte para quedar encima del campo de texto y de la lista.
func _pintar_menu(ci: CanvasItem) -> void:
	var pl := plan()
	if fase != "menu" or not (pl["menu"] as Dictionary).has("r"):
		return
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var T: Dictionary = PanelBeta.TEMA
	var mn: Dictionary = pl["menu"]
	var rm: Rect2 = mn["r"]
	var pm: float = mn["pm"]
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	ci.draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
	PanelBeta._caja(ci, rm, T["carta"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var m: Dictionary = mensajes[elegido]
	PanelBeta._parrafo(ci, rm.position + Vector2(pm, pm), TEXTOS["menu_titulo"] % [m["autor"], m["hora"]], rm.size.x - 2 * pm, t_cab, T["tinta"], true)
	PanelBeta._parrafo(ci, rm.position + Vector2(pm, pm + UI.fuente().get_height(t_cab) + roundf(2 * k)), str(mn["cita"]), rm.size.x - 2 * pm, t_txt, T["tinta"])
	var nb := 0
	for b in mn["botones"]:
		var fondo: Color = T["boton_corregir"] if b["accion"] == "borrar" else T["boton_neutro"]
		PanelBeta._boton(ci, b["r"], fondo, str(b["rotulo"]), k, foco_menu == nb, false, T["texto_boton"] if b["accion"] == "borrar" else T["tinta"])
		nb += 1
	PanelBeta._parrafo(ci, Vector2(rm.position.x + pm, float(mn["y_pie"])), str(mn["pie"]), rm.size.x - 2 * pm, t_cab, T["gris"])
