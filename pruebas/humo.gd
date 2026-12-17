extends Node
## Prueba de humo del constructor (NO es la verificación independiente).
## Uso: godot --headless --path . -- --prueba=res://pruebas/humo.gd --guardado=/tmp/x.json [--fase=2] [--fotos=1]
## Juega con las mismas teclas que una persona (principal.pulsar) y con pasos de casilla.

const MenuPausa = preload("res://codigo/menu.gd")  ## el menú de pausa: lleva «opciones» y «sel» como un diálogo
const Dialogo = preload("res://codigo/dialogo.gd")
const Combate = preload("res://codigo/combate.gd")

var P
var M
var fallos := 0

func _ready() -> void:
	P = get_parent()
	M = P.mundo
	_correr.call_deferred()

func cuadros(n: int = 2) -> void:
	for i in n:
		await get_tree().process_frame

func comprobar(cond: bool, que: String) -> void:
	print(("OK     " if cond else "FALLO  ") + que)
	if not cond:
		fallos += 1

func foto(nombre: String) -> void:
	if not Partida.args.has("fotos") or DisplayServer.get_name() == "headless":
		return
	await cuadros(3)
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path("res://capturas/" + nombre + ".png"))

func arriba_pila() -> Variant:
	return P.pila.back() if not P.pila.is_empty() else null

func pulsar(a: String) -> void:
	P.pulsar(a)
	await cuadros()

## Acepta textos hasta que no quede ninguna caja abierta o aparezca una lista de opciones.
func pasar_textos() -> void:
	for i in 400:
		var t = arriba_pila()
		if t != null and t.get("linea") != null:
			await pulsar("aceptar")  # petición de nombre: se acepta el que viene
			continue
		if t == null or not ((t is Dialogo or t is MenuPausa)):
			return
		if not t.opciones.is_empty() and t._ultima():
			return
		await pulsar("aceptar")

func opcion(k: int) -> void:
	await pasar_textos()
	var t = arriba_pila()
	for i in k:
		await pulsar("abajo")
	await pulsar("aceptar")

func andar(d: String, n: int) -> void:
	for i in n:
		M.paso(d)  # sin esperar: si salta un combate, lo lleva la prueba
		await cuadros(1)
		# Al cruzar una puerta el mapa funde a negro y vuelve (15-12): mientras dura, el mando no responde. La prueba
		# mueve al jugador sin pasar por el mando, así que espera aquí lo que esperaría un jugador.
		for k in 120:
			if not M.bloqueado or arriba_pila() != null:
				break
			await cuadros(1)
		if arriba_pila() != null:
			return

## Lleva un combate entero. captura: id de la especie que se quiere capturar ("" = ninguna).
func combate(captura: String) -> String:
	var c = null
	for n in P.pila:
		if n is Combate:
			c = n
	if c == null:
		return ""
	var especie: String = c.rival["especie"]
	var res := [""]
	c.terminado.connect(func(r): res[0] = r)
	for i in 3000:
		if res[0] != "":
			break
		var t = arriba_pila()
		if (t is Dialogo or t is MenuPausa) and not t.opciones.is_empty() and t._ultima():
			var primera := str(t.opciones[0])
			if primera == "Luchar":
				if especie == captura:
					if Partida.cuantos("red") == 0:
						Partida.sumar("red", 5)  # trampa de la prueba de humo: no quedarse sin redes
					var debil: bool = c.rival["vida"] * 2 < Partida.Alimana.vida_max(c.rival)
					await opcion(1 if debil else 0)
				else:
					await opcion(4)
			else:
				await opcion(0)
		else:
			await pulsar("aceptar")
	await pasar_textos()
	await cuadros(3)
	return res[0] + ":" + especie

func _correr() -> void:
	await cuadros(5)
	if Partida.args.get("fase", "1") == "2":
		await _fase2()
	else:
		await _fase1()
	print("RESULTADO: %s (%d fallos)" % ["BIEN" if fallos == 0 else "MAL", fallos])
	get_tree().quit(0 if fallos == 0 else 1)

func _fase1() -> void:
	await foto("01_titulo")
	await pulsar("aceptar")  # Partida nueva (no hay guardado)
	await pasar_textos()
	comprobar(M.mapa_id == "casa_campeon" and M.visible, "la partida nueva empieza en tu casa, en la Plaza de los Vecinos de Badajoz")
	await foto("02_casa")
	await andar("abajo", 3)
	comprobar(M.mapa_id == "badajoz", "al salir de casa se llega a Badajoz (mapa: %s)" % M.mapa_id)
	await foto("03_badajoz")
	# Badajoz del plano A11 (14-12): la ciudad es grande, así que los trechos largos se saltan colocando al
	# jugador; lo que se comprueba se anda. Tu casa da a la calle de la Puerta de Palmas (21,42).
	comprobar(M.jx == 51 and M.jy == 22, "y se sale delante de tu puerta, al norte de la ciudad (%d,%d)" % [M.jx, M.jy])
	await andar("abajo", 1)
	await andar("derecha", 3)
	# Las zapatillas las pone Jorge en su tienda, más abajo. Aquí nadie para al jugador.
	await pasar_textos()
	comprobar(arriba_pila() == null and not M.bloqueado and Partida.cuantos("zapatillas") == 0, "por las calles del casco nadie para al jugador (las zapatillas las pone Jorge en su tienda)")
	# Sin alimaña no se puede salir por el este: el vecino y las vallas cierran la plazuela de la salida a las Vegas
	M.cargar_mapa("badajoz", 72, 61, "derecha")
	await cuadros(4)
	await andar("derecha", 8)
	comprobar(M.jx == 75 and M.jy == 61 and M.mapa_id == "badajoz" and M.objeto_en(76, 61) != null, "sin alimaña, un vecino corta el paso al este (%d,%d)" % [M.jx, M.jy])
	M.cargar_mapa("badajoz", 64, 28, "arriba")
	await cuadros(4)
	await andar("arriba", 1)
	comprobar(M.mapa_id == "laboratorio", "se entra al laboratorio (mapa: %s)" % M.mapa_id)
	await andar("arriba", 3)
	await foto("04_laboratorio")
	await pulsar("aceptar")  # cesta de la derecha: ocelin
	await foto("05_eleccion")
	await opcion(0)
	await pasar_textos()
	var eq: Array = Partida.datos["equipo"]
	comprobar(eq.size() == 1 and eq[0]["especie"] == "ocelin", "se elige una de las tres iniciales y entra en el equipo")
	comprobar(Partida.cuantos("red") == 0 and Partida.cuantos("perras") == 30 and not Partida.tiene_cuaderno(), "la profesora ya no da redes: da ungüentos y 30 perras, y todavía no hay Cuaderno")
	# Desde el 16-12 (D-POKEHISPANIA-ZAPATERIA-JORGE) la profesora manda primero a por las zapatillas y luego da la del cuaderno
	comprobar(Misiones.estado("las_zapatillas_de_jorge") == "activa" and Misiones.estado("cuaderno_dra_blanco") == "", "la profesora manda a la zapatería de Jorge al entregar la inicial")
	await andar("abajo", 4)
	comprobar(M.mapa_id == "badajoz" and M.jx == 64 and M.jy == 28, "se sale del laboratorio")
	M.cargar_mapa("badajoz", 57, 22, "arriba")
	await cuadros(4)
	await andar("arriba", 2)
	comprobar(M.mapa_id == "zapateria_jorge", "se entra a la zapatería de Jorge (mapa: %s)" % M.mapa_id)
	await andar("arriba", 4)
	await pulsar("aceptar")
	await pasar_textos()
	comprobar(Partida.tiene_calzado() and Misiones.estado("las_zapatillas_de_jorge") == "hecha", "Jorge te pone las zapatillas")
	var prof: Dictionary = Datos.personas["profesora"]
	M.cargar_mapa("laboratorio", int(prof["x"]), int(prof["y"]) + 1, "arriba")
	await cuadros(4)
	await pulsar("aceptar")
	await pasar_textos()
	comprobar(Misiones.estado("cuaderno_dra_blanco") == "activa", "de vuelta, la profesora da la misión del cuaderno")
	M.cargar_mapa("badajoz", 72, 60, "derecha")  # por el carril de arriba se llega a la fila de la Dra. Blanco
	await cuadros(4)
	await andar("derecha", 5)
	comprobar(M.mapa_id == "vegas", "por el este se llega a las Vegas del Guadiana, ya no a la Siberia (mapa: %s)" % M.mapa_id)
	await foto("06_vegas")
	await andar("derecha", 11)
	await andar("arriba", 1)  # la Dra. Blanco está justo encima del camino: solo gira
	await pulsar("aceptar")
	await pasar_textos()
	comprobar(Partida.tiene_cuaderno() and Partida.cuantos("red") == 5 and Misiones.estado("cuaderno_dra_blanco") == "hecha", "la Dra. Blanco da el Cuaderno y 5 redes (misión 1 cumplida)")
	comprobar(Partida.datos["cuaderno"].get("ocelin", "") == "capturada", "al recibir el Cuaderno se apunta la inicial")
	await andar("izquierda", 3)
	await andar("arriba", 4)
	# Vueltas por los carrizos hasta capturar un galápago
	var capturado := false
	var combates := 0
	var foto_hecha := false
	for vuelta in 400:
		if capturado:
			break
		for d in ["derecha", "derecha", "izquierda", "izquierda", "izquierda", "izquierda", "derecha", "derecha"]:
			M.paso(d)  # sin esperar: si salta un combate, lo lleva la prueba
			await cuadros(1)
			if arriba_pila() != null:
				combates += 1
				if not foto_hecha:
					await pasar_textos()
					await foto("07_combate")
					foto_hecha = true
				var r: String = await combate("galapozo")
				Partida.curar_equipo()  # trampa de la prueba de humo: entre combates se cura, para no depender de la suerte
				if r == "captura:galapozo":
					capturado = true
					break
				if M.mapa_id != "vegas":
					break
		if M.mapa_id != "vegas":
			comprobar(false, "la prueba se quedó sin alimañas en pie y volvió a casa")
			return
	comprobar(capturado, "aparece un galápago entre los carrizos, se combate y se captura (%d combates)" % combates)
	var en_equipo := false
	for ind in Partida.datos["equipo"]:
		if ind["especie"] == "galapozo":
			en_equipo = true
	comprobar(en_equipo, "el galápago capturada está en el equipo")
	comprobar(Partida.datos["cuaderno"].get("galapozo", "") == "capturada", "el galápago figura como capturada en el Cuaderno de campo")
	await pulsar("menu")
	await foto("08_menu")
	await opcion(0)
	await foto("09_equipo")
	await pulsar("cancelar")
	await opcion(1)
	for i in 13:
		await pulsar("abajo")
	await foto("10_cuaderno_ciervo")
	await pulsar("cancelar")
	await opcion(2)  # el menú recuerda dónde estaba (Cuaderno): dos más abajo es Guardar
	await pasar_textos()
	await pulsar("cancelar")
	comprobar(FileAccess.file_exists(Partida.ruta_guardado), "al guardar desde el menú se escribe el fichero de partida")
	print("POSICION %s %d %d" % [M.mapa_id, M.jx, M.jy])

func _fase2() -> void:
	var t = arriba_pila()
	comprobar(t != null and str(t.opciones[0][1]) == "continuar", "al volver a abrir, el título ofrece Continuar")
	await pulsar("aceptar")
	await cuadros(3)
	comprobar(M.mapa_id == "vegas", "la partida sigue en las Vegas (mapa: %s, casilla %d,%d)" % [M.mapa_id, M.jx, M.jy])
	var especies: Array = []
	for ind in Partida.datos["equipo"]:
		especies.append(ind["especie"])
	comprobar("galapozo" in especies and especies.size() >= 2, "el equipo cargado conserva la inicial y el galápago: %s" % str(especies))
	comprobar(Partida.datos["cuaderno"].get("galapozo", "") == "capturada", "el Cuaderno cargado conserva el galápago")
	comprobar(typeof(Partida.datos["equipo"][0]["nivel"]) == TYPE_INT, "los niveles se cargan como números enteros")
