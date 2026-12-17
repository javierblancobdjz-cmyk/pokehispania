extends Node
## Música y sonidos (autoload «Sonido»). Todo se sintetiza aquí, al vuelo: no hay ficheros de audio ni nada ajeno.
##  - Música: partituras de texto propias en sonido/partituras.json; cada voz (melodía, bajo, percusión) es una
##    onda de 8 bits que se monta la primera vez que hace falta y va en su propio reproductor, en bucle.
##  - Efectos cortos: recetas de más abajo (EFECTOS). Grito de cada alimaña: sale de su ficha (grito()).
##  - Qué música toca la decide sola, mirando en qué mapa se está y si hay combate (no hace falta llamarla).
##  - «Sonido: sí/no» (Menú) se guarda en el aparato (user://ajustes.json), no en la partida.
##  - En el navegador no suena nada hasta el primer toque o tecla. Sin ventana (--headless) no se monta nada.
## Para otros: Sonido.efecto("salto"), Sonido.musica("sierra") (fija una música; "" la suelta), Sonido.grito("hozon").

const FREC := 22050
const MUSICAS := ["ciudad", "campo", "sierra", "combate_salvaje", "combate_entrenador"]
const SEMITONO := {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}

## Efectos: tramos seguidos. dur en segundos; f0 -> f1 en Hz; onda: cuadrada, triangular, ruido o silencio;
## vol 0-1; ciclo de la cuadrada; cae: cuánto se apaga a lo largo del tramo (0 nada, 1 del todo).
const EFECTOS := {
	"ascensor_timbre": [  # el «din-don» del ascensor al llamarlo y al llegar
		{"dur": 0.14, "f0": 1320, "f1": 1320, "onda": "triangular", "vol": 0.42, "cae": 0.9},
		{"dur": 0.24, "f0": 990, "f1": 990, "onda": "triangular", "vol": 0.42, "cae": 0.95},
	],
	"ascensor_puertas": [  # las puertas que se cierran: un roce y un golpe sordo
		{"dur": 0.22, "f0": 2600, "f1": 900, "onda": "ruido", "vol": 0.16, "cae": 0.4},
		{"dur": 0.07, "f0": 150, "f1": 90, "onda": "triangular", "vol": 0.45, "cae": 0.9},
	],
	"timbre": [  # el timbre de la bici al montar: dos toques agudos
		{"dur": 0.07, "f0": 2350, "f1": 2350, "onda": "triangular", "vol": 0.5, "cae": 0.8},
		{"dur": 0.04, "f0": 2350, "f1": 2350, "onda": "triangular", "vol": 0.0, "cae": 0.0},
		{"dur": 0.16, "f0": 2350, "f1": 2300, "onda": "triangular", "vol": 0.5, "cae": 0.95},
	],
	"menu": [{"dur": 0.035, "f0": 990, "f1": 990, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.22, "cae": 0.8}],
	"charla": [  # ha llegado algo a la charla: dos notitas hacia arriba
		{"dur": 0.07, "f0": 784, "f1": 784, "onda": "triangular", "vol": 0.34, "cae": 0.6},
		{"dur": 0.13, "f0": 1175, "f1": 1175, "onda": "triangular", "vol": 0.34, "cae": 0.95},
	],
	"clic": [
		{"dur": 0.012, "f0": 6000, "f1": 3000, "onda": "ruido", "vol": 0.22, "cae": 0.6},
		{"dur": 0.03, "f0": 660, "f1": 520, "onda": "triangular", "vol": 0.5, "cae": 0.9},
	],
	"golpe": [
		{"dur": 0.05, "f0": 5200, "f1": 1800, "onda": "ruido", "vol": 0.5, "cae": 0.5},
		{"dur": 0.11, "f0": 190, "f1": 70, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.45, "cae": 0.9},
	],
	"captura": [
		{"dur": 0.07, "f0": 523, "f1": 523, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.32, "cae": 0.3},
		{"dur": 0.07, "f0": 659, "f1": 659, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.32, "cae": 0.3},
		{"dur": 0.07, "f0": 784, "f1": 784, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.32, "cae": 0.3},
		{"dur": 0.24, "f0": 1047, "f1": 1047, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.34, "cae": 0.9},
	],
	"red_lanza": [  # la red sale de la mano: un soplo que sube
		{"dur": 0.22, "f0": 300, "f1": 900, "onda": "ruido", "vol": 0.18, "cae": 0.6},
	],
	"red_cae": [  # cae encima: plomos que golpean el suelo
		{"dur": 0.05, "f0": 180, "f1": 120, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.24, "cae": 0.9},
		{"dur": 0.04, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0},
		{"dur": 0.05, "f0": 160, "f1": 110, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.2, "cae": 0.9},
	],
	"red_meneo": [  # la alimaña forcejea: roce de cuerdas
		{"dur": 0.09, "f0": 700, "f1": 400, "onda": "ruido", "vol": 0.14, "cae": 0.7},
		{"dur": 0.06, "f0": 220, "f1": 160, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.16, "cae": 0.9},
	],
	"red_zafa": [  # se suelta: un tirón hacia arriba y cae
		{"dur": 0.08, "f0": 400, "f1": 900, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.24, "cae": 0.3},
		{"dur": 0.16, "f0": 700, "f1": 250, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.22, "cae": 0.9},
	],
	"nivel": [
		{"dur": 0.08, "f0": 392, "f1": 392, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.32, "cae": 0.2},
		{"dur": 0.08, "f0": 494, "f1": 494, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.32, "cae": 0.2},
		{"dur": 0.08, "f0": 587, "f1": 587, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.32, "cae": 0.2},
		{"dur": 0.08, "f0": 784, "f1": 784, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.32, "cae": 0.2},
		{"dur": 0.05, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.3, "f0": 1175, "f1": 1175, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.34, "cae": 0.9},
	],
	"choque": [{"dur": 0.07, "f0": 150, "f1": 70, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.26, "cae": 0.9}],  # golpecito sordo al empujar contra algo
	"balido": [  # la oveja que te roza en la cañada: un «beee» que tiembla y cae
		{"dur": 0.42, "f0": 470, "f1": 400, "onda": "triangular", "vol": 0.42, "cae": 0.7, "vib": 13, "hondo": 0.09},
	],
	"salto": [{"dur": 0.13, "f0": 280, "f1": 760, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.3, "cae": 0.6}],
	"aleteo": [  # Volar: tres golpes de ala, cada uno un soplo de aire que sube y se apaga
		{"dur": 0.12, "f0": 900, "f1": 2600, "onda": "ruido", "vol": 0.3, "cae": 0.8},
		{"dur": 0.08, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.12, "f0": 1000, "f1": 2800, "onda": "ruido", "vol": 0.3, "cae": 0.8},
		{"dur": 0.08, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.16, "f0": 1100, "f1": 3200, "onda": "ruido", "vol": 0.26, "cae": 1.0},
	],
	"alerta": [
		{"dur": 0.06, "f0": 988, "f1": 988, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.34, "cae": 0.2},
		{"dur": 0.03, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.16, "f0": 1319, "f1": 1319, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.34, "cae": 0.8},
	],
	"hierba": [
		{"dur": 0.06, "f0": 7000, "f1": 4000, "onda": "ruido", "vol": 0.2, "cae": 0.9},
		{"dur": 0.05, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.07, "f0": 6000, "f1": 3500, "onda": "ruido", "vol": 0.24, "cae": 0.9},
		{"dur": 0.04, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.09, "f0": 7500, "f1": 3000, "onda": "ruido", "vol": 0.18, "cae": 1.0},
	],
	# Puertas de los edificios (15-12, sonidos propios): al entrar, el pestillo y la bisagra que sube; al salir, la
	# bisagra que baja y el golpe sordo de la hoja al cerrarse.
	# El cencerro del manso en el jaral (16-12): «to-lón», de lejos a cerca según se avanza por la senda buena.
	"cencerro_lejos": [
		{"dur": 0.18, "f0": 784, "f1": 770, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.1, "cae": 0.85, "vib": 9, "hondo": 0.01},
		{"dur": 0.06, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.3, "f0": 587, "f1": 575, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.1, "cae": 0.95, "vib": 9, "hondo": 0.01},
	],
	"cencerro_medio": [
		{"dur": 0.18, "f0": 784, "f1": 770, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.2, "cae": 0.85, "vib": 9, "hondo": 0.01},
		{"dur": 0.06, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.3, "f0": 587, "f1": 575, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.2, "cae": 0.95, "vib": 9, "hondo": 0.01},
	],
	"cencerro_cerca": [
		{"dur": 0.18, "f0": 784, "f1": 770, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.34, "cae": 0.85, "vib": 9, "hondo": 0.01},
		{"dur": 0.06, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.3, "f0": 587, "f1": 575, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.34, "cae": 0.95, "vib": 9, "hondo": 0.01},
	],
	"puerta_abre": [
		{"dur": 0.02, "f0": 4200, "f1": 2200, "onda": "ruido", "vol": 0.26, "cae": 0.7},
		{"dur": 0.16, "f0": 210, "f1": 330, "onda": "triangular", "vol": 0.4, "cae": 0.5, "vib": 22, "hondo": 0.06},
	],
	"puerta_cierra": [
		{"dur": 0.1, "f0": 300, "f1": 200, "onda": "triangular", "vol": 0.34, "cae": 0.4, "vib": 22, "hondo": 0.06},
		{"dur": 0.03, "f0": 3000, "f1": 900, "onda": "ruido", "vol": 0.4, "cae": 0.5},
		{"dur": 0.09, "f0": 120, "f1": 60, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.4, "cae": 0.9},
	],
	"revancha": [
		{"dur": 0.08, "f0": 659, "f1": 659, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.3, "cae": 0.2},
		{"dur": 0.02, "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0, "cae": 0.0},
		{"dur": 0.18, "f0": 784, "f1": 932, "onda": "cuadrada", "ciclo": 0.25, "vol": 0.3, "cae": 0.7},
	],
	# La campana nueva de Espantaperros (15-12, sonido propio): el golpe del badajo y dos notas largas que se apagan.
	"campana": [
		{"dur": 0.02, "f0": 2600, "f1": 1400, "onda": "ruido", "vol": 0.3, "cae": 0.6},
		{"dur": 0.5, "f0": 784, "f1": 780, "onda": "triangular", "vol": 0.5, "cae": 1.0, "vib": 6, "hondo": 0.02},
		{"dur": 0.7, "f0": 523, "f1": 520, "onda": "triangular", "vol": 0.4, "cae": 1.0, "vib": 5, "hondo": 0.03},
	],
	"perras": [
		{"dur": 0.05, "f0": 1319, "f1": 1319, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.26, "cae": 0.2},
		{"dur": 0.2, "f0": 1760, "f1": 1760, "onda": "cuadrada", "ciclo": 0.5, "vol": 0.26, "cae": 1.0},
	],
}

var activo := true          ## «Sonido: sí/no»
var ruta_ajustes := "user://ajustes.json"  ## "" = ni se lee ni se guarda (las pruebas)
var sin_aparato := false    ## sin ventana: no hay altavoz, no se monta ni se reproduce nada
var exige_toque := false    ## navegador: nada suena hasta el primer toque o tecla
var tocado := false
var partituras := {}
var sonando := ""           ## música que suena (o sonaría) ahora
var pedida := ""            ## música que toca según el mapa y el combate
var fijada := ""            ## música pedida a mano con musica(); manda sobre la del mapa
var cuenta := {}            ## cuántas veces se ha pedido cada efecto (para las pruebas)
var ultimo_efecto := ""
var ultimo_grito := ""

var _pistas := {}           ## nombre -> [AudioStreamWAV por voz] (ya montadas)
var _montando := ""         ## pista que se está montando a ratos
var _efectos := {}          ## nombre -> AudioStreamWAV
var _gritos := {}
var _tramos := {}           ## trozos de onda ya hechos: clave -> PackedByteArray
var _golpes := {}           ## bombo, caja y plato ya hechos, por volumen
var _voces: Array = []      ## reproductores de la música (uno por voz)
var _cortos: Array = []     ## reproductores de efectos
var _k_corto := 0
var _nivel := 0.0           ## 0-1: volumen de la música ahora (sube y baja poco a poco al cambiar)
var _azar := RandomNumberGenerator.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	sin_aparato = DisplayServer.get_name() == "headless"
	exige_toque = OS.has_feature("web")
	if Partida.args.has("prueba"):
		ruta_ajustes = ""  # las pruebas no tocan los ajustes del aparato
	var f := FileAccess.open("res://sonido/partituras.json", FileAccess.READ)
	if f != null:
		var d = JSON.parse_string(f.get_as_text())
		if d is Dictionary:
			partituras = d
	leer_ajustes()
	if sin_aparato:
		return
	for i in 3:
		var p := AudioStreamPlayer.new()
		p.volume_db = -60.0
		add_child(p)
		_voces.append(p)
	for i in 4:
		var p := AudioStreamPlayer.new()
		p.volume_db = linear_to_db(clampf(float(partituras.get("volumen_efectos", 0.7)), 0.05, 1.0))
		add_child(p)
		_cortos.append(p)

func _exit_tree() -> void:
	for p in _voces + _cortos:
		p.stop()
		p.stream = null

# ---------------------------------------------------------------- lo que usan los demás

## ¿Puede sonar algo ahora mismo?
func puede_sonar() -> bool:
	return activo and (tocado or not exige_toque)

## Efecto corto. Si el nombre no existe o el sonido está quitado, no pasa nada.
func efecto(nombre: String) -> void:
	if not EFECTOS.has(nombre):
		return
	ultimo_efecto = nombre
	cuenta[nombre] = int(cuenta.get(nombre, 0)) + 1
	if sin_aparato or not puede_sonar():
		return
	_tocar(onda_efecto(nombre))

## Sonido propio de una alimaña (al aparecer en combate).
func grito(especie: String) -> void:
	if not Datos.alimanas.has(especie):
		return
	ultimo_grito = especie
	cuenta["grito"] = int(cuenta.get("grito", 0)) + 1
	if sin_aparato or not puede_sonar():
		return
	_tocar(onda_grito(especie))

## Todas las músicas que hay en las partituras: las cinco de siempre (MUSICAS) y, detrás, las de comarca (14-12).
func nombres_musicas() -> Array:
	var r: Array = MUSICAS.duplicate()
	for m in partituras.get("musicas", {}):
		if not r.has(str(m)):
			r.append(str(m))
	return r

## Fija una música a mano (una de las partituras). "" la suelta y vuelve a mandar el mapa.
func musica(nombre: String) -> void:
	fijada = nombre if nombres_musicas().has(nombre) else ""

## Tecla o botón: en un menú abierto, las flechas hacen el «paso de menú».
func tecla(a: String, en_menu: bool) -> void:
	if en_menu and a in ["arriba", "abajo", "izquierda", "derecha"]:
		efecto("menu")

func texto_menu() -> String:
	return "Sonido: sí" if activo else "Sonido: no"

## Mete (o pone al día) la opción «Sonido: sí/no» en la lista del menú, detrás de «Aviso de misión».
func poner_en_menu(opciones: Array) -> void:
	for i in opciones.size():
		if str(opciones[i]).begins_with("Sonido: "):
			opciones[i] = texto_menu()
			return
	var k := opciones.size()
	for i in opciones.size():
		if str(opciones[i]).begins_with("Aviso de misión"):
			k = i + 1
	opciones.insert(k, texto_menu())

func alternar() -> void:
	poner(not activo)

func poner(si: bool) -> void:
	activo = si
	guardar_ajustes()
	if not activo:
		_callar()
	else:
		efecto("menu")

## Qué música le toca a un mapa: la de la lista «zonas» de las partituras o, si no sale, por lo que tiene.
func zona_de(mapa_id: String, mapa: Dictionary = {}) -> String:
	var zonas: Dictionary = partituras.get("zonas", {})
	for z in zonas:
		if (zonas[z] as Array).has(mapa_id):
			return str(z)
	if mapa.is_empty():
		mapa = Datos.mapa(mapa_id)
	if bool(mapa.get("oscuro", false)):
		return "sierra"
	if bool(mapa.get("interior", false)) or (mapa.get("encuentros", {}) as Dictionary).is_empty():
		return "ciudad"
	return "campo"

# ---------------------------------------------------------------- ajustes

func leer_ajustes() -> void:
	if ruta_ajustes == "" or not FileAccess.file_exists(ruta_ajustes):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(ruta_ajustes))
	if d is Dictionary and typeof(d.get("sonido")) == TYPE_BOOL:
		activo = d["sonido"]

func guardar_ajustes() -> void:
	if ruta_ajustes == "":
		return
	var f := FileAccess.open(ruta_ajustes, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify({"sonido": activo}))
		f.close()

# ---------------------------------------------------------------- director: qué suena y cuándo

func _input(ev: InputEvent) -> void:
	if not tocado and (ev is InputEventKey or ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.is_pressed():
		tocado = true

## La música que toca ahora: la de combate si hay uno abierto; si no, la del mapa; en el título, ninguna.
func _toca_ahora() -> String:
	var P = get_tree().current_scene
	if P == null or P.get("pila") == null or P.get("mundo") == null:
		return ""
	var en_combate := ""
	for n in P.pila:
		var guion = n.get_script()
		var ruta: String = guion.resource_path if guion != null else ""
		if ruta.ends_with("/combate.gd"):
			en_combate = "combate_salvaje" if bool(n.get("salvaje")) else "combate_entrenador"
		elif ruta.ends_with("/combate_red.gd"):
			en_combate = "combate_entrenador"
	if fijada != "":
		return fijada
	if en_combate != "":
		return en_combate
	if not P.mundo.visible or str(P.mundo.mapa_id) == "":
		return ""
	return zona_de(str(P.mundo.mapa_id), P.mundo.mapa)

func _process(delta: float) -> void:
	pedida = _toca_ahora()
	if sin_aparato:
		sonando = pedida if puede_sonar() else ""
		return
	var quiero := pedida if puede_sonar() else ""
	if quiero == sonando:
		if sonando != "" and _nivel < 1.0:
			_nivel = minf(1.0, _nivel + delta / 0.6)  # entra poco a poco
			_poner_volumen()
		return
	# Cambio de música: la que suena se apaga poco a poco y, mientras, se monta la nueva.
	if quiero != "" and not _pistas.has(quiero) and _montando == "":
		_montar_a_ratos(quiero)
	if sonando != "" and _nivel > 0.0:
		_nivel = maxf(0.0, _nivel - delta / 0.35)
		_poner_volumen()
		return
	if quiero != "" and not _pistas.has(quiero):
		return  # aún se está montando
	for p in _voces:
		p.stop()
	sonando = quiero
	_nivel = 0.0
	_poner_volumen()
	if quiero == "":
		return
	var ondas: Array = _pistas[quiero]
	for i in _voces.size():
		if i < ondas.size():
			_voces[i].stream = ondas[i]
			_voces[i].play()

func _poner_volumen() -> void:
	var tope := clampf(float(partituras.get("volumen_musica", 0.5)), 0.05, 1.0)
	var db := linear_to_db(maxf(0.001, tope * _nivel * _nivel))
	for p in _voces:
		p.volume_db = db

func _callar() -> void:
	for p in _voces + _cortos:
		p.stop()
	sonando = ""
	_nivel = 0.0

func _tocar(onda: AudioStreamWAV) -> void:
	if onda == null or _cortos.is_empty():
		return
	var p: AudioStreamPlayer = _cortos[_k_corto]
	_k_corto = (_k_corto + 1) % _cortos.size()
	p.stream = onda
	p.play()

# ---------------------------------------------------------------- síntesis

func _onda(datos: PackedByteArray, bucle: bool) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_8_BITS
	w.mix_rate = FREC
	w.stereo = false
	w.data = datos
	if bucle:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = datos.size()
	return w

## Onda hecha muestra a muestra a partir de tramos (los efectos y los gritos: son cortos).
func sintetizar(tramos: Array) -> PackedByteArray:
	var out := PackedByteArray()
	var fase := 0.0
	var ruido := 0.0
	_azar.seed = 20261214
	for t in tramos:
		var n := int(float(t["dur"]) * FREC)
		var ini := out.size()
		out.resize(ini + n)  # lo nuevo queda a cero: silencio
		var onda := str(t["onda"])
		if onda == "silencio" or n <= 0:
			continue
		var f0 := float(t["f0"])
		var f1 := float(t["f1"])
		var vol := float(t["vol"]) * 127.0
		var cae := float(t.get("cae", 0.0))
		var ciclo := float(t.get("ciclo", 0.5))
		var vib := float(t.get("vib", 0.0))    # vibrato: veces por segundo
		var hondo := float(t.get("hondo", 0.0))  # y cuánto sube y baja (parte de la nota)
		var borde := mini(40, n / 4)             # entrada y salida sin chasquido
		for i in n:
			var x := float(i) / n
			var f := lerpf(f0, f1, x)
			if vib > 0.0:
				f *= 1.0 + hondo * sin(TAU * vib * i / FREC)
			var antes := fase
			fase = fmod(fase + f / FREC, 1.0)
			var v := 0.0
			match onda:
				"cuadrada":
					v = 1.0 if fase < ciclo else -1.0
				"triangular":
					v = 4.0 * absf(fase - 0.5) - 1.0
				_:
					if fase < antes:  # ruido: un valor nuevo cada vuelta (f0 alto = siseo; bajo = ronco)
						ruido = _azar.randf_range(-1.0, 1.0)
					v = ruido
			var a := vol * (1.0 - cae * x)
			if i < borde:
				a *= float(i) / borde
			elif i > n - borde:
				a *= float(n - i) / borde
			out[ini + i] = int(v * a) & 0xFF
	return out

func onda_efecto(nombre: String) -> AudioStreamWAV:
	if not EFECTOS.has(nombre):
		return null
	if not _efectos.has(nombre):
		_efectos[nombre] = _onda(sintetizar(EFECTOS[nombre]), false)
	return _efectos[nombre]

## El grito de cada alimaña sale de su ficha: las grandes (más vida) suenan graves y las pequeñas agudas;
## el nombre decide el dibujo del sonido (cuántos golpes de voz, si sube o baja, si tiembla). La cría, la joven
## y la adulta de una misma familia no suenan igual porque cambian de nombre y de tamaño.
func receta_grito(especie: String) -> Array:
	var f: Dictionary = Datos.alimanas.get(especie, {})
	var r := RandomNumberGenerator.new()
	r.seed = hash("grito:" + especie)
	var base := clampf(1150.0 - float(f.get("vida", 50)) * 9.0, 190.0, 900.0) * r.randf_range(0.88, 1.14)
	var onda := "cuadrada" if r.randf() < 0.75 else "triangular"
	var ciclo: float = [0.5, 0.25, 0.125][r.randi() % 3]
	var vol := 0.32 if onda == "cuadrada" else 0.5
	var tramos: Array = []
	match r.randi() % 5:
		0:  # un chillido que cae
			tramos.append({"dur": r.randf_range(0.2, 0.3), "f0": base * 1.5, "f1": base * 0.7, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.7})
		1:  # sube y baja
			tramos.append({"dur": r.randf_range(0.09, 0.14), "f0": base, "f1": base * 1.6, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.1})
			tramos.append({"dur": r.randf_range(0.14, 0.2), "f0": base * 1.6, "f1": base * 0.8, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.8})
		2:  # dos golpes de voz
			tramos.append({"dur": 0.08, "f0": base * 1.2, "f1": base, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.5})
			tramos.append({"dur": r.randf_range(0.04, 0.07), "f0": 0, "f1": 0, "onda": "silencio", "vol": 0.0})
			tramos.append({"dur": r.randf_range(0.12, 0.18), "f0": base * 1.3, "f1": base * 0.85, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.8})
		3:  # un trino que tiembla
			tramos.append({"dur": r.randf_range(0.24, 0.34), "f0": base * 1.1, "f1": base * 1.25, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.7, "vib": r.randf_range(14.0, 26.0), "hondo": 0.12})
		_:  # un gruñido ronco y una nota
			tramos.append({"dur": r.randf_range(0.08, 0.12), "f0": base * 2.2, "f1": base * 1.4, "onda": "ruido", "vol": 0.3, "cae": 0.5})
			tramos.append({"dur": r.randf_range(0.14, 0.2), "f0": base * 0.9, "f1": base * 0.6, "onda": onda, "ciclo": ciclo, "vol": vol, "cae": 0.8})
	return tramos

func onda_grito(especie: String) -> AudioStreamWAV:
	if not _gritos.has(especie):
		_gritos[especie] = _onda(sintetizar(receta_grito(especie)), false)
	return _gritos[especie]

## Frecuencia de una nota escrita («A4» = 440 Hz, «C#5», «Bb2»). 0 si es un silencio o no se entiende.
func frecuencia(nota: String) -> float:
	if nota.length() < 2 or not SEMITONO.has(nota[0]):
		return 0.0
	var st: int = SEMITONO[nota[0]]
	var resto := nota.substr(1)
	if resto.begins_with("#"):
		st += 1
		resto = resto.substr(1)
	elif resto.begins_with("b"):
		st -= 1
		resto = resto.substr(1)
	if not resto.is_valid_int():
		return 0.0
	if int(resto) < 0 or int(resto) > 8:
		push_warning("Partitura: octava imposible en «%s»" % nota)  # una errata («C32») colgaba el montaje
		return 0.0
	return 440.0 * pow(2.0, (st - 9 + (int(resto) - 4) * 12) / 12.0)

## Las notas de una voz, seguidas: [[nota, negras], ...]
func notas_de(voz: Dictionary) -> Array:
	var r: Array = []
	for compas in voz.get("compases", []):
		for trozo in str(compas).split(" ", false):
			var veces := 1
			var p := trozo.split("*")
			if p.size() == 2 and p[1].is_valid_int():
				veces = int(p[1])
			var q := p[0].split(":")
			if q.size() != 2 or not q[1].is_valid_float():
				push_warning("Partitura: no se entiende «%s»" % trozo)
				continue
			for k in veces:
				r.append([q[0], float(q[1])])
	return r

## Negras que suma una voz.
func negras_de(voz: Dictionary) -> float:
	var t := 0.0
	for n in notas_de(voz):
		t += float(n[1])
	return t

## Un trozo de onda con un número entero de vueltas (o casi), para repetirlo: así una nota larga cuesta poco.
func _tramo(f: float, onda: String, ciclo: float, amp: int) -> PackedByteArray:
	var clave := "%s:%.2f:%.3f:%d" % [onda, f, ciclo, amp]
	if _tramos.has(clave):
		return _tramos[clave]
	var periodo := FREC / f
	var mejor := 1
	var error := 9.0
	for k in range(1, 17):
		var largo := k * periodo
		if largo > 420.0 and k > 1:
			break
		var e := absf(largo - roundf(largo)) / largo
		if largo >= 90.0 and e < error - 0.00001:
			error = e
			mejor = k
	var n := int(roundf(mejor * periodo))
	var out := PackedByteArray()
	out.resize(n)
	for i in n:
		var fase := fmod(float(i) * mejor / n, 1.0)
		var v := (1.0 if fase < ciclo else -1.0) if onda == "cuadrada" else 4.0 * absf(fase - 0.5) - 1.0
		out[i] = int(v * amp) & 0xFF
	_tramos[clave] = out
	return out

## Bombo, caja y plato de la percusión.
func _golpe(cual: String, vol: float) -> PackedByteArray:
	var clave := "%s:%.2f" % [cual, vol]
	if not _golpes.has(clave):
		var receta: Array = []
		match cual:
			"b":
				receta = [{"dur": 0.12, "f0": 160, "f1": 45, "onda": "triangular", "vol": minf(1.0, vol * 2.6), "cae": 0.9}]
			"c":
				receta = [{"dur": 0.09, "f0": 4200, "f1": 2400, "onda": "ruido", "vol": vol, "cae": 1.0}]
			_:
				receta = [{"dur": 0.035, "f0": 9000, "f1": 9000, "onda": "ruido", "vol": vol * 0.7, "cae": 1.0}]
		_golpes[clave] = sintetizar(receta)
	return _golpes[clave]

## La onda entera de una voz: n muestras exactas.
func _montar_voz(voz: Dictionary, por_negra: float, total: int) -> PackedByteArray:
	var out := PackedByteArray()
	var onda := str(voz.get("onda", "cuadrada"))
	var vol := float(voz.get("vol", 0.3))
	var ciclo := float(voz.get("ciclo", 0.5))
	var corte := clampf(float(voz.get("corte", 0.9)), 0.1, 1.0)
	var negras := 0.0
	for n in notas_de(voz):
		var ini := int(roundf(negras * por_negra))
		negras += float(n[1])
		var fin := mini(total, int(roundf(negras * por_negra)))
		if out.size() != ini:
			out.resize(ini)
		if fin <= ini:
			continue
		var nota := str(n[0])
		if onda == "ruido":
			if nota != "-":
				var g := _golpe(nota, vol)
				out.append_array(g.slice(0, mini(g.size(), fin - ini)))
		else:
			var f := frecuencia(nota)
			if f > 0.0:
				# Cuatro escalones de volumen, de más a menos (como los chips viejos), y un respiro al final.
				var suena := int((fin - ini) * corte)
				var a := mini(suena, int(0.04 * FREC))
				var b := mini(suena - a, int(0.09 * FREC))
				var c := (suena - a - b) / 2
				var largos := [a, b, c, suena - a - b - c]
				var fuerza := [1.0, 0.78, 0.62, 0.5]
				for k in 4:
					if largos[k] <= 0:
						continue
					var t := _tramo(f, onda, ciclo, int(vol * fuerza[k] * 127.0))
					var cabe := int(largos[k] / t.size()) * t.size()  # vueltas enteras: sin chasquido al cambiar de escalón
					if cabe <= 0:
						continue
					var trozo := t.duplicate()
					while trozo.size() < cabe:
						trozo.append_array(trozo)
					trozo.resize(cabe)
					out.append_array(trozo)
		out.resize(fin)  # lo que falte hasta la nota siguiente, silencio
	out.resize(total)
	return out

## Monta una música entera (todas sus voces) de una vez. Devuelve [AudioStreamWAV por voz]; [] si no existe.
func pista(nombre: String) -> Array:
	if _pistas.has(nombre):
		return _pistas[nombre]
	var m: Dictionary = partituras.get("musicas", {}).get(nombre, {})
	var voces: Array = m.get("voces", [])
	if voces.is_empty():
		return []
	var por_negra := 60.0 / float(m.get("tempo", 120)) * FREC
	var total := int(roundf(negras_de(voces[0]) * por_negra))
	var ondas: Array = []
	for v in voces:
		ondas.append(_onda(_montar_voz(v, por_negra, total), true))
	_pistas[nombre] = ondas
	return ondas

## Lo mismo, pero una voz por cuadro, para que el juego no dé un tirón al cambiar de zona por primera vez.
func _montar_a_ratos(nombre: String) -> void:
	_montando = nombre
	var m: Dictionary = partituras.get("musicas", {}).get(nombre, {})
	var voces: Array = m.get("voces", [])
	var ondas: Array = []
	if not voces.is_empty():
		var por_negra := 60.0 / float(m.get("tempo", 120)) * FREC
		var total := int(roundf(negras_de(voces[0]) * por_negra))
		for v in voces:
			ondas.append(_onda(_montar_voz(v, por_negra, total), true))
			await get_tree().process_frame
	_pistas[nombre] = ondas
	_montando = ""

## Las voces de una música mezcladas en una sola onda (solo para sacar muestras que se puedan oír fuera del juego).
func mezcla(nombre: String) -> AudioStreamWAV:
	var ondas := pista(nombre)
	if ondas.is_empty():
		return null
	var n: int = ondas[0].data.size()
	var out := PackedByteArray()
	out.resize(n)
	for i in n:
		var s := 0
		for o in ondas:
			var b: int = o.data[i]
			s += b - 256 if b > 127 else b
		out[i] = clampi(s, -127, 127) & 0xFF
	return _onda(out, false)
