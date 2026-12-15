extends Control
## ACCESO ADELANTADO A LOS MAPAS (D-POKEHISPANIA-ACCESO-ADELANTADO, 15-12-2026).
## Un interruptor arriba a la derecha, SOLO en las partidas que el servidor marca con «adelantado: true» (las marca
## Javier, por nombre; aquí no hay nombres ni claves). Activado = se juega el paquete de pruebas (los mapas nuevos, en
## obras) SIN poderes de creador; Desactivado = la versión normal. Tocarlo guarda la partida, cambia la clave
## «pkh_canal» del navegador y recarga el juego, que sigue con la misma partida (codigo/nube.gd).
## Debajo, con el acceso activado y ya jugando, el botón «Sugerir aquí»: abre la hoja de codigo/instancia.gd en modo
## sugerencia, con el mapa, el sitio y la casilla puestos solos; Javier las lee en el Panel de la beta > Jugadores.
## Las cuentas de creador no llevan interruptor (siguen siempre en la versión de pruebas): solo «Sugerir aquí».
## Va en los dos paquetes: el de todos tiene que saber enseñar el interruptor para poder entrar.
## CHARLA (D-POKEHISPANIA-CHARLA-ADELANTADO, 15-12): debajo, el botón «Charla» (codigo/charla.gd) para las partidas
## marcadas y la de creador, en la versión que tengan puesta, con un globito teja con los mensajes nuevos. Al
## entrar y cada CHARLA_CADA segundos se dice al servidor que se está jugando y dónde (pkh_charla_ping), y él contesta
## cuántos mensajes hay sin leer. Si hay más que antes: sonidito, globito y, si es un aviso de Javier
## (pkh_charla_nuevos), una tira corta abajo; tocarla abre la charla. «Silenciar charla» (Menú) quita sonido y globito.

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Instancia = preload("res://codigo/instancia.gd")
const Titulo = preload("res://codigo/titulo.gd")
const Charla = preload("res://codigo/charla.gd")

const CHARLA_CADA := 20.0   ## segundos entre aviso y aviso de «estoy jugando»
const TIRA_DURA := 9.0      ## segundos que se queda la tira del aviso

const TEXTOS := {"rotulo": "Acceso adelantado", "si": "Activado", "no": "Desactivado", "cambiando": "Cambiando…", "sugerir": "Sugerir aquí", "charla": "Charla", "tira": "Javier: %s"}

var P
var ocupado := false      ## se está guardando y cambiando de versión
var _apretado := ""       ## "interruptor" | "sugerir" | "charla" | ""
var charla_nuevos := 0    ## mensajes de la charla que esta partida no ha leído
var charla_aviso := ""    ## el último aviso de Javier sin leer (texto de la tira)
var charla_preguntas := 0 ## cuántas veces se ha preguntado al servidor (para las pruebas)
var tira: Control         ## la tira del aviso, abajo (nodo aparte: no tapa el mapa)
var _charla_reloj := 0.0  ## segundos que faltan para volver a preguntar
var _charla_pidiendo := false
var _charla_estrenada := false  ## ya se sabe cuántos había al entrar
var _charla_quien := ""   ## de qué partida son esos números
var _aviso_visto := 0     ## id del último aviso ya enseñado en la tira
var _tira_queda := 0.0

static func instalar(P_) -> Control:
	var a: Control = (load("res://codigo/acceso.gd") as GDScript).new()
	a.P = P_
	a.name = "AccesoAdelantado"
	P_.marco.add_child(a)
	a.tira = Control.new()
	a.tira.name = "TiraCharla"
	a.tira.visible = false
	a.tira.mouse_filter = Control.MOUSE_FILTER_STOP
	a.tira.focus_mode = Control.FOCUS_NONE
	a.tira.draw.connect(a._pintar_tira)
	a.tira.gui_input.connect(a._toque_tira)
	P_.marco.add_child(a.tira)
	return a

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false

func k() -> float:
	return 960.0 / 540.0 if P.panel != null and P.panel.visible else 1.2

func _en_titulo() -> bool:
	return P.pila.size() == 1 and P.pila[0] is Titulo

func _jugando() -> bool:
	return P.pila.is_empty() and P.mundo.visible and not P.mundo.bloqueado

## ¿Se enseña el interruptor? Solo a la partida marcada, y nunca a las de creador o probador.
func con_interruptor() -> bool:
	return Nube.con_acceso() and (_en_titulo() or _jugando())

## ¿Se enseña «Sugerir aquí»? Jugando la versión de pruebas con una partida marcada (también la de creador).
func con_sugerir() -> bool:
	return _jugando() and Nube.adelantado and Nube.en_beta() and not ocupado

## ¿Esta partida puede usar la charla? Solo las marcadas y la de creador, y con cuenta (nombre y PIN).
func charla_permitida() -> bool:
	return (Nube.adelantado or Nube.creador == true) and not PanelBeta.credenciales().is_empty()

## ¿Se enseña el botón «Charla»? Jugando, en la versión que sea.
func con_charla() -> bool:
	return _jugando() and charla_permitida() and not ocupado

func activado() -> bool:
	return Nube.canal() == "adelantado"

## Dónde va cada cosa, en puntos del marco: {"interruptor": Rect2, "sugerir": Rect2} (solo lo que se enseña).
func zonas() -> Dictionary:
	var kk := k()
	var z := {}
	var derecha: float = P.marco.size.x - 16.0
	if P.boton_completa != null and P.boton_completa.visible:
		derecha = P.boton_completa.position.x - P.marco.position.x - 12.0  # a la izquierda de «pantalla completa»
	var y := 16.0
	if con_interruptor():
		var w := roundf(176 * kk)
		var h := roundf(42 * kk)
		z["interruptor"] = Rect2(derecha - w, y, w, h)
		y += h + roundf(8 * kk)
	if con_sugerir():
		var tam := PanelBeta._l("menudo", kk)
		var w2 := roundf(UI.ancho_texto(TEXTOS["sugerir"], tam) + 30 * kk)
		var h2 := roundf(tam * 1.3 + 14 * kk) + PanelBeta._m("sombra_boton", kk)
		z["sugerir"] = Rect2(derecha - w2, y, w2, h2)
		y += h2 + roundf(8 * kk)
	if con_charla():
		var tam3 := PanelBeta._l("menudo", kk)
		var w3 := roundf(UI.ancho_texto(TEXTOS["charla"], tam3) + tam3 * 1.5 + 30 * kk)
		var h3 := roundf(tam3 * 1.3 + 14 * kk) + PanelBeta._m("sombra_boton", kk)
		z["charla"] = Rect2(derecha - w3, y, w3, h3)
	return z

## Dónde va la tira del aviso: abajo del todo de la parte del juego, a lo ancho.
func zona_tira() -> Rect2:
	if _tira_queda <= 0.0 or charla_aviso == "" or not con_charla():
		return Rect2()
	var kk := k()
	var tam := PanelBeta._l("menudo", kk)
	var w: float = P.marco.size.x - 32.0
	var dentro := w - roundf(24 * kk) - tam * 1.6
	var h := roundf(20 * kk) + minf(PanelBeta._alto(TEXTOS["tira"] % charla_aviso, dentro, tam), UI.fuente().get_height(tam) * 2.0)
	return Rect2(16.0, P.marco.size.y - float(P.solape) - h - roundf(14 * kk), w, h)

## «Silenciar charla»: ni sonidito ni globito (los avisos de Javier siguen saliendo en su tira).
func muda() -> bool:
	return Partida.datos.get("charla_muda") == true

## Dice que se está jugando y dónde, y trae cuántos mensajes hay sin leer; si hay más que antes, mira si alguno es un aviso.
func preguntar_charla() -> void:
	if _charla_pidiendo or not charla_permitida():
		return
	var c := PanelBeta.credenciales()
	_charla_pidiendo = true
	_charla_reloj = CHARLA_CADA
	charla_preguntas += 1
	var M = P.mundo
	var visto := int(Partida.datos.get("charla_visto", 0))
	var r = await PanelBeta._transporte("pkh_charla_ping", {"p_nombre": c["nombre"], "p_pin": c["pin"], "p_desde": visto,
		"p_datos": {"escribiendo": false, "mapa": str(M.mapa_id), "sitio": sitio_de(M), "x": int(M.jx), "y": int(M.jy)}})
	_charla_pidiendo = false
	if typeof(r) != TYPE_DICTIONARY or str(r.get("estado", "")) != "ok":
		return   # sin conexión o sin permiso: no se enseña nada y se vuelve a preguntar a su hora
	if _charla_abierta() or visto != int(Partida.datos.get("charla_visto", 0)) or str(c["nombre"]) != _charla_quien:
		return   # mientras contestaba se ha abierto la charla o ha entrado otra partida: ese número ya no vale
	var antes := charla_nuevos
	charla_nuevos = int(r["nuevos"]) if typeof(r.get("nuevos")) in [TYPE_INT, TYPE_FLOAT] else 0
	if charla_nuevos <= antes:
		_charla_estrenada = true
		return
	if _charla_estrenada and not muda() and P.pila.is_empty():   # al entrar en la partida no suena: solo lo que llega jugando
		Sonido.efecto("charla")
	_charla_estrenada = true
	r = await PanelBeta._transporte("pkh_charla_nuevos", {"p_nombre": c["nombre"], "p_pin": c["pin"], "p_desde": visto})
	if typeof(r) != TYPE_DICTIONARY or _charla_abierta() or str(c["nombre"]) != _charla_quien:
		return
	var a = r.get("aviso")
	if typeof(a) == TYPE_DICTIONARY and typeof(a.get("id")) in [TYPE_INT, TYPE_FLOAT] and int(a["id"]) > _aviso_visto:
		_aviso_visto = int(a["id"])
		charla_aviso = PanelBeta._linea(a.get("texto", "") if a.get("texto") != null else "").substr(0, 200)
		_tira_queda = TIRA_DURA if charla_aviso != "" else 0.0

func _charla_abierta() -> bool:
	return P.pila.any(func(n): return n.get_script() == Charla)

## Abre la charla con el sitio donde está el jugador; al cerrarla, lo leído ya no cuenta como nuevo.
func abrir_charla() -> void:
	var M = P.mundo
	for i in 60:
		if not M.moviendo:
			break
		await get_tree().process_frame
	M.bloqueado = true
	_tira_queda = 0.0
	await Charla.abrir(P, str(M.mapa_id), sitio_de(M))
	M.bloqueado = false
	charla_nuevos = 0
	charla_aviso = ""
	_charla_reloj = CHARLA_CADA

func _llevar_charla(d: float) -> void:
	var quien := str(PanelBeta.credenciales().get("nombre", "")) if charla_permitida() else ""
	if quien != _charla_quien:   # otra partida (o ninguna): lo de la anterior no vale
		_charla_quien = quien
		charla_nuevos = 0
		charla_aviso = ""
		_aviso_visto = 0
		_tira_queda = 0.0
		_charla_reloj = 0.0
		_charla_estrenada = false
	if quien != "" and P.mundo.visible:
		_charla_reloj -= d
		if _charla_reloj <= 0.0 and not _charla_abierta():   # también en un combate o en un menú: se sigue jugando
			preguntar_charla()
	if _tira_queda > 0.0 and _jugando():
		_tira_queda -= d
	var rt := zona_tira()
	if rt.size == Vector2.ZERO:
		if tira.visible:
			tira.visible = false
	else:
		tira.visible = true
		if tira.position != rt.position or tira.size != rt.size:
			tira.position = rt.position
			tira.size = rt.size
		tira.queue_redraw()

func _pintar_tira() -> void:
	var kk := k()
	var T: Dictionary = PanelBeta.TEMA
	var tam := PanelBeta._l("menudo", kk)
	var sombra := roundf(3 * kk)
	var r := Rect2(Vector2.ZERO, tira.size - Vector2(0, sombra))
	PanelBeta._redonda(tira, Rect2(Vector2(0, sombra), r.size), T["tinta"], roundf(14 * kk))
	PanelBeta._redonda(tira, r, T["blanco"], roundf(14 * kk), PanelBeta._m("borde", kk), T["tinta"])
	Charla.pintar_globo(tira, Vector2(roundf(12 * kk), roundf(10 * kk)), tam, T["tinta"])
	var x := roundf(12 * kk) + tam * 1.6
	var s := PanelBeta._linea_corta(TEXTOS["tira"] % charla_aviso, (r.size.x - x - roundf(12 * kk)) * 1.9, tam)
	PanelBeta._parrafo(tira, Vector2(x, roundf(8 * kk)), s, r.size.x - x - roundf(12 * kk), tam, T["tinta"], true)

func _toque_tira(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		tira.accept_event()
		if not ev.pressed:
			pulsar("charla")

func _process(d: float) -> void:
	_llevar_charla(d)
	var z := zonas()
	if z.is_empty():
		if visible:
			visible = false
			_apretado = ""
		return
	visible = true
	var caja: Rect2 = z.values()[0]
	for r in z.values():
		caja = caja.merge(r)
	if caja.position != position or caja.size != size:
		position = caja.position
		size = caja.size
	queue_redraw()

func _draw() -> void:
	var kk := k()
	var T: Dictionary = PanelBeta.TEMA
	var z := zonas()
	if z.has("interruptor"):
		var r: Rect2 = z["interruptor"]
		r.position -= position
		var sombra := roundf(3 * kk)
		PanelBeta._redonda(self, Rect2(r.position + Vector2(0, sombra), r.size - Vector2(0, sombra)), T["tinta"], roundf(12 * kk))
		PanelBeta._redonda(self, Rect2(r.position, r.size - Vector2(0, sombra)), T["blanco"], roundf(12 * kk), PanelBeta._m("borde", kk), T["tinta"])
		var x := r.position.x + roundf(10 * kk)
		var chica := int(9 * kk)
		var grande := int(13 * kk)
		PanelBeta._parrafo(self, Vector2(x, r.position.y + roundf(5 * kk)), TEXTOS["rotulo"], -1, chica, T["gris"], true)
		PanelBeta._parrafo(self, Vector2(x, r.position.y + roundf(16 * kk)), TEXTOS["cambiando"] if ocupado else (TEXTOS["si"] if activado() else TEXTOS["no"]), -1, grande, T["tinta"], true)
		# El interruptor: pista oliva con la bola a la derecha si está activado; gris con la bola a la izquierda si no.
		var pw := roundf(44 * kk)
		var ph := roundf(22 * kk)
		var pista := Rect2(r.end.x - roundf(10 * kk) - pw, r.position.y + (r.size.y - sombra - ph) / 2.0, pw, ph)
		PanelBeta._redonda(self, pista, T["oliva"] if activado() else T["boton_apagado"], ph / 2.0, PanelBeta._m("borde", kk), T["tinta"])
		var rb := ph / 2.0 - roundf(4 * kk)
		var cx := pista.end.x - ph / 2.0 if activado() else pista.position.x + ph / 2.0
		draw_circle(Vector2(cx, pista.position.y + ph / 2.0), rb + roundf(2 * kk), T["tinta"])
		draw_circle(Vector2(cx, pista.position.y + ph / 2.0), rb, T["blanco"])
	if z.has("sugerir"):
		var r2: Rect2 = z["sugerir"]
		r2.position -= position
		var sombra2 := PanelBeta._m("sombra_boton", kk)
		var hundido := sombra2 * 0.5 if _apretado == "sugerir" else 0.0
		var cara := Rect2(r2.position + Vector2(0, hundido), r2.size - Vector2(0, sombra2))
		if _apretado != "sugerir":
			PanelBeta._redonda(self, Rect2(r2.position + Vector2(0, sombra2), cara.size), T["tinta"], PanelBeta.PILDORA)
		PanelBeta._redonda(self, cara, T["oliva"], PanelBeta.PILDORA, PanelBeta._m("borde", kk), T["tinta"])
		var tam := PanelBeta._l("menudo", kk)
		PanelBeta._parrafo(self, Vector2(cara.position.x, cara.position.y + (cara.size.y - UI.fuente().get_height(tam)) / 2.0), TEXTOS["sugerir"], cara.size.x, tam, T["texto_boton"], true, HORIZONTAL_ALIGNMENT_CENTER)
	if z.has("charla"):
		var r3: Rect2 = z["charla"]
		r3.position -= position
		_pintar_charla(r3, kk)

func _pintar_charla(r3: Rect2, kk: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var sombra := PanelBeta._m("sombra_boton", kk)
	var hundido := sombra * 0.5 if _apretado == "charla" else 0.0
	var cara := Rect2(r3.position + Vector2(0, hundido), r3.size - Vector2(0, sombra))
	if _apretado != "charla":
		PanelBeta._redonda(self, Rect2(r3.position + Vector2(0, sombra), cara.size), T["tinta"], PanelBeta.PILDORA)
	PanelBeta._redonda(self, cara, T["blanco"], PanelBeta.PILDORA, PanelBeta._m("borde", kk), T["tinta"])
	var tam := PanelBeta._l("menudo", kk)
	var ancho := UI.ancho_texto(TEXTOS["charla"], tam) + tam * 1.5
	var x := cara.position.x + (cara.size.x - ancho) / 2.0
	var y := cara.position.y + (cara.size.y - UI.fuente().get_height(tam)) / 2.0
	Charla.pintar_globo(self, Vector2(x, y + tam * 0.2), tam * 0.95, T["tinta"])
	PanelBeta._parrafo(self, Vector2(x + tam * 1.5, y), TEXTOS["charla"], -1, tam, T["tinta"], true)
	if charla_nuevos > 0 and not muda():   # el globito teja con cuántos hay sin leer
		var n := "99+" if charla_nuevos > 99 else str(charla_nuevos)
		var tn := int(tam * 0.8)
		var rad := maxf(tn * 0.75, (UI.ancho_texto(n, tn) + tn * 0.7) / 2.0)
		var c := Vector2(cara.end.x - rad * 0.7, cara.position.y + rad * 0.45)
		draw_circle(c, rad + maxf(2.0, kk), T["tinta"])
		draw_circle(c, rad, T["teja"])
		PanelBeta._parrafo(self, Vector2(c.x - rad, c.y - UI.fuente().get_height(tn) / 2.0), n, rad * 2.0, tn, T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)

func _zona_en(p: Vector2) -> String:
	var z := zonas()
	for id in z:
		if (z[id] as Rect2).has_point(p + position):
			return str(id)
	return ""

func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if ev.pressed:
			_apretado = _zona_en(ev.position)
		else:
			var cual := _apretado
			_apretado = ""
			if cual != "" and _zona_en(ev.position) == cual:
				pulsar(cual)
		queue_redraw()

## Lo que hace cada botón (también lo llaman las pruebas).
func pulsar(cual: String) -> void:
	if ocupado:
		return
	if cual == "interruptor" and con_interruptor():
		ocupado = true
		queue_redraw()
		await Nube.cambiar_acceso()   # guarda, cambia de versión y recarga (en el navegador ya no vuelve)
		ocupado = false
	elif cual == "sugerir" and con_sugerir():
		await sugerir()
	elif cual == "charla" and con_charla():
		await abrir_charla()

## Abre la hoja «Sugerir aquí» con el sitio donde está el jugador. Devuelve "ok" si se ha enviado.
func sugerir() -> String:
	var M = P.mundo
	for i in 60:   # a mitad de un paso no se para: se espera a que llegue a la casilla
		if not M.moviendo:
			break
		await get_tree().process_frame
	M.bloqueado = true
	var r: String = await Instancia.abrir_sugerencia(P, str(M.mapa_id), sitio_de(M), int(M.jx), int(M.jy))
	M.bloqueado = false
	return r

## «Badajoz · Casa de la Milagros»: el sitio de la región y, si es otro, el nombre del mapa.
static func sitio_de(M) -> String:
	var comarca := PanelBeta.nombre_sitio(str(M.mapa_id))
	var nombre := str(M.mapa.get("nombre", ""))
	if nombre == "" or nombre == comarca:
		return comarca if comarca != "" else str(M.mapa_id)
	return nombre if comarca == "" or comarca == str(M.mapa_id) else "%s · %s" % [comarca, nombre]
