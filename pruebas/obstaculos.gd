extends Node
## Prueba de obstáculos: en todos los mapas, lo que parece sólido lo es.
## Uso: godot --headless --path . -- --prueba=res://pruebas/obstaculos.gd --guardado=<copia de la partida que deja humo.gd>
##  - cada persona, cartel o cosa que se ve (contenedores, vallas, cadenas, bolsas...) tapa su casilla, con cualquier bandera;
##  - las casillas con dibujo de obstáculo (bancos, fuente, piedras, tapias, rejas...) no se pisan;
##  - los adornos que salen solos sobre casillas que se pisan son solo cosas planas (matas y flores).
## Solo el modo «fantasma» del perfil de creador atraviesa cosas, y es a propósito.

const PLANOS := ["casillas/mata", "casillas/flor_blanca", "casillas/flor_rosa", "casillas/flor_amarilla"]
const DIBUJOS_SOLIDOS := ["banco", "fuente", "granito", "tapia", "reja", "soportal", "valla", "tobogan", "columpio", "mesa", "cama", "estanteria", "encina", "pino", "alcornoque", "arbusto", "muralla", "torre", "almenas", "torre_nido", "columnas", "presa", "huerta", "muro", "tejado", "ventana", "pared", "cueva_pared"]

var P
var M
var fallos := 0

func ok(c: bool, t: String) -> void:
	print(("OK     " if c else "FALLO  ") + t)
	if not c:
		fallos += 1

func _ready() -> void:
	P = get_parent()
	_correr.call_deferred()

func _correr() -> void:
	for i in 5:
		await get_tree().process_frame
	P.pulsar("aceptar")  # Continuar
	for i in 5:
		await get_tree().process_frame
	M = P.mundo
	ok(not (Nube.creador and bool(Partida.datos.get("fantasma", false))), "la prueba no va en modo fantasma")
	# ---- casillas
	var mal: Array = []
	for l in Datos.casillas:
		if not Datos.casillas[l] is Dictionary:
			continue  # la nota «_leeme»
		var c: Dictionary = Datos.casillas[l]
		var dibujo := str(c.get("sprite", "")).get_file()
		if DIBUJOS_SOLIDOS.has(dibujo) and not c.get("solido", false):
			mal.append("%s (%s)" % [l, dibujo])
	ok(mal.is_empty(), "las casillas con dibujo de obstáculo no se pisan %s" % str(mal))
	mal = []
	for l in Datos.casillas:
		if not Datos.casillas[l] is Dictionary:
			continue  # la nota «_leeme»
		var c: Dictionary = Datos.casillas[l]
		if c.get("solido", false):
			continue
		for a in c.get("adornos", []):
			if not PLANOS.has(str(a.get("sprite", ""))):
				mal.append("%s: %s" % [l, a.get("sprite", "")])
	ok(mal.is_empty(), "sobre las casillas que se pisan solo salen adornos planos (matas y flores) %s" % str(mal))
	# ---- cosas de todos los mapas
	var mapas: Array = []
	var d := DirAccess.open("res://datos/mapas")
	for f in d.get_files():
		if f.ends_with(".json"):
			mapas.append(f.get_basename())
	mapas.sort()
	var guardadas: Dictionary = Partida.datos["banderas"].duplicate(true)
	var cosas := 0
	mal = []
	for id in mapas:
		M.cargar_mapa(id, 0, 0, "abajo")
		for o in M.mapa.get("objetos", []):
			if str(o.get("oculto", "")) == "si" or str(o.get("aparece", "")) == "encuentro":
				continue  # escondido a propósito (o sale solo como encuentro de la hierba: el Viejo del Risco): no se ve ni estorba
			# Las banderas justas para que esta cosa esté: así se prueban también las que salen más adelante.
			Partida.datos["banderas"] = {}
			if o.has("si_bandera"):
				Partida.poner_bandera(str(o["si_bandera"]))
			# Y la hora justa, si solo está a ciertas horas («hora: crepusculo», el Viejo del Risco).
			# Un guardián (15-12) pide además la búsqueda abierta, reputación y sus misiones (codigo/guardianes.gd).
			if o.has("guardian"):
				Partida.poner_bandera("guardianes_abierta")
				Partida.datos["reputacion"] = 100
				for b in load("res://codigo/guardianes.gd").de(str(o["guardian"])).get("necesita", []):
					Partida.poner_bandera(str(b))
			Datos._hora_forzada = {"crepusculo": 7, "no_crepusculo": 12, "amanecer": 7, "no_amanecer": 12}.get(str(o.get("hora", "")), -1)
			if not M.objeto_visible(o):
				mal.append("%s %d,%d no se puede hacer aparecer" % [id, o["x"], o["y"]])
				continue
			cosas += 1
			if str(o.get("pisable", "")) == "si":
				continue  # cuelga del techo y se pasa por debajo (la lámpara de la Catedral, 16-12)
			if M.transitable(int(o["x"]), int(o["y"])):
				mal.append("%s %d,%d (%s) se atraviesa" % [id, o["x"], o["y"], str(o.get("sprite", o.get("tipo", "")))])
	Partida.datos["banderas"] = guardadas
	Datos._hora_forzada = -1
	ok(mal.is_empty() and cosas > 100, "las %d personas, carteles y cosas de los %d mapas tapan su casilla %s" % [cosas, mapas.size(), str(mal)])
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit()
