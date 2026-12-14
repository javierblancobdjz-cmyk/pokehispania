extends Control
## LA INSTANCIA DEL AYUNTAMIENTO: cualquier jugador le cuenta al creador qué le gusta, qué falla o qué pide.
## Se rellena en la ventanilla del Ayuntamiento de Badajoz (guion «instancia» de codigo/mundo.gd) y se entrega con
## pkh_instancia_entregar. Si la partida está guardada en internet va firmada con su nombre (el servidor comprueba
## nombre y PIN) salvo que se marque «Anónimo»; sin cuenta, siempre anónima. El creador las lee en el Panel de la
## beta, pestaña «Jugadores».
##
## SEGURIDAD. No pide ni guarda ningún dato personal: solo el asunto, el texto, el mapa y el sello de la versión.
## Aquí no hay claves nuevas: se llama por el mismo punto que el panel (PanelBeta._transporte, que en las pruebas
## es un servidor simulado) y los topes (5 al día por partida, 100 anónimas, 300 en total) los pone el servidor.
## El aspecto sale de PanelBeta.TEMA.

signal cerrado(valor)   ## "ok" si se ha registrado; "" si se deja para otro día
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")

const FUNCION := "pkh_instancia_entregar"
const ASUNTOS := ["me_gusta", "algo_falla", "pido_algo"]
const TEXTO_MIN := 3
const TEXTO_MAX := 500
const MESES := ["ENE", "FEB", "MAR", "ABR", "MAY", "JUN", "JUL", "AGO", "SEP", "OCT", "NOV", "DIC"]

const TEXTOS := {
	"cabecera": "EXCMO. AYUNTAMIENTO DE BADAJOZ",
	"sub": "INSTANCIA GENERAL · Registro de entrada",
	"don": "D./Dña.: ",
	"anonimo": "Anónimo",
	"casilla": "Entregarla como «Anónimo»",
	"asunto": "Asunto:",
	"me_gusta": "Me gusta",
	"algo_falla": "Algo falla",
	"pido_algo": "Pido algo",
	"expone": "EXPONE Y SOLICITA:",
	"tocar": "Toca aquí para escribir",
	"pregunta": "Expone y solicita (hasta 500 letras):",
	"aviso": "Hasta 500 letras. No pongas tu teléfono, correo ni dirección.",
	"entregar": "Entregar en ventanilla",
	"otro_dia": "Otro día",
	"enviando": "El funcionario busca el sello…",
	"sello": "REGISTRADO",
	"vale": "Vale",
	"registrada": "Queda registrada. La leerá quien hace el juego.",
}

## Lo que dice el funcionario (castúo ligero, según las fichas de personajes). También lo usa el guion del mundo.
const FRASES := {
	"saludo": "Funcionario: ¡Buenas! Si quiere usted pedir algo o decir qué le falta al juego, me rellena la instancia, que aquí todo va por papeles.",
	"otro_dia": "Funcionario: Pues aquí me tiene, de ocho a tres. Sin prisa, criatura.",
	"ok": "Funcionario: Apuntao queda. Se lo paso al alcalde.",
	"cupo": "Por hoy ya está bien de papeles, vuelva usted mañana.",
	"sin_conexion": "Se me ha caído el sistema, vuelva usted luego. El papel se lo guardo como está.",
	"corto": "Aquí falta letra: ponga al menos tres, que con menos no hay quien lo registre.",
	"largo": "Eso no cabe en el papel: son 500 letras como mucho.",
	"asunto": "Me tiene que marcar un asunto.",
	"pin": "No me cuadra la firma con la partida. Márquela como «Anónimo» o salga al título y entre otra vez con nombre y PIN.",
	"bloqueada": "Su partida está bloqueada un rato por el PIN. Márquela como «Anónimo» o vuelva en un cuarto de hora.",
	"nuevo": "Aquí no me consta ninguna partida con ese nombre. Márquela como «Anónimo».",
	"datos": "La firma no tiene la forma correcta. Márquela como «Anónimo».",
	"otro": "Hoy no me deja el sistema registrarla, vuelva usted luego.",
}

const COLOR_ASUNTO := {"me_gusta": "oliva", "algo_falla": "teja", "pido_algo": "pizarra"}

## «Sugerir aquí» del acceso adelantado: lo que cambia respecto a la instancia.
const FUNCION_SUGERENCIA := "pkh_sugerencia_enviar"
const ASUNTOS_SUGERENCIA := ["mapa", "algo_falla", "idea"]
const COLOR_SUGERENCIA := {"mapa": "oliva", "algo_falla": "teja", "idea": "pizarra"}
const TEXTOS_SUGERENCIA := {
	"cabecera": "SUGERIR AQUÍ",
	"sub": "Acceso adelantado · lo lee Javier",
	"don": "Sitio: ",
	"asunto": "¿De qué va?",
	"mapa": "El mapa",
	"algo_falla": "Algo falla",
	"idea": "Una idea",
	"expone": "CUÉNTALO:",
	"pregunta": "Cuéntalo (hasta 500 letras):",
	"aviso": "Hasta 500 letras, 10 al día. Va firmada con tu partida.",
	"entregar": "Enviar a Javier",
	"otro_dia": "Ahora no",
	"enviando": "Enviando…",
	"sello": "ENVIADA",
	"registrada": "Enviada. Javier la verá con el sitio exacto donde estabas.",
}
const FRASES_SUGERENCIA := {
	"corto": "Falta letra: escribe al menos tres.",
	"largo": "No cabe: son 500 letras como mucho.",
	"asunto": "Marca de qué va: el mapa, algo que falla o una idea.",
	"pin": "No cuadra el PIN con la partida. Sal al título y entra otra vez con nombre y PIN.",
	"bloqueada": "Tu partida está bloqueada un rato por el PIN. Prueba en un cuarto de hora.",
	"nuevo": "No consta ninguna partida con ese nombre. Entra con nombre y PIN.",
	"no_adelantado": "Esta partida no tiene el acceso adelantado. Pídeselo a Javier.",
	"cupo": "Ya van diez por hoy. Mañana, más.",
	"espera": "Espera unos segundos entre una y otra.",
	"sin_conexion": "No hay conexión. Lo escrito se queda aquí: prueba otra vez.",
	"otro": "Ahora no se ha podido enviar. Prueba luego.",
}

var P                         ## quien lleva las pantallas
var mapa := ""                ## dónde se entrega (id del mapa)
var modo := "instancia"       ## "instancia" (ventanilla del Ayuntamiento) o "sugerencia" («Sugerir aquí» del acceso adelantado)
var sitio := ""               ## sugerencia: nombre del sitio, puesto solo
var sx := 0                   ## sugerencia: casilla
var sy := 0
var asunto := "me_gusta"
var anonima := false
var texto := ""
var nota_error := ""
var fase := "papel"           ## papel | registrada
var ocupado := false
var foco := 1                 ## teclado: 0 casilla, 1 asunto, 2 entregar, 3 otro día
var fecha_sello := ""
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var zona_forzada := Rect2()
var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa (parado) se ve detrás
var panel_quieto := true      ## panel táctil: sin botones mientras está abierto

var _editor: TextEdit
var _toque := {"activo": false}

## Abre la instancia y espera a que se cierre. Devuelve "ok" si ha quedado registrada.
static func abrir(P_, mapa_: String) -> String:
	var p: Control = (load("res://codigo/instancia.gd") as GDScript).new()
	p.P = P_
	p.mapa = mapa_
	P_.abrir(p)
	var r = await p.cerrado
	P_.cerrar(p)
	return str(r)

## «Sugerir aquí» (D-POKEHISPANIA-ACCESO-ADELANTADO): la misma hoja, con el sitio puesto solo (mapa, nombre y casilla),
## tres asuntos (El mapa / Algo falla / Una idea) y siempre firmada. Se manda con pkh_sugerencia_enviar.
static func abrir_sugerencia(P_, mapa_: String, sitio_: String, x: int, y: int) -> String:
	var p: Control = (load("res://codigo/instancia.gd") as GDScript).new()
	p.P = P_
	p.mapa = mapa_
	p.modo = "sugerencia"
	p.sitio = sitio_
	p.sx = x
	p.sy = y
	p.asunto = "mapa"
	P_.abrir(p)
	var r = await p.cerrado
	P_.cerrar(p)
	return str(r)

func asuntos() -> Array:
	return ASUNTOS_SUGERENCIA if modo == "sugerencia" else ASUNTOS

func tx(clave: String) -> String:
	if modo == "sugerencia" and TEXTOS_SUGERENCIA.has(clave):
		return str(TEXTOS_SUGERENCIA[clave])
	return str(TEXTOS[clave])

func frase(estado: String) -> String:
	if modo == "sugerencia":
		return str(FRASES_SUGERENCIA.get(estado, FRASES_SUGERENCIA["otro"]))
	return str(FRASES.get(estado, FRASES["otro"]))

func color_de(a: String) -> String:
	return str((COLOR_SUGERENCIA if modo == "sugerencia" else COLOR_ASUNTO)[a])

## ¿Se puede entregar sin firma? Solo la instancia del Ayuntamiento.
func _con_casilla() -> bool:
	return modo == "instancia" and not firma().is_empty()

## La partida con que se firmaría: {"nombre", "pin"} o {} si no está guardada en internet.
static func firma() -> Dictionary:
	return PanelBeta.credenciales()

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anonima = firma().is_empty() and modo == "instancia"
	if not _con_cuadro_del_navegador():
		_poner_editor.call_deferred()

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

# ---------------------------------------------------------------- lo que hace

func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	match p[0]:
		"asunto":
			if fase == "papel" and p.size() > 1 and p[1] in asuntos():
				asunto = p[1]
				foco = 1
		"casilla":
			if fase == "papel" and _con_casilla():
				anonima = not anonima
				foco = 0
		"escribir":
			await _escribir()
		"entregar":
			await entregar()
		"otro_dia":
			_quitar_editor()
			cerrado.emit("")
		"vale":
			cerrado.emit("ok")
	queue_redraw()

static func limpiar(s: String) -> String:
	return PanelBeta._linea(s).substr(0, TEXTO_MAX).strip_edges()

func entregar() -> void:
	if fase != "papel":
		return
	var t := limpiar(_texto_escrito())
	if t.length() < TEXTO_MIN:
		nota_error = frase("corto")
		queue_redraw()
		asentado.emit()
		return
	var c := {} if anonima else firma()
	var cuerpo := {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")), "p_asunto": asunto, "p_texto": t,
		"p_mapa": mapa, "p_sello": PanelBeta.sello_propio()}
	if modo == "sugerencia":
		cuerpo = {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")), "p_datos": {"asunto": asunto, "texto": t,
			"mapa": mapa, "sitio": sitio, "x": sx, "y": sy, "canal": "adelantado", "sello": PanelBeta.sello_propio()}}
	ultimo_envio = cuerpo
	ocupado = true
	nota_error = ""
	queue_redraw()
	var r = await PanelBeta._transporte(FUNCION_SUGERENCIA if modo == "sugerencia" else FUNCION, cuerpo)
	ocupado = false
	var estado := str(r.get("estado", "")) if typeof(r) == TYPE_DICTIONARY else ""
	if estado == "":
		estado = "sin_conexion"
	if estado == "ok":
		texto = t
		_quitar_editor()
		fase = "registrada"
		var d := Time.get_datetime_dict_from_system()
		fecha_sello = "%d %s %d" % [d["day"], MESES[int(d["month"]) - 1], d["year"]]
	else:
		nota_error = frase(estado)  # el papel sigue abierto, con lo escrito
	queue_redraw()
	asentado.emit()

# ---------------------------------------------------------------- el texto (como las notas del panel)

func _con_cuadro_del_navegador() -> bool:
	return OS.has_feature("web") and P != null and P.get("tactil") != null

func _escribir() -> void:
	if fase != "papel" or not _con_cuadro_del_navegador():
		return
	var t: String = await P.pedir_texto(tx("pregunta"), texto, TEXTO_MAX)
	if t != "":
		poner_texto(t)

## Deja escrito ese texto (lo usan el cuadro del navegador y las pruebas).
func poner_texto(t: String) -> void:
	texto = t.replace("\n", " ").substr(0, TEXTO_MAX)
	nota_error = ""
	if _editor != null:
		_editor.text = texto
	queue_redraw()

func texto_escrito_para_prueba() -> String:
	return _texto_escrito()

func _texto_escrito() -> String:
	return _editor.text if _editor != null else texto

func _poner_editor() -> void:
	if fase != "papel" or _editor != null:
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
	var c := _cuadro(pl)
	_editor.position = (c["campo"] as Rect2).position
	_editor.size = (c["campo"] as Rect2).size
	_editor.add_theme_font_size_override("font_size", PanelBeta._l("campo", float(pl["k"])))

func _al_escribir() -> void:
	var t := _editor.text
	var limpio := t.replace("\n", " ").substr(0, TEXTO_MAX)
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
			_accion("entregar")
		elif ev.keycode == KEY_ESCAPE:
			_editor.accept_event()
			_accion("otro_dia")

# ---------------------------------------------------------------- teclado, dedo y ratón

func entrada(a: String) -> void:
	if ocupado:
		return
	if fase == "registrada":
		if a in ["aceptar", "cancelar", "menu"]:
			_accion("vale")
		return
	var primero := 0 if _con_casilla() else 1
	match a:
		"arriba": foco = maxi(primero, foco - 1)
		"abajo": foco = mini(3, foco + 1)
		"izquierda", "derecha":
			if foco == 1:
				asunto = asuntos()[clampi(asuntos().find(asunto) + (1 if a == "derecha" else -1), 0, asuntos().size() - 1)]
		"aceptar":
			match foco:
				0: _accion("casilla")
				2: _accion("entregar")
				3: _accion("otro_dia")
		"cancelar": _accion("otro_dia")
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
			_accion(z)

## Qué se puede tocar ahora: [{"id", "r"}] en coordenadas de esta pantalla.
func zonas() -> Array:
	var c := _cuadro(plan())
	var res: Array = []
	if fase == "registrada":
		res.append({"id": "vale", "r": c["vale"]})
		return res
	if c.has("casilla"):
		res.append({"id": "casilla", "r": c["casilla"]})
	for a in asuntos():
		res.append({"id": "asunto:" + a, "r": c["asunto_" + a]})
	if _editor == null:
		res.append({"id": "escribir", "r": c["campo"]})
	res.append({"id": "entregar", "r": c["entregar"]})
	res.append({"id": "otro_dia", "r": c["otro_dia"]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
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
	return Rect2(0, arriba, 960, alto)

func plan() -> Dictionary:
	var z := zona()
	var alta := z.size.y >= 1000.0
	return {"z": z, "alta": alta, "k": 960.0 / 540.0 if alta else 1.2}

func _nombre_firma() -> String:
	var c := firma()
	if modo == "sugerencia":
		return "%s · casilla %d, %d" % [sitio, sx, sy]
	return tx("anonimo") if anonima or c.is_empty() else str(c["nombre"])

## Dónde va cada cosa del papel.
func _cuadro(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var x := roundf(22 * k)
	var w := 960.0 - 2 * x
	var px := 6 + roundf(20 * k)
	var wi := w - 2 * px
	var c := {"xi": x + px, "wi": wi}
	var hay := {}
	var y := 6 + roundf(16 * k)
	c["y_cabecera"] = y
	y += PanelBeta._l("nombre", k) * 1.3
	c["y_sub"] = y
	y += PanelBeta._l("menudo", k) * 1.3 + roundf(8 * k)
	c["y_raya"] = y
	y += roundf(10 * k)
	c["y_don"] = y
	y += PanelBeta._l("cuerpo", k) * 1.35
	if fase == "papel" and _con_casilla():
		c["y_casilla"] = y
		y += roundf(30 * k)
		hay["casilla"] = true
	y += roundf(4 * k)
	c["y_asunto"] = y
	y += PanelBeta._l("cuerpo", k) * 1.35
	c["y_pastillas"] = y
	var alto_p := roundf(40 * k)
	y += alto_p + roundf(10 * k)
	c["y_expone"] = y
	y += PanelBeta._l("cuerpo", k) * 1.35
	var alto_campo := roundf((120 if pl["alta"] else 76) * k)
	if _editor == null and texto != "":
		var dentro := 4 + roundf(10 * k)
		alto_campo = clampf(PanelBeta._alto(texto, wi - 2 * dentro, PanelBeta._l("campo", k)) + 2 * dentro, alto_campo, roundf((330 if pl["alta"] else 150) * k))
	c["y_campo"] = y
	y += alto_campo + roundf(4 * k)
	c["y_aviso"] = y
	y += PanelBeta._alto(tx("aviso"), wi - roundf(90 * k), PanelBeta._l("menudo", k)) + roundf(8 * k)
	if nota_error != "":
		c["y_error"] = y
		y += PanelBeta._alto(nota_error, wi, PanelBeta._l("nota", k)) + roundf(8 * k)
	c["y_botones"] = y
	var alto_b := roundf(48 * k)
	y += alto_b + roundf(8 * k)
	if fase == "papel":
		c["y_otro"] = y
		y += roundf(40 * k) + roundf(4 * k)
	else:
		c["y_pie"] = y
		y += PanelBeta._alto(tx("registrada"), wi, PanelBeta._l("menudo", k)) + roundf(4 * k)
	y += roundf(12 * k) + 6
	var arriba := z.position.y + maxf(10.0, floorf((z.size.y - y) / 2.0))
	c["caja"] = Rect2(x, arriba, w, y)
	for clave in c.keys():
		if str(clave).begins_with("y_"):
			c[clave] = float(c[clave]) + arriba
	if hay.has("casilla"):
		c["casilla"] = Rect2(x + px, float(c["y_casilla"]), wi, roundf(28 * k))
	var hueco := roundf(8 * k)
	var ancho_p := (wi - 2 * hueco) / 3.0
	for i in asuntos().size():
		c["asunto_" + asuntos()[i]] = Rect2(x + px + i * (ancho_p + hueco), float(c["y_pastillas"]), ancho_p, alto_p)
	c["campo"] = Rect2(x + px, float(c["y_campo"]), wi, alto_campo)
	c["entregar"] = Rect2(x + px, float(c["y_botones"]), wi, alto_b)
	c["vale"] = Rect2(x + px + wi / 4.0, float(c["y_botones"]), wi / 2.0, alto_b)
	if c.has("y_otro"):
		c["otro_dia"] = Rect2(x + px + wi / 4.0, float(c["y_otro"]), wi / 2.0, roundf(40 * k))
	return c

# ---------------------------------------------------------------- pintar (todo sale de PanelBeta.TEMA)

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro(pl)
	draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
	PanelBeta._caja(self, c["caja"], T["franja_corregido"].lerp(T["blanco"], 0.55), roundf(6 * k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	PanelBeta._parrafo(self, Vector2(xi, c["y_cabecera"]), tx("cabecera"), wi, PanelBeta._l("nombre", k), T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
	PanelBeta._parrafo(self, Vector2(xi, c["y_sub"]), tx("sub"), wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_CENTER)
	var raya := roundf(8 * k)
	var xr := xi
	while xr < xi + wi:
		draw_rect(Rect2(xr, float(c["y_raya"]), minf(raya, xi + wi - xr), maxf(2.0, roundf(1.5 * k))), T["gris"])
		xr += raya * 1.8
	PanelBeta._parrafo(self, Vector2(xi, c["y_don"]), tx("don") + _nombre_firma(), wi, PanelBeta._l("cuerpo", k), T["tinta"], true)
	if c.has("casilla"):
		var rc: Rect2 = c["casilla"]
		var lado := roundf(22 * k)
		var cuadro := Rect2(rc.position.x, rc.position.y + (rc.size.y - lado) / 2.0, lado, lado)
		PanelBeta._redonda(self, cuadro.grow(PanelBeta._m("halo_ancho", k)) if foco == 0 and _editor == null else cuadro, T["halo"] if foco == 0 and _editor == null else Color(0, 0, 0, 0), roundf(6 * k))
		PanelBeta._redonda(self, cuadro, T["blanco"], roundf(5 * k), PanelBeta._m("borde", k), T["tinta"])
		if anonima:
			PanelBeta._visto(self, cuadro.position + Vector2(lado * 0.14, lado * 0.02), lado * 0.82, T["tinta"])
		PanelBeta._parrafo(self, Vector2(cuadro.end.x + roundf(8 * k), rc.position.y + (rc.size.y - UI.fuente().get_height(PanelBeta._l("nota", k))) / 2.0), tx("casilla"), wi, PanelBeta._l("nota", k), T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_asunto"]), tx("asunto"), wi, PanelBeta._l("cuerpo", k), T["tinta"])
	for a in asuntos():
		var puesto: bool = a == asunto
		PanelBeta._boton(self, c["asunto_" + a], T[color_de(a)] if puesto else T["boton_neutro"], tx(a), k, puesto and foco == 1 and fase == "papel" and _editor == null, false, T["texto_boton"] if puesto else T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_expone"]), tx("expone"), wi, PanelBeta._l("cuerpo", k), T["tinta"], true)
	var escrito := _texto_escrito()
	if _editor == null:
		var campo: Rect2 = c["campo"]
		PanelBeta._caja(self, campo, T["blanco"], PanelBeta._m("radio_campo", k), k)
		var dentro := 4 + roundf(10 * k)
		PanelBeta._parrafo(self, campo.position + Vector2(dentro, dentro), tx("tocar") if escrito == "" else escrito, campo.size.x - 2 * dentro, PanelBeta._l("campo", k), T["texto_apagado"] if escrito == "" else T["tinta"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_aviso"]), tx("aviso"), wi - roundf(90 * k), PanelBeta._l("menudo", k), T["gris"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_aviso"]), "%d / %d" % [limpiar(escrito).length(), TEXTO_MAX], wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
	if c.has("y_error"):
		PanelBeta._parrafo(self, Vector2(xi, c["y_error"]), nota_error, wi, PanelBeta._l("nota", k), T["aviso"], true)
	if fase == "registrada":
		PanelBeta._boton(self, c["vale"], T["boton_vale"], tx("vale"), k, true)
		PanelBeta._parrafo(self, Vector2(xi, c["y_pie"]), tx("registrada"), wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_CENTER)
		_pintar_sello(c, k)
	else:
		PanelBeta._boton(self, c["entregar"], T["boton_principal"], tx("enviando") if ocupado else tx("entregar"), k, foco == 2 and _editor == null, false, T["tinta"])
		PanelBeta._boton(self, c["otro_dia"], T["boton_neutro"], tx("otro_dia"), k, foco == 3 and _editor == null, false, T["gris"])
	_colocar_editor()

## El sello de caucho: «REGISTRADO» y la fecha, torcido, en teja, arriba a la derecha del papel.
func _pintar_sello(c: Dictionary, k: float) -> void:
	var caja: Rect2 = c["caja"]
	var color: Color = UI.TEJA
	var tam := PanelBeta._l("cuerpo", k)
	var tam_f := PanelBeta._l("menudo", k)
	var w := maxf(UI.ancho_texto(tx("sello"), tam), UI.ancho_texto(fecha_sello, tam_f)) + roundf(28 * k)
	var h := tam * 1.25 + tam_f * 1.25 + roundf(12 * k)
	var centro := Vector2(caja.end.x - w / 2.0 - roundf(14 * k), float(c["y_don"]) + h / 2.0 - roundf(6 * k))
	draw_set_transform(centro, -0.19, Vector2.ONE)
	var r := Rect2(-w / 2.0, -h / 2.0, w, h)
	PanelBeta._redonda(self, r, Color(color, 0.08), roundf(6 * k), maxf(3.0, roundf(3 * k)), color)
	PanelBeta._parrafo(self, Vector2(r.position.x, r.position.y + roundf(5 * k)), tx("sello"), w, tam, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	PanelBeta._parrafo(self, Vector2(r.position.x, r.position.y + roundf(5 * k) + tam * 1.25), fecha_sello, w, tam_f, color, true, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
