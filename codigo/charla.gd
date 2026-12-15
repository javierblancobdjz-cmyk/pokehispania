extends Control
## CHARLA DE LA CUADRILLA (D-POKEHISPANIA-CHARLA-ADELANTADO y D-POKEHISPANIA-CHARLA-MEJOR, 15-12-2026).
## A pantalla entera y dentro del juego, SOLO para las partidas que el servidor marca con «adelantado: true» y para la de
## creador. No hay mensajes privados, ni fotos, ni enlaces: todo es texto llano, pintado letra a letra.
## Servidor (aquí no hay claves nuevas, se entra con el nombre y el PIN de la partida):
##   pkh_charla_leer(p_nombre, p_pin, p_desde, p_antes) -> {estado, creador, ultimo_id, mensajes[], cambios[], borrados[], avisos[]}
##   pkh_charla_ping(p_nombre, p_pin, p_datos {escribiendo, mapa, sitio, x, y}, p_desde) -> {jugando[], escribiendo[], en_el_acceso, nuevos}
##   pkh_charla_enviar(p_nombre, p_pin, p_datos {texto, mapa, sitio, aviso, responde_a, adjunto}) -> {estado[, hasta]}
##   pkh_charla_reaccionar(p_nombre, p_pin, p_id, p_emoji)   ·   pkh_charla_moderar(…)  (solo creador)
## Con la charla abierta se lee y se avisa de que se está cada REFRESCO segundos; cada COMPLETA lecturas se relee entera
## (así se van las reacciones quitadas y entra lo que llegó desordenado). Jugando, el aviso lo da codigo/acceso.gd.
## En el móvil se escribe con el teclado del juego (codigo/teclado.gd); en ordenador, con el de verdad.
## RETAR: crea una sala (codigo/red.gd) y manda su código como adjunto; a quien se reta le sale «Aceptar reto».

signal cerrado(valor)   ## "" al volver, o {"que": "retar" | "aceptar", …}: lo lleva abrir()
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const Teclado = preload("res://codigo/teclado.gd")
const Emojis = preload("res://codigo/emojis.gd")

const TEXTO_MAX := 200
const REFRESCO := 2.0         ## segundos entre lectura y lectura, con la charla abierta
const COMPLETA := 12          ## cada cuántas lecturas se relee todo
const MANTENER := 0.45        ## segundos con el dedo quieto sobre un mensaje para abrir su menú
const RETO_VALE := 900.0      ## segundos que un reto se puede aceptar
const ESPERA_ENVIO := 3.2     ## el servidor pide 3 s entre mensajes
const ACCIONES := ["a_sugerencias", "borrar", "callar", "descallar", "desfijar"]
const REACCIONES := ["👍", "😂", "😮", "❤️", "🐗", "🦅"]   ## las que admite el servidor

const TEXTOS := {
	"titulo": "Charla de la cuadrilla",
	"sub": "%d jugando ahora · %d en el acceso",
	"sub_sin": "Solo para el acceso adelantado",
	"volver": "Volver",
	"modo_mensaje": "Mensaje",
	"modo_aviso": "Aviso fijado",
	"tu": "%s (tú)",
	"normas": "Sin teléfonos ni direcciones.",
	"normas_aviso": "Aviso fijado: sale arriba, en amarillo, a todos.",
	"hueco": "Escribe a la cuadrilla…",
	"hueco_aviso": "Escribe el aviso…",
	"queda": "QUEDA %d",
	"enviar": "Enviar",
	"cargando": "Abriendo la charla…",
	"vacio": "Todavía no ha escrito nadie. Estrena tú la charla.",
	"hoy": "HOY", "ayer": "AYER",
	"escribe_uno": "%s está escribiendo…",
	"escriben_dos": "%s y %s están escribiendo…",
	"escriben_mas": "Varios están escribiendo…",
	"respondes": "Respondes a %s: %s",
	"cita_alimana": "enseñó una alimaña",
	"menu_titulo": "%s · %s",
	"responder": "Responder",
	"donde": "Ver dónde está %s",
	"retar": "Retar a %s",
	"a_sugerencias": "Pasar a sugerencias",
	"borrar": "Borrar mensaje",
	"callar": "Callar a %s 1 día",
	"descallar": "Dejar hablar a %s",
	"desfijar": "Quitar el aviso fijado",
	"nada": "Cerrar",
	"mas_titulo": "Añadir a la charla",
	"mas_alimana": "Enseñar alimaña",
	"mas_sitio": "Mi sitio",
	"mi_sitio": "📍 Estoy en %s",
	"que_alimana": "¿Qué alimaña enseñas?",
	"alimana_rara": "Alimaña de otra versión",
	"esta_en": "%s está en %s.",
	"escribio_en": "%s no está jugando ahora. Escribió esto desde %s.",
	"fuera_del_mapa": "%s está en «%s», que no sale en tu mapa.",
	"sin_sitio": "No se sabe dónde está %s.",
	"reto_texto": "¡Te reto a un combate, %s!",
	"reto_para_ti": "Te reta a un combate",
	"reto_mio": "Has retado a %s",
	"reto_otro": "Ha retado a %s",
	"reto_pasado": "Reto pasado",
	"aceptar_reto": "Aceptar reto",
	"abriendo": "Abriendo la sala…",
	"entrando": "Entrando en el reto de %s…",
	"esperando": "Esperando a que %s acepte el reto…",
}

## Lo que se le dice al jugador según conteste el servidor al enviar o al abrir.
const FRASES := {
	"corto": "Escribe algo antes de enviar.",
	"largo": "Es demasiado largo: caben 200 letras.",
	"espera": "Muy seguido: espera tres segundos y dale otra vez a «Enviar».",
	"cupo": "Has llegado al tope de 200 mensajes de hoy. Mañana puedes seguir.",
	"callado": "Javier te ha quitado la palabra hasta el %s. Puedes seguir leyendo.",
	"callado_sin_fecha": "Javier te ha quitado la palabra un rato. Puedes seguir leyendo.",
	"no_adelantado": "Esta partida no tiene el acceso adelantado: la charla es solo para quien lo tiene.",
	"pin": "El servidor no reconoce el PIN de esta partida. Entra otra vez con tu nombre y tu PIN.",
	"bloqueada": "Esta partida está bloqueada por demasiados PIN fallados. Díselo a Javier.",
	"nuevo": "Esta partida no está guardada en internet. Guárdala primero con nombre y PIN.",
	"datos": "Esta partida no está guardada en internet. Guárdala primero con nombre y PIN.",
	"sin_conexion": "No hay conexión. Lo que has escrito sigue aquí: prueba otra vez.",
	"no_existe": "Ese mensaje ya no está.",
	"otro": "No se ha podido. Prueba otra vez dentro de un rato.",
}

const FRASES_RETO := {
	"sin_equipo": "Para un combate necesitas al menos una alimaña.",
	"creador": "El perfil de creador no combate. Para eso, entra con tu partida normal.",
	"sin_conexion": "No hay conexión a internet.",
	"lleno": "Ahora mismo hay demasiadas salas abiertas. Prueba dentro de un rato.",
	"no_existe": "Ese reto ya no está en pie.",
	"llena": "Ese reto ya lo ha aceptado alguien.",
	"nadie": "%s no ha aceptado el reto.",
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

static var ahora_fijo := -1.0  ## para las pruebas: la hora universal (segundos), en vez de la del aparato

var P                         ## quien lleva las pantallas
var mapa := ""                ## dónde está el jugador (id del mapa), se pone solo
var sitio := ""               ## y su nombre legible
var fase := "cargando"        ## cargando | charla | menu | mas | cerrada (sin acceso: solo el mensaje y «Volver»)
var soy_creador := false
var mensajes: Array = []      ## del más viejo al más nuevo (ver _mensaje_limpio)
var avisos: Array = []        ## hasta 3 avisos fijados, el más nuevo primero
var jugando: Array = []       ## [{nombre, autor, mapa, sitio}]: quién está jugando ahora
var en_acceso := 0            ## cuántos hay en el acceso (0 = no se sabe todavía)
var otros_escriben: Array = []
var ultimo_id := 0
var texto := ""
var nota_error := ""          ## en teja, encima del campo
var nota_bien := ""           ## en gris
var caido := false            ## varias lecturas seguidas sin respuesta
var motivo := ""              ## fase «cerrada»: por qué no se puede entrar
var ocupado := false          ## mandando algo (leer no estorba)
var como_aviso := false       ## creador: lo siguiente que se envíe va como aviso fijado
var desplazo := 0.0           ## cuánto se ha subido la lista (0 = pegada abajo, a lo último)
var nuevos_abajo := 0         ## los que han llegado mientras se leía más arriba
var sin_mas := false          ## ya no hay mensajes más viejos
var elegido := -1             ## menú: id del mensaje
var responde_a := -1          ## id del mensaje al que se responde
var foco_menu := 0
var lecturas := 0             ## cuántas veces se ha leído (para las pruebas)
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var zona_forzada := Rect2()
var sobre_el_mapa := true     ## Principal: se coloca ella sola (a todo el alto)
var panel_quieto := true      ## panel táctil: sin botones mientras está abierta
var tapada := false           ## hay otra pantalla encima (la lista de alimañas, el mapa)

var _editor: TextEdit
var teclado: Control           ## el teclado del juego (solo con pantalla táctil); visible = escribiendo
var escribiendo := false
var cursor := 0                ## detrás de qué letra va el cursor (con el teclado del juego)
var _desde := 0                ## primera letra que se ve en el campo
var _lienzo: Control          ## la lista, recortada a su hueco
var _velo: Control            ## el menú, por encima de todo
var _toque := {"activo": false}
var _leyendo := false
var _releer := false
var _pidiendo_ping := false
var _t_leer := 0.0
var _t_ping := 0.0
var _fallos := 0
var _cambio := 0              ## sube cada vez que cambia la lista: lo medido deja de valer
var _medido := {}             ## {"clave", "fichas", "alto"}

static var _retos_muertos := {}   ## códigos de reto que ya no valen

# ---------------------------------------------------------------- abrir, y lo que se hace fuera de la pantalla

## Abre la charla y espera a que se cierre. Los retos se llevan aquí: la charla se quita, se espera o se juega, y si no
## sale adelante se vuelve a ella diciendo por qué.
static func abrir(P_, mapa_: String, sitio_: String) -> void:
	var antes := {}
	while true:
		var p: Control = (load("res://codigo/charla.gd") as GDScript).new()
		p.P = P_
		p.mapa = mapa_
		p.sitio = sitio_
		p.texto = str(antes.get("texto", ""))
		p.cursor = p.texto.length()
		p.nota_error = str(antes.get("error", ""))
		P_.abrir(p)
		var r = await p.cerrado
		var escrito: String = p.texto
		P_.cerrar(p)
		if typeof(r) != TYPE_DICTIONARY:
			return
		var fallo := ""
		if r["que"] == "retar":
			fallo = await _retar(P_, str(r["nombre"]), str(r["autor"]), mapa_, sitio_)
		elif r["que"] == "aceptar":
			fallo = await _aceptar_reto(P_, str(r["codigo"]), str(r["autor"]))
		if fallo == "":
			return   # se ha jugado: de vuelta al mapa
		antes = {"texto": escrito, "error": fallo}

static func _puede_combatir() -> String:
	if Nube.creador:
		return "creador"
	return "sin_equipo" if (Partida.datos["equipo"] as Array).is_empty() else ""

static func _cartel(P_, texto_: String) -> Control:
	var e: Control = load("res://codigo/espera.gd").new()
	e.texto = texto_
	e.cancelable = false
	P_.abrir(e)
	return e

## Crea la sala, manda el reto y espera. Devuelve "" si se ha llegado a la sala, o lo que hay que decir.
static func _retar(P_, nombre: String, autor: String, mapa_: String, sitio_: String) -> String:
	var no := _puede_combatir()
	if no != "":
		return FRASES_RETO[no]
	var e := _cartel(P_, TEXTOS["abriendo"])
	var r: String = await Red.crear_sala()
	var fallo: String = "" if r == "ok" else str(FRASES_RETO.get(r, FRASES["otro"]))
	var codigo: String = Red.codigo
	if fallo == "":
		var c := PanelBeta.credenciales()
		var cuerpo := {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", "")), "p_datos": {"texto": TEXTOS["reto_texto"] % autor,
			"mapa": mapa_, "sitio": sitio_, "aviso": false, "adjunto": {"tipo": "reto", "codigo": codigo, "para": nombre}}}
		var rr = await PanelBeta._transporte("pkh_charla_enviar", cuerpo)
		if _estado_de(rr) == "espera":   # se acababa de escribir: se espera y se prueba otra vez
			await P_.get_tree().create_timer(ESPERA_ENVIO).timeout
			rr = await PanelBeta._transporte("pkh_charla_enviar", cuerpo)
		if _estado_de(rr) != "ok":
			fallo = frase(_estado_de(rr), rr)
	P_.cerrar(e)
	if fallo != "":
		Red.cerrar()
		return fallo
	var llega: bool = await P_.esperar_red(TEXTOS["esperando"] % autor, func(): return Red.enlazado)
	if not llega:
		Red.cerrar()
		_retos_muertos[codigo] = true
		return FRASES_RETO["nadie"] % autor
	_retos_muertos[codigo] = true
	await P_.sala()
	Red.cerrar()
	return ""

static func _aceptar_reto(P_, codigo: String, autor: String) -> String:
	var no := _puede_combatir()
	if no != "":
		return FRASES_RETO[no]
	var e := _cartel(P_, TEXTOS["entrando"] % autor)
	var r: String = await Red.unirse_sala(codigo)
	P_.cerrar(e)
	if r != "ok":
		Red.cerrar()
		if r != "sin_conexion":
			_retos_muertos[codigo] = true
		return str(FRASES_RETO.get(r, FRASES["otro"]))
	_retos_muertos[codigo] = true
	await P_.sala()
	Red.cerrar()
	return ""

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
	_estirar(true)
	leer.call_deferred()
	ping.call_deferred()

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

## Móvil en vertical: la charla se queda con todo el alto (el panel de botones se quita); al soltarlo, todo vuelve a su sitio.
func _estirar(si: bool) -> void:
	if not _vertical():
		return
	var alto: float = get_viewport().get_visible_rect().size.y
	if si:
		if not P.panel.visible and P.marco.size.y == alto:
			return
		P.marco.size = Vector2(P.marco.size.x, alto)
		P.solape = 0.0
		P.panel.visible = false
	else:
		if P.panel.visible:
			return
		P._recolocar()
	P.capa_ui.position.y = P.marco.size.y - P.solape - P.JUEGO.y
	_repintar()

func _vertical() -> bool:
	return _tactil() and Partida.manejo == "panel"

func _con_teclado() -> bool:
	return escribiendo and fase == "charla" and not tapada

## Deja sitio a otra pantalla (lista de alimañas, mapa) y, al acabar, vuelve.
func _tapar(si: bool) -> void:
	tapada = si
	if si:
		escribiendo = false
	_llevar_teclado()
	_estirar(not si)
	_repintar()

func _process(d: float) -> void:
	if _soy_la_de_arriba() and not tapada:
		_estirar(true)
	_llevar_teclado()
	if fase in ["charla", "menu", "mas"]:
		_t_leer += d
		_t_ping += d
		if _t_leer >= REFRESCO and not _leyendo:
			leer(lecturas % COMPLETA == 0)
		if _t_ping >= REFRESCO and not _pidiendo_ping:
			ping()
	# Dedo quieto sobre un mensaje: su menú.
	if _toque["activo"] and fase == "charla" and not _toque.get("arrastra", false) and str(_toque.get("msg", "")) != "":
		_toque["tiempo"] = float(_toque.get("tiempo", 0.0)) + d
		if float(_toque["tiempo"]) >= MANTENER:
			_toque["activo"] = false
			if _tactil():
				P.panel.vibrar()
			_accion("mantener:" + str(_toque["msg"]))

# ---------------------------------------------------------------- servidor

static func _estado_de(r: Variant) -> String:
	var e := str(r.get("estado", "")) if typeof(r) == TYPE_DICTIONARY else ""
	return e if e != "" else "sin_conexion"

static func frase(estado: String, r: Variant = null) -> String:
	if estado == "callado":
		var hasta := PanelBeta.fecha(str(r.get("hasta", ""))) if typeof(r) == TYPE_DICTIONARY else ""
		return FRASES["callado"] % hasta.replace(" ", " a las ") if hasta != "" else str(FRASES["callado_sin_fecha"])
	return str(FRASES.get(estado, FRASES["otro"]))

## Texto llano de una línea: sin saltos ni signos raros de control.
static func limpiar(s: String) -> String:
	return PanelBeta._linea(s).substr(0, TEXTO_MAX).strip_edges()

static func _campo_limpio(m: Dictionary, cual: String, tope: int) -> String:
	return PanelBeta._linea(m.get(cual, "") if m.get(cual) != null else "").substr(0, tope)

static func _es_num(v: Variant) -> bool:
	return typeof(v) in [TYPE_INT, TYPE_FLOAT]

static func _lista(r: Dictionary, cual: String) -> Array:
	return r[cual] if typeof(r.get(cual)) == TYPE_ARRAY else []

static func ahora() -> float:
	return ahora_fijo if ahora_fijo >= 0.0 else Time.get_unix_time_from_system()

## «HOY», «AYER» o «12-12», según el día de ese mensaje en la hora del aparato.
static func rotulo_dia(dia: String) -> String:
	for i in 2:
		if dia == PanelBeta.fecha(Time.get_datetime_string_from_unix_time(int(ahora()) - i * 86400)).left(5):
			return TEXTOS["hoy"] if i == 0 else TEXTOS["ayer"]
	return dia

static func _mensaje_limpio(m: Variant) -> Dictionary:
	if typeof(m) != TYPE_DICTIONARY or not _es_num(m.get("id")):
		return {}
	var creada := str(m.get("creada", ""))
	var cuando := PanelBeta.fecha(creada)
	var res := {
		"id": int(m["id"]), "yo": m.get("yo") == true,
		"autor": _campo_limpio(m, "autor", 24),
		"texto": Emojis.sin_cuadrados(_campo_limpio(m, "texto", TEXTO_MAX)),
		"mapa": _campo_limpio(m, "mapa", 60), "sitio": _campo_limpio(m, "sitio", 60),
		"aviso": m.get("aviso") == true,
		"hora": cuando.right(5), "dia": cuando.left(5),
		"unix": Time.get_unix_time_from_datetime_string(creada.substr(0, 19)) if creada.length() >= 19 else 0,
		"responde": {}, "reacciones": [], "adjunto": {},
	}
	var q = m.get("responde")
	if typeof(q) == TYPE_DICTIONARY and _es_num(q.get("id")):
		res["responde"] = {"id": int(q["id"]), "autor": _campo_limpio(q, "autor", 24), "texto": Emojis.sin_cuadrados(_campo_limpio(q, "texto", 60))}
	for x in _lista(m, "reacciones"):
		if typeof(x) == TYPE_DICTIONARY and REACCIONES.has(str(x.get("emoji", ""))) and _es_num(x.get("n")):
			res["reacciones"].append({"emoji": str(x["emoji"]), "n": int(x["n"]), "mia": x.get("mia") == true})
	res["reacciones"].sort_custom(func(a, b): return REACCIONES.find(a["emoji"]) < REACCIONES.find(b["emoji"]))
	var a = m.get("adjunto")
	if typeof(a) == TYPE_DICTIONARY:
		if a.get("tipo") == "alimana":
			res["adjunto"] = {"tipo": "alimana", "especie": str(a.get("especie", "")), "nivel": int(a["nivel"]) if _es_num(a.get("nivel")) else 1, "mote": Emojis.sin_cuadrados(_campo_limpio(a, "mote", 14))}
		elif a.get("tipo") == "reto":
			res["adjunto"] = {"tipo": "reto", "codigo": str(a.get("codigo", "")), "para": _campo_limpio(a, "para", 12)}
	return res

func _quien() -> Dictionary:
	var c := PanelBeta.credenciales()
	return {"p_nombre": str(c.get("nombre", "")), "p_pin": str(c.get("pin", ""))}

## Trae lo nuevo desde lo último leído, las reacciones y lo borrado; con «todo», los últimos 100 otra vez.
func leer(todo: bool = false) -> void:
	if _leyendo:
		_releer = _releer or todo
		return
	_leyendo = true
	_t_leer = 0.0
	var desde := 0 if todo or lecturas == 0 else ultimo_id
	var cuerpo := _quien()
	cuerpo.merge({"p_desde": desde, "p_antes": 0})
	var r = await PanelBeta._transporte("pkh_charla_leer", cuerpo)
	_leyendo = false
	var e := _estado_de(r)
	if e == "ok":
		_fallos = 0
		var estaba := [caido, soy_creador, fase, avisos]
		caido = false
		soy_creador = r.get("creador") == true
		if lecturas == 0:
			sin_mas = _lista(r, "mensajes").size() < 100
		lecturas += 1
		var distinto := _mezclar(r, desde)
		ultimo_id = int(r["ultimo_id"]) if _es_num(r.get("ultimo_id")) else ultimo_id
		_visto()
		if fase == "cargando":
			fase = "charla"
			if not _tactil():
				_poner_editor.call_deferred()
		if fase == "menu" and mensaje(elegido).is_empty():
			_cerrar_menu()
		if responde_a >= 0 and mensaje(responde_a).is_empty():
			responde_a = -1
		if distinto or estaba != [caido, soy_creador, fase, avisos]:
			_acotar()
			_repintar()
	elif fase == "cargando":
		fase = "cerrada"       # no se ha podido entrar: se dice por qué y solo queda «Volver»
		motivo = frase(e, r)
		_repintar()
	else:
		_fallos += 1
		if _fallos == 3:
			caido = true
			_repintar()
	if _releer:
		_releer = false
		leer(true)
	asentado.emit()

## Junta lo que llega con lo que ya había. true si algo ha cambiado.
func _mezclar(r: Dictionary, desde: int) -> bool:
	var por_id := {}
	for m in mensajes:
		por_id[m["id"]] = m
	var venidos := {}
	for m in _lista(r, "mensajes"):
		var ml := _mensaje_limpio(m)
		if not ml.is_empty():
			venidos[ml["id"]] = ml
	if desde == 0:   # lectura entera: lo que ya no viene es que se ha ido
		var primero: int = venidos.keys().min() if _lista(r, "mensajes").size() >= 100 else 0   # menos de 100: ha venido todo
		for id in por_id.keys():
			if id >= primero and not venidos.has(id):
				por_id.erase(id)
	var llegados := 0
	for id in venidos:
		if not por_id.has(id) and id > ultimo_id and not es_mio(venidos[id]):
			llegados += 1
		por_id[id] = venidos[id]
	for m in _lista(r, "cambios"):
		var mc := _mensaje_limpio(m)
		if not mc.is_empty() and por_id.has(mc["id"]):
			por_id[mc["id"]] = mc
	for id in _lista(r, "borrados"):
		if _es_num(id):
			por_id.erase(int(id))
	avisos = []
	for a in _lista(r, "avisos"):
		var al := _mensaje_limpio(a)
		if not al.is_empty() and avisos.size() < 3:
			avisos.append(al)
	if not soy_creador:   # lo fijado arriba no se repite en la lista (al creador sí: desde ahí lo quita)
		for a in avisos:
			por_id.erase(a["id"])
	var ids := por_id.keys()
	ids.sort()
	var lista := ids.map(func(id): return por_id[id])
	if lista == mensajes:
		return false
	var alto_antes: float = plan()["alto_lista"]
	mensajes = lista
	_cambio += 1
	if desplazo > 0.0:   # se está leyendo más arriba: lo que entra abajo no mueve la vista
		desplazo = maxf(1.0, desplazo + float(plan()["alto_lista"]) - alto_antes)
		nuevos_abajo += llegados
	return true

## Los 50 de antes, al llegar arriba del todo.
func leer_antes() -> void:
	if sin_mas or _leyendo or mensajes.is_empty():
		return
	_leyendo = true
	var cuerpo := _quien()
	cuerpo.merge({"p_desde": 0, "p_antes": int(mensajes[0]["id"])})
	var r = await PanelBeta._transporte("pkh_charla_leer", cuerpo)
	_leyendo = false
	if _estado_de(r) == "ok":
		var viejos: Array = []
		var fijos := avisos.map(func(a): return a["id"])
		for m in _lista(r, "mensajes"):
			var ml := _mensaje_limpio(m)
			if not ml.is_empty() and ml["id"] < mensajes[0]["id"] and (soy_creador or not fijos.has(ml["id"])):
				viejos.append(ml)
		sin_mas = _lista(r, "mensajes").size() < 50
		mensajes = viejos + mensajes   # la lista se mide desde abajo: lo que se está viendo no se mueve
		_cambio += 1
		_repintar()
	asentado.emit()

## Dice al servidor que se está aquí (y si se está escribiendo) y trae quién más está.
func ping() -> void:
	if _pidiendo_ping or fase == "cerrada":
		return
	_pidiendo_ping = true
	_t_ping = 0.0
	var M = P.mundo
	var cuerpo := _quien()
	cuerpo.merge({"p_datos": {"escribiendo": _texto_escrito().strip_edges() != "", "mapa": mapa, "sitio": sitio, "x": int(M.jx), "y": int(M.jy)}, "p_desde": ultimo_id})
	var r = await PanelBeta._transporte("pkh_charla_ping", cuerpo)
	_pidiendo_ping = false
	if _estado_de(r) != "ok":
		return
	var antes := [jugando, en_acceso, otros_escriben]
	en_acceso = int(r["en_el_acceso"]) if _es_num(r.get("en_el_acceso")) else en_acceso
	jugando = []
	for j in _lista(r, "jugando"):
		if typeof(j) == TYPE_DICTIONARY:
			var d: Dictionary = j["donde"] if typeof(j.get("donde")) == TYPE_DICTIONARY else {}
			jugando.append({"nombre": _campo_limpio(j, "nombre", 24), "autor": _campo_limpio(j, "autor", 24), "mapa": _campo_limpio(d, "mapa", 60), "sitio": _campo_limpio(d, "sitio", 60)})
	otros_escriben = _lista(r, "escribiendo").map(func(x): return PanelBeta._linea(x).substr(0, 24))
	if antes != [jugando, en_acceso, otros_escriben]:
		_repintar()

## Deja apuntado en la partida hasta dónde se ha leído, para que el globito del botón no cuente lo ya visto.
func _visto() -> void:
	if ultimo_id > int(Partida.datos.get("charla_visto", 0)):
		Partida.datos["charla_visto"] = ultimo_id

## Manda un mensaje con esos datos. true si ha salido.
func _mandar(datos: Dictionary) -> bool:
	if ocupado:
		return false
	var cuerpo := _quien()
	cuerpo["p_datos"] = {"texto": "", "mapa": mapa, "sitio": sitio, "aviso": false}
	cuerpo["p_datos"].merge(datos, true)
	if responde_a >= 0:
		cuerpo["p_datos"]["responde_a"] = responde_a
	ultimo_envio = cuerpo
	ocupado = true
	nota_error = ""
	nota_bien = ""
	_repintar()
	var r = await PanelBeta._transporte("pkh_charla_enviar", cuerpo)
	ocupado = false
	var e := _estado_de(r)
	if e == "ok":
		responde_a = -1
		desplazo = 0.0
		nuevos_abajo = 0
		await leer()
	else:
		nota_error = frase(e, r)   # lo escrito sigue en el campo
		asentado.emit()
	_repintar()
	return e == "ok"

func enviar() -> void:
	if fase != "charla" or ocupado:
		return
	var t := limpiar(_texto_escrito())
	if t == "":
		nota_bien = ""
		nota_error = frase("corto")
		_repintar()
		asentado.emit()
		return
	if await _mandar({"texto": t, "aviso": como_aviso and soy_creador}):
		poner_texto("")
		como_aviso = false
		_repintar()

## Pone o quita una reacción.
func reaccionar(id: int, emoji: String) -> void:
	if ocupado or mensaje(id).is_empty() or not REACCIONES.has(emoji):
		return
	ocupado = true
	var cuerpo := _quien()
	cuerpo.merge({"p_id": id, "p_emoji": emoji})
	var r = await PanelBeta._transporte("pkh_charla_reaccionar", cuerpo)
	ocupado = false
	var e := _estado_de(r)
	if e == "ok":
		nota_error = ""
	else:
		nota_error = frase(e, r)
	_repintar()
	await leer(true)

## Creador: borrar, quitar un aviso, callar un día, dejar hablar o pasar a sugerencias.
func moderar(id: int, accion: String) -> void:
	if not soy_creador or ocupado or mensaje(id).is_empty() or not (accion in ACCIONES):
		return
	ocupado = true
	_repintar()
	var cuerpo := _quien()
	cuerpo.merge({"p_id": id, "p_accion": accion})
	var r = await PanelBeta._transporte("pkh_charla_moderar", cuerpo)
	ocupado = false
	var e := _estado_de(r)
	nota_error = "" if e == "ok" else str(FRASES_MODERAR.get(e, frase(e, r)))
	nota_bien = str(FRASES_MODERAR[accion]) if e == "ok" else ""
	_repintar()
	await leer(true)

# ---------------------------------------------------------------- lo que hace

func mensaje(id: int) -> Dictionary:
	for m in mensajes:
		if m["id"] == id:
			return m
	return {}

func es_mio(m: Dictionary) -> bool:
	var c := PanelBeta.credenciales()
	return m.get("yo", false) or (not c.is_empty() and str(m["autor"]).strip_edges().to_lower() == str(c["nombre"]).strip_edges().to_lower())

## El que está jugando con ese nombre de autor ({} si no está).
func jugador(autor: String) -> Dictionary:
	for j in jugando:
		if str(j["autor"]).to_lower() == autor.to_lower():
			return j
	return {}

## El nombre tal como se escribe de quien tiene esa clave (el reto viaja con la clave).
func nombre_de(clave: String) -> String:
	for j in jugando:
		if j["nombre"] == clave:
			return j["autor"]
	for m in mensajes:
		if str(m["autor"]).to_lower() == clave:
			return m["autor"]
	return clave

func se_puede_aceptar(m: Dictionary) -> bool:
	var a: Dictionary = m["adjunto"]
	return a.get("tipo") == "reto" and not es_mio(m) and str(a["para"]) == str(_quien()["p_nombre"]).strip_edges().to_lower() and _reto_vivo(m)

func _reto_vivo(m: Dictionary) -> bool:
	return not _retos_muertos.has(m["adjunto"]["codigo"]) and ahora() - float(m["unix"]) < RETO_VALE

func _cerrar_menu() -> void:
	fase = "charla"
	elegido = -1
	foco_menu = 0

func _salir(valor: Variant) -> void:
	_quitar_editor()
	escribiendo = false
	_llevar_teclado()
	_estirar(false)
	cerrado.emit(valor)

func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	match p[0]:
		"volver":
			_salir("")
			return
		"modo":
			if soy_creador and fase == "charla":
				como_aviso = p[1] == "aviso"
		"escribir":
			_abrir_teclado(true)
		"enviar":
			await enviar()
		"mas":
			if fase == "charla":
				fase = "mas"
				foco_menu = 0
		"no_responder":
			responde_a = -1
		"abajo":
			desplazo = 0.0
			nuevos_abajo = 0
		"mantener":
			if fase == "charla" and not mensaje(int(p[1])).is_empty():
				elegido = int(p[1])
				foco_menu = 0
				fase = "menu"
		"reac":
			var cual := int(p[1])
			_cerrar_menu()
			await reaccionar(cual, REACCIONES[int(p[2])])
		"aceptar_reto":
			var mr := mensaje(int(p[1]))
			if not mr.is_empty() and se_puede_aceptar(mr):
				_salir({"que": "aceptar", "codigo": mr["adjunto"]["codigo"], "autor": mr["autor"]})
				return
		"hacer":
			await _hacer(p[1])
		"nada":
			_cerrar_menu()
	_repintar()

## Un botón de los dos menús (el del mensaje y el de «+»).
func _hacer(cual: String) -> void:
	var m := mensaje(elegido)
	var id := elegido
	_cerrar_menu()
	match cual:
		"mas_alimana":
			await ensenar_alimana()
		"mas_sitio":
			await _mandar({"texto": (TEXTOS["mi_sitio"] % sitio).substr(0, TEXTO_MAX)})
		"responder":
			responde_a = id
			if _tactil():
				_abrir_teclado(true)
		"donde":
			await ver_donde(m)
		"retar":
			var j := jugador(str(m.get("autor", "")))
			if not j.is_empty():
				_salir({"que": "retar", "nombre": j["nombre"], "autor": j["autor"]})
		_:
			await moderar(id, cual)

## Se elige del equipo o de la caja; lo que haya escrito en el campo va con la ficha.
func ensenar_alimana() -> void:
	var Alimana = load("res://codigo/alimana.gd")
	var todas: Array = Partida.datos["equipo"] + Partida.datos["caja"]
	if todas.is_empty():
		nota_error = "Todavía no tienes ninguna alimaña que enseñar."
		return
	var rotulos: Array = todas.map(func(i): return "%s · nv %d" % [Alimana.nombre(i), int(i["nivel"])])
	_tapar(true)
	var op: int = await P.elegir(TEXTOS["que_alimana"], rotulos, true)
	_tapar(false)
	if op < 0 or op >= todas.size():
		return
	var ind: Dictionary = todas[op]
	if await _mandar({"texto": limpiar(_texto_escrito()), "adjunto": {"tipo": "alimana", "especie": str(ind["especie"]), "nivel": int(ind["nivel"]), "mote": str(ind.get("mote", ""))}}):
		poner_texto("")

## Abre el Mapa con el sitio de esa persona marcado: donde está jugando o, si no juega, desde donde escribió.
func ver_donde(m: Dictionary) -> void:
	if m.is_empty():
		return
	var j := jugador(str(m["autor"]))
	var d: Dictionary = j if not j.is_empty() and (j["mapa"] != "" or j["sitio"] != "") else m
	var rotulo: String = d["sitio"] if d["sitio"] != "" else PanelBeta.nombre_sitio(str(d["mapa"]))
	if rotulo == "":
		nota_error = TEXTOS["sin_sitio"] % m["autor"]
		return
	var en_mapa := ""
	for id in Datos.region.get("sitios", {}):
		if (Datos.region["sitios"][id].get("mapas", []) as Array).has(d["mapa"]):
			en_mapa = id
	if en_mapa == "":
		nota_error = TEXTOS["fuera_del_mapa"] % [m["autor"], rotulo]
		return
	_tapar(true)
	var r: Control = load("res://codigo/pantalla_region.gd").new()
	r.marcado = en_mapa
	r.marcado_linea = TEXTOS["esta_en" if d == j else "escribio_en"] % [m["autor"], rotulo]
	P.abrir(r)
	get_tree().process_frame.connect(r.queue_redraw, CONNECT_ONE_SHOT | CONNECT_DEFERRED)   # ya con la pantalla en su sitio
	await r.cerrado
	P.cerrar(r)
	_tapar(false)

## Los botones del menú abierto: [{"id", "rotulo", "accion", "mitad"}].
func acciones_menu() -> Array:
	if fase == "mas":
		return [{"accion": "mas_alimana", "rotulo": TEXTOS["mas_alimana"]}, {"accion": "mas_sitio", "rotulo": "📍 " + str(TEXTOS["mas_sitio"])}] if sitio != "" else [{"accion": "mas_alimana", "rotulo": TEXTOS["mas_alimana"]}]
	var m := mensaje(elegido)
	if m.is_empty():
		return []
	var autor: String = m["autor"]
	var a: Array = [{"accion": "responder", "rotulo": TEXTOS["responder"]}]
	if not es_mio(m):
		a.append({"accion": "donde", "rotulo": "📍 " + str(TEXTOS["donde"]) % autor})
		if not Nube.creador and not jugador(autor).is_empty():
			a.append({"accion": "retar", "rotulo": TEXTOS["retar"] % autor})
	if soy_creador:
		a.append({"accion": "a_sugerencias", "rotulo": TEXTOS["a_sugerencias"], "mitad": true})
		a.append({"accion": "borrar", "rotulo": TEXTOS["borrar"], "mitad": true})
		a.append({"accion": "callar", "rotulo": TEXTOS["callar"] % autor, "mitad": true})
		a.append({"accion": "descallar", "rotulo": TEXTOS["descallar"] % autor, "mitad": true})
		if m["aviso"]:
			a.append({"accion": "desfijar", "rotulo": TEXTOS["desfijar"]})
	return a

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
		nuevos_abajo = 0
	_llevar_teclado()
	_repintar()

## Móvil en vertical: en la franja de los botones. En horizontal: en la parte de abajo del juego.
func _llevar_teclado() -> void:
	if teclado == null:
		return
	var ver := _con_teclado() and _soy_la_de_arriba()
	var r := Rect2(P.panel.position, P.panel.size) if _vertical() else Rect2(P.marco.position + Vector2(0, P.marco.size.y * 0.5), Vector2(P.marco.size.x, P.marco.size.y * 0.5))
	if teclado.visible != ver or teclado.position != r.position or teclado.size != r.size or teclado.apagado != ocupado:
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
	if ocupado or tapada:
		return
	if fase in ["menu", "mas"]:
		var bs: Array = plan()["menu"]["botones"]
		match a:
			"arriba", "izquierda": foco_menu = maxi(0, foco_menu - 1)
			"abajo", "derecha": foco_menu = mini(bs.size() - 1, foco_menu + 1)
			"aceptar": _accion(str(bs[clampi(foco_menu, 0, bs.size() - 1)]["id"]))
			"cancelar", "menu": _accion("nada")
		_repintar()
		return
	match a:
		"arriba": mover(roundf(80 * float(plan()["k"])))
		"abajo": mover(-roundf(80 * float(plan()["k"])))
		"aceptar": _accion("enviar" if fase == "charla" else "volver")
		"cancelar", "menu": _accion("volver")

## Sube (positivo) o baja la lista; cerca de lo más viejo, pide los de antes.
func mover(dy: float) -> void:
	desplazo += dy
	_acotar()
	if desplazo <= 0.0:
		nuevos_abajo = 0
	var pl := plan()
	if dy > 0.0 and float(pl["y_lista"]) > -roundf(120 * float(pl["k"])):
		leer_antes()
	_repintar()

func _acotar() -> void:
	var pl := plan()
	desplazo = clampf(desplazo, 0.0, maxf(0.0, float(pl["alto_lista"]) - (pl["lista"] as Rect2).size.y))

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba() or tapada:
		return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if fase == "charla":
			mover(40.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -40.0)
		return
	if ev is InputEventMouseMotion and _toque["activo"]:
		var pos_m: Vector2 = make_input_local(ev).position
		if _toque.get("en_lista", false) and (_toque.get("arrastra", false) or absf(pos_m.y - float(_toque["y0"])) > 10.0):
			_toque["arrastra"] = true
			mover(pos_m.y - float(_toque["y"]))
			_toque["y"] = pos_m.y
		return
	if not (ev is InputEventMouseButton):
		return
	var pos: Vector2 = make_input_local(ev).position
	if ev.button_index == MOUSE_BUTTON_RIGHT and ev.pressed and fase == "charla":
		var md := _mensaje_en(pos)   # en ordenador, el botón derecho abre el menú del mensaje
		if md != "":
			get_viewport().set_input_as_handled()
			_accion("mantener:" + md)
		return
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if ev.pressed:
		_toque = {"activo": true, "zona": zona_en(pos), "msg": _mensaje_en(pos), "y0": pos.y, "y": pos.y, "tiempo": 0.0, "arrastra": false,
			"en_lista": fase == "charla" and (plan()["lista"] as Rect2).has_point(pos)}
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
		elif z == "" and fase in ["menu", "mas"] and not (plan()["menu"]["r"] as Rect2).has_point(pos):
			_accion("nada")   # tocar fuera cierra el menú
		elif escribiendo and _toque["en_lista"] and not _toque["arrastra"]:
			_abrir_teclado(false)   # tocar la charla recoge el teclado

func _mensaje_en(p: Vector2) -> String:
	for z in zonas():
		if str(z["id"]).begins_with("msg:") and (z["r"] as Rect2).has_point(p):
			return str(z["id"]).substr(4)
	return ""

## Qué se puede tocar ahora: [{"id", "r"}] en coordenadas de esta pantalla.
func zonas() -> Array:
	var pl := plan()
	var res: Array = []
	if fase in ["menu", "mas"]:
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
	res.append({"id": "mas", "r": pl["mas"]})
	if not _con_teclado():   # con el teclado del juego, «Enviar» es una de sus teclas
		res.append({"id": "enviar", "r": pl["enviar"]})
	if responde_a >= 0:
		res.append({"id": "no_responder", "r": pl["no_responder"]})
	if (pl["abajo"] as Rect2).size.x > 0.0:
		res.append({"id": "abajo", "r": pl["abajo"]})
	var lista: Rect2 = pl["lista"]
	var fichas: Array = pl["fichas"]
	for i in fichas.size():
		var f: Dictionary = fichas[i]
		var id: int = mensajes[i]["id"]
		var o := lista.position + (f["r"] as Rect2).position + Vector2(0, float(pl["y_lista"]))
		var en_pantalla := Rect2(o, (f["r"] as Rect2).size).intersection(lista)
		if en_pantalla.size.y <= 0.0:
			continue
		for c in f["chips"]:
			var rc := Rect2(o + (c["r"] as Rect2).position, (c["r"] as Rect2).size)
			if lista.encloses(rc):
				res.append({"id": "reac:%d:%d" % [id, REACCIONES.find(c["emoji"])], "r": rc})
		if f.has("aceptar"):
			var ra := Rect2(o + (f["aceptar"] as Rect2).position, (f["aceptar"] as Rect2).size)
			if lista.intersects(ra):
				res.append({"id": "aceptar_reto:%d" % id, "r": ra.intersection(lista)})
		if en_pantalla.size.y >= minf((f["r"] as Rect2).size.y, lista.size.y) * 0.3:
			res.append({"id": "msg:%d" % id, "r": en_pantalla})
	return res

func zona_en(p: Vector2) -> String:
	var z := zonas()
	for una in z:
		if not str(una["id"]).begins_with("msg:") and (una["r"] as Rect2).has_point(p):
			return str(una["id"])
	var m := _mensaje_en(p)
	return "msg:" + m if m != "" else ""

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
		if _con_teclado():
			alto = P.panel.position.y if _vertical() else P.marco.size.y * 0.5   # lo de abajo se lo lleva el teclado
	return Rect2(0, arriba, 960, alto)

func _cita_de(autor: String, t: String) -> String:
	return "%s: %s" % [autor, t if t != "" else str(TEXTOS["cita_alimana"])]

## Lo que mide un mensaje a ese ancho. «r» va en la lista; las demás piezas, desde la esquina de «r».
func _medir(m: Dictionary, y: float, ancho: float, k: float) -> Dictionary:
	var mio := es_mio(m)
	var px := roundf(12 * k)
	var w_max := roundf(ancho * 0.86)
	var dentro := w_max - 2 * px
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	var f := {"mio": mio, "px": px, "chips": [], "autor": TEXTOS["tu"] % m["autor"] if mio else str(m["autor"])}
	f["autor_w"] = UI.ancho_texto(str(f["autor"]), t_cab) + maxf(1.0, t_cab * 0.04)
	f["resto"] = " · " + str(m["hora"]) + (" · " + str(m["sitio"]) if str(m["sitio"]) != "" and not mio else "")
	f["resto"] = PanelBeta._linea_corta(str(f["resto"]), dentro - float(f["autor_w"]), t_cab)
	var w: float = float(f["autor_w"]) + UI.ancho_texto(str(f["resto"]), t_cab)
	var alto_cab := UI.fuente().get_height(t_cab)
	var yy := roundf(8 * k) + alto_cab + roundf(2 * k)
	if not (m["responde"] as Dictionary).is_empty():
		f["cita"] = PanelBeta._linea_corta(_cita_de(m["responde"]["autor"], m["responde"]["texto"]), dentro - roundf(18 * k), t_cab)
		f["cita_r"] = Rect2(px, yy + roundf(2 * k), 0, alto_cab + roundf(8 * k))
		w = maxf(w, UI.ancho_texto(str(f["cita"]), t_cab) + roundf(20 * k))
		yy = (f["cita_r"] as Rect2).end.y + roundf(4 * k)
	if str(m["texto"]) != "":
		w = maxf(w, minf(dentro, UI.fuente().get_multiline_string_size(str(m["texto"]), HORIZONTAL_ALIGNMENT_LEFT, dentro, t_txt, -1, PanelBeta.CORTE).x + 2.0))
		f["y_txt"] = yy
		yy += PanelBeta._alto(str(m["texto"]), w, t_txt) + roundf(3 * k)
	var tipo := str(m["adjunto"].get("tipo", ""))
	if tipo != "":
		w = maxf(w, minf(dentro, roundf(250 * k)))
		var acepta := tipo == "reto" and se_puede_aceptar(m)
		f["adj_r"] = Rect2(px, yy + roundf(3 * k), 0, roundf((66 if tipo == "alimana" else (96 if acepta else 42)) * k))
		if acepta:
			f["aceptar"] = Rect2(px + roundf(8 * k), (f["adj_r"] as Rect2).position.y + roundf(42 * k), w - roundf(16 * k), roundf(46 * k))
		yy = (f["adj_r"] as Rect2).end.y + roundf(5 * k)
	if not (m["reacciones"] as Array).is_empty():
		var xc := px
		var h_c := roundf(28 * k)
		yy += roundf(3 * k)
		for x in m["reacciones"]:
			var wc := roundf(34 * k) + UI.ancho_texto(str(x["n"]), t_cab) + roundf(8 * k)
			if xc > px and xc + wc > px + dentro:
				xc = px
				yy += h_c + roundf(4 * k)
			f["chips"].append({"r": Rect2(xc, yy, wc, h_c), "emoji": x["emoji"], "n": x["n"], "mia": x["mia"]})
			w = maxf(w, xc + wc - px)
			xc += wc + roundf(6 * k)
		yy += h_c + roundf(2 * k)
	for cual in ["cita_r", "adj_r"]:
		if f.has(cual):
			f[cual] = Rect2((f[cual] as Rect2).position, Vector2(w, (f[cual] as Rect2).size.y))
	if f.has("aceptar"):
		f["aceptar"] = Rect2((f["aceptar"] as Rect2).position, Vector2(w - roundf(16 * k), (f["aceptar"] as Rect2).size.y))
	f["w"] = w
	f["sombra"] = PanelBeta._m("sombra_tarjeta", k)
	var total := w + 2 * px
	f["r"] = Rect2(ancho - total if mio else 0.0, y, total, yy + roundf(7 * k) + float(f["sombra"]))
	return f

## Todos los mensajes medidos y apilados, con su raya de día. Se guarda: medir cien textos en cada cuadro es caro.
func _fichas(wi: float, k: float) -> Dictionary:
	var clave := [_cambio, wi, k, _retos_muertos.size(), int(ahora() / 60.0), jugando.size()]
	if _medido.get("clave") == clave:
		return _medido
	var fichas: Array = []
	var yy := 0.0
	var dia := ""
	for m in mensajes:
		var y_dia := -1.0
		if m["dia"] != dia:
			dia = m["dia"]
			y_dia = yy + roundf(2 * k)
			yy += roundf(26 * k)
		var f := _medir(m, yy, wi, k)
		if y_dia >= 0.0:
			f["y_dia"] = y_dia
			f["dia"] = rotulo_dia(dia)
		fichas.append(f)
		yy += (f["r"] as Rect2).size.y + roundf(8 * k)
	_medido = {"clave": clave, "fichas": fichas, "alto": yy}
	return _medido

## Quién sale en las caritas: los que juegan y, en gris, los últimos que han escrito.
func caritas() -> Array:
	var res: Array = jugando.map(func(j): return {"autor": j["autor"], "juega": true})
	var vistos := jugando.map(func(j): return str(j["autor"]).to_lower())
	for i in range(mensajes.size() - 1, -1, -1):
		var a := str(mensajes[i]["autor"])
		if a != "" and not vistos.has(a.to_lower()):
			vistos.append(a.to_lower())
			res.append({"autor": a, "juega": false})
	return res

func subtitulo() -> String:
	return TEXTOS["sub"] % [jugando.size(), en_acceso] if en_acceso > 0 else str(TEXTOS["sub_sin"])

## Dónde va cada cosa. Las medidas son las de la maqueta (un móvil de 540 de ancho) por «k».
func plan() -> Dictionary:
	var z := zona()
	var k := 960.0 / 540.0 if z.size.y >= 1000.0 or _vertical() else 1.2
	var p := {"z": z, "k": k}
	var xi := roundf(14 * k)
	var wi := 960.0 - 2 * xi
	p["xi"] = xi
	p["wi"] = wi
	var t_txt := PanelBeta._l("texto", k)
	var t_cab := PanelBeta._l("menudo", k)
	var alto_cab := UI.fuente().get_height(t_cab)
	var borde := PanelBeta._m("borde", k)
	# Cabecera
	var cab := Rect2(0, z.position.y, 960, roundf(62 * k))
	p["cabecera"] = cab
	var lado := roundf(38 * k)
	p["volver"] = Rect2(xi, cab.position.y + (cab.size.y - lado - borde) / 2.0, lado, lado + PanelBeta._m("sombra_boton", k))
	p["x_titulo"] = xi + lado + roundf(11 * k)
	var y := cab.end.y + roundf(8 * k)
	p["modo_mensaje"] = Rect2()
	p["modo_aviso"] = Rect2()
	if soy_creador and not _con_teclado() and fase in ["charla", "menu", "mas"]:
		var hueco := roundf(8 * k)
		var alto_b := roundf(38 * k)
		p["modo_mensaje"] = Rect2(xi, y, (wi - hueco) / 2.0, alto_b)
		p["modo_aviso"] = Rect2(xi + (wi + hueco) / 2.0, y, (wi - hueco) / 2.0, alto_b)
		y += alto_b + roundf(8 * k)
	# Los avisos fijados, arriba y en amarillo (con el teclado abierto, solo el último y en una línea).
	var fijados: Array = []
	if fase in ["charla", "menu", "mas"]:
		var pa := roundf(12 * k)
		var w_txt := wi - 2 * pa - alto_cab * 1.1
		for a in avisos.slice(0, 1) if _con_teclado() else avisos:
			var s := PanelBeta._linea_corta("%s: %s" % [a["autor"], a["texto"]], w_txt * (0.97 if _con_teclado() else 1.9), t_cab)
			var h := PanelBeta._alto(s, w_txt, t_cab) + roundf(14 * k)
			fijados.append({"r": Rect2(xi, y, wi, h), "texto": s, "pa": pa, "w": w_txt})
			y += h + PanelBeta._m("sombra_tarjeta", k) + roundf(7 * k)
	p["fijados"] = fijados
	# Abajo: la cita, la nota (o el fallo), el campo, «+» y «Enviar».
	var fondo := z.end.y - roundf(10 * k)
	var alto_campo := roundf(46 * k)
	var w_enviar := roundf(96 * k)
	var w_mas := roundf(44 * k)
	var h8 := roundf(7 * k)
	var der := xi + wi
	p["enviar"] = Rect2()
	if not _con_teclado():
		p["enviar"] = Rect2(der - w_enviar, fondo - alto_campo, w_enviar, alto_campo)
		der -= w_enviar + h8
	p["mas"] = Rect2(der - w_mas, fondo - alto_campo, w_mas, alto_campo)
	der -= w_mas + h8
	p["campo"] = Rect2(xi, fondo - alto_campo, der - xi, alto_campo)
	var yb := fondo - alto_campo - roundf(5 * k)
	var q := mensaje(responde_a)
	if not q.is_empty():
		var h_q := alto_cab + roundf(10 * k)
		p["respuesta"] = Rect2(xi, yb - h_q, wi, h_q)
		p["no_responder"] = Rect2(xi + wi - roundf(40 * k), yb - h_q - roundf(4 * k), roundf(40 * k), h_q + roundf(8 * k))
		p["respuesta_t"] = PanelBeta._linea_corta(TEXTOS["respondes"] % [q["autor"], q["texto"] if q["texto"] != "" else TEXTOS["cita_alimana"]], wi - roundf(60 * k), t_cab)
		yb -= h_q + roundf(5 * k)
	var cuenta := ""
	var n := _texto_escrito().length()
	if _con_teclado() or n >= 150:
		cuenta = TEXTOS["queda"] % (TEXTO_MAX - n)
	p["cuenta"] = cuenta
	var w_nota := wi - (UI.ancho_texto(cuenta, t_cab) + roundf(10 * k) if cuenta != "" else 0.0)
	var alto_nota := maxf(alto_cab, PanelBeta._alto(nota_texto(), w_nota, t_cab))
	p["nota"] = Rect2(xi, yb - alto_nota, w_nota, alto_nota)
	var lista := Rect2(xi, y, wi, maxf(40.0, yb - alto_nota - roundf(6 * k) - y))
	p["lista"] = lista
	var med := _fichas(wi, k) if fase in ["charla", "menu", "mas"] else {"fichas": [], "alto": 0.0}
	var alto: float = med["alto"]
	p["fichas"] = med["fichas"]
	p["alto_lista"] = alto
	p["y_lista"] = -(maxf(0.0, alto - lista.size.y) - clampf(desplazo, 0.0, maxf(0.0, alto - lista.size.y)))
	p["abajo"] = Rect2()
	if desplazo > roundf(60 * k):
		var w_ab := roundf(44 * k)
		p["abajo"] = Rect2(lista.end.x - w_ab, lista.end.y - w_ab - roundf(4 * k), w_ab, w_ab)
	p["menu"] = {"botones": [], "r": Rect2()}
	if fase in ["menu", "mas"]:
		p["menu"] = _plan_menu(z, xi, wi, k)
	return p

## El menú de un mensaje (sus reacciones y lo que se puede hacer) o el de «+», sobre la charla.
func _plan_menu(z: Rect2, xi: float, wi: float, k: float) -> Dictionary:
	var pm := roundf(14 * k)
	var t_txt := PanelBeta._l("texto", k)
	var alto_b := roundf(46 * k)
	var sep := roundf(7 * k)
	var x := xi + pm
	var w := wi - 2 * pm
	var y := pm
	var mn := {"pm": pm, "cita": ""}
	var bs: Array = []
	y += UI.fuente().get_height(PanelBeta._l("menudo", k)) + roundf(3 * k)
	if fase == "menu":
		var m := mensaje(elegido)
		var s: String = str(m.get("texto", ""))
		mn["cita"] = PanelBeta._linea_corta(s, w * 1.9, t_txt)
		y += PanelBeta._alto(str(mn["cita"]), w, t_txt) + roundf(9 * k)
		var lado := minf(roundf(58 * k), (w - 5 * sep) / 6.0)
		for i in REACCIONES.size():
			bs.append({"id": "reac:%d:%d" % [elegido, i], "r": Rect2(x + i * (lado + sep), y, lado, alto_b), "emoji": REACCIONES[i],
				"mia": (m.get("reacciones", []) as Array).any(func(e): return e["mia"] and e["emoji"] == REACCIONES[i])})
		y += alto_b + sep
	else:
		y += roundf(6 * k)
	var izquierda := true
	for a in acciones_menu():
		var r := Rect2(x, y, w, alto_b)
		if a.get("mitad", false):
			r = Rect2(x if izquierda else x + (w + sep) / 2.0, y, (w - sep) / 2.0, alto_b)
			izquierda = not izquierda
		bs.append({"id": "hacer:" + str(a["accion"]), "r": r, "rotulo": a["rotulo"], "accion": a["accion"]})
		if izquierda:
			y += alto_b + sep
	bs.append({"id": "nada", "r": Rect2(x, y, w, alto_b), "rotulo": TEXTOS["nada"], "accion": "nada"})
	y += alto_b + pm
	var arriba := z.position.y + maxf(roundf(6 * k), (z.size.y - y) / 2.0)
	for b in bs:
		b["r"] = Rect2((b["r"] as Rect2).position + Vector2(0, arriba), (b["r"] as Rect2).size)
	mn["r"] = Rect2(xi, arriba, wi, y)
	mn["botones"] = bs
	return mn

## Lo que se lee encima del campo: el fallo, lo que acaba de pasar, quién está escribiendo o las normas.
func nota_texto() -> String:
	if nota_error != "":
		return nota_error
	if caido:
		return "Sin conexión. Se sigue intentando…"
	if nota_bien != "":
		return nota_bien
	match otros_escriben.size():
		0: return str(TEXTOS["normas_aviso"] if como_aviso and soy_creador else TEXTOS["normas"])
		1: return TEXTOS["escribe_uno"] % otros_escriben[0]
		2: return TEXTOS["escriben_dos"] % otros_escriben
	return TEXTOS["escriben_mas"]

func _colocar() -> void:
	var pl := plan()
	if _lienzo != null:
		_lienzo.position = (pl["lista"] as Rect2).position
		_lienzo.size = (pl["lista"] as Rect2).size
	if _editor != null:
		_editor.position = (pl["campo"] as Rect2).position
		_editor.size = (pl["campo"] as Rect2).size - Vector2(0, PanelBeta._m("sombra_boton", float(pl["k"])))
		_editor.add_theme_font_size_override("font_size", PanelBeta._l("texto", float(pl["k"])))
		var ver := fase == "charla" and not tapada
		if ver and not _editor.visible:
			_editor.grab_focus.call_deferred()
		_editor.visible = ver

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

## Dos espadas cruzadas, pintadas a mano.
static func pintar_espadas(ci: CanvasItem, c: Vector2, q: float, color: Color) -> void:
	for s in [-1.0, 1.0]:
		ci.draw_line(c + Vector2(-q * s, -q), c + Vector2(q * 0.75 * s, q * 0.75), color, maxf(2.0, q * 0.24), true)
		ci.draw_line(c + Vector2(q * 0.2 * s, q * 0.8), c + Vector2(q * 0.8 * s, q * 0.2), color, maxf(2.0, q * 0.2), true)

static func color_de(autor: String) -> Color:
	var T: Dictionary = PanelBeta.TEMA
	var colores := [T["oliva"], T["pizarra"], T["boton_corregir"], Color("6d5aa0"), Color("3f8f7f"), Color("b98a35")]
	return colores[absi(autor.to_lower().hash()) % colores.size()]

func _pintar_cabecera(pl: Dictionary, k: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var cab: Rect2 = pl["cabecera"]
	draw_rect(cab, T["boton_neutro"])
	draw_rect(Rect2(cab.position + Vector2(0, cab.size.y - PanelBeta._m("borde", k)), Vector2(960, PanelBeta._m("borde", k))), T["tinta"])
	var v: Rect2 = pl["volver"]
	PanelBeta._boton(self, v, T["blanco"], "", k, false, false, T["tinta"])
	var c := Vector2(v.get_center().x - roundf(1 * k), v.position.y + (v.size.y - PanelBeta._m("sombra_boton", k)) / 2.0)
	draw_polyline(PackedVector2Array([c + Vector2(4, -7) * k, c + Vector2(-4, 0) * k, c + Vector2(4, 7) * k]), T["tinta"], 3.0 * k, true)
	var x: float = pl["x_titulo"]
	var t_tit := PanelBeta._l("nombre", k)
	var t_cab := PanelBeta._l("menudo", k)
	var alto := UI.fuente().get_height(t_tit) + UI.fuente().get_height(t_cab)
	var y := cab.position.y + (cab.size.y - PanelBeta._m("borde", k) - alto) / 2.0
	PanelBeta._parrafo(self, Vector2(x, y), TEXTOS["titulo"], -1, t_tit, T["tinta"], true)
	var sub := subtitulo()
	PanelBeta._parrafo(self, Vector2(x, y + UI.fuente().get_height(t_tit)), sub, -1, t_cab, T["gris"])
	# Las caritas, de derecha a izquierda, las que quepan.
	var paso := roundf(34 * k)
	var fin: float = float(pl["xi"]) + float(pl["wi"])
	var caben := int((fin - x - maxf(UI.ancho_texto(TEXTOS["titulo"], t_tit), UI.ancho_texto(sub, t_cab)) - 8 * k) / paso)
	var quienes := caritas().slice(0, clampi(caben, 0, 5))
	for i in quienes.size():
		var q: Dictionary = quienes[i]
		var rad := roundf(15 * k)
		var cc := Vector2(fin - rad - (quienes.size() - 1 - i) * paso, cab.position.y + cab.size.y / 2.0)
		draw_circle(cc, rad, T["tinta"], true, -1.0, true)
		draw_circle(cc, rad - 2.5 * k, color_de(q["autor"]) if q["juega"] else Color("a6a69f"), true, -1.0, true)
		PanelBeta._parrafo(self, Vector2(cc.x - rad, cc.y - UI.fuente().get_height(t_cab) / 2.0), str(q["autor"]).left(1).to_upper(), rad * 2, t_cab, T["texto_boton"], true, HORIZONTAL_ALIGNMENT_CENTER)
		if q["juega"]:
			var cp := cc + Vector2(10, 10) * k
			draw_circle(cp, 6.5 * k, T["tinta"], true, -1.0, true)
			draw_circle(cp, 4.5 * k, Color("4caf50"), true, -1.0, true)

func _draw() -> void:
	var pl := plan()
	var z: Rect2 = pl["z"]
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var xi: float = pl["xi"]
	var wi: float = pl["wi"]
	draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["pie"])
	_pintar_cabecera(pl, k)
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	if fase == "cargando" or fase == "cerrada":
		PanelBeta._parrafo(self, Vector2(xi, (pl["cabecera"] as Rect2).end.y + roundf(24 * k)), TEXTOS["cargando"] if fase == "cargando" else motivo, wi, PanelBeta._l("cuerpo", k), T["gris"] if fase == "cargando" else T["tinta"])
		return
	if (pl["modo_aviso"] as Rect2).size.x > 0.0:
		PanelBeta._boton(self, pl["modo_mensaje"], T["oliva"] if not como_aviso else T["boton_neutro"], TEXTOS["modo_mensaje"], k, false, false, T["texto_boton"] if not como_aviso else T["tinta"])
		PanelBeta._boton(self, pl["modo_aviso"], T["amarillo"] if como_aviso else T["boton_neutro"], TEXTOS["modo_aviso"], k, false, false, T["tinta"])
	var alto_cab := UI.fuente().get_height(t_cab)
	for f in pl["fijados"]:
		var r: Rect2 = f["r"]
		PanelBeta._caja(self, r, T["boton_principal"], PanelBeta._m("radio_tarjeta", k), k, PanelBeta._m("sombra_tarjeta", k))
		pintar_chincheta(self, Vector2(r.position.x + float(f["pa"]) - 3 * k, r.position.y + roundf(7 * k)), alto_cab * 0.9, T["aviso"])
		PanelBeta._parrafo(self, Vector2(r.position.x + float(f["pa"]) + alto_cab * 0.95, r.position.y + roundf(7 * k)), str(f["texto"]), float(f["w"]) + 4, t_cab, T["tinta"], true)
	var nr: Rect2 = pl["nota"]
	var malo := nota_error != "" or caido
	PanelBeta._parrafo(self, nr.position, nota_texto(), nr.size.x, t_cab, T["aviso"] if malo else T["gris"], malo)
	if str(pl["cuenta"]) != "":
		PanelBeta._parrafo(self, Vector2(xi, nr.end.y - alto_cab), str(pl["cuenta"]), wi, t_cab, T["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
	if pl.has("respuesta"):
		var rr: Rect2 = pl["respuesta"]
		PanelBeta._redonda(self, rr, T["fondo"], PanelBeta._m("radio_franja", k))
		draw_rect(Rect2(rr.position + Vector2(0, 3 * k), Vector2(4 * k, rr.size.y - 6 * k)), T["pizarra"])
		PanelBeta._parrafo(self, rr.position + Vector2(12 * k, 5 * k), str(pl["respuesta_t"]), -1, t_cab, T["tinta"])
		var ce: Vector2 = (pl["no_responder"] as Rect2).get_center()
		for s in [-1.0, 1.0]:
			draw_line(ce + Vector2(-5 * s, -5) * k, ce + Vector2(5 * s, 5) * k, T["tinta"], 2.5 * k, true)
	if _editor == null or not _editor.visible:
		var cr: Rect2 = pl["campo"]
		var cara := Rect2(cr.position, cr.size - Vector2(0, PanelBeta._m("sombra_boton", k)))
		PanelBeta._redonda(self, cara, T["blanco"], PanelBeta._m("radio_campo", k), PanelBeta._m("borde", k), T["tinta"])
		var s := texto if texto != "" else str(TEXTOS["hueco_aviso"] if como_aviso and soy_creador else TEXTOS["hueco"])
		var y_c: float = cara.position.y + (cara.size.y - UI.fuente().get_height(t_txt)) / 2.0
		var x_c: float = cara.position.x + roundf(12 * k)
		if _con_teclado():
			var visto := _ventana(cr.size.x - 24 * k, t_txt)
			PanelBeta._parrafo(self, Vector2(x_c, y_c), visto if texto != "" else PanelBeta._linea_corta(s, cara.size.x - 24 * k, t_txt), -1, t_txt, T["tinta"] if texto != "" else T["gris"])
			var x_cur: float = x_c + UI.ancho_texto(texto.substr(_desde, cursor - _desde), t_txt)
			draw_rect(Rect2(x_cur, y_c + 2 * k, roundf(2 * k), UI.fuente().get_height(t_txt) - 4 * k), T["tinta"])
		else:
			PanelBeta._parrafo(self, Vector2(x_c, y_c), PanelBeta._linea_corta(s, cara.size.x - 24 * k, t_txt), -1, t_txt, T["tinta"] if texto != "" else T["gris"])
	PanelBeta._boton(self, pl["mas"], T["boton_neutro"], "", k, false, false, T["tinta"])
	var cm: Vector2 = (pl["mas"] as Rect2).get_center() - Vector2(0, PanelBeta._m("sombra_boton", k) / 2.0)
	draw_line(cm - Vector2(8, 0) * k, cm + Vector2(8, 0) * k, T["tinta"], 3.0 * k)
	draw_line(cm - Vector2(0, 8) * k, cm + Vector2(0, 8) * k, T["tinta"], 3.0 * k)
	if not _con_teclado():
		PanelBeta._boton(self, pl["enviar"], T["boton_apagado"] if ocupado else T["boton_principal"], TEXTOS["enviar"], k, false, false, T["tinta"])
	if mensajes.is_empty():
		PanelBeta._parrafo(self, (pl["lista"] as Rect2).position + Vector2(0, roundf(10 * k)), TEXTOS["vacio"], wi, PanelBeta._l("cuerpo", k), T["gris"])

## La lista de mensajes se pinta en su propio lienzo, que la recorta.
func _pintar_lista() -> void:
	var pl := plan()
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var t_cab := PanelBeta._l("menudo", k)
	var t_txt := PanelBeta._l("texto", k)
	var alto_cab := UI.fuente().get_height(t_cab)
	var dy: float = pl["y_lista"]
	var fichas: Array = pl["fichas"]
	for i in fichas.size():
		var f: Dictionary = fichas[i]
		var m: Dictionary = mensajes[i]
		var r := Rect2((f["r"] as Rect2).position + Vector2(0, dy), (f["r"] as Rect2).size - Vector2(0, float(f["sombra"])))
		if r.position.y - 40 * k > _lienzo.size.y:
			break
		if r.end.y < -10:
			continue
		if f.has("y_dia"):
			PanelBeta._parrafo(_lienzo, Vector2(0, float(f["y_dia"]) + dy), str(f["dia"]), float(pl["wi"]), t_cab, T["gris"], true, HORIZONTAL_ALIGNMENT_CENTER)
		var o := r.position
		var x := o.x + float(f["px"])
		var fondo: Color = T["oliva"].lerp(T["blanco"], 0.78) if f["mio"] else (T["boton_principal"] if m["aviso"] else T["boton_neutro"])
		PanelBeta._caja(_lienzo, r, fondo, PanelBeta._m("radio_tarjeta", k), k, float(f["sombra"]), true, fase == "menu" and elegido == m["id"])
		var y := o.y + roundf(8 * k)
		PanelBeta._parrafo(_lienzo, Vector2(x, y), str(f["autor"]), -1, t_cab, T["tinta"], true)
		PanelBeta._parrafo(_lienzo, Vector2(x + float(f["autor_w"]), y), str(f["resto"]), -1, t_cab, T["gris"])
		if f.has("cita"):
			var rq := Rect2(o + (f["cita_r"] as Rect2).position, (f["cita_r"] as Rect2).size)
			PanelBeta._redonda(_lienzo, rq, T["fondo"], roundf(6 * k))
			_lienzo.draw_rect(Rect2(rq.position, Vector2(4 * k, rq.size.y)), T["pizarra"])
			PanelBeta._parrafo(_lienzo, rq.position + Vector2(11 * k, 4 * k), str(f["cita"]), -1, t_cab, T["tinta"])
		if f.has("y_txt"):
			PanelBeta._parrafo(_lienzo, Vector2(x, o.y + float(f["y_txt"])), str(m["texto"]), float(f["w"]), t_txt, T["tinta"])
		if f.has("adj_r"):
			var ra := Rect2(o + (f["adj_r"] as Rect2).position, (f["adj_r"] as Rect2).size)
			PanelBeta._redonda(_lienzo, ra, T["blanco"], PanelBeta._m("radio_campo", k), maxf(2.0, 2.0 * k), T["tinta"])
			if m["adjunto"]["tipo"] == "alimana":
				_pintar_alimana(ra, m["adjunto"], k)
			else:
				_pintar_reto(ra, m, k)
				if f.has("aceptar"):
					PanelBeta._boton(_lienzo, Rect2(o + (f["aceptar"] as Rect2).position, (f["aceptar"] as Rect2).size), T["boton_principal"], TEXTOS["aceptar_reto"], k, false, false, T["tinta"])
		for c in f["chips"]:
			var rc := Rect2(o + (c["r"] as Rect2).position, (c["r"] as Rect2).size)
			PanelBeta._redonda(_lienzo, rc, T["amarillo"].lerp(T["blanco"], 0.55) if c["mia"] else T["blanco"], PanelBeta.PILDORA, maxf(2.0, 2.0 * k), T["tinta"])
			Emojis.pintar(_lienzo, rc.position + Vector2(18 * k, rc.size.y / 2.0), str(c["emoji"]).left(1), 16 * k)
			PanelBeta._parrafo(_lienzo, Vector2(rc.position.x + 31 * k, rc.position.y + (rc.size.y - alto_cab) / 2.0), str(c["n"]), -1, t_cab, T["tinta"], true)
	var ab: Rect2 = pl["abajo"]
	if ab.size.x > 0.0:   # «ir a lo último», con los que han llegado mientras
		var ca := ab.get_center() - _lienzo.position
		var rad := ab.size.x / 2.0 - 2 * k
		_lienzo.draw_circle(ca, rad, T["tinta"], true, -1.0, true)
		_lienzo.draw_circle(ca, rad - 3 * k, T["amarillo"] if nuevos_abajo > 0 else T["blanco"], true, -1.0, true)
		if nuevos_abajo > 0:
			PanelBeta._parrafo(_lienzo, ca - Vector2(rad, alto_cab / 2.0), str(mini(99, nuevos_abajo)), rad * 2, t_cab, T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			_lienzo.draw_polyline(PackedVector2Array([ca + Vector2(-7, -3) * k, ca + Vector2(0, 5) * k, ca + Vector2(7, -3) * k]), T["tinta"], 3.0 * k, true)

func _pintar_alimana(r: Rect2, a: Dictionary, k: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var t_txt := PanelBeta._l("texto", k)
	var t_cab := PanelBeta._l("menudo", k)
	var conocida: bool = Datos.alimanas.has(a["especie"])
	var fi: Dictionary = Datos.alimanas[a["especie"]] if conocida else {}
	var nombre: String = a["mote"] if a["mote"] != "" else str(fi.get("nombre", TEXTOS["alimana_rara"]))
	var debajo: String = ("%s · %s" % [fi["nombre"], fi["nombre_comun"]] if a["mote"] != "" else str(fi["nombre_comun"])) if conocida else ""
	if conocida:
		UI.alimana(_lienzo, Arte.alimana_txt(a["especie"]), r.position + Vector2(8 * k, (r.size.y - 52 * k) / 2.0), 52.0 * k / 32.0)
	var x := r.position.x + (68 if conocida else 14) * k
	var w := r.end.x - x - 8 * k
	var y := r.position.y + (r.size.y - UI.fuente().get_height(t_txt) - UI.fuente().get_height(t_cab)) / 2.0
	PanelBeta._parrafo(_lienzo, Vector2(x, y), PanelBeta._linea_corta("%s · nv %d" % [nombre, a["nivel"]], w, t_txt), -1, t_txt, T["tinta"], true)
	PanelBeta._parrafo(_lienzo, Vector2(x, y + UI.fuente().get_height(t_txt)), PanelBeta._linea_corta(debajo, w, t_cab), -1, t_cab, T["gris"])

func _pintar_reto(r: Rect2, m: Dictionary, k: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var t_cab := PanelBeta._l("menudo", k)
	var s: String = TEXTOS["reto_pasado"]
	if _reto_vivo(m):
		s = TEXTOS["reto_para_ti"] if se_puede_aceptar(m) else TEXTOS["reto_mio" if es_mio(m) else "reto_otro"] % nombre_de(m["adjunto"]["para"])
	var c := r.position + Vector2(22, 21) * k
	pintar_espadas(_lienzo, c, 8 * k, T["tinta"] if _reto_vivo(m) else T["gris"])
	PanelBeta._parrafo(_lienzo, Vector2(r.position.x + 40 * k, c.y - UI.fuente().get_height(t_cab) / 2.0), PanelBeta._linea_corta(s, r.size.x - 48 * k, t_cab), -1, t_cab, T["tinta"] if _reto_vivo(m) else T["gris"], _reto_vivo(m))

## Los menús van en un nodo aparte para quedar encima del campo de texto y de la lista.
func _pintar_menu(ci: CanvasItem) -> void:
	if not fase in ["menu", "mas"]:
		return
	var pl := plan()
	var k: float = pl["k"]
	var z: Rect2 = pl["z"]
	var T: Dictionary = PanelBeta.TEMA
	var mn: Dictionary = pl["menu"]
	var rm: Rect2 = mn["r"]
	var pm: float = mn["pm"]
	var t_cab := PanelBeta._l("menudo", k)
	ci.draw_rect(Rect2(0, z.position.y, 960, z.size.y), T["velo"])
	PanelBeta._caja(ci, rm, T["carta"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var m := mensaje(elegido)
	PanelBeta._parrafo(ci, rm.position + Vector2(pm, pm), TEXTOS["mas_titulo"] if fase == "mas" else TEXTOS["menu_titulo"] % [m.get("autor", ""), m.get("hora", "")], rm.size.x - 2 * pm, t_cab, T["tinta"], true)
	PanelBeta._parrafo(ci, rm.position + Vector2(pm, pm + UI.fuente().get_height(t_cab) + roundf(3 * k)), str(mn["cita"]), rm.size.x - 2 * pm, PanelBeta._l("texto", k), T["tinta"])
	var con_foco := Partida.manejo != "panel"
	var nb := 0
	for b in mn["botones"]:
		var r: Rect2 = b["r"]
		var foco := con_foco and foco_menu == nb
		if b.has("emoji"):
			var sombra := PanelBeta._m("sombra_boton", k)
			var cara := Rect2(r.position, r.size - Vector2(0, sombra))
			PanelBeta._caja(ci, cara, T["amarillo"] if b["mia"] else T["boton_neutro"], PanelBeta._m("radio_campo", k), k, sombra, true, foco)
			Emojis.pintar(ci, cara.get_center(), str(b["emoji"]).left(1), 26 * k)
		else:
			var borra: bool = b["accion"] == "borrar"
			PanelBeta._boton(ci, r, T["boton_corregir"] if borra else T["boton_neutro"], str(b["rotulo"]), k, foco, false, T["texto_boton"] if borra else T["tinta"])
		nb += 1
