extends Control
## EDITOR DE MAPAS (Menú > Creador > «Editor de mapas»): solo con la marca de creador, fuera de salas de amigos y
## andando por un mapa. Pone una rejilla sobre el mapa en que se está y deja tocar casillas para poner o quitar cosas:
## Arbusto, Quitar, Piedra, Hierba (alta, la de las alimañas del mapa), Cartel (pide el texto) y Persona (pide nombre
## y frase). Lo nuevo lleva un borde discontinuo ocre. Si un cambio deja algo sin poder llegarse (una salida, una
## persona, un cartel) o encierra al jugador, sale el aviso «Esto cierra el paso» (aviso, no prohibición).
## «▶ Probar andando» deja andar por el mapa con los cambios puestos SOLO EN MEMORIA; «Volver al editor» devuelve al
## jugador a su casilla. «Mandar al Mac» lo apunta en el servidor (pkh_nota_enviar, tipo «mapa») con la lista
## cambios[] = [{x, y, antes, despues, que, texto?, nombre?, sprite?, quitar?}] en las letras de MAPAS/LEEME.md; el Mac
## lo pasa al fichero con `python3 herramientas/nota_mapa.py aplicar <nota.json>`. El juego NO cambia ningún fichero:
## al salir del editor el mapa queda como estaba.
##
## Está partido en bloques, de arriba abajo (como codigo/nota_mal.gd y codigo/cambiar_frase.gd):
##
##   1. LO QUE CAMBIA DE UNA APP A OTRA  rótulos, herramientas (qué letra pone cada una), topes y quién puede.
##   2. LOS CAMBIOS                      el modelo: cambios por casilla, deshacer, la copia del mapa en memoria y la
##                                      lista que se manda.
##   3. EL PASO                          alcanzabilidad: desde la casilla del jugador, ¿se llega a lo de antes?
##   4. PROBAR ANDANDO                   andar con los cambios puestos, sin salidas ni encuentros; al salir, todo vuelve.
##   5. MANDAR                           la nota al Mac (PanelBeta.enviar_nota) y sus errores.
##   6. LA PANTALLA                      reparto, pintado, dedo, ratón y teclado (y la franja del móvil: clase Pie).
##
## El servidor y el tema son los del Panel de la beta (codigo/panel_beta.gd): PanelBeta.enviar_nota("mapa", …), que pasa
## por su único punto de llamadas (PanelBeta.servidor en las pruebas), y los colores y medidas de PanelBeta.TEMA.
##
## SEGURIDAD. Sin la marca de creador que da el servidor (Nube.creador), o con una sala de amigos abierta
## (PanelBeta.permiso()), no hay opción de menú, empezar() no abre nada y no se llama a nada. Aquí no hay nombres,
## claves ni códigos: se mandan el nombre y el PIN con que ya se ha entrado y el servidor lo vuelve a comprobar todo.
##
## CÓMO SE USA
##   Móvil: tocar una casilla pone lo elegido en la paleta (abajo, donde va el panel de botones); arrastrar el mapa con
##   el dedo, o la cruceta pequeña de la paleta, lo mueve. «↶ Deshacer» y «Salir», en la barra de arriba.
##   Ordenador: clic pone, arrastrar mueve el mapa. Flechas: mover el recuadro blanco · Espacio, Z o Intro: poner ·
##   1 a 6: elegir herramienta · Retroceso o Ctrl+Z: deshacer · P: probar andando · M: mandar al Mac · Esc: salir.
##   Probando: flechas o cruceta para andar, Z o «Hablar · Ver» para leer un cartel, Esc o «Volver al editor».
##
## ENGANCHES (lo único que se toca fuera de este fichero):
##   creador.gd    menu(): opción «Editor de mapas» si EditorMapas.se_puede_abrir(P); EditorMapas.empezar_luego(P)
##   mundo.gd      var desplazo_editor y camara(): suma ese desplazo (mover el mapa sin mover al jugador)
##   panel_beta.gd TEMA: colores «editor_nuevo» (borde discontinuo ocre) y «editor_rejilla»

signal cerrado(valor)   ## el editor pide cerrarse
signal asentado         ## ha terminado lo que estaba haciendo (para las pruebas)

const UI = preload("res://codigo/ui.gd")
const PanelBeta = preload("res://codigo/panel_beta.gd")
const PanelTactil = preload("res://codigo/panel_tactil.gd")

# =====================================================================================================
# 1. LO QUE CAMBIA DE UNA APP A OTRA
# =====================================================================================================

const TIPO := "mapa"                   ## tipo de nota en el servidor
const CARTEL_MAX := 200                ## letras del texto de un cartel o de la frase de una persona
const NOMBRE_MAX := 24                 ## letras del nombre de una persona
const SPRITE_PERSONA := "personas/vecino"   ## dibujo de una persona nueva (el Mac puede cambiarlo en el fichero)
const PANEO_CRUCETA := 3               ## casillas que corre el mapa cada toque de la cruceta pequeña

## Las herramientas, en el orden de la paleta. «letra»: lo que pone en la casilla («hierba» = la hierba alta del mapa).
const HERRAMIENTAS := [
	{"id": "arbusto", "rotulo": "Arbusto", "letra": "b"},
	{"id": "quitar", "rotulo": "Quitar", "letra": ""},
	{"id": "piedra", "rotulo": "Piedra", "letra": "Z"},
	{"id": "hierba", "rotulo": "Hierba", "letra": "hierba"},
	{"id": "cartel", "rotulo": "Cartel", "letra": ""},
	{"id": "persona", "rotulo": "Persona", "letra": ""},
]

const TEXTOS := {
	"barra": "EDITOR · %s · %s",
	"barra_probando": "PROBANDO · %s",
	"un_cambio": "1 cambio",
	"cambios": "%d cambios",
	"deshacer": "Deshacer",
	"salir": "Salir",
	"paleta": "PON EN LA CASILLA",
	"probar": "Probar andando",
	"mandar": "Mandar al Mac",
	"volver_editor": "Volver al editor",
	"hablar": "Hablar · Ver",
	"ayuda_movil": "Toca una casilla para poner lo elegido. Arrastra el mapa o usa la cruceta para moverlo.",
	"ayuda_teclado": "Clic: poner · arrastrar: mover · flechas y espacio · 1-6: elegir · Retroceso: deshacer · P: probar · Esc: salir",
	"ayuda_probar_movil": "Nada de esto se guarda en el mapa. Las salidas no llevan a ningún sitio.",
	"ayuda_probar_teclado": "Flechas: andar · Z: hablar · Esc: volver al editor. Nada se guarda; las salidas no llevan a ningún sitio.",
	"cierra": "Esto cierra el paso: ya no se llega a %s.",
	"encierra": "Esto te deja encerrado: no llegas a ninguna salida.",
	"y_mas": "%s y %d más",
	"salida_a": "la salida hacia %s",
	"cartel_nuevo": "el cartel nuevo (%d,%d)",
	"persona_nueva": "%s (nueva)",
	"cartel_de": "el cartel «%s»",
	"cartel_en": "el cartel de %d,%d",
	"cosa_en": "lo que hay en %d,%d",
	# mensajes cortos
	"tope": "Ya hay %d cambios, el tope de una nota. Manda estos y sigue en otra.",
	"ahi_estas": "Ahí estás tú: eso no se puede poner encima.",
	"ocupada": "Ahí ya hay algo. Quítalo antes con «Quitar».",
	"no_se_quita": "Eso es de una misión o tiene guion: no se quita desde aquí. Cuéntalo con «Esto está mal».",
	"nada_que_quitar": "Aquí no hay nada que quitar.",
	"ya_es": "Esa casilla ya es eso.",
	"no_pisable": "Un cartel o una persona van en una casilla que se pisa.",
	"en_salida": "Esa casilla es una salida: ahí no va ni un cartel ni una persona.",
	"fuera": "Esa casilla está fuera del mapa.",
	"nada_deshacer": "No hay nada que deshacer.",
	"sin_cambios": "Todavía no has cambiado nada.",
	"hierba_sin_zona": "Este mapa no tiene hierba con alimañas: el Mac tendrá que decir cuáles salen.",
	# preguntas
	"pide_cartel": "¿Qué pone el cartel?",
	"pide_nombre": "¿Cómo se llama?",
	"pide_frase": "¿Qué dice?",
	# mandar
	"mandar_titulo": "Mandar al Mac",
	"mandar_linea": "%s · %s · %s",
	"mandar_pregunta": "¿Algo que decirle al Mac? (si no, va el resumen)",
	"mandar_tocar": "Toca aquí para escribir (opcional)",
	"mandar_teclado": "Intro: mandar  ·  Esc: cancelar",
	"mandar_pie": "El Mac lo pone en el fichero del mapa, lo comprueba y lo verás en tu beta. Aquí no cambia nada.",
	"mandar_ojo": "Ojo: ",
	"enviando": "Enviando al Mac…",
	"enviada": "Enviada al Mac · Nota n.º %d",
	"enviada_sin_id": "Enviada al Mac",
	"enviada_texto": "Hasta que el Mac lo ponga en el mapa, tu beta sigue igual. La sigues en Menú → Creador → Panel de la beta → «Tus notas».",
	"vale": "Vale",
	"cancelar": "Cancelar",
	# salir
	"salir_titulo": "¿Salir sin mandar?",
	"salir_texto": "Se pierden %s. El mapa se queda como estaba.",
	"salir_si": "Sí, salir",
	"salir_no": "Seguir",
	# resumen
	"res_arbusto": ["1 arbusto", "%d arbustos"],
	"res_piedra": ["1 piedra", "%d piedras"],
	"res_hierba": ["1 casilla de hierba alta", "%d casillas de hierba alta"],
	"res_quitar": ["1 cosa quitada", "%d cosas quitadas"],
	"res_cartel": ["1 cartel", "%d carteles"],
	"res_persona": ["1 persona", "%d personas"],
}

## ¿Se puede usar ahora? Solo con la marca del servidor y sin sala de amigos (lo mismo que el Panel de la beta).
static func permiso() -> bool:
	return PanelBeta.permiso()

## ¿Sale la opción en el menú del creador? Con permiso y con un mapa cargado y a la vista.
static func se_puede_abrir(P) -> bool:
	return permiso() and P != null and P.mundo != null and P.mundo.visible and P.mundo.ancho > 0

## Lo que hace la opción del menú: espera a que se cierre el menú (como mucho un segundo) y abre el editor.
static func empezar_luego(P) -> void:
	if not permiso():
		return
	for i in 60:
		await P.get_tree().process_frame
		if P.pila.is_empty() and not P.mundo.bloqueado:
			break
	await empezar(P)

## Abre el editor sobre el mapa en que se está y espera a que se cierre. Sin permiso no hace nada.
static func empezar(P) -> void:
	if not se_puede_abrir(P) or not P.pila.is_empty() or P.mundo.bloqueado:
		return
	var M = P.mundo
	for i in 60:   # a mitad de un paso no se abre: se espera a que llegue a la casilla
		if not M.moviendo:
			break
		await P.get_tree().process_frame
	if M.moviendo or not se_puede_abrir(P) or not P.pila.is_empty():
		return
	M.bloqueado = true
	var e: Control = (load("res://codigo/editor_mapas.gd") as GDScript).new()
	e.P = P
	e.preparar()
	P.abrir(e)
	await e.cerrado
	e.devolver_mapa()
	P.cerrar(e)
	M.bloqueado = false
	M.queue_redraw()

# =====================================================================================================
# 2. LOS CAMBIOS
# =====================================================================================================

var P                         ## quien lleva las pantallas
var M                         ## el mundo
var mapa_id := ""
var original := {}            ## el mapa tal como estaba (el de Datos: NUNCA se toca)
var copia := {}               ## el mapa con los cambios, en memoria: lo pinta el mundo mientras dura el editor
var filas0: Array = []        ## las letras de antes
var cambios := {}             ## Vector2i -> {x, y, antes, despues, que, texto?, nombre?, sprite?, quitar?} (en orden)
var historial: Array = []     ## [{pos, previo}] para deshacer, el último al final
var herramienta := "arbusto"
var cursor := Vector2i.ZERO   ## el recuadro blanco (teclado)
var desplazo := Vector2.ZERO  ## cuánto se ha corrido el mapa (unidades del mapa)
var inicio := Vector2i.ZERO   ## dónde estaba el jugador al abrir (desde ahí se mide el paso)
var base_alcance := {}        ## objetivos a los que se llegaba al abrir: clave -> {texto, c}
var perdidos: Array = []      ## [{texto, c}] a los que ya no se llega
var aviso := ""               ## «Esto cierra el paso…» ("" si nada)
var letra_hierba := "j"
var hierba_con_zona := true

## Deja el editor listo: copia el mapa en memoria y mide a dónde se llega. Lo llama empezar().
func preparar() -> void:
	M = P.mundo
	Vida.a_su_sitio(M)  # mundo vivo: quien haya paseado, a su casilla, y nadie se mueve con el editor abierto
	Vida.pausada = true
	mapa_id = str(M.mapa_id)
	original = M.mapa
	filas0 = (original.get("filas", []) as Array).duplicate()
	inicio = Vector2i(M.jx, M.jy)
	cursor = inicio
	M.rotulo_t = 0.0   # el rótulo grande del nombre del mapa quedaría debajo de la barra
	var enc: Dictionary = original.get("encuentros", {})
	hierba_con_zona = false
	for l in enc:
		if bool(Datos.casillas.get(str(l), {}).get("encuentro", false)):
			letra_hierba = str(l)
			hierba_con_zona = true
			break
	_rehacer_copia()
	base_alcance = _objetivos(_alcanzables())
	_medir_paso()

## Al cerrar: el mundo vuelve a pintar el mapa de verdad, con el jugador donde estaba y la cámara en su sitio.
func devolver_mapa() -> void:
	if fase == "probar":
		_dejar_de_probar()
	Vida.pausada = false
	if M == null:
		return
	M.mapa = original
	M.filas = original.get("filas", [])
	M.desplazo_editor = Vector2.ZERO
	M.queue_redraw()

func letra0(c: Vector2i) -> String:
	if c.y < 0 or c.y >= filas0.size() or c.x < 0 or c.x >= str(filas0[c.y]).length():
		return ""
	return str(filas0[c.y])[c.x]

## La letra que tiene ahora la casilla (con los cambios).
func letra_ahora(c: Vector2i) -> String:
	return str(cambios[c]["despues"]) if cambios.has(c) else letra0(c)

func dentro(c: Vector2i) -> bool:
	return letra0(c) != ""

## La cosa del mapa de verdad que se ve en esa casilla (persona, cartel, cosa…), o null.
func cosa_original(c: Vector2i) -> Variant:
	for o in original.get("objetos", []):
		if int(o["x"]) == c.x and int(o["y"]) == c.y and M.objeto_visible(o) and str(o.get("oculto", "")) != "si":
			return o
	return null

## ¿Hay algo encima de la casilla ahora (una cosa de antes que no se ha quitado, o una nueva)?
func hay_cosa(c: Vector2i) -> bool:
	if cambios.has(c) and cambios[c].has("cosa"):
		return true
	return cosa_original(c) != null and not (cambios.has(c) and cambios[c].has("quitar"))

func es_salida(c: Vector2i) -> bool:
	for s in original.get("salidas", []):
		if int(s["x"]) == c.x and int(s["y"]) == c.y:
			return true
	return false

func _solida(l: String) -> bool:
	return l == "" or bool(Datos.casillas.get(l, {}).get("solido", false))

## Lo que queda al quitar algo de una letra: la que lleva debajo (si se pisa) o el suelo del sitio.
func suelo_de(l: String) -> String:
	var base := str(Datos.casillas.get(l, {}).get("base", ""))
	if base != "" and not _solida(base) and not bool(Datos.casillas.get(base, {}).get("encuentro", false)):
		return base
	return "s" if bool(original.get("interior", false)) else "."

## Una cosa del mapa que se puede quitar desde aquí: persona, cartel o cosa sin misión, guion ni banderas.
func se_puede_quitar(o: Dictionary) -> bool:
	if not (str(o.get("tipo", "")) in ["npc", "cartel", "cosa"]):
		return false
	for k in ["id", "guion", "si_bandera", "si_no_bandera", "bloquea", "se_aparta", "vista", "rastro"]:
		if o.has(k):
			return false
	return true

## Pone la herramienta elegida en la casilla c. Devuelve "" si ha cambiado algo, o el mensaje de por qué no.
## Cartel y Persona preguntan el texto (en el móvil con navegador, con el cuadro del navegador).
func poner(c: Vector2i) -> String:
	var r: String = await _poner(c)
	if r != "":
		avisar(r)
	queue_redraw()
	asentado.emit()
	return r

func _poner(c: Vector2i) -> String:
	if not dentro(c):
		return TEXTOS["fuera"]
	cursor = c
	var nuevo_en := not cambios.has(c)
	if nuevo_en and cambios.size() >= PanelBeta.CAMBIOS_MAX and herramienta != "quitar":
		return TEXTOS["tope"] % PanelBeta.CAMBIOS_MAX
	var antes := letra0(c)
	var previo: Dictionary = cambios.get(c, {})
	var quitada = previo.get("quitar")   # una cosa de antes que ya se había quitado de esta casilla
	match herramienta:
		"quitar":
			if cambios.has(c):
				_cambiar(c, {})   # lo puesto aquí se va: la casilla vuelve a como estaba
				return ""
			var o = cosa_original(c)
			if o != null:
				if not se_puede_quitar(o):
					return TEXTOS["no_se_quita"]
				var q := {"tipo": str(o.get("tipo", ""))}
				for k in ["nombre", "sprite", "rotulo"]:
					if o.has(k):
						q[k] = str(o[k])
				var t = o.get("texto", [])
				if t is Array and not t.is_empty():
					q["texto"] = str(t[0])
				elif typeof(t) == TYPE_STRING and t != "":
					q["texto"] = str(t)
				_cambiar(c, {"x": c.x, "y": c.y, "antes": antes, "despues": antes, "que": "quitar", "quitar": q, "_obj": o})
				return ""
			if _solida(antes) or bool(Datos.casillas.get(antes, {}).get("encuentro", false)):
				_cambiar(c, {"x": c.x, "y": c.y, "antes": antes, "despues": suelo_de(antes), "que": "quitar"})
				return ""
			return TEXTOS["nada_que_quitar"]
		"arbusto", "piedra", "hierba":
			var l := letra_de(herramienta)
			if c == Vector2i(M.jx, M.jy) and _solida(l):
				return TEXTOS["ahi_estas"]
			if hay_cosa(c):
				return TEXTOS["ocupada"]   # una persona o un cartel (de antes o nuevo): primero se quita
			if l == antes and quitada == null:
				if cambios.has(c):
					_cambiar(c, {})
					return ""
				return TEXTOS["ya_es"]
			if letra_ahora(c) == l and cambios.has(c):
				return TEXTOS["ya_es"]
			var d := {"x": c.x, "y": c.y, "antes": antes, "despues": l, "que": herramienta}
			if quitada != null:
				d["quitar"] = quitada
				d["_obj"] = previo.get("_obj")
			_cambiar(c, d)
			if herramienta == "hierba" and not hierba_con_zona:
				return TEXTOS["hierba_sin_zona"]
			return ""
		"cartel", "persona":
			if c == Vector2i(M.jx, M.jy):
				return TEXTOS["ahi_estas"]
			if es_salida(c):
				return TEXTOS["en_salida"]
			if (cosa_original(c) != null and quitada == null) or previo.has("cosa"):
				return TEXTOS["ocupada"]
			var debajo := letra_ahora(c)
			if _solida(debajo):
				return TEXTOS["no_pisable"]
			var d := {"x": c.x, "y": c.y, "antes": antes, "despues": debajo, "que": herramienta}
			if herramienta == "cartel":
				var t: String = await _preguntar(TEXTOS["pide_cartel"], CARTEL_MAX)
				if t == "":
					return ""   # cancelado: no se pone nada
				d["texto"] = t
				d["cosa"] = {"tipo": "cartel", "texto": [t]}
			else:
				var n: String = await _preguntar(TEXTOS["pide_nombre"], NOMBRE_MAX)
				if n == "":
					return ""
				var f: String = await _preguntar(TEXTOS["pide_frase"], CARTEL_MAX)
				if f == "":
					return ""
				d["nombre"] = n
				d["texto"] = f
				d["sprite"] = SPRITE_PERSONA
				d["cosa"] = {"tipo": "npc", "nombre": n, "texto": [f], "sprite": SPRITE_PERSONA}
			if quitada != null:
				d["quitar"] = quitada
				d["_obj"] = previo.get("_obj")
			if not cambios.has(c) and cambios.size() >= PanelBeta.CAMBIOS_MAX:
				return TEXTOS["tope"] % PanelBeta.CAMBIOS_MAX
			_cambiar(c, d)
			return ""
	return ""

## La letra que pone una herramienta.
func letra_de(id: String) -> String:
	for h in HERRAMIENTAS:
		if h["id"] == id:
			return letra_hierba if h["letra"] == "hierba" else str(h["letra"])
	return ""

## Apunta el cambio de la casilla c (vacío = la casilla vuelve a como estaba), con su vuelta atrás.
func _cambiar(c: Vector2i, d: Dictionary) -> void:
	historial.append({"pos": c, "previo": cambios[c].duplicate() if cambios.has(c) else {}})
	_fijar(c, d)

func _fijar(c: Vector2i, d: Dictionary) -> void:
	cambios.erase(c)
	if not d.is_empty():
		cambios[c] = d
	_rehacer_copia()
	_medir_paso()
	queue_redraw()

## «↶ Deshacer»: la última casilla tocada vuelve a como estaba antes de tocarla.
func deshacer() -> bool:
	if historial.is_empty():
		avisar(TEXTOS["nada_deshacer"])
		return false
	var h: Dictionary = historial.pop_back()
	_fijar(h["pos"], h["previo"])
	cursor = h["pos"]
	asentado.emit()
	return true

## La copia del mapa que pinta el mundo: las letras de antes con los cambios, sin lo quitado y con lo nuevo.
func _rehacer_copia() -> void:
	var filas: Array = filas0.duplicate()
	for c in cambios:
		var f: String = filas[c.y]
		filas[c.y] = f.substr(0, c.x) + str(cambios[c]["despues"]) + f.substr(c.x + 1)
	var objs: Array = []
	for o in original.get("objetos", []):
		var c := Vector2i(int(o["x"]), int(o["y"]))
		if cambios.has(c) and cambios[c].has("quitar") and is_same(cambios[c].get("_obj"), o):
			continue
		objs.append(o)
	for c in cambios:
		if cambios[c].has("cosa"):
			var n: Dictionary = (cambios[c]["cosa"] as Dictionary).duplicate(true)
			n["x"] = c.x
			n["y"] = c.y
			n["_nuevo"] = true
			objs.append(n)
	copia = original.duplicate(false)
	copia["filas"] = filas
	copia["objetos"] = objs
	if M != null:
		M.mapa = copia
		M.filas = filas
		M.queue_redraw()

## La lista que se manda: una entrada por casilla, en el orden en que se tocaron, sin lo de uso interno.
func cambios_para_nota() -> Array:
	var r: Array = []
	for c in cambios:
		var d: Dictionary = {}
		for k in cambios[c]:
			if not str(k).begins_with("_") and k != "cosa":
				d[k] = cambios[c][k]
		r.append(d)
	return r

func n_cambios() -> int:
	return cambios.size()

func texto_cuenta() -> String:
	return TEXTOS["un_cambio"] if cambios.size() == 1 else TEXTOS["cambios"] % cambios.size()

## «3 arbustos, 1 piedra y 1 cartel».
func resumen() -> String:
	var cuenta := {}
	for c in cambios:
		var q := str(cambios[c].get("que", ""))
		cuenta[q] = int(cuenta.get(q, 0)) + 1
	var partes: Array = []
	for h in HERRAMIENTAS:
		var n: int = cuenta.get(h["id"], 0)
		if n > 0:
			var f: Array = TEXTOS["res_" + str(h["id"])]
			partes.append(str(f[0]) if n == 1 else str(f[1]) % n)
	if partes.is_empty():
		return ""
	if partes.size() == 1:
		return partes[0]
	return ", ".join(partes.slice(0, partes.size() - 1)) + " y " + str(partes[-1])

func nombre_mapa() -> String:
	return str(original.get("nombre", mapa_id))

# =====================================================================================================
# 3. EL PASO: desde la casilla del jugador, ¿a qué se llega andando? (lo mismo que mapas.py, en sencillo)
# =====================================================================================================

## Casillas a las que se llega andando desde «inicio» con el mapa de ahora (saltando bancales y muritos como al andar).
func _alcanzables() -> Dictionary:
	var tapan := {}
	for o in copia.get("objetos", []):
		if M.objeto_visible(o) and str(o.get("oculto", "")) != "si":
			tapan[Vector2i(int(o["x"]), int(o["y"]))] = true
	var pisable := func(c: Vector2i) -> bool:
		var l := _letra_copia(c)
		return l != "" and not _solida(l) and not tapan.has(c)
	var vistas := {inicio: true}
	var cola: Array = [inicio]
	while not cola.is_empty():
		var c: Vector2i = cola.pop_front()
		for d in M.VEC:
			var v: Vector2i = M.VEC[d]
			var uno: Vector2i = c + v
			var l1 := _letra_copia(uno)
			var cas: Dictionary = Datos.casillas.get(l1, {})
			var salto := "abajo" if bool(cas.get("bancal", false)) else str(cas.get("salto", ""))
			var q := Vector2i(-1, -1)
			if salto == d and pisable.call(c + v * 2):
				q = c + v * 2
			elif pisable.call(uno):
				q = uno
			if q.x >= 0 and not vistas.has(q):
				vistas[q] = true
				cola.append(q)
	return vistas

func _letra_copia(c: Vector2i) -> String:
	var f: Array = copia.get("filas", [])
	if c.y < 0 or c.y >= f.size() or c.x < 0 or c.x >= str(f[c.y]).length():
		return ""
	return str(f[c.y])[c.x]

## A qué se llega: las salidas (por mapa de destino) y cada persona, cartel o cosa (desde una casilla de al lado).
## {clave: {"texto", "c"}}.
func _objetivos(alc: Dictionary) -> Dictionary:
	var r := {}
	for s in copia.get("salidas", []):
		var c := Vector2i(int(s["x"]), int(s["y"]))
		if alc.has(c):
			var a := str(s.get("a", ""))
			r["salida:" + a] = {"texto": TEXTOS["salida_a"] % PanelBeta.nombre_mapa(a), "c": c}
	for o in copia.get("objetos", []):
		var tipo := str(o.get("tipo", ""))
		if tipo == "invisible" or not M.objeto_visible(o) or str(o.get("oculto", "")) == "si":
			continue
		var c := Vector2i(int(o["x"]), int(o["y"]))
		var llega := false
		for d in M.VEC:
			if alc.has(c + M.VEC[d]):
				llega = true
		if llega:
			r["cosa:%d,%d:%s" % [c.x, c.y, tipo]] = {"texto": _nombre_cosa(o), "c": c}
	return r

func _nombre_cosa(o: Dictionary) -> String:
	var c := Vector2i(int(o["x"]), int(o["y"]))
	if bool(o.get("_nuevo", false)):
		return TEXTOS["persona_nueva"] % str(o.get("nombre", "?")) if str(o.get("tipo", "")) == "npc" else TEXTOS["cartel_nuevo"] % [c.x, c.y]
	if str(o.get("nombre", "")) != "":
		return str(o["nombre"])
	if str(o.get("rotulo", "")) != "":
		return TEXTOS["cartel_de"] % str(o["rotulo"])
	if str(o.get("tipo", "")) == "cartel":
		return TEXTOS["cartel_en"] % [c.x, c.y]
	return TEXTOS["cosa_en"] % [c.x, c.y]

## Vuelve a medir a dónde se llega y pone (o quita) el aviso «Esto cierra el paso».
func _medir_paso() -> void:
	var ahora := _objetivos(_alcanzables())
	perdidos.clear()
	for k in base_alcance:
		var cb: Vector2i = base_alcance[k]["c"]
		if str(k).begins_with("cosa:") and cambios.has(cb) and cambios[cb].has("quitar"):
			continue   # lo que se ha quitado a propósito no cuenta como perdido
		if not ahora.has(k):
			perdidos.append(base_alcance[k])
	# Lo nuevo también tiene que poder alcanzarse.
	for o in copia.get("objetos", []):
		if bool(o.get("_nuevo", false)):
			var k := "cosa:%d,%d:%s" % [int(o["x"]), int(o["y"]), str(o.get("tipo", ""))]
			if not ahora.has(k):
				perdidos.append({"texto": _nombre_cosa(o), "c": Vector2i(int(o["x"]), int(o["y"]))})
	var salidas_antes := base_alcance.keys().filter(func(k): return str(k).begins_with("salida:")).size()
	var salidas_ahora := ahora.keys().filter(func(k): return str(k).begins_with("salida:")).size()
	if salidas_antes > 0 and salidas_ahora == 0:
		aviso = TEXTOS["encierra"]
	elif not perdidos.is_empty():
		var nombres: Array = perdidos.map(func(p): return str(p["texto"]))
		var lista := ""
		if nombres.size() <= 2:
			lista = " y ".join(nombres)
		else:
			lista = TEXTOS["y_mas"] % [", ".join(nombres.slice(0, 2)), nombres.size() - 2]
		aviso = TEXTOS["cierra"] % lista
	else:
		aviso = ""

# =====================================================================================================
# 4. PROBAR ANDANDO: se anda por la copia en memoria; ni salidas, ni encuentros, ni misiones. Al salir, todo vuelve.
# =====================================================================================================

var _guardado_jugador := {}
var _paso := {}               ## paso en marcha: {desde, hasta, t, dur, salto}
var _dir_dedo := ""           ## dirección que aprieta el dedo en la cruceta (móvil)

func probar() -> void:
	mensaje = ""   # el aviso corto de antes no sigue en la pantalla nueva
	_mensaje_t = 0.0
	if fase != "editar":
		return
	_guardado_jugador = {"jx": M.jx, "jy": M.jy, "dir": M.dir, "pos": M.pos_visual, "paso_n": M._paso_n,
		"fantasma": Partida.datos.get("fantasma"), "tenia_fantasma": Partida.datos.has("fantasma")}
	Partida.datos["fantasma"] = false   # probando, nada se atraviesa (se devuelve al volver)
	M.set_process(false)                # el mundo no hace nada por su cuenta: ni salidas, ni encuentros, ni misiones
	M.desplazo_editor = Vector2.ZERO
	_paso = {}
	_dir_dedo = ""
	fase = "probar"
	M.queue_redraw()
	queue_redraw()
	asentado.emit()

func volver_al_editor() -> void:
	mensaje = ""   # el aviso corto de antes no sigue en la pantalla nueva
	_mensaje_t = 0.0
	if fase != "probar":
		return
	_dejar_de_probar()
	fase = "editar"
	_poner_desplazo(desplazo)
	queue_redraw()
	asentado.emit()

func _dejar_de_probar() -> void:
	var g := _guardado_jugador
	if g.is_empty():
		return
	M.jx = g["jx"]
	M.jy = g["jy"]
	M.dir = g["dir"]
	M.pos_visual = g["pos"]
	M._paso_n = g["paso_n"]
	M.moviendo = false
	M._saltando = false
	M._salto_t = 0.0
	if g["tenia_fantasma"]:
		Partida.datos["fantasma"] = g["fantasma"]
	else:
		Partida.datos.erase("fantasma")
	M.set_process(true)
	_guardado_jugador = {}
	_paso = {}
	M.queue_redraw()

## Dirección que se aprieta ahora: la del dedo en la cruceta o la de las teclas.
func _direccion() -> String:
	if _dir_dedo != "":
		return _dir_dedo
	for d in ["arriba", "abajo", "izquierda", "derecha"]:
		if Input.is_action_pressed(d):
			return d
	return ""

## Empieza un paso hacia d (o un salto de bancal o murito), como el mundo, pero sin lo que pasa al llegar.
func dar_paso(d: String) -> bool:
	if fase != "probar" or not _paso.is_empty():
		return false
	M.dir = d
	M.queue_redraw()
	var q: Vector2i = M.destino_paso(M.jx, M.jy, d)
	if q.x < 0:
		return false
	var salto: bool = q != Vector2i(M.jx, M.jy) + M.VEC[d]
	_paso = {"desde": M.pos_visual, "hasta": Vector2(q) * M.T, "t": 0.0, "salto": salto,
		"dur": M.SALTO_DUR if salto else 1.0 / (M.VEL * Partida.factor_paso())}
	M.jx = q.x
	M.jy = q.y
	M._paso_n += 1
	M.moviendo = true
	M._saltando = salto
	M._salto_t = 0.0
	M._salto_desde = M.pos_visual
	return true

func _andar(delta: float) -> void:
	if _paso.is_empty():
		var d := _direccion()
		if d != "" and _soy_la_de_arriba():
			dar_paso(d)
		return
	_paso["t"] = float(_paso["t"]) + delta / float(_paso["dur"])
	var t := clampf(float(_paso["t"]), 0.0, 1.0)
	M.pos_visual = (_paso["desde"] as Vector2).lerp(_paso["hasta"], t)
	if bool(_paso["salto"]):
		M._salto_t = t
	M.queue_redraw()
	if t >= 1.0:
		M.pos_visual = _paso["hasta"]
		M.moviendo = false
		M._saltando = false
		_paso = {}
		var d2 := _direccion()
		if d2 != "" and _soy_la_de_arriba():
			dar_paso(d2)

## Para las pruebas: un paso entero de golpe. Devuelve si se ha movido.
func paso_de_prueba(d: String) -> bool:
	if not dar_paso(d):
		return false
	M.pos_visual = _paso["hasta"]
	M.moviendo = false
	M._saltando = false
	_paso = {}
	M.queue_redraw()
	return true

## «Hablar · Ver» probando: lee lo que dice la cosa de delante (un cartel nuevo, una persona nueva…).
func hablar() -> void:
	if fase != "probar" or not _paso.is_empty():
		return
	var v: Vector2i = M.VEC[M.dir]
	var o = M.objeto_en(M.jx + v.x, M.jy + v.y)
	if o == null:
		return
	var t = o.get("texto", ["..."])
	await P.decir(t if t is Array else [str(t)])

# =====================================================================================================
# 5. MANDAR
# =====================================================================================================

var fase := "editar"          ## editar | probar | mandar | enviada | salir
var ocupado := false
var nota_error := ""
var texto := ""               ## lo que se le dice al Mac (opcional)
var sel_modal := 0
var id_enviada := -1
var ultimo_envio := {}        ## lo último que se ha mandado (para las pruebas)
var _editor: TextEdit

func abrir_mandar() -> void:
	mensaje = ""   # el aviso corto de antes no sigue en la pantalla nueva
	_mensaje_t = 0.0
	if fase != "editar":
		return
	if cambios.is_empty():
		avisar(TEXTOS["sin_cambios"])
		return
	fase = "mandar"
	nota_error = ""
	sel_modal = 0
	if not _con_cuadro_del_navegador():
		_poner_editor.call_deferred()
	queue_redraw()

func datos_nota() -> Dictionary:
	var t := PanelBeta.limpiar_texto_nota(_texto_escrito())
	var res := resumen()
	if t == "":
		t = "%s: %s." % [nombre_mapa(), res]
	var ctx := {
		"fichero": "MAPAS/%s.txt" % mapa_id,
		"mapa_nombre": nombre_mapa(),
		"interior": bool(original.get("interior", false)),
		"medidas": [str(filas0[0]).length() if not filas0.is_empty() else 0, filas0.size()],
		"jugador": [inicio.x, inicio.y],
		"resumen": res,
		"letra_hierba": letra_hierba,
		"hierba_con_zona": hierba_con_zona,
		"cierra_el_paso": perdidos.map(func(p): return {"texto": str(p["texto"]), "x": (p["c"] as Vector2i).x, "y": (p["c"] as Vector2i).y}),
		"aviso": aviso,
		"herramienta": "editor_mapas",
		"beta": PanelBeta.es_beta(),
		"manejo": Partida.manejo,
	}
	var tt := Time.get_datetime_dict_from_system()
	ctx["hora"] = "%04d-%02d-%02d %02d:%02d" % [tt["year"], tt["month"], tt["day"], tt["hour"], tt["minute"]]
	return {"texto": t, "mapa": mapa_id, "x": inicio.x, "y": inicio.y, "sello_beta": PanelBeta.sello_propio(), "contexto": ctx, "cambios": cambios_para_nota()}

func mandar() -> void:
	if fase != "mandar" or ocupado:
		return
	var datos := datos_nota()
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
		nota_error = PanelBeta.mensaje(str(r["estado"]))   # el cuadro sigue abierto, con los cambios y lo escrito
	queue_redraw()
	asentado.emit()

func _con_cuadro_del_navegador() -> bool:
	return OS.has_feature("web") and P != null and P.get("tactil") != null

func _escribir() -> void:
	if fase != "mandar" or not _con_cuadro_del_navegador():
		return
	var t: String = await P.pedir_texto(TEXTOS["mandar_pregunta"], texto, PanelBeta.TEXTO_NOTA_MAX)
	if t != "":
		poner_texto(t)

## Deja escrito ese texto para el Mac (lo usan el cuadro del navegador y las pruebas).
func poner_texto(t: String) -> void:
	texto = t.replace("\n", " ").substr(0, PanelBeta.TEXTO_NOTA_MAX)
	if _editor != null:
		_editor.text = texto
	queue_redraw()

func _texto_escrito() -> String:
	return _editor.text if _editor != null else texto

## Pregunta un texto corto (cartel, nombre, frase). "" = cancelado.
func _preguntar(pregunta: String, maximo: int) -> String:
	var t: String = await P.pedir_texto(pregunta, "", maximo)
	return PanelBeta.limpiar_texto_nota(t).substr(0, maximo)

func _poner_editor() -> void:
	if fase != "mandar" or _editor != null:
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
	var r: Rect2 = _cuadro_mandar(pl)["campo"]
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

# =====================================================================================================
# 6. LA PANTALLA
# =====================================================================================================

var sobre_el_mapa := true     ## Principal: no es pantalla completa; el mapa se ve (y se pinta con los cambios)
var panel_quieto := true      ## panel táctil: sin sus botones (la paleta va en su sitio, clase Pie)
var mensaje := ""             ## aviso corto abajo del mapa («Ahí estás tú…»)
var _mensaje_t := 0.0
var _toque := {"activo": false}
var _pie: Control             ## la franja de debajo del juego en el móvil (paleta y cruceta)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if P != null and P.get("tactil") != null and P.get("panel") != null and P.tactil != null:
		_pie = Pie.new()
		_pie.E = self
		_pie.visible = false
		P.tactil.add_child(_pie)
	_seguir_marco()
	_poner_desplazo(Vector2.ZERO)

func _exit_tree() -> void:
	if _pie != null and is_instance_valid(_pie):
		_pie.queue_free()
	_pie = null

func _soy_la_de_arriba() -> bool:
	return P != null and not P.pila.is_empty() and P.pila.back() == self and not is_queued_for_deletion()

## Esta pantalla ocupa el marco entero del juego: sus coordenadas son las del marco (las del mapa en pantalla).
func _seguir_marco() -> void:
	var capa := get_parent()
	var pos := -(capa as Control).position if capa is Control else Vector2.ZERO
	if position != pos or size != P.marco.size:
		position = pos
		size = P.marco.size

func movil() -> bool:
	return P != null and P.get("panel") != null and P.panel != null and P.panel.visible

func _process(delta: float) -> void:
	_seguir_marco()
	if _mensaje_t > 0.0:
		_mensaje_t -= delta
		if _mensaje_t <= 0.0:
			mensaje = ""
			queue_redraw()
	if fase == "probar":
		_andar(delta)
		queue_redraw()
	if _pie != null and is_instance_valid(_pie):
		var ver := movil() and _soy_la_de_arriba() and fase in ["editar", "probar"]
		_pie.visible = ver
		if ver and (_pie.position != P.panel.position or _pie.size != P.panel.size):
			_pie.position = P.panel.position
			_pie.size = P.panel.size
		if ver:
			_pie.queue_redraw()
	_colocar_editor()

func avisar(t: String) -> void:
	mensaje = t
	_mensaje_t = 3.0
	queue_redraw()

func elegir_herramienta(id: String) -> void:
	for h in HERRAMIENTAS:
		if h["id"] == id:
			herramienta = id
			if id == "hierba" and not hierba_con_zona:
				avisar(TEXTOS["hierba_sin_zona"])
	queue_redraw()

# ---------------------------------------------------------------- cámara y casillas

## Corre el mapa: d en unidades del mapa. Se acota para que todo el mapa pueda asomar entre la barra y la paleta.
func _poner_desplazo(d: Vector2) -> void:
	if M == null:
		return
	M.desplazo_editor = Vector2.ZERO
	var base: Vector2 = M.camara()
	var z: float = M.scale.x
	var a: Rect2 = plan()["vista"]
	var tam: Vector2 = Vector2(M.ancho, M.alto) * M.T
	var f := base + d
	for eje in 2:
		var p1: float = -a.position[eje] / z - M.T * 0.5
		var p2: float = tam[eje] - a.end[eje] / z + M.T * 0.5
		f[eje] = clampf(f[eje], minf(p1, p2), maxf(p1, p2))
	desplazo = (f - base).round()
	M.desplazo_editor = desplazo
	M.queue_redraw()
	queue_redraw()

## Corre el mapa lo justo para que se vea la casilla c (teclado).
func _asomar(c: Vector2i) -> void:
	var r := rect_casilla(c)
	var a: Rect2 = plan()["vista"]
	var z: float = M.scale.x
	var d := desplazo
	if r.position.x < a.position.x:
		d.x -= (a.position.x - r.position.x) / z
	elif r.end.x > a.end.x:
		d.x += (r.end.x - a.end.x) / z
	if r.position.y < a.position.y:
		d.y -= (a.position.y - r.position.y) / z
	elif r.end.y > a.end.y:
		d.y += (r.end.y - a.end.y) / z
	_poner_desplazo(d)

## Dónde se ve la casilla c, en coordenadas del marco.
func rect_casilla(c: Vector2i) -> Rect2:
	var z: float = M.scale.x
	var cam: Vector2 = M.camara()
	return Rect2((Vector2(c) * M.T - cam) * z, Vector2(M.T, M.T) * z)

## La casilla bajo el punto p del marco.
func casilla_en(p: Vector2) -> Vector2i:
	var z: float = M.scale.x
	var m: Vector2 = p / z + M.camara()
	return Vector2i(floori(m.x / M.T), floori(m.y / M.T))

## Para las pruebas: el punto de la pantalla (ventana) en el centro de la casilla c.
func centro_en_ventana(c: Vector2i) -> Vector2:
	return get_viewport().get_final_transform() * (get_global_transform_with_canvas() * rect_casilla(c).get_center())

# ---------------------------------------------------------------- lo que hace cada botón

func _accion(id: String) -> void:
	if ocupado:
		return
	var p := id.split(":")
	match p[0]:
		"herramienta":
			elegir_herramienta(p[1])
		"deshacer":
			deshacer()
		"salir":
			if cambios.is_empty():
				cerrado.emit(0)
			else:
				fase = "salir"
				sel_modal = 1
		"salir_si":
			cerrado.emit(0)
		"salir_no":
			fase = "editar"
		"probar":
			probar()
		"volver_editor":
			volver_al_editor()
		"hablar":
			await hablar()
		"mandar_abrir":
			abrir_mandar()
		"mandar":
			await mandar()
		"cancelar":
			_quitar_editor()
			fase = "editar"
			nota_error = ""
		"escribir":
			await _escribir()
		"vale":
			cerrado.emit(0)
		"cruz":
			var v: Vector2i = M.VEC[p[1]]
			_poner_desplazo(desplazo + Vector2(v) * M.T * PANEO_CRUCETA)
	queue_redraw()

## Teclado (y las acciones que llegan de Principal.pulsar).
func entrada(a: String) -> void:
	if ocupado:
		return
	match fase:
		"editar":
			match a:
				"arriba", "abajo", "izquierda", "derecha":
					var c: Vector2i = cursor + M.VEC[a]
					if dentro(c):
						cursor = c
						_asomar(c)
				"aceptar":
					await poner(cursor)
				"cancelar":
					_accion("salir")
				"menu":
					abrir_mandar()
		"probar":
			match a:
				"aceptar":
					await hablar()
				"cancelar", "menu":
					volver_al_editor()
		"mandar":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("mandar" if sel_modal == 0 else "cancelar")
				"cancelar": _accion("cancelar")
		"enviada":
			if a in ["aceptar", "cancelar", "menu"]:
				_accion("vale")
		"salir":
			match a:
				"izquierda": sel_modal = 0
				"derecha": sel_modal = 1
				"aceptar": _accion("salir_si" if sel_modal == 0 else "salir_no")
				"cancelar": _accion("salir_no")
	queue_redraw()

func _input(ev: InputEvent) -> void:
	if not _soy_la_de_arriba():
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and fase == "editar":
		var k: int = ev.keycode
		if k >= KEY_1 and k <= KEY_6:
			elegir_herramienta(str(HERRAMIENTAS[k - KEY_1]["id"]))
		elif k == KEY_BACKSPACE or (k == KEY_Z and (ev.ctrl_pressed or ev.meta_pressed)):
			deshacer()
		elif k == KEY_P:
			probar()
		else:
			return
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var pos: Vector2 = make_input_local(ev).position
		if ev.pressed:
			var z := zona_en(pos)
			var en_mapa: bool = z == "" and fase == "editar" and (plan()["vista"] as Rect2).has_point(pos)
			_toque = {"activo": z != "" or en_mapa, "zona": z, "pos": pos, "en_mapa": en_mapa, "arrastra": false, "desplazo": desplazo}
			if _toque["activo"]:
				get_viewport().set_input_as_handled()
		elif _toque["activo"]:
			_toque["activo"] = false
			get_viewport().set_input_as_handled()
			if _toque["arrastra"]:
				return
			var z2 := str(_toque["zona"])
			if z2 != "" and zona_en(pos) == z2:
				_accion(z2)
			elif bool(_toque["en_mapa"]) and fase == "editar":
				poner(casilla_en(pos))
	elif ev is InputEventMouseMotion and _toque["activo"] and bool(_toque["en_mapa"]):
		var pos2: Vector2 = make_input_local(ev).position
		var dd: Vector2 = pos2 - (_toque["pos"] as Vector2)
		if dd.length() > 14.0:
			_toque["arrastra"] = true
		if _toque["arrastra"]:
			_poner_desplazo(Vector2(_toque["desplazo"]) - dd / float(M.scale.x))
			get_viewport().set_input_as_handled()

## Qué se puede tocar ahora en el marco: [{"id", "r"}].
func zonas() -> Array:
	var pl := plan()
	var res: Array = []
	match fase:
		"editar":
			res.append({"id": "deshacer", "r": pl["deshacer"]})
			res.append({"id": "salir", "r": pl["salir"]})
			if not bool(pl["movil"]):
				for i in HERRAMIENTAS.size():
					res.append({"id": "herramienta:" + str(HERRAMIENTAS[i]["id"]), "r": pl["herramientas"][i]})
				res.append({"id": "probar", "r": pl["probar"]})
				res.append({"id": "mandar_abrir", "r": pl["mandar"]})
		"probar":
			res.append({"id": "volver_editor", "r": pl["volver"]})
		"mandar":
			var c := _cuadro_mandar(pl)
			if _editor == null:
				res.append({"id": "escribir", "r": c["campo"]})
			res.append({"id": "mandar", "r": c["mandar"]})
			res.append({"id": "cancelar", "r": c["cancelar"]})
		"enviada":
			res.append({"id": "vale", "r": _cuadro_enviada(pl)["vale"]})
		"salir":
			var c2 := _cuadro_salir(pl)
			res.append({"id": "salir_si", "r": c2["si"]})
			res.append({"id": "salir_no", "r": c2["no"]})
	return res

func zona_en(p: Vector2) -> String:
	for z in zonas():
		if (z["r"] as Rect2).has_point(p):
			return str(z["id"])
	return ""

## Para las pruebas: pulsa esa zona (del marco o de la franja del móvil) como lo haría un dedo.
func pulsar_zona(id: String) -> bool:
	if ocupado:
		return false
	var todas: Array = zonas()
	if _pie != null and _pie.visible:
		todas += zonas_pie(_pie.size)
	for z in todas:
		if str(z["id"]) == id:
			if id.begins_with("cruz_probar:"):
				_dir_dedo = id.split(":")[1]
			else:
				await _accion(id)
			return true
	return false

# ---------------------------------------------------------------- reparto

## Medidas: en el móvil en vertical, las de la maqueta (540 de ancho) por k; en ordenador, 1,2.
func plan() -> Dictionary:
	var mov := movil()
	var k := 960.0 / 540.0 if mov else 1.2
	var W := 960.0
	var H: float = P.marco.size.y - (P.solape if mov else 0.0)
	var p := {"k": k, "movil": mov, "W": W, "H": H}
	var hb := roundf(54 * k)
	p["barra"] = Rect2(0, 0, W, hb)
	var mg := roundf(12 * k)
	var tam_b := PanelBeta._l("texto", k)
	var alto_b := roundf(34 * k)
	var w_salir := UI.ancho_texto(TEXTOS["salir"], tam_b) + roundf(28 * k)
	var w_desh := UI.ancho_texto(TEXTOS["deshacer"], tam_b) + roundf(28 * k) + tam_b
	p["salir"] = Rect2(W - mg - w_salir, (hb - alto_b) / 2.0, w_salir, alto_b)
	p["deshacer"] = Rect2((p["salir"] as Rect2).position.x - roundf(8 * k) - w_desh, (hb - alto_b) / 2.0, w_desh, alto_b)
	var w_volver := UI.ancho_texto(TEXTOS["volver_editor"], tam_b) + roundf(28 * k)
	p["volver"] = Rect2(W - mg - w_volver, (hb - alto_b) / 2.0, w_volver, alto_b)
	var y_aviso := hb
	if aviso != "" and fase in ["editar", "mandar", "salir"]:
		var h_av := PanelBeta._alto(aviso, W - 2 * mg, PanelBeta._l("nota", k)) + roundf(14 * k)
		p["aviso"] = Rect2(0, hb, W, h_av)
		y_aviso += h_av
	# Paleta en ordenador: una tira abajo del mapa (en el móvil va en la franja de debajo, clase Pie).
	var abajo := H
	if not mov and fase in ["editar", "mandar", "salir", "enviada"]:
		var lado := roundf(60 * k)
		var tam_a := PanelBeta._l("menudo", k)
		var alto_t := roundf(8 * k) + tam_a * 1.3 + roundf(4 * k) + lado + roundf(10 * k)
		var tira := Rect2(0, H - alto_t, W, alto_t)
		p["tira"] = tira
		p["y_ayuda"] = tira.position.y + roundf(6 * k)
		var y_b := tira.position.y + roundf(8 * k) + tam_a * 1.3 + roundf(4 * k)
		var hueco := roundf(6 * k)
		var hs: Array = []
		for i in HERRAMIENTAS.size():
			hs.append(Rect2(mg + i * (lado + hueco), y_b, lado, lado))
		p["herramientas"] = hs
		var x0: float = mg + HERRAMIENTAS.size() * (lado + hueco) + roundf(8 * k)
		var wb := (W - mg - x0 - hueco) / 2.0
		var hbtn := roundf(44 * k)
		p["probar"] = Rect2(x0, y_b + (lado - hbtn) / 2.0, wb, hbtn)
		p["mandar"] = Rect2(x0 + wb + hueco, y_b + (lado - hbtn) / 2.0, wb, hbtn)
		abajo = tira.position.y
	elif not mov and fase == "probar":
		var tam_a2 := PanelBeta._l("menudo", k)
		var alto_t2 := tam_a2 * 1.3 + roundf(14 * k)
		p["tira"] = Rect2(0, H - alto_t2, W, alto_t2)
		p["y_ayuda"] = H - alto_t2 + roundf(7 * k)
		abajo = H - alto_t2
	p["vista"] = Rect2(0, y_aviso, W, abajo - y_aviso)
	p["zona_cuadro"] = Rect2(0, hb, W, H - hb)
	return p

## La franja de debajo del juego en el móvil (coordenadas de la franja): paleta, botones, cruceta y ayuda.
func plan_pie(tam: Vector2) -> Dictionary:
	var k := 960.0 / 540.0
	var W := tam.x
	var mg := roundf(16 * k)
	var p := {"k": k}
	var y := roundf(16 * k)
	p["y_rotulo"] = y
	y += PanelBeta._l("menudo", k) * 1.3 + roundf(8 * k)
	var hueco := roundf(8 * k)
	var lado := floorf((W - 2 * mg - hueco * (HERRAMIENTAS.size() - 1)) / HERRAMIENTAS.size())
	var alto_h := lado + roundf(4 * k)
	var hs: Array = []
	for i in HERRAMIENTAS.size():
		hs.append(Rect2(mg + i * (lado + hueco), y, lado, alto_h))
	p["herramientas"] = hs
	y += alto_h + roundf(14 * k)
	var hb := roundf(46 * k)
	var wb := (W - 2 * mg - hueco) / 2.0
	p["probar"] = Rect2(mg, y, wb, hb)
	p["mandar"] = Rect2(mg + wb + hueco, y, wb, hb)
	y += hb + roundf(14 * k)
	var resto := tam.y - y - roundf(12 * k)
	var lado_c := clampf(resto, 0.0, roundf(150 * k))
	p["cruz"] = {"c": Vector2(mg + lado_c / 2.0, y + lado_c / 2.0), "lado": lado_c}
	p["ayuda"] = Rect2(mg + lado_c + roundf(16 * k), y, W - 2 * mg - lado_c - roundf(16 * k), lado_c)
	# Probando: cruceta grande y «Hablar · Ver», como en el panel de botones; arriba, volver al editor.
	var yv := roundf(18 * k)
	p["volver"] = Rect2(mg, yv, W - 2 * mg, hb)
	var y2 := yv + hb + roundf(14 * k)
	var lado2 := clampf(minf(tam.y - y2 - PanelBeta._l("menudo", k) * 2.6 - roundf(20 * k), W * 0.45), 0.0, W * 0.45)
	p["cruz_probar"] = {"c": Vector2(W * 0.3, y2 + lado2 / 2.0), "lado": lado2}
	var diam := minf(W * 0.24, lado2 * 0.7)
	p["hablar"] = {"c": Vector2(W * 0.76, y2 + lado2 / 2.0), "r": diam / 2.0}
	p["ayuda_probar"] = Rect2(mg, y2 + lado2 + roundf(10 * k), W - 2 * mg, PanelBeta._l("menudo", k) * 2.6)
	return p

## Zonas de la franja del móvil: [{"id", "r"}] en coordenadas de la franja.
func zonas_pie(tam: Vector2) -> Array:
	var pp := plan_pie(tam)
	var res: Array = []
	if fase == "editar":
		for i in HERRAMIENTAS.size():
			res.append({"id": "herramienta:" + str(HERRAMIENTAS[i]["id"]), "r": pp["herramientas"][i]})
		res.append({"id": "probar", "r": pp["probar"]})
		res.append({"id": "mandar_abrir", "r": pp["mandar"]})
		var cz: Dictionary = pp["cruz"]
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			res.append({"id": "cruz:" + d, "r": _brazo(cz["c"], cz["lado"], d)})
	elif fase == "probar":
		res.append({"id": "volver_editor", "r": pp["volver"]})
		var h: Dictionary = pp["hablar"]
		res.append({"id": "hablar", "r": Rect2(h["c"] - Vector2(h["r"], h["r"]), Vector2(h["r"], h["r"]) * 2.0)})
		var cz2: Dictionary = pp["cruz_probar"]
		for d in ["arriba", "abajo", "izquierda", "derecha"]:
			res.append({"id": "cruz_probar:" + d, "r": _brazo(cz2["c"], cz2["lado"], d)})
	return res

## El brazo de la cruceta hacia d (un tercio del lado).
func _brazo(c: Vector2, lado: float, d: String) -> Rect2:
	var t := lado / 3.0
	var v: Vector2 = Vector2(M.VEC[d])
	return Rect2(c + v * t - Vector2(t, t) / 2.0, Vector2(t, t))

## Lo que hace un dedo en la franja del móvil (la llama Pie._input con el punto en sus coordenadas).
func toque_pie(ev: InputEvent, pos: Vector2, tam: Vector2) -> bool:
	if not _soy_la_de_arriba():
		return false
	var dentro := Rect2(Vector2.ZERO, tam).has_point(pos)
	# Al soltar fuera solo cuenta si el toque empezó en la franja (si empezó en el mapa, es del editor).
	if not dentro and not (ev is InputEventMouseButton and not ev.pressed and bool(_toque.get("pie", false))):
		return false
	if ev is InputEventMouseButton and not ev.pressed and not bool(_toque.get("pie", false)):
		return false
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		var z := ""
		for zz in zonas_pie(tam):
			if (zz["r"] as Rect2).grow(10).has_point(pos):
				z = str(zz["id"])
				break
		if fase == "probar":
			var pp := plan_pie(tam)
			var cz: Dictionary = pp["cruz_probar"]
			if ev.pressed and pos.distance_to(cz["c"]) <= float(cz["lado"]) * 0.75:
				_dir_dedo = PanelTactil.direccion_de(pos - (cz["c"] as Vector2), _dir_dedo, float(cz["lado"]))
				_toque = {"activo": true, "zona": "cruceta", "pos": pos, "en_mapa": false, "arrastra": false, "desplazo": desplazo, "pie": true}
				return true
			if not ev.pressed and str(_toque.get("zona", "")) == "cruceta":
				_dir_dedo = ""
				_toque = {"activo": false}
				return true
		if ev.pressed:
			_toque = {"activo": z != "", "zona": z, "pos": pos, "en_mapa": false, "arrastra": false, "desplazo": desplazo, "pie": true}
		elif bool(_toque.get("activo", false)):
			_toque["activo"] = false
			_toque["pie"] = false
			if z != "" and z == str(_toque["zona"]):
				_accion(z)
		return true
	if ev is InputEventMouseMotion and str(_toque.get("zona", "")) == "cruceta" and fase == "probar":
		var cz3: Dictionary = plan_pie(tam)["cruz_probar"]
		_dir_dedo = PanelTactil.direccion_de(pos - (cz3["c"] as Vector2), _dir_dedo, float(cz3["lado"]))
		return true
	return false

func _caja_modal(pl: Dictionary, alto: float) -> Rect2:
	var k: float = pl["k"]
	var z: Rect2 = pl["zona_cuadro"]
	var x := roundf(22 * k)
	var arriba := z.position.y + maxf(10.0, floorf((z.size.y - alto) / 2.0))
	return Rect2(x, arriba, 960.0 - 2 * x, alto)

## «EDITOR · BADAJOZ · 8 cambios»; si no cabe (móvil, con Deshacer y Salir al lado), sin «EDITOR · » para que el número se lea.
func _titulo_barra(nombre: String, ancho: float, tam: int) -> String:
	var t: String = TEXTOS["barra"] % [nombre, texto_cuenta()]
	if UI.ancho_texto(t, tam) <= ancho:
		return t
	return "%s · %s" % [nombre, texto_cuenta()]

func _cuadro_mandar(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var px := 6 + roundf(20 * k)
	var wi := 960.0 - 2 * roundf(22 * k) - 2 * px
	var c := {"wi": wi}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += PanelBeta._alto(TEXTOS["mandar_titulo"], wi, PanelBeta._l("cuadro", k)) + roundf(2 * k)
	c["linea"] = TEXTOS["mandar_linea"] % [nombre_mapa(), texto_cuenta(), ("beta " + PanelBeta.sello_propio()) if PanelBeta.sello_propio() != "" else "sin sello"]
	c["y_linea"] = y
	y += PanelBeta._alto(c["linea"], wi, PanelBeta._l("menudo", k)) + roundf(8 * k)
	c["y_resumen"] = y
	y += PanelBeta._alto(resumen() + ".", wi, PanelBeta._l("cuerpo", k)) + roundf(8 * k)
	if aviso != "":
		c["y_ojo"] = y
		y += PanelBeta._alto(TEXTOS["mandar_ojo"] + aviso, wi - roundf(16 * k), PanelBeta._l("nota", k)) + roundf(18 * k)
	c["y_pregunta"] = y
	y += PanelBeta._alto(TEXTOS["mandar_pregunta"], wi, PanelBeta._l("cuerpo", k)) + roundf(8 * k)
	var alto_campo := roundf((90 if bool(pl["movil"]) else 64) * k)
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
	y += PanelBeta._alto(TEXTOS["mandar_pie"], wi, PanelBeta._l("menudo", k)) + roundf(18 * k) + 6
	var caja := _caja_modal(pl, y)
	c["caja"] = caja
	c["xi"] = caja.position.x + px
	for clave in ["y_titulo", "y_linea", "y_resumen", "y_ojo", "y_pregunta", "y_campo", "y_cuenta", "y_error", "y_botones", "y_pie"]:
		if c.has(clave):
			c[clave] = float(c[clave]) + caja.position.y
	c["campo"] = Rect2(float(c["xi"]), float(c["y_campo"]), wi, alto_campo)
	var ancho_b := (wi - roundf(10 * k)) / 2.0
	c["mandar"] = Rect2(float(c["xi"]), float(c["y_botones"]), ancho_b, alto_b)
	c["cancelar"] = Rect2(float(c["xi"]) + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

func _texto_enviada() -> String:
	return TEXTOS["enviada"] % id_enviada if id_enviada >= 0 else TEXTOS["enviada_sin_id"]

func _cuadro_enviada(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var px := 6 + roundf(20 * k)
	var wi := 960.0 - 2 * roundf(22 * k) - 2 * px
	var c := {"wi": wi}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += PanelBeta._alto(_texto_enviada(), wi - PanelBeta._l("cuadro", k) * 1.2, PanelBeta._l("cuadro", k)) + roundf(8 * k)
	c["y_texto"] = y
	y += PanelBeta._alto(TEXTOS["enviada_texto"], wi, PanelBeta._l("cuerpo", k)) + roundf(14 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(18 * k) + 6
	var caja := _caja_modal(pl, y)
	c["caja"] = caja
	c["xi"] = caja.position.x + px
	for clave in ["y_titulo", "y_texto", "y_botones"]:
		c[clave] = float(c[clave]) + caja.position.y
	c["vale"] = Rect2(float(c["xi"]) + wi / 4.0, float(c["y_botones"]), wi / 2.0, alto_b)
	return c

func _cuadro_salir(pl: Dictionary) -> Dictionary:
	var k: float = pl["k"]
	var px := 6 + roundf(20 * k)
	var wi := 960.0 - 2 * roundf(22 * k) - 2 * px
	var c := {"wi": wi, "texto": TEXTOS["salir_texto"] % texto_cuenta()}
	var y := 6 + roundf(18 * k)
	c["y_titulo"] = y
	y += PanelBeta._alto(TEXTOS["salir_titulo"], wi, PanelBeta._l("cuadro", k)) + roundf(8 * k)
	c["y_texto"] = y
	y += PanelBeta._alto(c["texto"], wi, PanelBeta._l("cuerpo", k)) + roundf(14 * k)
	c["y_botones"] = y
	var alto_b := roundf(46 * k)
	y += alto_b + roundf(18 * k) + 6
	var caja := _caja_modal(pl, y)
	c["caja"] = caja
	c["xi"] = caja.position.x + px
	for clave in ["y_titulo", "y_texto", "y_botones"]:
		c[clave] = float(c[clave]) + caja.position.y
	var ancho_b := (wi - roundf(10 * k)) / 2.0
	c["si"] = Rect2(float(c["xi"]), float(c["y_botones"]), ancho_b, alto_b)
	c["no"] = Rect2(float(c["xi"]) + ancho_b + roundf(10 * k), float(c["y_botones"]), ancho_b, alto_b)
	return c

# ---------------------------------------------------------------- pintar (los colores salen de PanelBeta.TEMA)

func _color(clave: String, si_no: Color) -> Color:
	return PanelBeta.TEMA.get(clave, si_no)

## Pinta una letra del mapa (con la que lleva debajo) en el rectángulo r.
func pintar_letra(ci: CanvasItem, l: String, r: Rect2) -> void:
	var c: Dictionary = Datos.casillas.get(l, {})
	if c.has("base"):
		pintar_letra(ci, str(c["base"]), r)
	var tex: Texture2D = Arte.textura(str(c.get("sprite", "")))
	if tex != null:
		ci.draw_texture_rect(tex, r, false)
	else:
		ci.draw_rect(r, Color(str(c.get("color", "ff00ff"))))

## El dibujo de cada herramienta en la paleta.
func pintar_icono(ci: CanvasItem, id: String, r: Rect2, k: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var suelo := "s" if bool(original.get("interior", false)) else "."
	match id:
		"quitar":
			var g := maxf(2.0, roundf(3 * k))
			var caja := Rect2(r.position + r.size * Vector2(0.18, 0.28), r.size * Vector2(0.64, 0.44))
			var punta := caja.position + Vector2(-r.size.x * 0.12, caja.size.y / 2.0)
			ci.draw_colored_polygon(PackedVector2Array([punta, caja.position, caja.position + Vector2(caja.size.x, 0), caja.end, caja.position + Vector2(0, caja.size.y)]), T["blanco"])
			ci.draw_polyline(PackedVector2Array([punta, caja.position, caja.position + Vector2(caja.size.x, 0), caja.end, caja.position + Vector2(0, caja.size.y), punta]), T["tinta"], g, true)
			var cc := caja.get_center() + Vector2(caja.size.x * 0.05, 0)
			var s := caja.size.y * 0.26
			ci.draw_line(cc - Vector2(s, s), cc + Vector2(s, s), T["tinta"], g, true)
			ci.draw_line(cc + Vector2(-s, s), cc + Vector2(s, -s), T["tinta"], g, true)
		"cartel":
			pintar_letra(ci, suelo, r)
			var t1: Texture2D = Arte.textura("casillas/cartel")
			if t1 != null:
				ci.draw_texture_rect(t1, r, false)
		"persona":
			pintar_letra(ci, suelo, r)
			var t2: Texture2D = Arte.textura(SPRITE_PERSONA)
			if t2 != null:
				ci.draw_texture_rect(t2, r, false)
		_:
			pintar_letra(ci, letra_de(id), r)

## Un botón de la paleta: icono arriba y rótulo debajo; el elegido, en amarillo y con halo.
func pintar_herramienta(ci: CanvasItem, i: int, r: Rect2, k: float) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var h: Dictionary = HERRAMIENTAS[i]
	var elegida: bool = h["id"] == herramienta
	var sombra := PanelBeta._m("sombra_tarjeta", k) * 0.75
	var cara := Rect2(r.position, r.size - Vector2(0, sombra))
	PanelBeta._caja(ci, cara, T["amarillo"] if elegida else T["carta"], PanelBeta._m("radio_franja", k), k, sombra, true, elegida)
	var tam: int = _cabe(str(h["rotulo"]), cara.size.x - roundf(8 * k), PanelBeta._l("menudo", k))
	var alto_t := UI.fuente().get_height(tam)
	var lado := minf(cara.size.x * 0.62, cara.size.y - alto_t - roundf(12 * k))
	var ri := Rect2(cara.position.x + (cara.size.x - lado) / 2.0, cara.position.y + roundf(5 * k), lado, lado)
	pintar_icono(ci, str(h["id"]), ri, k)
	PanelBeta._parrafo(ci, Vector2(cara.position.x, cara.end.y - alto_t - roundf(4 * k)), str(h["rotulo"]), cara.size.x, tam, T["tinta"], false, HORIZONTAL_ALIGNMENT_CENTER)

## El tamaño de letra (de tam hacia abajo, sin bajar del 75 %) con que t cabe en ancho.
func _cabe(t: String, ancho: float, tam: int) -> int:
	var minimo := int(ceil(tam * 0.75))
	while tam > minimo and UI.ancho_texto(t, tam) > ancho:
		tam -= 1
	return tam

## Rectángulo de rayas (lo nuevo): ocre, de rayas cortas.
func rayas(ci: CanvasItem, r: Rect2, color: Color, ancho: float) -> void:
	var raya := maxf(4.0, r.size.x / 6.0)
	var esquinas := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		ci.draw_dashed_line(esquinas[i], esquinas[(i + 1) % 4], color, ancho, raya, true, true)

## La flecha de «Deshacer», a mano (la letra del navegador no trae ↶).
func _flecha_deshacer(ci: CanvasItem, c: Vector2, tam: float, color: Color) -> void:
	var g := maxf(2.0, tam * 0.14)
	ci.draw_arc(c + Vector2(tam * 0.1, tam * 0.08), tam * 0.36, -PI * 0.95, PI * 0.45, 16, color, g, true)
	var p := c + Vector2(tam * 0.1 - tam * 0.36, tam * 0.08)
	ci.draw_colored_polygon(PackedVector2Array([p + Vector2(-tam * 0.2, -tam * 0.05), p + Vector2(tam * 0.2, -tam * 0.05), p + Vector2(0, tam * 0.24)]), color)

func _pastilla(ci: CanvasItem, r: Rect2, rotulo: String, k: float, con_flecha: bool = false) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var tam := PanelBeta._l("texto", k)
	PanelBeta._caja(ci, r, T["carta"], PanelBeta.PILDORA, k)
	var w: float = UI.ancho_texto(rotulo, tam) + (float(tam) if con_flecha else 0.0)
	var x: float = r.position.x + (r.size.x - w) / 2.0
	var y := r.position.y + (r.size.y - UI.fuente().get_height(tam)) / 2.0
	if con_flecha:
		_flecha_deshacer(ci, Vector2(x + tam * 0.4, r.get_center().y), tam, T["tinta"])
		x += tam
	PanelBeta._parrafo(ci, Vector2(x, y), rotulo, -1, tam, T["tinta"], true)

## La cruceta (pequeña en la paleta, grande probando): una cruz clara con sus flechas.
func pintar_cruceta(ci: CanvasItem, c: Vector2, lado: float, k: float, apretada: String = "") -> void:
	if lado < 20.0:
		return
	var T: Dictionary = PanelBeta.TEMA
	var t := lado / 3.0
	var sombra := roundf(3 * k)
	var vert := Rect2(c - Vector2(t / 2.0, lado / 2.0), Vector2(t, lado))
	var hori := Rect2(c - Vector2(lado / 2.0, t / 2.0), Vector2(lado, t))
	for r in [vert, hori]:
		PanelBeta._redonda(ci, Rect2(r.position + Vector2(0, sombra), r.size), T["tinta"], roundf(6 * k))
	for r in [vert, hori]:
		PanelBeta._redonda(ci, r, T["carta"], roundf(6 * k), PanelBeta._m("borde", k), T["tinta"])
	PanelBeta._redonda(ci, Rect2(c - Vector2(t / 2.0 - PanelBeta._m("borde", k), t / 2.0 - PanelBeta._m("borde", k)), Vector2(t, t) - Vector2.ONE * 2 * PanelBeta._m("borde", k)), T["carta"], 0.0)
	for d in ["arriba", "abajo", "izquierda", "derecha"]:
		var v := Vector2(M.VEC[d])
		var m := c + v * t
		var q := t * 0.22
		var n := Vector2(-v.y, v.x)
		var col: Color = T["pizarra"] if d != apretada else T["tinta"]
		ci.draw_colored_polygon(PackedVector2Array([m + v * q, m - v * q * 0.7 + n * q * 1.1, m - v * q * 0.7 - n * q * 1.1]), col)

func _draw() -> void:
	if M == null:
		return
	var pl := plan()
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var vista: Rect2 = pl["vista"]
	if fase != "probar":
		_pintar_rejilla(pl)
	# La barra de arriba.
	var barra: Rect2 = pl["barra"]
	draw_rect(barra, T["papel"])
	draw_rect(Rect2(0, barra.end.y - PanelBeta._m("borde", k), barra.size.x, PanelBeta._m("borde", k)), T["tinta"])
	var tam_n := PanelBeta._l("nombre", k)
	var y_t := (barra.size.y - UI.fuente().get_height(tam_n)) / 2.0
	var nombre := str(original.get("rotulo", "")) if str(original.get("rotulo", "")) != "" else nombre_mapa().to_upper()
	if fase == "probar":
		var ancho_p: float = (pl["volver"] as Rect2).position.x - roundf(24 * k)
		PanelBeta._parrafo(self, Vector2(roundf(14 * k), y_t), PanelBeta._linea_corta(TEXTOS["barra_probando"] % nombre, ancho_p, tam_n), -1, tam_n, T["tinta"], true)
		_pastilla(self, pl["volver"], TEXTOS["volver_editor"], k)
	else:
		var ancho_e: float = (pl["deshacer"] as Rect2).position.x - roundf(24 * k)
		PanelBeta._parrafo(self, Vector2(roundf(14 * k), y_t), PanelBeta._linea_corta(_titulo_barra(nombre, ancho_e, tam_n), ancho_e, tam_n), -1, tam_n, T["tinta"], true)
		_pastilla(self, pl["deshacer"], TEXTOS["deshacer"], k, true)
		_pastilla(self, pl["salir"], TEXTOS["salir"], k)
	if pl.has("aviso"):
		var ra: Rect2 = pl["aviso"]
		draw_rect(ra, T["franja_nota"])
		draw_rect(Rect2(0, ra.end.y - maxf(1.0, roundf(2 * k)), ra.size.x, maxf(1.0, roundf(2 * k))), T["aviso"])
		PanelBeta._parrafo(self, ra.position + Vector2(roundf(12 * k), roundf(7 * k)), aviso, ra.size.x - roundf(24 * k), PanelBeta._l("nota", k), T["aviso"], true)
	# La tira de abajo en ordenador.
	if pl.has("tira"):
		var tira: Rect2 = pl["tira"]
		draw_rect(tira, T["pie"])
		draw_rect(Rect2(0, tira.position.y, tira.size.x, PanelBeta._m("borde", k)), T["tinta"])
		var ayuda: String = TEXTOS["ayuda_probar_teclado"] if fase == "probar" else TEXTOS["ayuda_teclado"]
		var tam_ay := _cabe(ayuda, 960.0 - roundf(24 * k), PanelBeta._l("menudo", k))
		PanelBeta._parrafo(self, Vector2(roundf(12 * k), float(pl["y_ayuda"])), PanelBeta._linea_corta(ayuda, 960.0 - roundf(24 * k), tam_ay), -1, tam_ay, T["gris"])
		if pl.has("herramientas") and fase != "probar":
			for i in HERRAMIENTAS.size():
				pintar_herramienta(self, i, pl["herramientas"][i], k)
			PanelBeta._boton(self, pl["probar"], T["boton_neutro"], "▶ " + TEXTOS["probar"] if _tiene_signo("▶") else TEXTOS["probar"], k, false, false, T["tinta"])
			PanelBeta._boton(self, pl["mandar"], T["boton_vale"], TEXTOS["mandar"], k)
	# Aviso corto.
	if mensaje != "" and fase in ["editar", "probar"]:
		var tam_m := PanelBeta._l("nota", k)
		var wm := minf(vista.size.x - roundf(40 * k), UI.ancho_texto(mensaje, tam_m) + roundf(36 * k))
		var hm := PanelBeta._alto(mensaje, wm - roundf(36 * k), tam_m) + roundf(18 * k)
		var rm := Rect2(vista.get_center().x - wm / 2.0, vista.end.y - hm - roundf(16 * k), wm, hm)
		PanelBeta._redonda(self, rm, T["tinta"], roundf(12 * k))
		PanelBeta._parrafo(self, rm.position + Vector2(roundf(18 * k), roundf(9 * k)), mensaje, wm - roundf(36 * k), tam_m, T["blanco"], false, HORIZONTAL_ALIGNMENT_CENTER)
	match fase:
		"mandar": _pintar_mandar(pl)
		"enviada": _pintar_enviada(pl)
		"salir": _pintar_salir(pl)

## ¿La letra del juego trae ese signo? (la del navegador no trae ▶ ni ↶: entonces se pinta a mano o se quita)
func _tiene_signo(s: String) -> bool:
	return UI.fuente().has_char(s.unicode_at(0))

func _pintar_rejilla(pl: Dictionary) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var k: float = pl["k"]
	var vista: Rect2 = pl["vista"]
	var z: float = M.scale.x
	var lado: float = M.T * z
	var cam: Vector2 = M.camara()
	var x0 := maxi(0, floori(cam.x / M.T))
	var y0 := maxi(0, floori(cam.y / M.T))
	var x1 := mini(M.ancho, ceili((cam.x + vista.end.x / z) / M.T) + 1)
	var y1 := mini(M.alto, ceili((cam.y + vista.end.y / z) / M.T) + 1)
	var rej: Color = _color("editor_rejilla", Color(0, 0, 0, 0.2))
	var g := maxf(1.0, roundf(1 * k))
	for x in range(x0, x1 + 1):
		var px: float = (x * M.T - cam.x) * z
		var top := maxf(vista.position.y, (0 - cam.y) * z)
		var bot := minf(vista.end.y, (M.alto * M.T - cam.y) * z)
		if px >= 0 and px <= 960 and bot > top:
			draw_line(Vector2(px, top), Vector2(px, bot), rej, g)
	for y in range(y0, y1 + 1):
		var py: float = (y * M.T - cam.y) * z
		if py < vista.position.y or py > vista.end.y:
			continue
		draw_line(Vector2(maxf(0.0, -cam.x * z), py), Vector2(minf(960.0, (M.ancho * M.T - cam.x) * z), py), rej, g)
	# Lo nuevo, con borde discontinuo ocre.
	var ocre: Color = _color("editor_nuevo", Color("d99a2b"))
	for c in cambios:
		var r := rect_casilla(c)
		if r.intersects(vista):
			rayas(self, r.grow(-maxf(1.0, roundf(1.5 * k))), ocre, maxf(2.0, roundf(3 * k)))
	# Lo que se queda sin poder llegarse: un aro de aviso.
	for p in perdidos:
		var r2 := rect_casilla(p["c"])
		if r2.intersects(vista):
			draw_arc(r2.get_center(), lado * 0.55, 0, TAU, 32, T["aviso"], maxf(2.0, roundf(3 * k)), true)
	# El recuadro blanco (donde actúa el teclado; en el móvil, la última casilla tocada).
	var rc := rect_casilla(cursor)
	if rc.intersects(vista):
		draw_rect(rc.grow(-maxf(1.0, roundf(2 * k))), T["tinta"], false, maxf(2.0, roundf(4 * k)))
		draw_rect(rc.grow(-maxf(2.0, roundf(4 * k))), T["blanco"], false, maxf(2.0, roundf(3 * k)))

func _pintar_mandar(pl: Dictionary) -> void:
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro_mandar(pl)
	var z: Rect2 = pl["zona_cuadro"]
	draw_rect(z, T["velo"])
	PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	PanelBeta._parrafo(self, Vector2(xi, c["y_titulo"]), TEXTOS["mandar_titulo"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_linea"]), c["linea"], wi, PanelBeta._l("menudo", k), T["gris"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_resumen"]), resumen() + ".", wi, PanelBeta._l("cuerpo", k), T["tinta"])
	if c.has("y_ojo"):
		var t_ojo: String = TEXTOS["mandar_ojo"] + aviso
		var h := PanelBeta._alto(t_ojo, wi - roundf(16 * k), PanelBeta._l("nota", k)) + roundf(10 * k)
		PanelBeta._caja(self, Rect2(xi, float(c["y_ojo"]), wi, h), T["franja_nota"], PanelBeta._m("radio_franja", k), k, 0.0, false)
		PanelBeta._parrafo(self, Vector2(xi + roundf(8 * k), float(c["y_ojo"]) + roundf(5 * k)), t_ojo, wi - roundf(16 * k), PanelBeta._l("nota", k), T["aviso"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_pregunta"]), TEXTOS["mandar_pregunta"], wi, PanelBeta._l("cuerpo", k), T["tinta"])
	var escrito := _texto_escrito()
	if _editor == null:
		var campo: Rect2 = c["campo"]
		PanelBeta._caja(self, campo, T["blanco"], PanelBeta._m("radio_campo", k), k)
		var dentro_ := 4 + roundf(10 * k)
		PanelBeta._parrafo(self, campo.position + Vector2(dentro_, dentro_), TEXTOS["mandar_tocar"] if escrito == "" else escrito, campo.size.x - 2 * dentro_, PanelBeta._l("campo", k), T["texto_apagado"] if escrito == "" else T["tinta"])
	else:
		PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), TEXTOS["mandar_teclado"], wi, PanelBeta._l("menudo", k), T["gris"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_cuenta"]), "%d / %d" % [PanelBeta.limpiar_texto_nota(escrito).length(), PanelBeta.TEXTO_NOTA_MAX], wi, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_RIGHT)
	if c.has("y_error"):
		PanelBeta._parrafo(self, Vector2(xi, c["y_error"]), nota_error, wi, PanelBeta._l("nota", k), T["aviso"], true)
	PanelBeta._boton(self, c["mandar"], T["boton_vale"], TEXTOS["mandar"], k, sel_modal == 0)
	PanelBeta._boton(self, c["cancelar"], T["boton_neutro"], TEXTOS["cancelar"], k, sel_modal == 1, false, T["gris"])
	PanelBeta._parrafo(self, Vector2(xi, c["y_pie"]), TEXTOS["enviando"] if ocupado else TEXTOS["mandar_pie"], wi, PanelBeta._l("menudo", k), T["gris"])

func _pintar_enviada(pl: Dictionary) -> void:
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro_enviada(pl)
	draw_rect(pl["zona_cuadro"], T["velo"])
	PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	var tc := PanelBeta._l("cuadro", k)
	PanelBeta._visto(self, Vector2(xi, float(c["y_titulo"]) + tc * 0.15), tc * 0.9, T["oliva"])
	PanelBeta._parrafo(self, Vector2(xi + tc * 1.2, c["y_titulo"]), _texto_enviada(), wi - tc * 1.2, tc, T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_texto"]), TEXTOS["enviada_texto"], wi, PanelBeta._l("cuerpo", k), T["tinta"])
	PanelBeta._boton(self, c["vale"], T["boton_vale"], TEXTOS["vale"], k, true)

func _pintar_salir(pl: Dictionary) -> void:
	var k: float = pl["k"]
	var T: Dictionary = PanelBeta.TEMA
	var c := _cuadro_salir(pl)
	draw_rect(pl["zona_cuadro"], T["velo"])
	PanelBeta._caja(self, c["caja"], T["papel"], PanelBeta._m("radio_caja", k), k, PanelBeta._m("sombra_caja", k))
	var xi: float = c["xi"]
	var wi: float = c["wi"]
	PanelBeta._parrafo(self, Vector2(xi, c["y_titulo"]), TEXTOS["salir_titulo"], wi, PanelBeta._l("cuadro", k), T["tinta"], true)
	PanelBeta._parrafo(self, Vector2(xi, c["y_texto"]), c["texto"], wi, PanelBeta._l("cuerpo", k), T["tinta"])
	PanelBeta._boton(self, c["si"], T["boton_corregir"], TEXTOS["salir_si"], k, sel_modal == 0)
	PanelBeta._boton(self, c["no"], T["boton_neutro"], TEXTOS["salir_no"], k, sel_modal == 1, false, T["tinta"])

## La franja del móvil (la pinta Pie): paleta y botones editando; cruceta y «Hablar · Ver» probando.
func pintar_pie(ci: CanvasItem, tam: Vector2) -> void:
	var T: Dictionary = PanelBeta.TEMA
	var pp := plan_pie(tam)
	var k: float = pp["k"]
	var radio := roundf(20 * k)
	ci.draw_rect(Rect2(Vector2.ZERO, tam), T["tinta"])
	PanelBeta._redonda(ci, Rect2(0, 0, tam.x, tam.y + radio), T["pie"], radio)
	if fase == "editar":
		PanelBeta._parrafo(ci, Vector2(roundf(16 * k), pp["y_rotulo"]), TEXTOS["paleta"], -1, PanelBeta._l("menudo", k), T["gris"], true)
		for i in HERRAMIENTAS.size():
			pintar_herramienta(ci, i, pp["herramientas"][i], k)
		PanelBeta._boton(ci, pp["probar"], T["boton_neutro"], ("▶ " if _tiene_signo("▶") else "") + TEXTOS["probar"], k, false, false, T["tinta"])
		PanelBeta._boton(ci, pp["mandar"], T["boton_vale"], TEXTOS["mandar"], k)
		var cz: Dictionary = pp["cruz"]
		pintar_cruceta(ci, cz["c"], cz["lado"], k)
		var ra: Rect2 = pp["ayuda"]
		var tam_a := PanelBeta._l("nota", k)
		PanelBeta._parrafo(ci, Vector2(ra.position.x, ra.position.y + maxf(0.0, (ra.size.y - PanelBeta._alto(TEXTOS["ayuda_movil"], ra.size.x, tam_a)) / 2.0)), TEXTOS["ayuda_movil"], ra.size.x, tam_a, T["gris"])
	elif fase == "probar":
		PanelBeta._boton(ci, pp["volver"], T["boton_neutro"], TEXTOS["volver_editor"], k, false, false, T["tinta"])
		var cz2: Dictionary = pp["cruz_probar"]
		pintar_cruceta(ci, cz2["c"], cz2["lado"], k, _dir_dedo)
		var h: Dictionary = pp["hablar"]
		var rh := Rect2(h["c"] - Vector2(h["r"], h["r"]), Vector2(h["r"], h["r"]) * 2.0)
		PanelBeta._caja(ci, rh, T["carta"], PanelBeta.PILDORA, k, PanelBeta._m("sombra_boton", k))
		var tam_h := PanelBeta._l("boton", k)
		PanelBeta._parrafo(ci, Vector2(rh.position.x, rh.get_center().y - UI.fuente().get_height(tam_h) / 2.0), TEXTOS["hablar"], rh.size.x, tam_h, T["tinta"], true, HORIZONTAL_ALIGNMENT_CENTER)
		PanelBeta._parrafo(ci, (pp["ayuda_probar"] as Rect2).position, TEXTOS["ayuda_probar_movil"], (pp["ayuda_probar"] as Rect2).size.x, PanelBeta._l("menudo", k), T["gris"], false, HORIZONTAL_ALIGNMENT_CENTER)

# ---------------------------------------------------------------- la franja del móvil

## Ocupa el sitio del panel de botones (debajo del juego) mientras el editor está abierto en el móvil.
class Pie extends Control:
	var E   ## el editor

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if E != null and is_instance_valid(E):
			E.pintar_pie(self, size)

	## Va antes que el panel de botones (está después en el árbol): lo que toca aquí no le llega.
	func _input(ev: InputEvent) -> void:
		if not visible or E == null or not is_instance_valid(E):
			return
		if not (ev is InputEventMouseButton or ev is InputEventMouseMotion):
			return
		var pos: Vector2 = make_input_local(ev).position
		if E.toque_pie(ev, pos, size):
			get_viewport().set_input_as_handled()
			queue_redraw()
