extends Node2D
## El mapa por casillas: caminar, hablar, cambiar de zona y encuentros en la hierba alta.

const Diario = preload("res://codigo/diario.gd")  ## las misiones, en claro: qué, dónde y cuántas llevas
const UI = preload("res://codigo/ui.gd")
const Alimana = preload("res://codigo/alimana.gd")
const AbrePaso = preload("res://codigo/abre_paso.gd")  ## la escena de un atajo que se abre al ganar («escena: abre_paso»)
const Cerezal = preload("res://codigo/cerezal.gd")  ## el Laberinto de los cerezos por niveles, y los que no se acaban
const Escena = preload("res://codigo/escena.gd")  ## personajes que entran y salen de escena (se limpia al cargar un mapa)
const Vuelo = preload("res://codigo/vuelo.gd")    ## animación de echar a volar y aterrizar
const CambiarFrase = preload("res://codigo/cambiar_frase.gd")  ## sabe con quién se habla, para la chapa «Cambiar frase»
const Leyendas = preload("res://codigo/leyendas.gd")          ## leyendas del cuaderno de campo
const CartelSitio = preload("res://codigo/cartel_sitio.gd")    ## cartel de presentación al entrar en cada sitio
const Version = preload("res://codigo/version.gd")
const Instancia = preload("res://codigo/instancia.gd")       ## la instancia de la ventanilla del Ayuntamiento

const T := 48
const VEL := 4.0  # casillas por segundo, al paso (con zapatillas, ×1,75 = 7: datos/objetos.json)
const GIRO_MS := 100       ## apretar menos que esto una dirección a la que no se mira solo gira, sin dar el paso
const CHOQUE_CADA := 0.34  ## segundos entre golpecitos al empujar contra algo (menos de 3 por segundo)
var pantalla := Vector2(960, 720)  ## trozo de mapa que se ve; en el móvil en vertical es más alto
var tapa := 0.0  ## alto de pantalla (unidades del mapa) que tapa el panel táctil por abajo: la cámara centra sin él
var sin_escena := false  ## true: los textos se leen sin que nadie entre en escena (el creador leyendo personajes)
var desplazo_editor := Vector2.ZERO  ## editor de mapas (codigo/editor_mapas.gd): corre la cámara sin mover al jugador
const VEC := {"arriba": Vector2i(0, -1), "abajo": Vector2i(0, 1), "izquierda": Vector2i(-1, 0), "derecha": Vector2i(1, 0)}

var principal
var mapa_id := ""
var mapa := {}
var filas: Array = []
var ancho := 0
var alto := 0
var jx := 0
var jy := 0
var dir := "abajo"
var pos_visual := Vector2.ZERO
var moviendo := false
var bloqueado := false
var rotulo_t := 0.0
var aviso_corto := ""       ## aviso de un momento abajo del mapa («Zapatillas quitadas: despacio»)
var aviso_corto_t := 0.0
var viajes_ascensor := 0     ## cuántas veces se ha viajado en ascensor (lo miran las pruebas)
var banda := {}            ## cartel del sitio cuyo nombre se enseña en una banda (al volver a un sitio ya presentado)
var banda_t := 0.0
var _beta := ""  # letrero de la versión beta; "-" si no toca
var _aviso_t := 0.0
var sin_encuentros := 0
var _en_salida := {}       ## casillas de salida del mapa actual: Vector2i -> true
var _flechas: Array = []   ## la flecha de la misión en sus ocho direcciones (0 = derecha, y sigue como el reloj)
var _tropezado = null      ## cosa contra la que ya se ha chocado (para no repetir su texto mientras se aprieta la flecha)
var _alerta = null         ## entrenador que acaba de ver al jugador: lleva un «!» encima
var _anda_cosa = null      ## cosa que anda de una casilla a otra (un entrenador que se acerca o se aparta)
var _anda_pos := Vector2.ZERO
var _tex_oscuro: Texture2D = null
var _rastro_k := -1        ## rastro de huellas: hasta cuál se ha seguido (-1 = ninguna)
var _rastro_en := false    ## ¿se va ahora mismo sobre el rastro?
var _rastro_avisado := false  ## ya se ha vuelto una vez al último bolo sin avanzar después
var _rastro_bolo := Vector2i(-1, -1)  ## casilla del último bolo de granito por el que se ha pasado siguiendo el rastro
var _estela: Array = []    ## últimas casillas pisadas: por ahí van las ovejas que siguen al jugador
var _fundido := 0.0        ## fundido a negro (0 = nada, 1 = negro del todo)
var _fundido_texto := ""
var _vuelo := {}            ## animación de Volar en marcha (codigo/vuelo.gd); vacío = no hay
# --- andar y saltar (pasos del jugador y de lo que camina; saltito de bancales y muritos)
const SALTO_DUR := 0.36    ## segundos que dura el saltito de un bancal o de un murito
const POLVO_DUR := 0.32    ## segundos que dura el polvillo al caer
var _pila_dir: Array = []   ## flechas apretadas, por orden: manda la última
var solo_girar := false     ## la cruceta del móvil con empuje corto (cerca del centro): gira, pero no da el paso
var _giro_d := ""           ## dirección a la que se acaba de girar y aún no se ha echado a andar
var _giro_t := 0.0
var _esperar_soltar := false  ## al cerrarse un texto, menú o combate: no se anda hasta soltar la flecha
var _habia_pantalla := false
var _choque_t := 0.0        ## >0: está empujando contra algo (mueve las piernas en el sitio)
var _choque_reloj := 0.0
var _choque_son := 0.0
var _paso_n := 0           ## pasos dados: con cada casilla cambia la pierna (dibujos _paso1 y _paso2)
var _saltando := false     ## en el aire, saltando un bancal o un murito: no se interrumpe (cuenta como «moviendo»)
var _salto_t := 0.0        ## por dónde va el salto, de 0 a 1
var _salto_desde := Vector2.ZERO
var _polvo_t := -1.0       ## polvillo al caer: segundos desde que cayó (-1 = no hay)
var _polvo_pos := Vector2.ZERO
var _anda_f := 0.0         ## cosa que anda: por dónde va de su casilla, de 0 a 1
var _anda_n := 0           ## cosa que anda: casillas que lleva (para alternar sus patas)

## ¿Zona salvaje, para la cuerda de huida? Los mapas con alimañas sueltas y las cuevas, menos las ciudades (Badajoz
## tiene césped alto en sus parques y sigue siendo ciudad).
func es_salvaje(id: String) -> bool:
	var m: Dictionary = Datos.mapa(id)
	if not m.has("encuentros") and not bool(m.get("oscuro", false)):
		return false
	# Trozos de ciudad con mapa propio y hierba (la Alcazaba y las murallas de Badajoz): «de_ciudad» en datos/region.json.
	if (Datos.region.get("de_ciudad", []) as Array).has(id):
		return false
	var sitios = Datos.region.get("sitios", {})
	for s in sitios:
		if typeof(sitios[s]) == TYPE_DICTIONARY and str(sitios[s].get("mapa", s)) == id and str(sitios[s].get("tipo", "")) == "ciudad":
			return false
	return true

func cargar_mapa(id: String, x: int, y: int, d: String = "") -> void:
	# La cuerda de huida vuelve a la entrada de la zona: se apunta al pasar de sitio seguro a zona salvaje.
	if mapa_id != "" and mapa_id != id and es_salvaje(id) and not es_salvaje(mapa_id):
		Partida.datos["entrada_salvaje"] = "%s %d,%d %s" % [id, x, y, d if d != "" else "abajo"]
	Misiones.reponer_banderas_inicio()  # partidas con una misión empezada antes de que tuviera bandera de inicio
	mapa_id = id
	mapa = Datos.mapa(id)
	filas = mapa.get("filas", [])
	alto = filas.size()
	ancho = str(filas[0]).length() if alto > 0 else 0
	if Partida.en_bici() and no_bici(x, y) != "":
		bajar_bici(no_bici(x, y))  # al entrar en una casa o en una cueva
	_en_salida.clear()
	for s in mapa.get("salidas", []):
		_en_salida[Vector2i(int(s["x"]), int(s["y"]))] = true
	_recolocar_cosas()
	Vida.al_cargar(self)  # mundo vivo: cada uno en su sitio y a empezar de cero
	Juegos.al_cargar(self, y)  # juegos de moverse: las ovejas de la cañada a su sitio y la montanera parada
	_buscar_acompanantes()
	_rastro_k = -1
	_rastro_en = false
	_rastro_avisado = false
	_rastro_bolo = Vector2i(-1, -1)
	_estela.clear()
	jx = x
	jy = y
	if d != "":
		dir = d
	pos_visual = Vector2(jx, jy) * T
	moviendo = false
	_saltando = false
	_polvo_t = -1.0
	rotulo_t = 2.5 if str(mapa.get("rotulo", "")) != "" else 0.0
	if CartelSitio.de_mapa(id) != "":
		Partida.datos["sitio"] = CartelSitio.de_mapa(id)
	_anotar()
	load("res://codigo/guardianes.gd").al_cargar(self)  # poderes: brillan los objetos escondidos y salen huellas
	queue_redraw()

## Al continuar una partida: si donde se guardó ya no se puede estar (el mapa ha cambiado y ahí hay ahora una casa o
## una persona), deja al jugador en la casilla pisable más cercana, sin tocar nada más de la partida.
func desatascar() -> bool:
	if ancho <= 0:
		return false
	# Casillas desde las que se llega andando a alguna salida (sin contar las cosas): si el mapa se ha rehecho, una partida
	# guardada puede caer en un rincón pisable pero cerrado (la otra orilla del río) y de ahí tampoco se saldría.
	var con_salida := {}
	var frente: Array = _en_salida.keys()
	for c in frente:
		con_salida[c] = true
	while not frente.is_empty():
		var c: Vector2i = frente.pop_back()
		for d in VEC:
			var n: Vector2i = c + VEC[d]
			if n.x < 0 or n.y < 0 or n.x >= ancho or n.y >= alto or con_salida.has(n) or casilla(n.x, n.y).get("solido", false):
				continue
			con_salida[n] = true
			frente.append(n)
	var aqui := Vector2i(jx, jy)
	if letra(jx, jy) != "" and not casilla(jx, jy).get("solido", false) and objeto_en(jx, jy) == null and (con_salida.is_empty() or con_salida.has(aqui)):
		return false
	var vistas := {Vector2i(jx, jy): true}
	var cola: Array = [Vector2i(jx, jy)]
	while not cola.is_empty():
		var p: Vector2i = cola.pop_front()
		for d in ["abajo", "izquierda", "derecha", "arriba"]:
			var q: Vector2i = p + VEC[d]
			if q.x < 0 or q.y < 0 or q.x >= ancho or q.y >= alto or vistas.has(q):
				continue
			vistas[q] = true
			if not casilla(q.x, q.y).get("solido", false) and objeto_en(q.x, q.y) == null and not _en_salida.has(q) and (con_salida.is_empty() or con_salida.has(q)):
				print("DESATASCADO %s %d,%d -> %d,%d" % [mapa_id, jx, jy, q.x, q.y])
				jx = q.x
				jy = q.y
				pos_visual = Vector2(jx, jy) * T
				_anotar()
				queue_redraw()
				return true
			cola.append(q)
	return false

func _anotar() -> void:
	Partida.datos["mapa"] = mapa_id
	Partida.datos["x"] = jx
	Partida.datos["y"] = jy
	Partida.datos["dir"] = dir
	Partida.anotar_paquete()  # de qué paquete es este mapa y su huella (partida segura al cambiar de versión)
	if typeof(Partida.datos.get("visitados")) != TYPE_DICTIONARY:
		Partida.datos["visitados"] = {}
	if not Cerezal.sin_fin(mapa_id):  # los niveles sin fin no se apuntan uno a uno
		Partida.datos["visitados"][mapa_id] = true

func letra(x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= ancho or y >= alto:
		return ""
	return str(filas[y])[x]

func casilla(x: int, y: int) -> Dictionary:
	var l := letra(x, y)
	if l == "":
		return {"solido": true}
	return Datos.casillas.get(l, {})

func objeto_visible(o: Dictionary) -> bool:
	if o.has("tipo") and not _sigue_ahi(o):
		return false
	if o.has("si_bandera") and not Partida.bandera(o["si_bandera"]):
		return false
	if o.has("si_no_bandera") and Partida.bandera(o["si_no_bandera"]):
		return false
	if o.has("guardian") and not load("res://codigo/guardianes.gd").visible(o):
		return false  # un guardián: solo con la búsqueda abierta, la reputación y lo que pida (codigo/guardianes.gd)
	if str(o.get("aparece", "")) == "encuentro":
		return false  # no está en el mapa: sale como encuentro de la hierba (el Viejo del Risco, codigo/lince.gd)
	match str(o.get("hora", "")):  # «hora: crepusculo» = solo al amanecer o al atardecer (el Viejo del Risco)
		"crepusculo":
			return Datos.es_crepusculo()
		"no_crepusculo":
			return not Datos.es_crepusculo()
		"amanecer":  # solo al amanecer (la Hombrera del castillo de Monfragüe)
			return Datos.es_amanecer()
		"no_amanecer":
			return not Datos.es_amanecer()
	return true

func objeto_en(x: int, y: int) -> Variant:
	for o in mapa.get("objetos", []):
		if o["y"] == y and objeto_visible(o) and (o["x"] == x or (o.has("ocupa") and x > int(o["x"]) and x < int(o["x"]) + int(str(o["ocupa"])))):
			return o  # «ocupa: N»: la cosa tapa N casillas hacia la derecha (un autobús)
	return null

func transitable(x: int, y: int) -> bool:
	if Nube.creador and bool(Partida.datos.get("fantasma", false)) and letra(x, y) != "":
		return true  # creador en modo fantasma: pasa por todo lo que esté dentro del mapa
	if casilla(x, y).get("solido", false):
		return false
	if casilla(x, y).get("vadear", false) and not Partida.bandera("poder_vadear"):
		return false  # las pasaderas: solo con el poder «Vadear» (codigo/guardianes.gd)
	var o = objeto_en(x, y)
	return o == null or str(o.get("oculto", "")) == "si" or str(o.get("pisable", "")) == "si"  # un objeto escondido no estorba; lo que cuelga del techo («pisable: si», la lámpara de la Catedral), tampoco

func activo() -> bool:
	return visible and not bloqueado and not moviendo and principal.pila.is_empty()

func _process(delta: float) -> void:
	if not visible:
		return
	if rotulo_t > 0.0:
		rotulo_t -= delta
		queue_redraw()
	if banda_t > 0.0:
		banda_t -= delta
		queue_redraw()
	if aviso_corto_t > 0.0:
		aviso_corto_t -= delta
		queue_redraw()
	if load("res://codigo/guardianes.gd").activo():
		queue_redraw()  # los poderes de los guardianes: brillos, pasos ocultos y huellas
	_aviso_t += delta
	if _aviso_t > 0.16:
		_aviso_t = 0.0
		_avisar_leyenda()
		queue_redraw()  # el vaivén del aviso de misión
	if _polvo_t >= 0.0:
		_polvo_t += delta
		if _polvo_t > POLVO_DUR:
			_polvo_t = -1.0
		queue_redraw()
	var apretada := dir_apretada()
	var hay_pantalla: bool = principal != null and not principal.pila.is_empty()
	if _habia_pantalla and not hay_pantalla and apretada != "":
		_esperar_soltar = true  # se acaba de cerrar un texto con la flecha apretada: que no eche a andar solo
	_habia_pantalla = hay_pantalla
	if apretada == "":
		_esperar_soltar = false
		_giro_d = ""
	_choque_son = maxf(0.0, _choque_son - delta)
	if _choque_t > 0.0:
		_choque_t -= delta
		_choque_reloj += delta
		queue_redraw()
	if moviendo:
		_avanzar(delta)
		queue_redraw()
	elif activo():
		_andar_si_aprieta(delta)

## La flecha que manda ahora: de las apretadas, la última que se pulsó ("" si ninguna).
func dir_apretada() -> String:
	for d in ["arriba", "abajo", "izquierda", "derecha"]:
		if Input.is_action_pressed(d):
			if not _pila_dir.has(d):
				_pila_dir.append(d)
		else:
			_pila_dir.erase(d)
	return "" if _pila_dir.is_empty() else str(_pila_dir.back())

## Si se aprieta una flecha, empieza a andar hacia ella. Devuelve si se ha movido.
## Parado y mirando a otro lado, primero gira: solo anda si la flecha sigue apretada GIRO_MS (un toque corto gira
## sin dar el paso). «seguido»: viene andando (acaba de llegar a una casilla), así que no hay espera.
func _andar_si_aprieta(delta := 0.0, seguido := false) -> bool:
	var d := dir_apretada()
	if d == "" or _esperar_soltar:
		return false
	if solo_girar:
		if dir != d:
			dir = d
			queue_redraw()
		_giro_d = ""  # si luego empuja más, echa a andar sin esperar
		return false
	if seguido or (d == dir and _giro_d != d):
		_giro_d = ""
		return mover(d)
	if _giro_d != d:
		dir = d
		_giro_d = d
		_giro_t = 0.0
		queue_redraw()
		return false
	_giro_t += delta
	if _giro_t * 1000.0 < GIRO_MS:
		return false
	_giro_d = ""
	return mover(d)

## Un cuadro de camino hacia la casilla de destino (andando o en el aire). Al llegar, si se sigue apretando la flecha,
## el paso siguiente empieza en ese mismo cuadro con lo que sobraba: andar seguido no da tirones entre casillas.
func _avanzar(delta: float) -> void:
	var destino := Vector2(jx, jy) * T
	var sobra := 0.0
	if _saltando:
		_salto_t += delta / (SALTO_DUR / clampf(Partida.factor_paso(), 1.0, 1.6))
		if _salto_t < 1.0:
			pos_visual = _salto_desde.lerp(destino, _salto_t)
			return
		_saltando = false  # ha caído: polvillo en el suelo
		_salto_t = 0.0
		_polvo_t = 0.0
		_polvo_pos = destino
	else:
		var tramo: float = VEL * Partida.factor_paso() * T * delta
		var falta := pos_visual.distance_to(destino)
		if falta - tramo > 0.01:
			pos_visual = pos_visual.move_toward(destino, tramo)
			return
		sobra = tramo - falta
	pos_visual = destino
	moviendo = false
	_al_llegar()
	if activo() and _andar_si_aprieta(0.0, true) and not _saltando and sobra > 0.0:
		pos_visual = pos_visual.move_toward(Vector2(jx, jy) * T, minf(sobra, T - 1.0))

## Hacia dónde se salta la casilla (x,y): "abajo" el bancal (U), "izquierda" o "derecha" los muritos de lado (< y >);
## "" si no es de saltar. Nunca hay salto hacia arriba.
func salto_de(x: int, y: int) -> String:
	var c := casilla(x, y)
	if c.get("bancal", false):
		return "abajo"
	var s := str(c.get("salto", ""))
	return s if s in ["abajo", "izquierda", "derecha"] else ""

## A dónde lleva dar un paso hacia d desde (x,y): la casilla de al lado o, si al lado hay un bancal o un murito que se
## salta hacia d, la del otro lado (dos más allá). Vector2i(-1, -1) si no se puede. Lo usan mover() y las pruebas.
func destino_paso(x: int, y: int, d: String) -> Vector2i:
	var v: Vector2i = VEC[d]
	if salto_de(x + v.x, y + v.y) == d and transitable(x + v.x * 2, y + v.y * 2):
		return Vector2i(x + v.x * 2, y + v.y * 2)  # desde el otro lado, desde arriba y desde abajo es un muro
	if transitable(x + v.x, y + v.y):
		return Vector2i(x + v.x, y + v.y)
	return Vector2i(-1, -1)

## Gira hacia d y, si se puede, empieza a andar una casilla (o a saltar un bancal o un murito). Devuelve si se ha movido.
func mover(d: String) -> bool:
	dir = d
	var v: Vector2i = VEC[d]
	queue_redraw()
	var q := destino_paso(jx, jy, d)
	if q.x < 0:
		_chocar()
		_tropezar(jx + v.x, jy + v.y)
		return false
	if Partida.en_bici() and no_bici(q.x, q.y) != "":
		bajar_bici(no_bici(q.x, q.y))  # se baja sola y sigue a pie
	_estela.append(Vector2i(jx, jy))
	if _estela.size() > 6:
		_estela.pop_front()
	if q != Vector2i(jx, jy) + v:
		# Saltito en arco: no se puede cortar (mientras dura, «moviendo» sigue puesto y ni el menú ni nada entra);
		# lo que haya al caer (salida, entrenador que ve, alimaña) pasa en _al_llegar(), ya en el suelo.
		_saltando = true
		_salto_t = 0.0
		_salto_desde = Vector2(jx, jy) * T
		pos_visual = _salto_desde
		if has_node("/root/Sonido"):
			get_node("/root/Sonido").call("efecto", "salto")
	jx = q.x
	jy = q.y
	_paso_n += 1
	_tropezado = null
	moviendo = true
	return true

## Empujar contra algo que no se pisa: mueve las piernas en el sitio y suena un golpecito (sin repetirlo sin parar).
func _chocar() -> void:
	if _choque_t <= 0.0:
		_choque_reloj = 0.0
	_choque_t = 0.2
	if _choque_son <= 0.0:
		_choque_son = CHOQUE_CADA
		if has_node("/root/Sonido"):
			get_node("/root/Sonido").call("efecto", "choque")

## Para pruebas: da un paso entero de golpe, sin animación, y espera a lo que provoque.
func paso(d: String) -> bool:
	if not mover(d):
		return false
	pos_visual = Vector2(jx, jy) * T
	moviendo = false
	_saltando = false
	await _al_llegar()
	return true

var fundidos_puerta := 0     ## cuántas veces se ha fundido al cruzar una puerta o una boca de cueva (lo miran las pruebas)
const PUERTA_FUNDE := 0.17   ## lo que tarda en irse a negro al cruzar una puerta, y otro tanto en volver (0,34 s en total)

## La letra de una casilla de otro mapa ("" si se sale).
func _letra_de(id: String, x: int, y: int) -> String:
	var f: Array = Datos.mapa(id).get("filas", [])
	return str(f[y]).substr(x, 1) if y >= 0 and y < f.size() and x >= 0 and x < str(f[y]).length() else ""

func _al_llegar() -> void:
	Partida.datos["pasos"] += 1
	_anotar()
	if await load("res://codigo/ascensor.gd").al_pisar(self):
		return  # un ascensor: se elige la planta (15-12)
	for s in mapa.get("salidas", []):
		if s["x"] == jx and s["y"] == jy:
			# De un sitio a otro (no al entrar o salir de una casa, un jaral o una cueva del mismo): fundido y cartel.
			var sitio_nuevo := CartelSitio.de_mapa(str(s["a"]))
			var presenta: bool = sitio_nuevo != "" and sitio_nuevo != str(Partida.datos.get("sitio", "")) and CartelSitio.activos()
			# Puerta de un edificio (15-12): de la calle a un interior o al revés, fundido corto a negro y vuelta, con
			# el sonido de la puerta que se abre (al entrar) o se cierra (al salir). Las cuevas funden igual, sin puerta.
			var entra: bool = bool(Datos.mapa(str(s["a"])).get("interior", false))
			var puerta: bool = not presenta and entra != bool(mapa.get("interior", false))
			if presenta:
				bloqueado = true
				await funde(1.0, 0.22)
			elif puerta:
				bloqueado = true
				var fuera: String = letra(jx, jy) if entra else _letra_de(str(s["a"]), int(s["ax"]), int(s["ay"]))
				if fuera != "o":  # «o» = boca de cueva
					Sonido.efecto("puerta_abre" if entra else "puerta_cierra")
				fundidos_puerta += 1
				await funde(1.0, PUERTA_FUNDE)
			var de_mapa := mapa_id
			cargar_mapa(s["a"], s["ax"], s["ay"], str(s.get("dir", dir)))
			Partida.guardar_solo()
			if presenta:
				await CartelSitio.presentar(self, sitio_nuevo)
				bloqueado = false
			elif puerta:
				await funde(0.0, PUERTA_FUNDE)
				bloqueado = false
			Cerezal.al_entrar(self, de_mapa)  # niveles sin fin: récord y banda
			await load("res://codigo/laberinto.gd").al_cambiar(self, de_mapa, s)  # jaral: «te has perdido», cencerro (16-12)
			await _al_entrar()
			await _misiones_al_pisar()
			await _vigilancia()
			return
	Cerezal.al_pisar(self)
	if await _misiones_al_pisar():
		return
	if await _pisar_escondido() or await _vigilancia() or await _seguir_rastro():
		return
	if await HierbaViva.al_pisar(self) or await Vida.al_pisar(self) or await Juegos.al_pisar(self) or await Revanchas.al_pisar(self): return  # mata que se mueve; alimaña a la vista; vencido que pide la revancha
	if casilla(jx, jy).get("encuentro", false) and not (Nube.creador and bool(Partida.datos.get("amuleto", true))):
		if sin_encuentros > 0:
			sin_encuentros -= 1
			return
		var zona := str(mapa.get("encuentros", {}).get(letra(jx, jy), ""))
		if zona != "" and Partida.rng.randf() < float(Datos.cfg("prob_encuentro", 0.14)):
			sin_encuentros = 3
			bloqueado = true
			if not await load("res://codigo/lince.gd").al_encuentro(self, zona):  # una de cada muchas veces, en su claro, el Viejo del Risco
				await principal.iniciar_encuentro(zona)
			bloqueado = false

## Texto que sale una sola vez al entrar en un mapa (campo "al_entrar" del mapa: {texto, bandera}).
func _al_entrar() -> void:
	var ae: Dictionary = mapa.get("al_entrar", {})
	var b := str(ae.get("bandera", ""))
	if not ae.has("texto") or b == "" or Partida.bandera(b):
		return
	Partida.poner_bandera(b)
	bloqueado = true
	await principal.decir(ae["texto"], CambiarFrase.origen_al_entrar(mapa_id))
	bloqueado = false

## Misiones que empiezan solas o que se cumplen al llegar a un sitio. Devuelve si ha pasado algo.
func _misiones_al_pisar() -> bool:
	await load("res://codigo/campo.gd").al_pisar(self)  # en la cueva de los murciélagos no se corre
	await load("res://codigo/guardianes.gd").al_pisar(self)  # a la Reina y a la Abuela Zanca no se llega corriendo
	if not Misiones.algo_al_pisar(mapa_id, jx, jy):
		return false
	bloqueado = true
	await Misiones.al_pisar(principal, mapa_id, jx, jy)
	bloqueado = false
	queue_redraw()
	return true

func entrada(a: String) -> void:
	if not activo():
		return
	if a == "aceptar":
		interactuar()
	elif a == "menu" or a == "cancelar":
		principal.abrir_menu()

## CÓMO SE VA: despacio, al trote (zapatillas) o en bici (15-12, D-POKEHISPANIA-DENSIDAD-Y-BICI). Un solo botón
## (el del calzado, tecla C) pasa de uno a otro entre los que se tienen.
func modos_de_ir() -> Array:
	var l: Array = ["despacio", "trote"] if Partida.tiene_calzado() else ["despacio"]
	if Partida.cuantos("bici") > 0:
		l.append("bici")
	return l

func modo_de_ir() -> String:
	if Partida.en_bici():
		return "bici"
	return "trote" if Partida.tiene_calzado() and bool(Partida.datos.get("corriendo", false)) else "despacio"

## Por qué no se puede ir en bici en esa casilla de ese mapa ("" si se puede): ni dentro de las casas, ni en
## cuevas, ni por la hierba alta (el agua no se pisa de ninguna forma).
func no_bici(x: int, y: int) -> String:
	var c: Dictionary = casilla(x, y)
	if str(c.get("nombre", "")).contains("cueva") or mapa_id.contains("cueva"):
		return "Por la cueva la bici no rueda."
	if bool(mapa.get("interior", false)):
		return "Aquí dentro no se va en bici."
	if bool(c.get("encuentro", false)):
		return "Por la hierba alta la bici no rueda."
	return ""

func poner_modo(m: String) -> void:
	if m == "bici":
		var no := no_bici(jx, jy)
		if no != "" or Partida.cuantos("bici") <= 0:
			aviso_corto = no if no != "" else "No llevas bici."
			aviso_corto_t = 1.8
			Partida.datos["en_bici"] = false
			queue_redraw()
			return
		Partida.datos["en_bici"] = true
		if has_node("/root/Sonido"):
			get_node("/root/Sonido").call("efecto", "timbre")
	else:
		Partida.datos["en_bici"] = false
		if Partida.tiene_calzado():
			Partida.datos["corriendo"] = m == "trote"
	_avisa_calzado()

## Se baja de la bici sola (hierba alta, cueva, una casa) y lo dice.
func bajar_bici(por_que: String) -> void:
	if not Partida.en_bici():
		return
	Partida.datos["en_bici"] = false
	aviso_corto = "Te bajas de la bici. " + por_que
	aviso_corto_t = 2.0
	queue_redraw()

## El botón del calzado: pasa al siguiente modo de ir (si la bici no puede aquí, lo dice y sigue a pie).
func alternar_calzado() -> void:
	var modos := modos_de_ir()
	if not activo() or modos.size() < 2:
		return
	var sig: String = modos[(modos.find(modo_de_ir()) + 1) % modos.size()]
	if sig == "bici" and no_bici(jx, jy) != "":
		aviso_corto = no_bici(jx, jy)
		aviso_corto_t = 1.8
		if modo_de_ir() != "despacio":
			Partida.datos["corriendo"] = false  # la vuelta sigue: del trote se pasa a despacio
		queue_redraw()
		return
	poner_modo(sig)

## Aviso corto de cómo se va ahora (se ve un momento abajo del mapa).
func _avisa_calzado() -> void:
	match modo_de_ir():
		"bici":
			aviso_corto = "En bici"
		"trote":
			aviso_corto = "Zapatillas puestas: al trote"
		_:
			aviso_corto = "Zapatillas quitadas: despacio" if Partida.tiene_calzado() else "A pie"
	aviso_corto_t = 1.6
	queue_redraw()

## Desplegable del calzado: cómo se va.
func elegir_calzado() -> void:
	var modos := modos_de_ir()
	if not activo() or modos.size() < 2:
		return
	bloqueado = true
	var rotulos := {"despacio": "Zapatillas quitadas (despacio)" if Partida.tiene_calzado() else "A pie", "trote": "Zapatillas puestas (al trote)", "bici": "En bici"}
	var ops: Array = []
	for m in modos:
		ops.append(rotulos[m])
	var k: int = await principal.elegir("¿Cómo vas?", ops, true, maxi(0, modos.find(modo_de_ir())))
	if k >= 0:
		poner_modo(modos[k])
	bloqueado = false

## Usa el objeto especial del atajo rápido.
func usar_atajo() -> void:
	if not activo():
		return
	var id := str(Partida.datos.get("atajo", ""))
	if id == "" or Partida.cuantos(id) <= 0 or not Datos.objetos.has(id):
		return
	var P = principal
	var o: Dictionary = Datos.objetos[id]
	bloqueado = true
	match str(o.get("uso", "")):
		"pescar":
			var v: Vector2i = VEC[dir]
			if not casilla(jx + v.x, jy + v.y).get("agua", false):
				await P.decir("Para pescar hay que ponerse mirando al agua.")
			elif str(mapa.get("pesca", "")) == "" or Partida.primera_en_pie() < 0:
				await P.decir("Echas la caña... Aquí no pica nada.")
			else:
				await P.decir("Echas la caña y esperas...")
				if Partida.rng.randf() < float(o.get("prob", 0.6)):
					await P.decir("¡Algo tira del sedal!")
					await P.iniciar_encuentro(str(mapa["pesca"]))
				else:
					await P.decir("No pica nada.")
		"otear":
			var nombres: Array = []
			var zonas: Array = mapa.get("encuentros", {}).values()
			if str(mapa.get("pesca", "")) != "":
				zonas.append(mapa["pesca"])
			for z in zonas:
				for e in Datos.encuentros.get(z, []):
					var esp := str(e.get("id", ""))
					if not Datos.alimanas.has(esp):
						continue
					var n := str(Datos.alimanas[esp]["nombre"]) if Partida.datos["cuaderno"].has(esp) else "???"
					if not nombres.has(n):
						nombres.append(n)
			var ocultas := 0
			for z in zonas:
				for e in Datos.encuentros.get(z, []):
					if Datos.alimanas.has(str(e.get("id", ""))) and not Partida.datos["cuaderno"].has(str(e.get("id", ""))):
						ocultas += 1
			nombres.erase("???")
			if ocultas > 0:
				nombres.append("%d que aún no conoces" % ocultas)
			if nombres.is_empty():
				await P.decir("Miras con los prismáticos. Por aquí no se ve ninguna alimaña.")
			else:
				await P.decir("Miras con los prismáticos. Por esta zona viven: %s." % ", ".join(nombres))
		_:
			await P.decir("%s: aquí no sirve de nada." % str(o.get("nombre", id)))
	bloqueado = false
	queue_redraw()

## Elige qué objeto especial va en el atajo rápido.
func elegir_atajo() -> void:
	if not activo():
		return
	var ids: Array = Partida.especiales()
	if ids.is_empty():
		return
	bloqueado = true
	var nombres: Array = []
	for id in ids:
		nombres.append(str(Datos.objetos[id]["nombre"]))
	var k: int = await principal.elegir("¿Qué objeto llevas a mano?", nombres, true, max(0, ids.find(Partida.datos.get("atajo", ""))))
	if k >= 0:
		Partida.datos["atajo"] = ids[k]
	bloqueado = false

func interactuar() -> void:
	var v: Vector2i = VEC[dir]
	var o = objeto_en(jx + v.x, jy + v.y)
	if o == null and Companera.casilla(self) == Vector2i(jx + v.x, jy + v.y):
		# Mirando a la alimaña que te sigue: hace su gesto, suena y se cuenta lo que hace.
		bloqueado = true
		await Companera.reaccionar(self)
		bloqueado = false
		queue_redraw()
		return
	if o == null:
		# No hay nadie ni nada puesto: se mira la casilla (un árbol, una fuente, la muralla, un monumento).
		var visto: Array = texto_mirar(jx + v.x, jy + v.y)
		if visto.is_empty():
			return
		bloqueado = true
		print("MIRAR %s %d,%d «%s»" % [mapa_id, jx + v.x, jy + v.y, str(visto[0]).left(40)])
		await principal.decir(visto)
		await load("res://codigo/herbario.gd").al_mirar(self, jx + v.x, jy + v.y)  # el herbario: mirar una planta la apunta
		bloqueado = false
		queue_redraw()
		return
	bloqueado = true
	var antes := CambiarFrase.hablar_con(self, o)
	await _guion(o)
	await load("res://codigo/lata.gd").pedir(self, o)  # después de lo suyo, hay vecinos que piden una perrunilla de la lata
	await load("res://codigo/palabras.gd").al_hablar(self, o)  # y quien enseña una palabra de aquí: se apunta en el cuaderno
	await load("res://codigo/cambios.gd").al_hablar(self, o)  # y quien cambia alimañas: «si me traes tal, te la cambio»
	await load("res://codigo/barca.gd").al_hablar(self, o)  # y la barca del tío Lucio: un atajo por el río
	await load("res://codigo/reputacion.gd").pista(self, o)  # con buena reputación, guardas y agentes dan una pista más
	await load("res://codigo/reputacion.gd").presentar(principal)  # la primera vez que cambia, la presenta la Profesora Encina
	CambiarFrase.callar(antes)
	bloqueado = false
	queue_redraw()

## Lo que se dice al mirar la casilla (x,y) con «Hablar · Ver» (D-POKEHISPANIA-MIRAR-COSAS). Primero las zonas MIRAR del
## mapa (un monumento concreto: el teatro, el puente), y si no hay, el «mirar» de su letra en datos/casillas.json (una
## encina, una fuente): si la letra tiene varias frases, a cada casilla le toca siempre la misma. Dentro de una casa manda
## «mirar_dentro» si la letra lo tiene. Las casillas vacías (hierba, camino) no tienen texto: devuelve [].
func texto_mirar(x: int, y: int) -> Array:
	var l := letra(x, y)
	if l == "":
		return []
	for z in mapa.get("mirar", []):
		if x >= int(z["x1"]) and x <= int(z["x2"]) and y >= int(z["y1"]) and y <= int(z["y2"]) and (str(z.get("solo", "")) == "" or str(z["solo"]).contains(l)):
			return (z["texto"] as Array).duplicate()
	var c: Dictionary = casilla(x, y)
	var v = c.get("mirar_dentro") if bool(mapa.get("interior", false)) and c.has("mirar_dentro") else c.get("mirar")
	if v == null:
		return []
	var frase := ""
	if v is Array:
		if (v as Array).is_empty():
			return []
		frase = str(v[_azar(x, y, 11) % (v as Array).size()])
	else:
		frase = str(v)
	var r: Array = []
	for t in frase.split("|"):
		if t.strip_edges() != "":
			r.append(t.strip_edges())
	return r

# ---------------------------------------------------------------- guiones

## Las misiones sueltas de naturalista (codigo/campo.gd): quien solo está para darlas habla de ellas lo primero; quien ya
## tenía su oficio (el arca, la cámara, un combate) hace primero lo suyo y después, en la misma charla, la ofrece.
func _guion(o: Dictionary) -> void:
	var C = load("res://codigo/campo.gd")
	if C.propio(o):
		if await C.al_hablar(self, o):
			return
		await _guion_de_siempre(o)
		return
	var tenia: bool = C.marca(str(o.get("id", "")))
	await _guion_de_siempre(o)
	if tenia and principal.pila.is_empty():
		await C.al_hablar(self, o)
	if o.has("avisa_guardian") and principal.pila.is_empty():
		await load("res://codigo/guardianes.gd").avisa(self, o)  # Cipriano y la Reina

func _guion_de_siempre(o: Dictionary) -> void:
	var P = principal
	await load("res://codigo/estudio.gd").al_hablar(self, o)  # la guía: quien sabe de la que llevas la mira antes de decir lo suyo
	if await Misiones.al_hablar(P, o):
		return
	if await _guion_de_ruta(o):
		return
	if await Revanchas.al_hablar(self, o): return  # un vencido con la revancha lista
	match str(o.get("guion", "")):
		"curar":
			await P.decir(o.get("texto", ["Descansáis un rato."]))
			Partida.curar_equipo()
			if not Partida.datos["equipo"].is_empty():
				await P.decir(o.get("texto_despues", ["Tus alimañas han recuperado las fuerzas."]))
		"profesora":
			await _guion_profesora()
		"inicial":
			await _guion_inicial(o)
		"ayudante":
			await _guion_ayudante()
		"tienda":
			await _guion_tienda(str(o.get("puesto", "")))
		"instancia":
			await _guion_instancia()
		"regalo":
			await _guion_regalo(o)
		"arca":
			await P.decir(o.get("texto", ["..."]))
			await _arca()
		"combate":
			await _guion_combate(o)
		"canada":
			await Juegos.guion_canada(self, o)
		"montanera":
			await Juegos.guion_montanera(self, o)
		"campo":  # una cosa de una misión suelta de naturalista (codigo/campo.gd)
			await load("res://codigo/campo.gd").guion(self, o)
		"guardianes_grabado":
			await load("res://codigo/guardianes.gd").guion_grabado(self, o)
		"campo_parcela":
			await load("res://codigo/campo.gd").guion_parcela(self, o)
		"tarea_campo":  # las tres tareas que recuperan la reputación, una al día (codigo/reputacion.gd)
			await load("res://codigo/reputacion.gd").guion_tarea(self, o)
		"planta":  # una planta del herbario puesta como cosa: la orquídea protegida, la dedalera (codigo/herbario.gd)
			await load("res://codigo/herbario.gd").guion_planta(self, o)
		"jardin_encina":
			await load("res://codigo/herbario.gd").guion_jardin(self, o)
		"maceta_poleo":
			await load("res://codigo/herbario.gd").guion_maceta(self, o)
		"estudio_dra":  # la Dra. Blanco del laboratorio: tareas de estudio y premios de la guía (codigo/estudio.gd)
			await load("res://codigo/estudio.gd").guion_dra(self, o)
		"lince_dra", "lince_senal":  # la segunda cámara trampa y las señales de los tres pasos (codigo/lince.gd)
			await load("res://codigo/lince.gd").guion(self, o)
		"cereceno", "colmena_cura":  # los claros de los niveles del cerezal (codigo/cerezal.gd)
			await Cerezal.guion(self, o)
		"feria":  # el tío Saturio: la Barraca con el juego de esta ciudad (codigo/feria.gd)
			await load("res://codigo/feria.gd").visitar(principal, mapa_id)
		"minijuego":  # un minijuego a pantalla completa (codigo/minijuegos.gd): la línea «juego: tajo» dice cuál
			await load("res://codigo/minijuegos.gd").guion(self, o)
		_:
			# Quien lleva «texto_despues» (y un id) dice «texto» la primera vez y lo otro desde entonces (el tío Ceferino).
			var idh := str(o.get("id", ""))
			if o.has("sonido"):  # una cosa que suena al tocarla (la campana de Espantaperros)
				Sonido.efecto(str(o["sonido"]))
			if o.has("texto_despues") and idh != "" and Partida.bandera("hablado_" + idh):
				await P.decir(o["texto_despues"])
			else:
				await P.decir(o.get("texto", ["..."]))
				if o.has("texto_despues") and idh != "":
					Partida.poner_bandera("hablado_" + idh)

func _guion_profesora() -> void:
	var P = principal
	if not Partida.bandera("inicial_elegido"):
		await P.decir([
			"Profesora Encina: ¡Por fin! Te estaba esperando.",
			"Llevo media vida estudiando las alimañas de Extremadura y me hacen falta ojos en el campo.",
			"En las cestas de la mesa hay tres crías que hemos sacado adelante aquí: un zorro, una nutria y un lagarto ocelado.",
			"Elige una. Será tu compañera de viaje.",
		])
		return
	var vistas := 0
	var capturadas := 0
	for id in Partida.datos["cuaderno"]:
		vistas += 1
		if Partida.datos["cuaderno"][id] == "capturada":
			capturadas += 1
	await P.decir([
		"Profesora Encina: ¿Qué tal va ese Cuaderno de campo?",
		"Llevas %d alimañas vistas y %d capturadas, de las %d que tengo fichadas." % [vistas, capturadas, Datos.orden_alimanas.size()],
		"Lo que captures lo medimos, lo anotamos y lo cuidamos. Aquí no se abate nada.",
	])

func _guion_inicial(o: Dictionary) -> void:
	var P = principal
	var especie := str(o.get("especie", ""))
	if not Datos.alimanas.has(especie):
		await P.decir("La cesta está vacía.")
		return
	var f: Dictionary = Datos.alimanas[especie]
	if Partida.bandera("inicial_elegido"):
		await P.decir("%s duerme hecha un ovillo. Ya tienes compañera de viaje." % f["nombre"])
		return
	if not Partida.bandera("hablo_profesora_cestas"):
		Partida.poner_bandera("hablo_profesora_cestas")
	await P.decir("En la cesta hay una cría: %s. %s, alimaña de tipo %s." % [f["nombre"], f["nombre_comun"], Datos.nombre_tipo(f["tipo"]).to_lower()])
	var op: int = await P.elegir("¿Te llevas a %s?" % f["nombre"], ["Sí", "No"], true)
	if op != 0:
		return
	Partida.aniadir(Alimana.crear(especie, int(Datos.cfg("nivel_inicial", 5))))
	Partida.poner_bandera("inicial_elegido")
	Partida.datos["banderas"]["inicial"] = especie
	var redes := int(Datos.cfg("redes_iniciales", 0))
	var ung := int(Datos.cfg("unguentos_iniciales", 3))
	var perras := int(Datos.cfg("perras_iniciales", 0))
	Partida.sumar("red", redes)
	Partida.sumar("unguento", ung)
	Partida.sumar("perras", perras)
	var especiales: Array = Partida.dar_especiales()
	var regalo: Array = []
	if redes > 0:
		regalo.append("%d redes de captura" % redes)
	if ung > 0:
		regalo.append("%d ungüentos" % ung)
	if perras > 0:
		regalo.append("%d perras para tus gastos" % perras)
	var texto: Array = ["¡%s se viene contigo!" % f["nombre"]]
	if not regalo.is_empty():
		texto.append("Profesora Encina: Buena elección. Toma: %s." % ", ".join(regalo))
	if not especiales.is_empty():
		texto.append("Y llévate esto también: %s." % ", ".join(especiales).to_lower())
	await P.decir(texto)
	# Si la Profesora tiene una misión que dar, la da ahora mismo.
	await Misiones.al_hablar(P, {"id": "profesora"})

func _guion_ayudante() -> void:
	var P = principal
	if not Partida.bandera("inicial_elegido"):
		await P.decir("Ayudante: La profesora te espera junto a la mesa de las cestas.")
		return
	var precio := int(Datos.articulo("red").get("precio", 10))
	if Partida.tiene_cuaderno() and Partida.cuantos("red") + Partida.cuantos("red_fina") == 0 and Partida.cuantos("perras") < precio:
		Partida.sumar("red", 2)
		await P.decir("Ayudante: ¿Sin redes y sin perras? Toma estas dos, que estaban para tirar. Y véncele a algún guarda del coto, que pagan bien.")
	else:
		await P.decir("Ayudante: El arca de la doctora Blanco también se abre desde aquí. Las alimañas que no te quepan en el equipo, aquí están bien cuidadas.")
	await _arca()

## El arca: las alimañas que no caben en el equipo. Se abre en el laboratorio y en el puesto de la Dra. Blanco.
func _arca() -> void:
	# Desde el 15-12 es una pantalla completa táctil (codigo/arca.gd): prado, ficha de cada alimaña y, en la
	# partida de creador, todas ordenadas. Se abre siempre, también vacía.
	await load("res://codigo/arca.gd").usar(principal)
	queue_redraw()

## Tienda: artículos, precios y lo que dice quien vende están en datos/tienda.json.
## Alguien que regala un objeto una sola vez (las zapatillas, en Badajoz). En el mapa: «guion: regalo», «objeto»,
## «bandera» (para que no se repita), «texto» (antes de darlo), «texto_como» (cómo se usa) y «texto_despues».
## Con «vista» y «mira», llama al jugador al pasar, como un entrenador, pero sin combate.
func _guion_regalo(o: Dictionary) -> void:
	var P = principal
	var id := str(o.get("objeto", ""))
	var b := str(o.get("bandera", ""))
	if id == "" or not Datos.objetos.has(id) or (b != "" and Partida.bandera(b)) or Partida.cuantos(id) > 0:
		await P.decir(o.get("texto_despues", ["..."]))
		return
	await P.decir(o.get("texto", ["Toma, para ti."]))
	if Partida.cuantos(id) > 0:
		return  # ya se lo han dado mientras hablaba (no se dan dos)
	Partida.datos["objetos"][id] = 1
	Partida.poner_bandera(b)
	print("REGALO ", id)
	var despues: Array = ["Recibes: %s." % str(Datos.objetos[id].get("nombre", id))]
	despues.append_array(o.get("texto_como", []))
	await P.decir(despues)
	if str(Datos.objetos[id].get("clase", "")) == "calzado":
		Partida.datos["corriendo"] = true  # se las pone en el momento
		_avisa_calzado()
	elif str(Datos.objetos[id].get("clase", "")) == "montura":
		poner_modo("bici")  # se monta en el momento (si ahí se puede)
	Partida.guardar_solo()
	queue_redraw()

## ¿Tiene todavía algo que regalar? (para que llame al jugador al pasar)
func _regalo_pendiente(o: Dictionary) -> bool:
	var id := str(o.get("objeto", ""))
	return str(o.get("guion", "")) == "regalo" and Datos.objetos.has(id) and Partida.cuantos(id) <= 0 and not Partida.bandera(str(o.get("bandera", "")))

## La ventanilla del Ayuntamiento: el funcionario ofrece rellenar una instancia (codigo/instancia.gd).
func _guion_instancia() -> void:
	var P = principal
	await P.decir(Instancia.FRASES["saludo"])
	var k: int = await P.elegir("", ["Rellenar instancia", "Otro día"], true)
	if k != 0:
		await P.decir(Instancia.FRASES["otro_dia"])
		return
	var r: String = await Instancia.abrir(P, mapa_id)
	await P.decir(Instancia.FRASES["ok" if r == "ok" else "otro_dia"])

func _guion_tienda(puesto: String = "") -> void:
	var P = principal
	var t: Dictionary = Datos.tienda
	var txt: Dictionary = t.get("textos", {})
	if puesto != "" and t.has("textos_" + puesto):
		txt = t["textos_" + puesto]  # otro puesto, otra tendera (Alburquerque)
	var moneda := str(t.get("moneda", "perras"))
	var arts: Array = t.get("articulos", [])
	if puesto != "" and t.has("surtido_" + puesto):
		# Un puesto con surtido propio vende solo eso (cada planta de La Alimaña Inglesa, lo suyo).
		var suyos: Array = []
		for a in arts:
			if (t["surtido_" + puesto] as Array).has(a["id"]):
				suyos.append(a)
		arts = suyos
	else:
		# Lo que es «solo_surtido» (la cuerda de huida) no se vende en las tiendas de siempre.
		arts = arts.filter(func(a): return not bool(a.get("solo_surtido", false)))
	await P.decir(str(txt.get("entrar", "¿Qué va a ser?")))
	var Rep = load("res://codigo/reputacion.gd")
	if Rep.valor() >= Rep.AMIGO:
		await P.decir("Te miran la hojita del Cuaderno. «A los amigos del campo, un diez por ciento menos».")
	var sel := 0
	var comprados := {}
	while true:
		var ops: Array = []
		for a in arts:
			ops.append("%s · %d" % [a["nombre"], Rep.precio(int(a["precio"]))])
		ops.append("Nada más")
		var k: int = await P.elegir("¿Qué te llevas? Tienes %d %s." % [Partida.cuantos("perras"), moneda], ops, true, sel)
		if k < 0 or k >= arts.size():
			break
		sel = k
		var a: Dictionary = arts[k]
		var id := str(a["id"])
		if str(a.get("necesita_bandera", "")) != "" and not Partida.bandera(str(a["necesita_bandera"])):
			await P.decir(str(txt.get("sin_bandera", "Eso todavía no te lo puedo vender.")))
			continue
		if Partida.cuantos("perras") < Rep.precio(int(a["precio"])):
			await P.decir(str(txt.get("sin_dinero", "No te llega.")))
			continue
		Partida.sumar("perras", -Rep.precio(int(a["precio"])))
		Partida.sumar(id, 1)
		print("TIENDA compra ", id, " quedan ", Partida.cuantos("perras"))
		var frase := str(txt.get("otra", "Otra."))
		if not comprados.has(id):
			frase = str(txt.get("compra_" + id, txt.get("compra", "Aquí tienes.")))
		comprados[id] = true
		await P.decir([frase, "Compras: %s. Llevas %d. %s" % [a["nombre"], Partida.cuantos(id), str(a.get("descripcion", ""))]])
	await P.decir(str(txt.get("salir", "Hasta luego.")))
	Partida.guardar_solo()

## Combate fijo contra alguien del mapa (un guarda, un animal que cierra el paso). No se puede capturar ni huir.
## Al vencer queda la bandera «vencido_<id>» y, si el objeto lo dice, se cobran perras.
## La alimaña de un combate fijo. «ataques: embestida | cornada» en el mapa le pone esos ataques en vez de los de su ficha.
func rival_de(o: Dictionary) -> Dictionary:
	var rival := Alimana.crear(str(o.get("especie", "")), int(o.get("nivel", 5)))
	if str(o.get("mote", "")) != "":
		rival["mote"] = str(o["mote"])
	var propios: Array = []
	for a in str(o.get("ataques", "")).split("|"):
		if Datos.ataques.has(a.strip_edges()):
			propios.append(a.strip_edges())
	if not propios.is_empty():
		rival["ataques"] = propios
	if str(o.get("entrada", "")) != "":
		rival["entrada"] = str(o["entrada"])  # cómo entra en combate: «coto» (por defecto) o «jefe»
	return rival

## «a | b» o ["a", "b"] -> ["a", "b"]
func _trozos(v) -> Array:
	if v is Array:
		return v
	var r: Array = []
	for t in str(v).split("|"):
		if t.strip_edges() != "":
			r.append(t.strip_edges())
	return r

## Las alimañas que salen detrás de la primera en un combate fijo: «equipo: especie:nivel:Mote | especie:nivel:Mote».
func _reserva_de(o: Dictionary) -> Array:
	var r: Array = []
	for t in _trozos(o.get("equipo", "")):
		var p: PackedStringArray = str(t).split(":")
		if p.size() >= 2 and Datos.alimanas.has(p[0].strip_edges()):
			var ind := Alimana.crear(p[0].strip_edges(), int(p[1]))
			if p.size() >= 3 and p[2].strip_edges() != "":
				ind["mote"] = p[2].strip_edges()
			# «ataques:» vale para todas las del combate, no solo para la primera.
			var propios: Array = []
			for at in str(o.get("ataques", "")).split("|"):
				if Datos.ataques.has(at.strip_edges()):
					propios.append(at.strip_edges())
			if not propios.is_empty():
				ind["ataques"] = propios
			r.append(ind)
	return r

func _guion_combate(o: Dictionary) -> void:
	var P = principal
	var b := "vencido_" + str(o.get("id", ""))
	if Partida.bandera(b):
		await P.decir(o.get("texto_despues", ["..."]))
		return
	if o.has("texto"):
		await P.decir(o["texto"])  # sin «texto», lo de antes del combate lo dice su misión (MISIONES/)
	if Partida.primera_en_pie() < 0:
		await P.decir("Tus alimañas no están para combatir.")
		return
	var rival := rival_de(o)
	var captura: bool = str(o.get("captura", "")) == "si"
	var res: String = await P.combatir(rival, false, str(o.get("aviso_red", "")), str(o.get("al_perder", al_perder_del_mapa())), {"red_inutil": str(o.get("red_inutil", "")) == "si", "huye_turnos": int(o.get("huye_turnos", 0)), "texto_se_va": " ".join(_trozos(o.get("texto_se_va", ""))), "reserva": _reserva_de(o), "frases": _trozos(o.get("texto_entre", "")), "entre_turnos": _trozos(o.get("texto_turnos", "")), "captura": captura, "retador": {"nombre": str(o.get("nombre", "")), "sprite": str(o.get("sprite", ""))}})
	if captura:
		# Combate para capturar, marcar y soltar: debilitarla no vale.
		if res == "victoria":
			await P.decir(_trozos(o.get("texto_debilitado", "Se sacude y se aparta. Para esto hace falta la red.")))
		if res != "captura":
			return
		if str(o.get("marca", "")) != "":
			Partida.poner_marca(str(o.get("especie", "")), str(o["marca"]))
	elif res != "victoria":
		if res == "derrota" and o.has("texto_pierde"):
			await P.decir(o["texto_pierde"])  # el Viejo del Risco: «vuelve otra tarde»
		return
	var con_escena: bool = AbrePaso.pide(o)
	var tapaban: Array = AbrePaso.pasos(self, o) if con_escena else []
	Partida.poner_bandera(b)
	print("COMBATE vencido ", o.get("id", ""))
	var texto: Array = (o.get("texto_gana", []) as Array).duplicate()
	var premio := int(o.get("perras", 0))
	if premio > 0:
		Partida.sumar("perras", premio)
		texto.append("Recibes %d perras." % premio)
	# «cuaderno: visto»: se dice que queda apuntada como vista (el combate ya la apuntó al empezar).
	var esp := str(o.get("especie", ""))
	if str(o.get("cuaderno", "")) == "visto" and Partida.tiene_cuaderno() and str(Partida.datos["cuaderno"].get(esp, "")) == "vista":
		texto.append("%s queda apuntada en el Cuaderno de campo como vista." % str(Datos.alimanas[esp]["nombre"]))
	# «recuerdo: id»: un objeto de datos/objetos.json (clase recuerdo) que se lleva quien gana, una sola vez.
	var rec := str(o.get("recuerdo", ""))
	if rec != "" and Datos.objetos.has(rec) and Partida.cuantos(rec) <= 0:
		Partida.datos["objetos"][rec] = 1
		if not con_escena:  # con escena, lo dice su último cartelito
			texto.append("Te llevas un recuerdo: %s." % str(Datos.objetos[rec].get("nombre", rec)).to_lower())
	# «premio: objeto:n» en un combate (15-12): además de las perras, quien pierde da un objeto, una sola vez.
	var pr := str(o.get("premio", "")).split(":")
	if pr.size() == 2 and pr[1].strip_edges().is_valid_int():
		Partida.sumar(pr[0].strip_edges(), int(pr[1]))
		texto.append("Recibes %s." % Misiones._texto_recompensa({"recompensa": [{"objeto": pr[0].strip_edges(), "cuantos": int(pr[1])}]}))
	if o.has("texto_cierre"):
		texto.append_array(o["texto_cierre"])
	texto.append_array(load("res://codigo/guardianes.gd").al_vencer(o))  # un guardián: lo que se dice y su poder
	if con_escena:
		Partida.guardar_solo()  # antes de la escena: si se cierra a mitad, al volver el paso ya está abierto
		fantasmas = tapaban.map(func(q): return {"o": q, "alfa": 1.0, "mueve": Vector2.ZERO})
	if not texto.is_empty():
		await P.decir(texto)
	if con_escena:
		await AbrePaso.correr(self, o, tapaban)
		if str(o.get("id", "")) == "vieja_cerezo":
			await Cerezal.tras_farolona(self)
	await Misiones.al_lograr(P)  # la misión de este combate, si se cumple sola (lo que se dice al ganar está en su ficha)
	# Si quien pierde tiene una misión que dar en cuanto se le gana (Herminia y su carta), la da ya, sin tener que volver a hablarle.
	await Misiones._ofrecer(P, str(o.get("id", "")))
	await _apartar(o)
	Partida.guardar_solo()

# ---------------------------------------------------------------- mecánicas de ruta (MAPAS/LEEME.md, «Mapas con barreras»)

## Dónde se despierta quien pierde en este mapa («al_perder:» en la cabecera): solo vale si ya se ha estado en ese sitio
## (si no, perder a propósito serviría para saltarse el camino); "" = en casa.
func al_perder_del_mapa() -> String:
	if Cerezal.sin_fin(mapa_id):
		return Cerezal.al_perder()  # el último claro pisado
	var sitio := str(mapa.get("al_perder", ""))
	var v = Partida.datos.get("visitados", {})
	if sitio == "" or typeof(v) != TYPE_DICTIONARY or not v.has(sitio.split(" ")[0]):
		return ""
	return sitio

## Cosas que se quitan solas: lo recogido, el objeto del suelo ya cogido, el paso oculto ya abierto y la prueba
## cumplida que no tiene dónde apartarse (una cancela).
func _sigue_ahi(o: Dictionary) -> bool:
	match str(o["tipo"]):
		"recoger", "objeto":
			return not Partida.bandera(str(o.get("bandera", "")))
		"paso_oculto":
			return not _cumple(o)
		"prueba":
			return o.has("se_aparta") or not Partida.bandera(str(o.get("bandera", "")))
	return true

## Cuántas cosas de misión de esa clase se llevan recogidas (ovejas, panas, huellas).
func cuenta(clase: String) -> int:
	return int(Partida.datos["banderas"].get("cuenta_" + clase, 0))

## «pide: oveja x3» (cosas de misión recogidas) o «pide: bandera». Devuelve [clase, cuántas] o ["", 0] si pide una bandera.
func _pide(o: Dictionary) -> Array:
	var p := str(o.get("pide", "")).strip_edges().split(" x")
	if p.size() == 2 and p[1].is_valid_int():
		return [p[0].strip_edges(), int(p[1])]
	return ["", 0]

func _cumple(o: Dictionary) -> bool:
	var p := _pide(o)
	if p[0] != "":
		return cuenta(p[0]) >= int(p[1])
	return str(o.get("pide", "")) == "" or Partida.bandera(str(o["pide"]))

## ¿Se ha apartado ya? El entrenador, al perder; la prueba, al cumplirla.
func _apartado(o: Dictionary) -> bool:
	if str(o.get("tipo", "")) == "prueba":
		return Partida.bandera(str(o.get("bandera", "")))
	return Partida.bandera("vencido_" + str(o.get("id", "")))

func _casilla_de(texto: String) -> Vector2i:
	var p := texto.split(",")
	return Vector2i(int(p[0]), int(p[1])) if p.size() == 2 else Vector2i(-1, -1)

## Al cargar el mapa, cada cosa en su sitio: en su puesto o, si ya se apartó, en su casilla de «se_aparta».
func _recolocar_cosas() -> void:
	_tropezado = null
	_alerta = null
	_anda_cosa = null
	Escena.limpiar(self)
	fantasmas = []
	mira_a = null
	Cerezal.al_cargar(self)
	for o in mapa.get("objetos", []):
		if o.has("_x0"):
			o["x"] = o["_x0"]
			o["y"] = o["_y0"]
		if o.has("se_aparta") and _apartado(o):
			var c := _casilla_de(str(o["se_aparta"]))
			if c.x >= 0:
				_mover_cosa(o, c)

func _mover_cosa(o: Dictionary, c: Vector2i) -> void:
	if not o.has("_x0"):
		o["_x0"] = o["x"]
		o["_y0"] = o["y"]
	o["x"] = c.x
	o["y"] = c.y

## Una cosa anda, casilla a casilla, hasta c (si no hay camino, aparece allí).
func _andar_cosa(o: Dictionary, c: Vector2i) -> void:
	var ini := Vector2i(int(o["x"]), int(o["y"]))
	var previo := {ini: ini}
	var cola: Array = [ini]
	while not cola.is_empty() and not previo.has(c):
		var p: Vector2i = cola.pop_front()
		for d in VEC:
			var q: Vector2i = p + VEC[d]
			if not previo.has(q) and (q == c or transitable(q.x, q.y)) and not casilla(q.x, q.y).get("solido", false):
				previo[q] = p
				cola.append(q)
	var camino: Array = []
	if previo.has(c):
		var k := c
		while k != ini:
			camino.push_front(k)
			k = previo[k]
	var dur: float = 0.16 * principal.ritmo()
	for q in camino:
		var desde := Vector2(int(o["x"]), int(o["y"])) * T
		_mover_cosa(o, q)
		_anda_cosa = o
		_anda_n += 1  # con cada casilla cambia de pata
		var t := 0.0
		while t < dur:
			_anda_f = t / dur
			_anda_pos = desde.lerp(Vector2(q) * T, t / dur)
			queue_redraw()
			await get_tree().process_frame
			t += get_process_delta_time()
	_anda_cosa = null
	_mover_cosa(o, c)
	queue_redraw()

## Tras perder el combate o cumplirse la prueba, quien tapaba el paso se va a su casilla de «se_aparta».
func _apartar(o: Dictionary) -> void:
	if not o.has("se_aparta") or not _apartado(o):
		return
	var c := _casilla_de(str(o["se_aparta"]))
	if c.x < 0 or c == Vector2i(int(o["x"]), int(o["y"])):
		return
	if c == Vector2i(jx, jy):
		_mover_cosa(o, c)  # no debería pasar (el comprobador de mapas no deja poner «se_aparta» pegado al puesto)
		return
	await _andar_cosa(o, c)

## Chocar con algo que tapa el paso o que se recoge vale como mirarlo (en el móvil se anda con la flecha apretada).
func _tropezar(x: int, y: int) -> void:
	var o = objeto_en(x, y)
	if o == null or is_same(o, _tropezado) or bloqueado or (principal != null and not principal.pila.is_empty()):
		return
	if str(o.get("bloquea", "")) != "si" and not str(o.get("tipo", "")) in ["recoger", "objeto", "prueba"]:
		return
	_tropezado = o
	interactuar()

## El primer entrenador con «vista» que tiene al jugador delante, en línea recta y sin nada en medio (null si ninguno).
func quien_me_ve() -> Variant:
	for o in mapa.get("objetos", []):
		var n := int(o.get("vista", 0))
		if n <= 0 or not objeto_visible(o):
			continue
		if not _regalo_pendiente(o) and (str(o.get("guion", "")) != "combate" or Partida.bandera("vencido_" + str(o.get("id", "")))):
			continue
		var v: Vector2i = VEC.get(Vida.mira_de(self, o), Vector2i(0, 1))  # mundo vivo: ve hacia donde mira ahora
		for k in range(1, n + 1):
			var c := Vector2i(int(o["x"]), int(o["y"])) + v * k
			if c == Vector2i(jx, jy):
				return o
			if not transitable(c.x, c.y):
				break
	return null

## Si un entrenador ve al jugador: «!», se acerca hasta ponerse a su lado y hay combate. Luego vuelve a su puesto.
func _vigilancia() -> bool:
	if _alerta != null:
		return false  # ya hay alguien llamando al jugador
	var o = quien_me_ve()
	if o == null:
		return false
	var regala: bool = _regalo_pendiente(o)  # quien regala algo llama a cualquiera, tenga o no alimañas
	if not regala and Partida.primera_en_pie() < 0:
		return false
	if not regala and Nube.creador and bool(Partida.datos.get("sin_retos", true)):
		return false  # perfil de creador: los entrenadores no le llaman
	var antes := bloqueado
	bloqueado = true
	var puesto := Vector2i(int(o["x"]), int(o["y"]))
	var v: Vector2i = VEC.get(Vida.mira_de(self, o), Vector2i(0, 1))
	_alerta = o
	Sonido.efecto("alerta")
	queue_redraw()
	print("VISTA ", o.get("id", ""))
	await principal.pausa(0.8)
	_alerta = null
	if Vector2i(jx, jy) - v != puesto:
		await _andar_cosa(o, Vector2i(jx, jy) - v)
	for d in VEC:
		if VEC[d] == -v:
			dir = d
	queue_redraw()
	var aqui := mapa_id
	var hablaba := CambiarFrase.hablar_con(self, o)
	await _guion(o)  # como al hablarle: si el combate es de una misión, la misión dice lo suyo antes
	await load("res://codigo/palabras.gd").al_hablar(self, o)  # si al verte (o al perder) enseña una palabra, se apunta
	CambiarFrase.callar(hablaba)
	if o.has("se_aparta") and _apartado(o):
		pass  # tapaba el paso y ha perdido: ya se ha ido a su casilla de «se_aparta»
	else:
		if mapa_id == aqui and Vector2i(jx, jy) != puesto and (regala or Partida.bandera("vencido_" + str(o.get("id", "")))) and objeto_visible(o):
			await _andar_cosa(o, puesto)  # (quien al perder desaparece, porque huye, no vuelve andando)
		o["x"] = puesto.x
		o["y"] = puesto.y
	bloqueado = antes
	queue_redraw()
	return true

## Un objeto escondido también se encuentra al pisar su casilla.
func _pisar_escondido() -> bool:
	for o in mapa.get("objetos", []):
		if o["x"] == jx and o["y"] == jy and str(o.get("tipo", "")) == "objeto" and objeto_visible(o):
			var antes := bloqueado
			bloqueado = true
			var hablaba := CambiarFrase.hablar_con(self, o)
			await _guion_de_ruta(o)
			CambiarFrase.callar(hablaba)
			bloqueado = antes
			queue_redraw()
			return true
	return false

## Cosas de ruta: lo que se recoge para una prueba, los objetos del suelo, las pruebas que tapan el paso y el paso oculto.
## Devuelve si la cosa era de estas.
func _guion_de_ruta(o: Dictionary) -> bool:
	var P = principal
	match str(o.get("tipo", "")):
		"recoger":
			var clase := str(o.get("objeto_mision", ""))
			var abiertos_antes: Array = []
			for q in mapa.get("objetos", []):
				if str(q.get("tipo", "")) == "paso_oculto" and _cumple(q):
					abiertos_antes.append(q)
			Partida.poner_bandera(str(o.get("bandera", "")))
			Partida.datos["banderas"]["cuenta_" + clase] = cuenta(clase) + 1
			_buscar_acompanantes()
			print("RECOGIDO ", clase, " ", cuenta(clase))
			Diario.recogido(self, clase)  # arriba: «Cesta de picotas · 2 de 3 · Para el de la cooperativa…»
			queue_redraw()
			await P.decir(o.get("texto", ["Lo recoges."]))
			for q in mapa.get("objetos", []):
				if str(q.get("tipo", "")) == "paso_oculto" and _cumple(q) and not abiertos_antes.has(q):
					await P.decir(q.get("texto_abre", ["Se ha abierto un paso."]))
			Partida.guardar_solo()
			return true
		"objeto":
			var id := str(o.get("objeto", ""))
			var n: int = max(1, int(o.get("cantidad", 1)))
			Partida.poner_bandera(str(o.get("bandera", "")))
			Partida.sumar(id, n)
			print("OBJETO ", id, " ", n)
			queue_redraw()
			var texto: Array = (o.get("texto", []) as Array).duplicate()
			texto.append("Encuentras %s." % Misiones._texto_recompensa({"recompensa": [{"objeto": id, "cuantos": n}]}))
			await P.decir(texto)
			Partida.guardar_solo()
			return true
		"paso_oculto":
			await P.decir(o.get("texto", ["Por aquí no se pasa."]))
			return true
		"prueba":
			if Partida.bandera(str(o.get("bandera", ""))):
				await P.decir(o.get("texto_despues", ["..."]))
				return true
			if not _cumple(o):
				var nuevo: bool = _pide(o)[0] != "" and not Diario._con_ficha(str(o.get("id", ""))) and not Partida.bandera("recado_" + str(o.get("id", "")))
				var falta: Array = (o.get("texto", []) as Array).duplicate()
				var p := _pide(o)
				if p[0] != "":
					falta.append("Llevas %d de %d." % [cuenta(p[0]), int(p[1])])
				if falta.is_empty():
					falta.append("Todavía no.")
				await P.decir(falta)
				if nuevo:
					# Un recado del mapa sin ficha de misión: se apunta en el diario al hablar con quien lo pide.
					Partida.poner_bandera("recado_" + str(o["id"]))
					await Diario.presentar_recado(P, str(o["id"]))
					Partida.guardar_solo()
				return true
			Partida.poner_bandera(str(o.get("bandera", "")))
			print("PRUEBA cumplida ", o.get("id", ""))
			var dicho: Array = (o.get("texto_cumple", []) as Array).duplicate()
			var premio := str(o.get("premio", "")).split(":")
			if premio.size() == 2 and premio[1].strip_edges().is_valid_int():
				Partida.sumar(premio[0].strip_edges(), int(premio[1]))
				dicho.append("Recibes %s." % Misiones._texto_recompensa({"recompensa": [{"objeto": premio[0].strip_edges(), "cuantos": int(premio[1])}]}))
			if not dicho.is_empty():
				await P.decir(dicho)
			# La misión de esta prueba, si la hay, dice lo suyo y da su recompensa (MISIONES/).
			if not await Misiones.al_lograr(P) and dicho.is_empty():
				await P.decir("Puedes pasar.")
			await _apartar(o)
			queue_redraw()
			Partida.guardar_solo()
			return true
	return false

# ---------------------------------------------------------------- rastro de huellas, fundido y ovejas que siguen

## Las huellas del rastro que se ven ahora, en el orden del mapa («rastro: nombre» en una cosa).
func _huellas() -> Array:
	var r: Array = []
	for o in mapa.get("objetos", []):
		if o.has("rastro") and objeto_visible(o):
			r.append(o)
	return r

func _junto_a_bolo(x: int, y: int) -> bool:
	for d in VEC:
		if str(casilla(x + VEC[d].x, y + VEC[d].y).get("nombre", "")) == "granito":
			return true
	return false

## Rastro de huellas: se sigue yendo a menos de tres casillas de cada huella, por su orden, sin saltarse ninguna.
## Quien se sale lo pierde y vuelve al último bolo de granito por el que pasó (una vez; si se sale otra vez sin haber
## avanzado, se le deja ir, y puede retomarlo donde lo dejó). Al llegar a la última huella queda la bandera
## «seguido_<nombre>»: con ella se abre el paso oculto que la pida y las huellas se quitan (si llevan «si_no_bandera»).
func _seguir_rastro() -> bool:
	var h := _huellas()
	if h.is_empty():
		return false
	var cerca := -1
	for i in h.size():
		if i > _rastro_k + 1:
			break
		if maxi(absi(int(h[i]["x"]) - jx), absi(int(h[i]["y"]) - jy)) <= 2:
			cerca = i
	if cerca < 0:
		if not _rastro_en:
			return false
		_rastro_en = false
		if _rastro_avisado or _rastro_bolo.x < 0:
			return false
		_rastro_avisado = true
		var antes := bloqueado
		bloqueado = true
		print("RASTRO perdido en ", jx, ",", jy, " vuelve a ", _rastro_bolo)
		await principal.decir(["Te has salido del rastro y lo pierdes.", "Vuelves al último bolo de granito."])
		jx = _rastro_bolo.x
		jy = _rastro_bolo.y
		pos_visual = Vector2(jx, jy) * T
		moviendo = false
		_estela.clear()
		_rastro_en = true
		_anotar()
		bloqueado = antes
		queue_redraw()
		return true
	if not _rastro_en or _rastro_bolo.x < 0 or _junto_a_bolo(jx, jy):
		_rastro_bolo = Vector2i(jx, jy)  # donde se coge el rastro y cada bolo por el que se pasa
	_rastro_en = true
	if cerca > _rastro_k:
		_rastro_k = cerca
		_rastro_avisado = false
		print("RASTRO huella ", cerca + 1, " de ", h.size())
	var ultima: Dictionary = h.back()
	if _rastro_k < h.size() - 1 or maxi(absi(int(ultima["x"]) - jx), absi(int(ultima["y"]) - jy)) > 1:
		return false
	# Fin del rastro
	var abiertos_antes: Array = []
	for q in mapa.get("objetos", []):
		if str(q.get("tipo", "")) == "paso_oculto" and _cumple(q):
			abiertos_antes.append(q)
	Partida.poner_bandera("seguido_" + str(ultima["rastro"]))
	print("RASTRO seguido ", ultima["rastro"])
	_rastro_k = -1
	_rastro_en = false
	var antes2 := bloqueado
	bloqueado = true
	queue_redraw()
	for q in mapa.get("objetos", []):
		if str(q.get("tipo", "")) == "paso_oculto" and _cumple(q) and not abiertos_antes.has(q):
			await principal.decir(q.get("texto_abre", ["Se ha abierto un paso."]))
	Partida.guardar_solo()
	bloqueado = antes2
	queue_redraw()
	return true

## Lleva el fundido a negro hasta «hasta» (0 = nada, 1 = negro) en «dur» segundos.
func funde(hasta: float, dur: float) -> void:
	var desde := _fundido
	dur *= minf(1.0, principal.ritmo() * 5.0)  # en las pruebas, casi al momento
	if dur < 0.03:
		# En las pruebas (ritmo 0,02), al momento y sin esperar ni un cuadro: las pruebas mueven al jugador sin pasar por
		# el mando y un fundido de dos cuadros al cruzar una puerta las descolocaba a veces. A ritmo de verdad no entra aquí.
		_fundido = hasta
		queue_redraw()
		return
	var t := 0.0
	while t < dur:
		await get_tree().process_frame
		t += get_process_delta_time()
		_fundido = lerpf(desde, hasta, minf(1.0, t / dur))
		queue_redraw()
	_fundido = hasta
	queue_redraw()

## Fundido a negro con un letrero en medio («Al día siguiente»): lo piden las misiones con «fundido:» al empezar.
func fundido(texto: String) -> void:
	var antes := bloqueado
	bloqueado = true
	_fundido_texto = texto
	print("FUNDIDO ", texto)
	var dur: float = 0.7 * principal.ritmo()
	for fase in [1.0, 0.0]:
		var t := 0.0
		while t < dur:
			_fundido = lerpf(1.0 - fase, fase, t / dur)
			queue_redraw()
			await get_tree().process_frame
			t += get_process_delta_time()
		_fundido = fase
		queue_redraw()
		if fase == 1.0:
			await principal.pausa(1.6)
	_fundido_texto = ""
	bloqueado = antes
	queue_redraw()

const FOTOGRAMA_MS := 900   ## lo que dura cada dibujo de una cosa con «fotogramas: 2»

## Aviso «Nueva leyenda en el cuaderno»: una vez por leyenda, con el mapa libre (sin textos ni combates delante).
func _avisar_leyenda() -> void:
	if principal == null or not principal.pila.is_empty() or bloqueado or not Partida.tiene_cuaderno():
		return
	if Leyendas.sin_avisar() != "":
		aviso_corto = "Nueva leyenda en el cuaderno"
		aviso_corto_t = 3.5

## Las cosas recogidas que siguen al jugador («sigue: si» en una cosa de tipo «recoger»: las ovejas), hasta que se
## cumple la prueba de este mapa que las pide.
## Si la cosa trae además «sigue_hasta: <bandera>» (Canelo, que se recoge en un mapa y se entrega en otro), sigue al
## jugador DE MAPA EN MAPA hasta que se pone esa bandera: ver _buscar_acompanantes().
func _seguidores() -> Array:
	var r: Array = []
	for o in _acompanan:
		if not Partida.bandera(str(o["sigue_hasta"])):
			r.append(o)
	var entregadas := {}
	for o in mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "prueba" and Partida.bandera(str(o.get("bandera", ""))):
			entregadas[_pide(o)[0]] = true
	for o in mapa.get("objetos", []):
		if str(o.get("tipo", "")) == "recoger" and str(o.get("sigue", "")) == "si" and str(o.get("sigue_hasta", "")) == "" and Partida.bandera(str(o.get("bandera", ""))) and not entregadas.has(str(o.get("objeto_mision", ""))):
			r.append(o)
	return r

## Los acompañantes que se llevan de un mapa a otro: cosas «recoger» ya recogidas (bandera «cogido_<mapa>_<x>_<y>»,
## que dice de qué mapa son) con «sigue: si» y «sigue_hasta». Se buscan al cargar un mapa y al recoger algo.
var _acompanan: Array = []

func _buscar_acompanantes() -> void:
	_acompanan = []
	for b in Partida.datos["banderas"]:
		var s := str(b)
		if not s.begins_with("cogido_") or not Partida.bandera(s):
			continue
		var p := s.substr(7).rsplit("_", true, 2)
		if p.size() != 3 or not FileAccess.file_exists(Datos.ruta("mapas/%s.json" % p[0])):
			continue
		for o in Datos.mapa(p[0]).get("objetos", []):
			if str(o.get("bandera", "")) == s and str(o.get("tipo", "")) == "recoger" and str(o.get("sigue", "")) == "si" and str(o.get("sigue_hasta", "")) != "":
				_acompanan.append(o)

## Cueva oscura («oscuro: si» en el mapa): solo se ve un círculo alrededor del jugador.
func _pintar_oscuridad(pj: Vector2) -> void:
	if _tex_oscuro == null:
		var n := 96
		var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
		for y in n:
			for x in n:
				var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
				img.set_pixel(x, y, Color(0.02, 0.03, 0.05, clampf((d - 0.5) / 0.45, 0.0, 1.0) * 0.96))
		_tex_oscuro = ImageTexture.create_from_image(img)
	var negro := Color(0.02, 0.03, 0.05, 0.96)
	var radio := T * 3.4
	var c := pj + Vector2(T, T) / 2.0
	var r := Rect2(c - Vector2(radio, radio), Vector2(radio, radio) * 2.0)
	draw_texture_rect(_tex_oscuro, r, false)
	draw_rect(Rect2(-T, -T, pantalla.x + 2 * T, r.position.y + T), negro)
	draw_rect(Rect2(-T, r.end.y, pantalla.x + 2 * T, pantalla.y - r.end.y + T), negro)
	draw_rect(Rect2(-T, r.position.y, r.position.x + T, r.size.y), negro)
	draw_rect(Rect2(r.end.x, r.position.y, pantalla.x - r.end.x + T, r.size.y), negro)

# ---------------------------------------------------------------- pintar

var fantasmas: Array = []    ## cosas que ya no están y aún se ven irse: [{o, alfa, mueve}] (codigo/abre_paso.gd)
var mira_a: Variant = null   ## centro de la cámara durante una escena (en unidades del mapa); null = el jugador
func centro_camara() -> Vector2:
	var vista := pantalla - Vector2(0, tapa)
	return camara() - desplazo_editor + vista / 2.0

func camara() -> Vector2:
	var tam := Vector2(ancho, alto) * T
	var vista := pantalla - Vector2(0, tapa)  # lo que queda a la vista encima del panel táctil
	var c: Vector2 = (mira_a if mira_a != null else pos_visual + Vector2(T, T) / 2.0) - vista / 2.0
	for eje in 2:
		if tam[eje] <= vista[eje]:
			c[eje] = (tam[eje] - vista[eje]) / 2.0
		else:
			c[eje] = clampf(c[eje], 0.0, tam[eje] - vista[eje])
	return c.round() + desplazo_editor  # el editor de mapas lo acota él mismo (deja asomar los bordes bajo su barra)

func _pintar_casilla(l: String, p: Vector2) -> void:
	var c: Dictionary = Datos.casillas.get(l, {})
	if c.has("base"):
		_pintar_casilla(c["base"], p)
	var tex := Arte.textura(str(c.get("sprite", "")))
	if tex != null:
		draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
	else:
		draw_rect(Rect2(p, Vector2(T, T)), Color(str(c.get("color", "ff00ff"))))

## El dibujo de una casilla alta: el suyo o, si la casilla trae «variantes» (datos/casillas.json), uno de ellos,
## siempre el mismo en cada sitio (los cerezos del Jerte: tres dibujos mezclados).
func _textura_alta(c: Dictionary, x: int, y: int) -> Texture2D:
	var v: Array = c.get("variantes", [])
	if not v.is_empty():
		var n := _azar(x, y, 7) % (v.size() + 1)
		if n > 0:
			var tv := Arte.textura(str(v[n - 1]))
			if tv != null:
				return tv
	return Arte.textura(str(c.get("sprite", "")))

# ---------------------------------------------------------------- techo de copas (Laberinto de los cerezos)
## Las casillas con «techo» (la copa de cerezo «ć») SE PISAN, pero su copa y la parte de arriba de los árboles altos
## de al lado se pintan ENCIMA del jugador y de la gente, como un techo seguido. A quien va debajo se le adivina,
## medio transparente; a los que están escondidos debajo no se les ve hasta que saltan con su «!».
const TECHO_VELADO := 0.45   ## cuánto se ve a quien va debajo del techo (0 = nada, 1 = entero)
const PARTE_COPA := 0.6      ## qué parte de arriba del dibujo de un árbol alto es copa (el resto es tronco)
var _techo_de := ""          ## mapa del que se sabe si tiene techo
var _techo_hay := false

func mapa_con_techo() -> bool:
	if _techo_de != mapa_id:
		_techo_de = mapa_id
		_techo_hay = false
		var letras := {}
		for l in Datos.casillas:
			if typeof(Datos.casillas[l]) == TYPE_DICTIONARY and Datos.casillas[l].get("techo", false):
				letras[l] = true
		if not letras.is_empty():
			for f in mapa.get("filas", []):
				for l in letras:
					if str(f).contains(l):
						_techo_hay = true
	return _techo_hay

func hay_techo(x: int, y: int) -> bool:
	return casilla(x, y).get("techo", false)

## ¿Va el jugador debajo del techo? (donde está o la casilla de la que viene, mientras anda)
func bajo_techo() -> bool:
	return mapa_con_techo() and (hay_techo(jx, jy) or hay_techo(int(round(pos_visual.x / T)), int(round(pos_visual.y / T))))

## Las piezas del techo que caen en ese trozo de mapa: [{"x", "y", "copa": bool, "r": Rect2 en el mapa (sin cámara)}].
## «copa» = casilla de techo; si no, es un árbol alto vecino, del que solo se pinta la copa (su parte de arriba).
func piezas_techo(x0: int, y0: int, x1: int, y1: int) -> Array:
	var res: Array = []
	if not mapa_con_techo():
		return res
	var px := T / 16.0
	for y in range(y0 - 1, y1 + 3):
		for x in range(x0 - 2, x1 + 3):
			var c: Dictionary = casilla(x, y)
			if c.get("techo", false):
				# La copa es la del árbol que diga la casilla («copa_de»: la letra de un árbol alto), a su tamaño y
				# centrada encima: con las de al lado hace un techo seguido. Sin «copa_de», su propio dibujo, ampliado.
				var arbol: Dictionary = Datos.casillas.get(str(c.get("copa_de", "")), {})
				var tex := _textura_alta(arbol, x, y) if not arbol.is_empty() else Arte.textura(str(c.get("sprite", "")))
				if tex == null:
					continue
				if arbol.is_empty():
					var tam := Vector2(tex.get_width(), tex.get_height()) * px * 1.75
					res.append({"x": x, "y": y, "copa": true, "tex": tex, "parte": 1.0, "r": Rect2(Vector2(x, y) * T + Vector2(T / 2.0, T * 0.42) - tam / 2.0, tam)})
				else:
					var tam := Vector2(tex.get_width(), tex.get_height() * PARTE_COPA) * px
					res.append({"x": x, "y": y, "copa": true, "tex": tex, "parte": PARTE_COPA, "r": Rect2(Vector2(x, y) * T + Vector2(T / 2.0, T * 0.4) - tam / 2.0, tam)})
			elif c.get("alto", false):
				var vecina := false
				for v in [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1)]:
					if hay_techo(x + v.x, y + v.y):
						vecina = true
						break
				var ta := _textura_alta(c, x, y)
				if not vecina or ta == null or ta.get_width() == ta.get_height():
					continue
				var tam2 := Vector2(ta.get_width(), ta.get_height()) * px
				res.append({"x": x, "y": y, "copa": false, "tex": ta, "parte": PARTE_COPA, "r": Rect2(Vector2(x, y) * T + Vector2(T / 2.0 - tam2.x / 2.0, T - tam2.y), Vector2(tam2.x, tam2.y * PARTE_COPA))})
	return res

func _pintar_techo(cam: Vector2, x0: int, y0: int, x1: int, y1: int, pj: Vector2) -> void:
	if not mapa_con_techo():
		return
	for pz in piezas_techo(x0, y0, x1, y1):
		var r: Rect2 = pz["r"]
		var tex: Texture2D = pz["tex"]
		draw_texture_rect_region(tex, Rect2(r.position - cam, r.size), Rect2(0, 0, tex.get_width(), roundf(tex.get_height() * float(pz["parte"]))))
	var velo := Color(1, 1, 1, TECHO_VELADO)
	# El entrenador que acaba de ver al jugador (o que viene andando hacia él) también se adivina.
	for o in [_alerta, _anda_cosa]:
		if o == null:
			continue
		if not hay_techo(int(o["x"]), int(o["y"])) and not is_same(o, _anda_cosa):
			continue
		var ruta := str(o.get("sprite", ""))
		var to := Arte.textura(ruta)
		if to != null:
			var po: Vector2 = (_anda_pos if is_same(o, _anda_cosa) else Vector2(o["x"], o["y"]) * T) - cam
			draw_texture_rect(to, _rect_cosa(o, ruta, to, po), false, velo)
		if is_same(_alerta, _anda_cosa):
			break
	if bajo_techo():
		_pintar_jugador(pj, velo)

## Número fijo para cada casilla: el mismo adorno sale siempre en el mismo sitio.
func _azar(x: int, y: int, sal: int = 0) -> int:
	return abs((x * 73856093) ^ (y * 19349663) ^ ((sal + mapa_id.hash()) * 83492791)) % 100

func _es_agua(x: int, y: int) -> bool:
	return casilla(x, y).get("agua", false)

## Qué paso toca ahora al jugador: 0 = quieto (o con los pies juntos, entre un paso y otro); 1 y 2 = cada pierna.
## Cada casilla es un paso: primero la pierna que toca y, al final de la casilla, los pies juntos.
func fase_paso() -> int:
	if not moviendo:
		return (1 + int(_choque_reloj / 0.17) % 2) if _choque_t > 0.0 else 0  # empujando contra algo: pasos en el sitio
	if _saltando:
		return 1 + _paso_n % 2  # en el aire, con las piernas abiertas
	return _fase(pos_visual.distance_to(Vector2(jx, jy) * T) / T, _paso_n)

## falta: lo que queda de casilla, de 1 a 0. n: cuántas casillas lleva.
func _fase(falta: float, n: int) -> int:
	return (1 + n % 2) if falta > 0.42 else 0

## El dibujo del jugador que toca ahora: el quieto de su dirección o uno de sus dos pasos (arte/personas/jugador_*_paso1 y 2).
func dibujo_jugador() -> String:
	if Partida.en_bici():
		# en bici: las ruedas dan media vuelta en cada media casilla (dos pasos); parado, el primero
		var rueda := 1
		if moviendo and not _saltando:
			rueda = 1 if pos_visual.distance_to(Vector2(jx, jy) * T) / T > 0.5 else 2
		return "personas/jugador_bici_%s_paso%d" % ["lado" if dir in ["izquierda", "derecha"] else dir, rueda]
	var base := "personas/jugador_lado" if dir in ["izquierda", "derecha"] else "personas/jugador_" + dir
	var n := fase_paso()
	return base if n == 0 or Arte.textura("%s_paso%d" % [base, n]) == null else "%s_paso%d" % [base, n]

## Cuánto está levantado del suelo en el salto (en unidades del mapa): un arco que sube media casilla y baja.
func altura_salto() -> float:
	return sin(PI * clampf(_salto_t, 0.0, 1.0)) * T * 0.5 if _saltando else 0.0

## Sombra en el suelo (se queda abajo mientras el jugador o una oveja van por el aire): más pequeña cuanto más alto.
func _pintar_sombra(p: Vector2, altura: float) -> void:
	var px := T / 16.0
	var k: float = roundf(altura / (T * 0.5) * 2.0)  # 0, 1 o 2 puntos menos por cada lado
	var tinta := Color(0.05, 0.1, 0.08, 0.42)
	draw_rect(Rect2(p + Vector2((3.0 + k) * px, 13.0 * px), Vector2((10.0 - 2.0 * k) * px, 2.0 * px)), tinta)
	draw_rect(Rect2(p + Vector2((4.0 + k) * px, 12.0 * px), Vector2((8.0 - 2.0 * k) * px, px)), tinta)
	draw_rect(Rect2(p + Vector2((4.0 + k) * px, 15.0 * px), Vector2((8.0 - 2.0 * k) * px, px)), tinta)

## Polvillo al caer de un salto: dos nubecillas que se abren a los lados de los pies y se van.
func _pintar_polvo(cam: Vector2) -> void:
	if _polvo_t < 0.0:
		return
	var px := T / 16.0
	var f := clampf(_polvo_t / POLVO_DUR, 0.0, 1.0)
	var k: float = floorf(f * 4.0)  # cuatro momentos, a puntos enteros
	var claro := Color(Color("f7efd9"), 1.0 - f * 0.7)
	var ocre := Color(Color("d9bd85"), 1.0 - f * 0.7)
	var base := _polvo_pos - cam + Vector2(0, 12.0 * px)
	for lado in [-1.0, 1.0]:
		var cx: float = (8.0 + lado * (5.0 + k)) * px
		var arriba: float = -floorf(k / 2.0) * px
		draw_rect(Rect2(base + Vector2(cx - 2.0 * px, arriba + px), Vector2(4.0 * px, 2.0 * px)), ocre)
		draw_rect(Rect2(base + Vector2(cx - px, arriba), Vector2(2.0 * px, 2.0 * px)), claro)
		draw_rect(Rect2(base + Vector2(cx + lado * 3.0 * px - 0.5 * px, arriba - k * px * 0.5), Vector2(px, px)), claro)

func _pintar_jugador(pj: Vector2, tinte: Color = Color.WHITE) -> void:
	if bool(_vuelo.get("sin_jugador", false)):
		return  # va subido en el ave: lo pinta Vuelo.pintar
	var px := T / 16.0
	if _saltando:
		if tinte == Color.WHITE:
			_pintar_sombra(pj, altura_salto())
		pj.y -= roundf(altura_salto() / px) * px
	elif moviendo and fase_paso() == 0:
		pj.y -= px  # balanceo: con los pies juntos, entre paso y paso, el cuerpo sube un punto
	var tj := Arte.textura(dibujo_jugador())
	if tj != null:
		UI.sprite(self, tj, pj, float(T) / tj.get_width(), dir == "derecha", tinte)
	elif tinte != Color.WHITE:
		draw_rect(Rect2(pj + Vector2(10, 4), Vector2(T - 20, T - 8)), Color(0.25, 0.56, 0.75, tinte.a))
	else:
		draw_rect(Rect2(pj + Vector2(10, 4), Vector2(T - 20, T - 8)), Color("3f8fc0"))
		draw_rect(Rect2(pj + Vector2(8, 0), Vector2(T - 16, 12)), Color("e0a030"))

## Los que van detrás del jugador (las ovejas): cada uno, una casilla más atrás por donde él ha pasado, andando a la
## vez que él y con sus patas alternando; si su tramo cruza un bancal o un murito, lo salta como él.
## Dibujos: <sprite>_paso1 y _paso2 al andar (si no hay ficheros, Arte los saca del dibujo quieto) y <sprite>_pie parado.
func _pintar_seguidores(cam: Vector2) -> void:
	var detras := _seguidores()
	if detras.is_empty():
		var comp = Companera.cosa(self)  # sin acompañante de misión, va detrás la primera alimaña del equipo
		if comp == null:
			return
		detras = [comp]
	var px := T / 16.0
	var avance := 1.0
	if moviendo:
		avance = clampf(_salto_t, 0.0, 1.0) if _saltando else 1.0 - clampf(pos_visual.distance_to(Vector2(jx, jy) * T) / T, 0.0, 1.0)
	for k in detras.size():
		var i := _estela.size() - 1 - k
		if i < 0:
			break
		var o: Dictionary = detras[k]
		var hasta: Vector2i = _estela[i]
		var desde: Vector2i = _estela[i - 1] if moviendo and i >= 1 else hasta
		if hasta == Vector2i(jx, jy):
			continue  # el jugador ha vuelto sobre sus pasos y está encima
		var tramo: Vector2i = hasta - desde
		if absi(tramo.x) + absi(tramo.y) > 2:
			desde = hasta
			tramo = Vector2i.ZERO
		if tramo.x != 0:
			o["_der"] = tramo.x > 0
		var ruta := str(o.get("sprite", ""))
		var p := Vector2(desde).lerp(Vector2(hasta), avance) * T - cam
		var tex: Texture2D = null
		if tramo == Vector2i.ZERO:
			tex = Arte.textura(ruta + "_pie")
		elif absi(tramo.x) + absi(tramo.y) == 2:
			var h: float = sin(PI * avance) * T * 0.5
			_pintar_sombra(p, h)
			p.y -= roundf(h / px) * px
			tex = Arte.paso(ruta, 1 + (_paso_n + k) % 2)
		else:
			var n := _fase(1.0 - avance, _paso_n + k)
			tex = Arte.paso(ruta, n) if n > 0 else Arte.textura(ruta + "_pie")
			if n == 0:
				p.y -= px
		if tex == null:
			tex = Arte.textura(ruta)
		if tex != null:
			# Solo se vuelven los que tienen dibujo de lado propio (miran a la izquierda, como las alimañas).
			var vuelta: bool = bool(o.get("_der", false)) and (Arte.textura(ruta + "_paso1") != null or o.has("_companera"))
			if o.has("_companera"):  # la alimaña que te sigue: su gesto al mirarla
				p += Companera.desplazo()
				vuelta = vuelta != Companera.vuelta()
			UI.sprite(self, tex, p, float(T) / tex.get_width(), vuelta)

## Adornos que no están en el mapa: matas, flores y piedras en la hierba; orilla de arena, juncos,
## nenúfares y rocas en el agua. Salen de la posición de la casilla, no hay que colocarlos a mano.
func _adornar(l: String, x: int, y: int, p: Vector2) -> void:
	var c: Dictionary = Datos.casillas.get(l, {})
	# Puente en vertical: pretil de piedra en los lados donde el puente se acaba (al otro lado, el agua).
	if c.get("pretil_lados", false):
		var gr := T / 16.0
		for lado in [-1, 1]:
			if not _es_puente(x + lado, y):
				var px0 := p.x if lado < 0 else p.x + T - 3.0 * gr
				draw_rect(Rect2(px0, p.y, 3.0 * gr, T), Color("8c9896"))
				draw_rect(Rect2(px0 + (2.0 * gr if lado < 0 else 0.0), p.y, gr, T), Color("2a2e33"))
				draw_rect(Rect2(px0 + (0.0 if lado < 0 else 2.0 * gr), p.y, gr, T), Color("2a2e33"))
	# Valla fina (15-12): el poste es la casilla; los travesaños hacia cada vecina que también sea valla fina se añaden solos.
	if c.get("valla_fina", false):
		for u in [["izq", -1, 0], ["der", 1, 0], ["arriba", 0, -1], ["abajo", 0, 1]]:
			if Datos.casillas.get(letra(x + int(u[1]), y + int(u[2])), {}).get("valla_fina", false):
				var tv := Arte.textura("casillas/valla_fina_" + str(u[0]))
				if tv != null:
					draw_texture_rect(tv, Rect2(p, Vector2(T, T)), false)
	var adornos: Array = c.get("adornos", [])
	if not adornos.is_empty():
		var tirada := _azar(x, y)
		for a in adornos:
			tirada -= int(a.get("de_cada_100", 0))
			if tirada < 0:
				var tex := Arte.textura(str(a.get("sprite", "")))
				if tex != null and not (a.get("lejos_de_orilla", false) and _toca_tierra(x, y)):
					draw_texture_rect(tex, Rect2(p, Vector2(T, T)), false)
				break
	if not c.get("agua", false):
		return
	# Orilla: franja de arena con entrantes, por cada lado que da a tierra.
	var arena := Color("e6cfa3")
	var borde := Color("c9a26b")
	var px := T / 16.0
	for lado in 4:
		var v: Vector2i = [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)][lado]
		if _es_agua(x + v.x, y + v.y) or casilla(x + v.x, y + v.y).is_empty() or _es_puente(x + v.x, y + v.y):
			continue
		for k in 4:
			var hondo := px * (3 + (_azar(x * 4 + k, y * 4 + lado, 9) % 3))
			var r: Rect2
			match lado:
				0: r = Rect2(p.x + k * 4 * px, p.y, 4 * px, hondo)
				1: r = Rect2(p.x + k * 4 * px, p.y + T - hondo, 4 * px, hondo)
				2: r = Rect2(p.x, p.y + k * 4 * px, hondo, 4 * px)
				_: r = Rect2(p.x + T - hondo, p.y + k * 4 * px, hondo, 4 * px)
			draw_rect(r.grow(px) .intersection(Rect2(p, Vector2(T, T))), borde)
			draw_rect(r, arena)
	# Esquinas: tierra solo en diagonal.
	for dx in [-1, 1]:
		for dy in [-1, 1]:
			if _es_agua(x + dx, y) and _es_agua(x, y + dy) and not _es_agua(x + dx, y + dy) and not casilla(x + dx, y + dy).is_empty():
				var q := Rect2(p.x + (T - 4 * px if dx > 0 else 0.0), p.y + (T - 4 * px if dy > 0 else 0.0), 4 * px, 4 * px)
				draw_rect(q, borde)
				draw_rect(Rect2(q.position + Vector2(px if dx > 0 else 0.0, px if dy > 0 else 0.0), q.size - Vector2(px, px)), arena)
	if _toca_tierra(x, y) and _azar(x, y, 3) < int(c.get("juncos_de_cada_100", 0)):
		var tj := Arte.textura("casillas/junco")
		if tj != null:
			draw_texture_rect(tj, Rect2(p, Vector2(T, T)), false)
	# Debajo de un puente de piedra se ven sus arcos sobre el agua.
	if _es_puente(x, y - 1):
		var ta := Arte.textura("casillas/arcos_puente")
		if ta != null:
			draw_texture_rect(ta, Rect2(p, Vector2(T, T)), false)

## Dónde se pinta el dibujo de una cosa. Los de una casilla (16 × 16) y los de alimañas, en su casilla. Los más grandes
## (maqueta v6 de Badajoz), a su tamaño —16 puntos, una casilla— y apoyados en su casilla: centrados, o desde su esquina
## inferior izquierda si la cosa dice «ancla: esquina» (los edificios).
func _pintar_grande(g: Array) -> void:
	draw_texture_rect(g[1], g[2], false, Color(1.0, 1.0, 1.0, float(g[3]) if g.size() > 3 else 1.0))

func _rect_cosa(o: Dictionary, ruta: String, tex: Texture2D, p: Vector2) -> Rect2:
	if ruta.begins_with("alimanas/") or (tex.get_width() == 16 and tex.get_height() == 16):
		return Rect2(p, Vector2(T, T))
	var tam := Vector2(tex.get_width(), tex.get_height()) * (T / 16.0)
	if str(o.get("ancla", "")) == "esquina":
		return Rect2(p + Vector2(0, T - tam.y), tam)
	return Rect2(p + Vector2((T - tam.x) / 2.0, T - tam.y), tam)

## El tipo de las alimañas de este mapa (15-12): el de su zona de encuentros, si datos/tipos.json le da uno
## («zonas»). Los mapas sin hierba alta, o con zonas sin tipo, no tienen.
func tipo_de_zona() -> String:
	var zonas: Dictionary = Datos.tipos.get("zonas", {})
	for z in (mapa.get("encuentros", {}) as Dictionary).values():
		if zonas.has(str(z)):
			return str(zonas[str(z)])
	return ""

func _es_puente(x: int, y: int) -> bool:
	return casilla(x, y).get("puente", false)

func _toca_tierra(x: int, y: int) -> bool:
	for v in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
		if not _es_agua(x + v.x, y + v.y) and not casilla(x + v.x, y + v.y).is_empty() and not _es_puente(x + v.x, y + v.y):
			return true
	return false

## Letra para pintar: en exteriores, fuera del mapa hay árboles; pero el camino de una salida sigue recto
## hasta el borde de la pantalla, para que la salida no sea un hueco entre copas.
func _letra_vista(x: int, y: int) -> String:
	var l := letra(x, y)
	if l == "" and not bool(mapa.get("interior", false)):
		var cx := clampi(x, 0, ancho - 1)
		var cy := clampi(y, 0, alto - 1)
		if (cx == x or cy == y) and _en_salida.has(Vector2i(cx, cy)):
			return letra(cx, cy)
		return "E"
	return l

## Hacia dónde sale del mapa una salida pegada al borde ("" si no está en el borde, como la puerta de una casa).
func lado_de_salida(x: int, y: int) -> String:
	if y >= alto - 1:
		return "abajo"
	if y <= 0:
		return "arriba"
	if x <= 0:
		return "izquierda"
	if x >= ancho - 1:
		return "derecha"
	return ""

## La flecha de la misión girada: 0 derecha, 1 abajo a la derecha, 2 abajo... 7 arriba a la derecha.
func _flecha(k: int) -> Texture2D:
	if _flechas.is_empty():
		_flechas.resize(8)
		var bases := {0: Arte.textura("iconos/flecha_guia"), 7: Arte.textura("iconos/flecha_guia_diag")}
		for primera in bases:
			if bases[primera] == null:
				continue
			var img: Image = bases[primera].get_image()
			for giro in 4:
				_flechas[(primera + giro * 2) % 8] = ImageTexture.create_from_image(img)
				img = img.duplicate()
				img.rotate_90(CLOCKWISE)
	return _flechas[posmod(k, 8)]

## Pinta una textura centrada en c con el lado pedido, a píxeles enteros de pantalla (transformación sin el acercamiento).
func _pintar_icono(tex: Texture2D, c: Vector2, lado: float, tinte: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var l := UI.lado_entero(float(tex.get_width()), lado)
	var p := ((c - Vector2(l, l) / 2.0) * UI.factor).round() / UI.factor
	draw_texture_rect(tex, Rect2(p, Vector2(l, l * tex.get_height() / tex.get_width())), false, tinte)

## Cartelitos con nombre encima de los carteles que llevan «rotulo:» en el mapa (los de las salidas).
func _pintar_rotulos_de_carteles(cam: Vector2, margen_arriba: float = 4.0) -> void:
	var z: float = scale.x
	var vista := pantalla * z
	var tam := int(roundf(14.0 * z))   # letra pequeña, en proporción a la casilla
	var alto_r := tam + 12.0
	for o in mapa.get("objetos", []):
		var nombre := str(o.get("rotulo", ""))
		if nombre == "" or str(o.get("tipo", "")) == "invisible" or not objeto_visible(o):
			continue
		var arriba := (Vector2(o["x"], o["y"]) * T - cam) * z   # esquina de la casilla, en pantalla
		if arriba.x < 0.0 or arriba.y < 0.0 or arriba.x + T * z > vista.x or arriba.y + T * z > vista.y:
			continue   # el cartel no se ve entero: sin rótulo suelto en el borde
		var w := UI.ancho_texto(nombre, tam) + 20.0
		var r := Rect2(arriba.x + T * z / 2.0 - w / 2.0, arriba.y - alto_r + 4.0, w, alto_r)
		# Va debajo del cartel si arriba taparía al jugador, a alguien, o quedaría tras el nombre del mapa y el botón Menú.
		var gente_arriba: bool = jy == int(o["y"]) - 1 and absi(jx - int(o["x"])) <= 2
		for k in [-1, 0, 1]:
			var v = objeto_en(int(o["x"]) + k, int(o["y"]) - 1)
			if v != null and objeto_visible(v):
				gente_arriba = true
		if r.position.y < margen_arriba or gente_arriba:
			r.position.y = arriba.y + T * z - 4.0
		r.position.x = clampf(r.position.x, 4.0, maxf(4.0, vista.x - w - 4.0))
		r.position = (r.position * UI.factor).round() / UI.factor
		UI.panel(self, r, UI.PAPEL, UI.TINTA, 3)
		UI.texto(self, r.position + Vector2(10, 3), nombre, tam)

## En las casas, una flecha en el felpudo: por ahí se sale.
func _pintar_salidas_interior(cam: Vector2) -> void:
	for c in _en_salida:
		var k: int = {"derecha": 0, "abajo": 2, "izquierda": 4, "arriba": 6}.get(lado_de_salida(c.x, c.y), -1)
		var tex: Texture2D = _flecha(k) if k >= 0 else null
		if tex == null:
			continue
		var kp: float = scale.x * UI.factor
		var lado: float = maxf(1.0, roundf(22.0 * kp / tex.get_width())) * tex.get_width() / kp
		var p := Vector2(c) * T - cam + Vector2(T - lado, T - lado) / 2.0
		p = (p * kp).round() / kp
		draw_texture_rect(tex, Rect2(p, Vector2(lado, lado)), false)

## Flecha de la misión: en el borde de la pantalla, hacia la salida que lleva al siguiente paso; si el paso está
## a la vista (una persona, una puerta), encima de él. Se apaga en el menú. Se pinta sin el acercamiento del mapa.
## «Ahora toca: …» (Javier, 16-12): la misión principal, siempre a la vista, debajo del rótulo del sitio. Se quita en Ajustes.
## Se calcula dos veces por segundo, no en cada cuadro.
var _toca := ""
var _toca_t := 0
var _toca_mapa := ""
func linea_ahora_toca() -> String:
	if not Partida.ahora_toca_activa() or mira_a != null or Juegos.en_juego or Juegos.en_canada(self):
		return ""
	var ahora := Time.get_ticks_msec()
	if ahora >= _toca_t or _toca_mapa != mapa_id:
		_toca = Misiones.linea_ahora_toca(mapa_id)
		_toca_t = ahora + 500
		_toca_mapa = mapa_id
	return _toca

## Dónde va, en pantalla. Vacío si no se pinta.
func rect_ahora_toca() -> Rect2:
	var s := linea_ahora_toca()
	if s == "":
		return Rect2()
	var fijo: bool = principal != null and principal.panel != null and principal.panel.visible
	var k := UI.u()
	var libre := pantalla.x * scale.x - 32.0
	var tam := UI.cabe_t(s, int(round(13.0 * k)), libre - 22.0 * k, int(round(10.0 * k)), 800)
	var y := 100.0 if str(mapa.get("rotulo", "")) != "" and (rotulo_t > 0.0 or fijo) else 16.0
	return Rect2(16.0, y, minf(UI.ancho_t(s, tam, 800) + 22.0 * k, libre), 25.0 * k)

func _pintar_ahora_toca() -> void:
	var r := rect_ahora_toca()
	if r.size.x <= 0.0:
		return
	var k := UI.u()
	var s := linea_ahora_toca()
	var tam := UI.cabe_t(s, int(round(13.0 * k)), r.size.x - 21.0 * k, int(round(10.0 * k)), 800)
	UI.caja(self, r, UI.TARJETA, r.size.y / 2.0, 1.6 * k, 1.8 * k)
	UI.texto_t(self, Vector2(r.position.x + 11.0 * k, r.get_center().y - tam * 0.68), UI.recorta_t(s, tam, r.size.x - 21.0 * k, 800), tam, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 800)

func _pintar_guia(cam: Vector2, _margen_arriba: float) -> void:
	# Aviso de misión: un bocadillo pequeño con «!» sobre la cabeza de la persona del siguiente paso,
	# solo si está en pantalla. Sin flechas en el borde ni etiquetas.
	if not Partida.guia_activa() or bloqueado or principal == null or not principal.pila.is_empty():
		return
	var g: Dictionary = Misiones.guia(mapa_id, jx, jy)
	if g.is_empty():
		return
	# También sobre la puerta de la casa donde espera esa persona (una salida que no está en el borde del mapa).
	var es_puerta: bool = str(g.get("clase", "")) == "salida" and lado_de_salida(int(g["x"]), int(g["y"])) == ""
	if es_puerta:
		# Si otra salida de este mapa lleva al mismo sitio (las dos bocas de una cueva), no es la puerta de una casa: no se señala.
		var destino := ""
		for sal in mapa.get("salidas", []):
			if int(sal["x"]) == int(g["x"]) and int(sal["y"]) == int(g["y"]):
				destino = str(sal.get("a", sal.get("mapa", "")))
		for sal in mapa.get("salidas", []):
			if (int(sal["x"]) != int(g["x"]) or int(sal["y"]) != int(g["y"])) and str(sal.get("a", sal.get("mapa", ""))) == destino and absi(int(sal["x"]) - int(g["x"])) + absi(int(sal["y"]) - int(g["y"])) > 1:
				es_puerta = false
	if not es_puerta and (str(g.get("clase", "")) != "meta" or objeto_en(int(g["x"]), int(g["y"])) == null):
		return
	var tex: Texture2D = Arte.textura("iconos/aviso_mision")
	if tex == null:
		return
	var z: float = scale.x
	var vista := pantalla * z
	var px := T * z / 16.0   # un punto del dibujo, en pantalla
	var arriba := (Vector2(int(g["x"]), int(g["y"])) * T - cam) * z
	if arriba.x < 0.0 or arriba.y < 0.0 or arriba.x + T * z > vista.x or arriba.y + T * z > vista.y:
		return
	var vaiven := roundf(sin(Time.get_ticks_msec() / 320.0)) * px   # sube y baja un punto
	_pintar_icono(tex, Vector2(arriba.x + T * z / 2.0, arriba.y - 4.0 * px + vaiven), tex.get_width() * px)

func _es_edificio(x: int, y: int) -> bool:
	var l := letra(x, y)
	return l != "" and "T#PW".contains(l)

## Casas: línea oscura por fuera y alero donde acaba el tejado. Caminos: esquinas redondeadas contra la hierba.
func _perfilar(l: String, x: int, y: int, p: Vector2) -> void:
	var px := T / 16.0
	if l != "" and "T#PW".contains(l):
		var tinta := Color("14201b")
		if l == "T" and letra(x, y + 1) != "T":
			draw_rect(Rect2(p.x, p.y + T - 3 * px, T, 2 * px), Color("9c2d22"))
			draw_rect(Rect2(p.x, p.y + T - px, T, px), tinta)
		if not _es_edificio(x - 1, y):
			draw_rect(Rect2(p.x, p.y, px, T), tinta)
		if not _es_edificio(x + 1, y):
			draw_rect(Rect2(p.x + T - px, p.y, px, T), tinta)
		if not _es_edificio(x, y - 1):
			draw_rect(Rect2(p.x, p.y, T, px), tinta)
		if not _es_edificio(x, y + 1):
			draw_rect(Rect2(p.x, p.y + T - px, T, px), tinta)
	elif l == ",":
		var hierba := Color("74c365")
		for dx in [-1, 1]:
			for dy in [-1, 1]:
				if _es_hierba(x + dx, y) and _es_hierba(x, y + dy):
					var ex := p.x + (T - px if dx > 0 else 0.0)
					var ey := p.y + (T - px if dy > 0 else 0.0)
					draw_rect(Rect2(p.x + (T - 3 * px if dx > 0 else 0.0), ey, 3 * px, px), hierba)
					draw_rect(Rect2(ex, p.y + (T - 3 * px if dy > 0 else 0.0), px, 3 * px), hierba)
					draw_rect(Rect2(p.x + (T - 2 * px if dx > 0 else 0.0), p.y + (T - 2 * px if dy > 0 else 0.0), 2 * px, 2 * px), hierba)

func _es_hierba(x: int, y: int) -> bool:
	var l := letra(x, y)
	return l != "" and ".fjrbEviyGntuYZ".contains(l)

func _draw() -> void:
	if not bool(mapa.get("interior", false)):
		draw_rect(Rect2(Vector2.ZERO, pantalla), Color("1f4a2c"))  # más allá del mapa, arboleda
	if ancho == 0:
		return
	var cam := camara()
	var exterior: bool = not bool(mapa.get("interior", false))
	# En exteriores, lo que queda fuera del mapa también se pinta: es arboleda.
	var x0: int = int(floor(cam.x / T)) if exterior else max(0, int(floor(cam.x / T)))
	var y0: int = int(floor(cam.y / T)) if exterior else max(0, int(floor(cam.y / T)))
	var x1: int = int((cam.x + pantalla.x) / T) if exterior else min(ancho - 1, int((cam.x + pantalla.x) / T))
	var y1: int = int((cam.y + pantalla.y) / T) if exterior else min(alto - 1, int((cam.y + pantalla.y) / T))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var l := _letra_vista(x, y)
			var p := Vector2(x, y) * T - cam
			if exterior and (Datos.casillas.get(l, {}).get("alto", false) or Datos.casillas.get(l, {}).get("techo", false)):
				_pintar_casilla(str(Datos.casillas[l].get("base", ".")), p)  # el árbol se pinta luego, por filas; la copa que se pisa, al final (techo)
			else:
				_pintar_casilla(l, p)
			if exterior:
				_adornar(l, x, y, p)
				_perfilar(l, x, y, p)
	if not exterior:
		_pintar_salidas_interior(cam)
	HierbaViva.pintar(self, cam)  # la mata de hierba alta que se agita
	var grandes: Array = []  # [fila en la que se apoya, dibujo, rectángulo]
	var n_cosa := -1
	for o in mapa.get("objetos", []):
		n_cosa += 1
		var p := Vector2(o["x"], o["y"]) * T - cam
		if p.x < -19.0 * T or p.y < -T or p.x > pantalla.x + T or p.y > pantalla.y + 19.0 * T:
			continue  # lejos de la pantalla (el dibujo más grande mide 18 casillas): ni se mira
		var tipo := str(o.get("tipo", ""))
		if tipo == "invisible" or not objeto_visible(o) or str(o.get("oculto", "")) == "si":
			continue
		if is_same(o, _anda_cosa):
			p = _anda_pos - cam  # va de una casilla a otra
		var ruta := str(o.get("sprite", "casillas/cartel" if tipo == "cartel" else ("casillas/bolsa" if tipo == "objeto" else "")))
		var tex := Arte.textura(ruta)
		if int(o.get("fotogramas", 1)) == 2 and (Time.get_ticks_msec() / FOTOGRAMA_MS) % 2 == 1 and Arte.textura(ruta + "_b") != null:
			tex = Arte.textura(ruta + "_b")  # «fotogramas: 2»: alterna con el dibujo <sprite>_b (el buitre del nido da de comer al pollo)
		if is_same(o, _anda_cosa) and tex != null:
			# Anda: sus dos pasos alternando (piernas o patas) y, entre uno y otro, un punto más arriba.
			var n_paso := _fase(1.0 - _anda_f, _anda_n)
			if n_paso > 0:
				tex = Arte.paso(ruta, n_paso)
			else:
				p.y -= T / 16.0
		var vida: Dictionary = Vida.pinta(self, n_cosa, o)  # mundo vivo: se gira, respira, aletea o ha echado a volar
		if not vida.is_empty():
			if bool(vida["fuera"]):
				continue  # el pájaro anda volando: su sitio se ve vacío
			p += vida["mueve"]
			if bool(vida["b"]) and Arte.textura(ruta + "_b") != null:
				tex = Arte.textura(ruta + "_b")
			if int(vida["paso"]) > 0 and tex != null:
				tex = Arte.paso(ruta, int(vida["paso"]))  # va de paseo
		if tex != null:
			var rc := _rect_cosa(o, ruta, tex, p)
			if not rc.intersects(Rect2(Vector2.ZERO, pantalla)):
				continue  # fuera de la pantalla
			if (rc.size.x > T + 0.5 or rc.size.y > T + 0.5) and str(o.get("plano", "")) != "si":  # «plano: si» = pintado en el suelo (una rotonda)
				# Dibujo grande (una farola, una torre, la catedral): se pinta luego, por filas, para que el jugador pase por detrás.
				grandes.append([int(o["y"]), tex, rc])
			elif not vida.is_empty() and (bool(vida["espejo"]) or float(vida["alfa"]) < 1.0):
				if bool(vida["espejo"]):
					draw_set_transform(Vector2(rc.position.x * 2.0 + rc.size.x, 0.0), 0.0, Vector2(-1.0, 1.0))  # en espejo: mira al otro lado
				draw_texture_rect(tex, rc, false, Color(1.0, 1.0, 1.0, float(vida["alfa"])))
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
			else:
				draw_texture_rect(tex, rc, false)
		else:
			draw_rect(Rect2(p + Vector2(8, 4), Vector2(T - 16, T - 8)), Color("e6cfa3") if tipo == "cartel" else Color("8a5a9a"))
		if Misiones.marca(o) != "":
			# Aviso amarillo sobre la cabeza: tiene una misión que dar o se le puede entregar una.
			var c := p + Vector2(T / 2.0, -T * 0.22)
			draw_circle(c, T * 0.26, UI.TINTA)
			draw_circle(c, T * 0.2, UI.OCRE)
			draw_rect(Rect2(c + Vector2(-T * 0.04, -T * 0.13), Vector2(T * 0.08, T * 0.15)), UI.TINTA)
			draw_rect(Rect2(c + Vector2(-T * 0.04, T * 0.06), Vector2(T * 0.08, T * 0.07)), UI.TINTA)
	for f in fantasmas:
		var rf := str(f["o"].get("sprite", ""))
		var tf := Arte.textura(rf)
		if tf != null:
			grandes.append([int(f["o"]["y"]), tf, _rect_cosa(f["o"], rf, tf, Vector2(f["o"]["x"], f["o"]["y"]) * T - cam + f["mueve"]), float(f["alfa"])])
	# Las ovejas recogidas van detrás del jugador, por donde ha pasado.
	_pintar_seguidores(cam)
	Vida.pintar_sueltas(self, cam)  # mundo vivo: alimañas salvajes a la vista
	Juegos.pintar(self, cam)  # juegos de moverse: ovejas de la cañada, bellotas y jabalíes de la montanera
	load("res://codigo/guardianes.gd").pintar(self, cam)  # poderes de los guardianes: brillos, pasos ocultos y huellas
	# Árboles y jugador, de arriba abajo: lo de más abajo tapa a lo de más arriba.
	var pj := pos_visual - cam
	var fila_j := int(ceil(pos_visual.y / T - 0.001))
	var pintado := false
	grandes.sort_custom(func(a, b): return a[0] < b[0])
	var ig := 0
	while ig < grandes.size() and grandes[ig][0] < y0:
		_pintar_grande(grandes[ig])  # se apoyan por encima de la pantalla y asoman
		ig += 1
	for y in range(y0, y1 + 2):
		while ig < grandes.size() and grandes[ig][0] <= y:
			_pintar_grande(grandes[ig])
			ig += 1
		if exterior:
			for x in range(x0 - 1, x1 + 2):
				var c: Dictionary = Datos.casillas.get(_letra_vista(x, y), {})
				if not c.get("alto", false):
					continue
				var tex := _textura_alta(c, x, y)
				if tex == null:
					continue
				var grande: float = T * (1.3 + 0.12 * (_azar(x, y, 5) % 3))
				var kp: float = scale.x * UI.factor  # píxeles de pantalla por unidad del mapa
				if kp > 0.0 and tex != null:
					grande = maxf(1.0, roundf(grande * kp / tex.get_width())) * tex.get_width() / kp  # cada punto de la copa, un número entero de píxeles
				var base := Vector2(x, y) * T - cam + Vector2(T / 2.0, T)
				if tex.get_width() != tex.get_height():
					# Dibujo alto y estrecho (farola, palmera, estatua): a su tamaño, apoyado en su casilla.
					var tam := Vector2(tex.get_width(), tex.get_height()) * (T / 16.0)
					draw_texture_rect(tex, Rect2(base - Vector2(tam.x / 2.0, tam.y), tam), false)
				else:
					draw_texture_rect(tex, Rect2(base - Vector2(grande / 2.0, grande), Vector2(grande, grande)), false)
		if y == fila_j:
			_pintar_jugador(pj)
			pintado = true
	if not pintado:
		_pintar_jugador(pj)
	while ig < grandes.size():
		_pintar_grande(grandes[ig])  # se apoyan por debajo de la pantalla: tapan lo que haya
		ig += 1
	_pintar_polvo(cam)
	# La hierba alta tapa los pies
	if not moviendo and casilla(jx, jy).get("encuentro", false):
		var th := Arte.textura(str(casilla(jx, jy).get("sprite", "")))
		if th != null:
			var tw := th.get_size()
			draw_texture_rect_region(th, Rect2(pj + Vector2(0, T * 0.62), Vector2(T, T * 0.38)), Rect2(0, tw.y * 0.62, tw.x, tw.y * 0.38))
	_pintar_techo(cam, x0, y0, x1, y1, pj)
	if not mapa.get("interior", false) and Datos.es_de_noche():
		draw_rect(Rect2(Vector2.ZERO, pantalla), Color(0.04, 0.07, 0.28, 0.42))
	if bool(mapa.get("oscuro", false)):
		_pintar_oscuridad(pj)
	if _alerta != null:
		# «!» rojo: este entrenador acaba de ver al jugador (encima de las copas de los árboles, para que se vea siempre).
		var ca := Vector2(_alerta["x"], _alerta["y"]) * T - cam + Vector2(T / 2.0, -T * 0.3)
		draw_rect(Rect2(ca - Vector2(T * 0.24, T * 0.34), Vector2(T * 0.48, T * 0.68)), UI.TINTA)
		draw_rect(Rect2(ca - Vector2(T * 0.18, T * 0.28), Vector2(T * 0.36, T * 0.56)), UI.PAPEL)
		draw_rect(Rect2(ca + Vector2(-T * 0.05, -T * 0.21), Vector2(T * 0.1, T * 0.26)), UI.ROJO)
		draw_rect(Rect2(ca + Vector2(-T * 0.05, T * 0.11), Vector2(T * 0.1, T * 0.1)), UI.ROJO)
	Vida.pintar_avisos(self, cam)  # mundo vivo: el «!» de la alimaña que te acaba de ver
	Juegos.pintar_encima(self, cam)
	var rot := str(mapa.get("rotulo", ""))
	var tz := tipo_de_zona()
	if rot != "" and tz != "":
		rot += " · " + Datos.nombre_tipo(tz).to_upper()  # «SIERRA DE SAN PEDRO · PLANTA»
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE / scale)  # el rótulo no crece con el acercamiento del mapa
	var fijo: bool = principal != null and principal.panel != null and principal.panel.visible
	if _beta == "":
		_beta = (Version.corta() if Version.corta() != "" else "Versión beta") + " · " + Version.sello() if Nube.en_beta() else "-"
	if Nube.creador or _beta != "-":
		var letrero := "Modo creador" if Nube.creador else ""
		if _beta != "-":
			letrero += ("  ·  " if letrero != "" else "") + _beta
		UI.texto(self, Vector2(10, (pantalla.y - tapa) * scale.y - 30), letrero, 20, UI.PAPEL)
	_pintar_guia(cam, 112.0 if fijo or rotulo_t > 0.0 else 44.0)
	Revanchas.pintar(self, cam)  # bocadillo de los vencidos que piden la revancha
	load("res://codigo/reputacion.gd").pintar(self)  # el aviso pequeño de la reputación («+5 · Has contado aves»)
	if rot != "" and (rotulo_t > 0.0 or fijo):
		# Rótulo del sitio con el tema común (ui.gd): tarjeta clara, borde de tinta y sombra plana.
		var tam := 34
		var w := UI.ancho_t(rot, tam, 900) + 104
		UI.caja(self, Rect2(16, 16, w, 72), UI.TARJETA, 18.0, 5.0, 4.5)
		UI.sprite(self, Arte.textura("iconos/bellota"), Vector2(34, 28), 4.0)
		UI.texto_t(self, Vector2(88, 28), rot, tam, UI.T_TINTA, -1, HORIZONTAL_ALIGNMENT_LEFT, 900)
	_pintar_ahora_toca()
	Juegos.pintar_hud(self)  # juegos de moverse: «Intentos», el reloj y «Bellotas»
	if not _vuelo.is_empty():
		Vuelo.pintar(self, cam)
	if _fundido > 0.0:
		var vista := pantalla * scale
		draw_rect(Rect2(Vector2.ZERO, vista), Color(0.02, 0.03, 0.05, _fundido))
	if aviso_corto_t > 0.0 and aviso_corto != "":
		var ka := UI.u()
		var tam_a := int(round(13.0 * ka))
		var wa := UI.ancho_t(aviso_corto, tam_a, 800) + 28.0 * ka
		var va := Vector2(pantalla.x, pantalla.y - tapa) * scale
		var ra := Rect2((va.x - wa) / 2.0, va.y - 46.0 * ka, wa, 28.0 * ka)
		var aa := clampf(aviso_corto_t / 0.3, 0.0, 1.0)
		draw_style_box(UI._estilo(Color(UI.T_TINTA, aa), ra.size.y / 2.0, 0, UI.T_TINTA), ra)
		UI.texto_t(self, Vector2(ra.position.x, ra.get_center().y - tam_a * 0.7), aviso_corto, tam_a, Color(UI.TARJETA, aa), wa, HORIZONTAL_ALIGNMENT_CENTER, 800)
	if banda_t > 0.0 and not banda.is_empty():
		CartelSitio.pinta_banda(self, banda, Vector2(pantalla.x, pantalla.y - tapa) * scale, clampf(banda_t / 0.3, 0.0, 1.0))
	if _fundido > 0.0:
		var vista := pantalla * scale
		if _fundido_texto != "":
			var tf := 40
			UI.texto(self, Vector2((vista.x - UI.ancho_texto(_fundido_texto, tf)) / 2.0, vista.y / 2.0 - tf), _fundido_texto, tf, Color(UI.PAPEL, _fundido))
