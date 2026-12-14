extends Node
## El reloj del juego (autoload «Tiempo», D-POKEHISPANIA-TIEMPO-POR-PASOS, 14-12). El tiempo se mide en PASOS andados
## (Partida.datos["pasos"], que ya contaba Mundo). Un solo sitio para preguntar la hora y para apuntar cuándo pasó algo:
##   Tiempo.ahora()          pasos que lleva la partida
##   Tiempo.apuntar(marca)   apunta «ahora» con ese nombre (en las banderas de la partida, como «rev_<id>» de las revanchas)
##   Tiempo.pasados(marca)   pasos andados desde entonces (un número enorme si no está apuntada: lo de antes no espera)
##   Tiempo.pasar(n)         el tiempo pasa sin andar (un desmayo, el botón del modo creador)
## Lo usan las revanchas («rev_<id>»), las misiones que se recargan («mis_<id>»: cuándo se cumplió) y el despertar
## tras perder un combate. Números y frases: datos/tiempo.json.

const MUCHO := 999999

var cfg := {}

func _ready() -> void:
	var d = Datos.leer_json("tiempo.json")
	cfg = d if d is Dictionary else {}

func ahora() -> int:
	return int(Partida.datos.get("pasos", 0))

func apuntada(marca: String) -> bool:
	return (Partida.datos["banderas"] as Dictionary).has(marca)

func apuntar(marca: String) -> void:
	Partida.datos["banderas"][marca] = ahora()

func pasados(marca: String) -> int:
	if not apuntada(marca):
		return MUCHO
	return ahora() - int(Partida.datos["banderas"][marca])

func pasar(n: int) -> void:
	Partida.datos["pasos"] = ahora() + maxi(0, n)

func numero(clave: String, por_defecto: int) -> int:
	return int(cfg.get(clave, por_defecto))

func texto(clave: String, por_defecto: String) -> String:
	return str(cfg.get(clave, por_defecto))

# ---------------------------------------------------------------- despertar tras perder

## Quien cura en ese mapa (una persona con «guion: curar»), o {} si nadie.
func _quien_cuida(id: String) -> Dictionary:
	if (cfg.get("sin_descanso", []) as Array).has(id):
		return {}
	for o in Datos.mapa(id).get("objetos", []):
		if str(o.get("guion", "")) == "curar" and str(o.get("tipo", "")) == "npc" and str(o.get("si_bandera", "")) == "" and str(o.get("si_no_bandera", "")) == "":
			return o
	return {}

## El sitio de descanso YA VISITADO más cercano a ese mapa, contando saltos de mapa: {mapa, x, y, quien} (x, y: donde
## está quien lo cuida), o {} si no hay ninguno. Solo vale lo visitado: perder no sirve para saltarse caminos.
func descanso_cercano(origen: String) -> Dictionary:
	var v = Partida.datos.get("visitados", {})
	if typeof(v) != TYPE_DICTIONARY:
		return {}
	for par in Misiones._mapas_desde(origen):
		var id := str(par[0])
		if not v.has(id):
			continue
		var o := _quien_cuida(id)
		if not o.is_empty():
			return {"mapa": id, "x": int(o["x"]), "y": int(o["y"]), "quien": o}
	return {}

## Cómo se llama al hablar quien cuida el sitio: lo que ya pone delante de sus frases («Enfermera: …»), o su nombre.
func _voz(o: Dictionary) -> String:
	var t := str(o.get("texto", ""))
	var k := t.find(": ")
	if k > 0 and k <= 24 and not t.substr(0, k).contains(".") and not t.substr(0, k).contains("|"):
		return t.substr(0, k)
	var n := str(o.get("nombre", "")).strip_edges()
	return n.substr(0, 1).to_upper() + n.substr(1) if n != "" else ""

## Tras perder un combate (lo llama Principal): transición suave. Texto, el jugador se tambalea, la pantalla se va a
## negro despacio con «Un rato después…», y despierta en el sitio que diga el mapa o el combate (al_perder) o, si no,
## en el sitio de descanso visitado más cercano, donde quien lo cuida le dice algo. Leve: no se pierde nada, el equipo
## queda curado y pasa un rato (pasos_desmayo).
func desmayo(P, al_perder: String) -> void:
	var M = P.mundo
	print("DESMAYO en ", M.mapa_id)
	await P.decir(texto("texto_derrota", "Tus alimañas no pueden más…"))
	for d in ["izquierda", "abajo", "derecha", "abajo", "izquierda", "abajo"]:
		M.dir = d
		M.queue_redraw()
		await P.pausa(0.14)
	M._fundido_texto = texto("letrero_despertar", "Un rato después…")
	await M.funde(1.0, 1.3)
	await P.pausa(1.2)
	Partida.curar_equipo()
	pasar(numero("pasos_desmayo", 100))
	var sitio := al_perder.strip_edges().split(" ", false)
	var xy := (sitio[1] if sitio.size() > 1 else "").split(",")
	var cuida := {}
	var frase := ""
	if sitio.size() >= 2 and xy.size() == 2 and Datos.mapa(sitio[0]).has("filas"):
		M.cargar_mapa(sitio[0], int(xy[0]), int(xy[1]), sitio[2] if sitio.size() > 2 else "arriba")
		frase = "Te apartaste a un lado a esperar. Tus alimañas ya están repuestas."
	else:
		var s := descanso_cercano(str(M.mapa_id))
		if s.is_empty():
			M.cargar_mapa(str(Datos.cfg("mapa_inicial", "casa")), int(Datos.cfg("x_inicial", 4)), int(Datos.cfg("y_inicial", 4)), "abajo")
			frase = "Volviste a casa como pudiste. Tus alimañas ya han descansado."
		else:
			cuida = s["quien"]
			M.cargar_mapa(str(s["mapa"]), int(s["x"]), int(s["y"]) + 1, "arriba")
			for d in [[0, 1, "arriba"], [-1, 0, "derecha"], [1, 0, "izquierda"], [0, -1, "abajo"]]:
				var x: int = int(s["x"]) + d[0]
				var y: int = int(s["y"]) + d[1]
				if not M.casilla(x, y).get("solido", false) and M.objeto_en(x, y) == null:
					M.cargar_mapa(str(s["mapa"]), x, y, d[2])
					break
	M.desatascar()
	print("DESPIERTA en ", M.mapa_id, " ", M.jx, ",", M.jy)
	await M.funde(0.0, 1.0)
	M._fundido_texto = ""
	if not cuida.is_empty():
		var frases: Array = cfg.get("frases_despertar", [])
		var voz := _voz(cuida)
		if frases.is_empty() or voz == "":
			frase = texto("texto_despertar_solo", "Abres los ojos un rato después. Tus alimañas ya están repuestas.")
		else:
			frase = str(frases[Partida.rng.randi_range(0, frases.size() - 1)])
			var trozos: Array = []
			for t in frase.split("|"):
				trozos.append("%s: %s" % [voz, t.strip_edges()])
			await P.decir(trozos)
			return
	await P.decir(Misiones.paginas(frase))
