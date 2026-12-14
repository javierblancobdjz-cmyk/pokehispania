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

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Instancia = preload("res://codigo/instancia.gd")
const Titulo = preload("res://codigo/titulo.gd")

const TEXTOS := {"rotulo": "Acceso adelantado", "si": "Activado", "no": "Desactivado", "cambiando": "Cambiando…", "sugerir": "Sugerir aquí"}

var P
var ocupado := false      ## se está guardando y cambiando de versión
var _apretado := ""       ## "interruptor" | "sugerir" | ""

static func instalar(P_) -> Control:
	var a: Control = (load("res://codigo/acceso.gd") as GDScript).new()
	a.P = P_
	a.name = "AccesoAdelantado"
	P_.marco.add_child(a)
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
	return z

func _process(_d: float) -> void:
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
